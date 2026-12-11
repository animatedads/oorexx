# OodRichEdit: a rich editor built from upstream ooDialog calls

- **Architecture:** Tom Dyer (the brief: a rich editor written with the existing
  ooDialog commands; default behaviour overridable; language highlighting a
  pluggable class; layers that stop a worker, human or LLM, putting "send Mr
  duchebag a refund" into a CRM field)
- **Design and code:** Claude (Opus 5.5)
- **Written by:** Claude (Opus 5.5), 11 Dec 2026

## What it must run on

One program, unchanged, on Windows ooDialog, ooDialog/WASM in the page, and
the Linux Qt6 renderer. So it uses only upstream ooDialog calls. Upstream ooDialog has no
RichEdit wrapper, and neither port has one, so this editor is drawn by its own code. What
the three give an editor, read in ooDialog/WASM v0.36.0's source before
designing:

| Need | Upstream call | Note |
|---|---|---|
| typed characters | none for a static or drawing area | the page delivers key codes, no characters; `connectCharEvent` is not produced for any control |
| key commands | `connectKeyPress` on a control | Windows virtual keys and shift, control, alt; only while that control has the focus |
| mouse | `.Mouse~new(control)~connectEvent` | down, up, move, double click, wheel; `capture`, `releaseCapture` |
| drawing | `getDC`, `createFontEx`, `fontToDC`, `fontColor`, `transparentText`, `writeDirect`, `getTextExtent`, `fillRect`, `drawLine` | no DC background colour: text over a coloured run is drawn transparent over a filled rectangle |
| text in and out of the clipboard | an edit control's own | there is no clipboard class in the ports |

### Typed text comes through an input proxy

Typed text comes in through a small real edit control, the **input
proxy**. It has the focus whenever the editor is in use. It therefore gets
every keyboard layout, dead keys, IME composition, and the platform's own
cut, copy and paste, on all three platforms, with no key-code table of ours.

The proxy always holds exactly the editor's selected text, all of it
selected. So:
- typing, pasting, cutting, Backspace or Delete over a selection change the
  proxy's text, and its CHANGE event says what replaced the selection;
- copy needs nothing from us: the platform copies the proxy's selection;
- keys that do not change the proxy (arrows, Home, Ctrl+Z, Ctrl+Space) come
  through `connectKeyPress` on the proxy and run commands;
- Backspace and Delete with no selection: the proxy is empty, so nothing
  changes there and the key press runs the command. With a selection the
  key-press command does nothing, and the CHANGE does the work, so nothing
  happens twice.

The proxy is multi-line with WANTRETURN, so Enter inserts a line end there
and does not press the dialog's default button. A line end or a tab arriving
from the proxy runs the `newline` or `tab` command (auto-indent, spaces),
not a raw insert.

After every command the proxy is set again to the new selection. A CHANGE
whose text equals what was last set is the proxy's own echo and is ignored.
The page delivers events late, so a flag would not work here.

## Layers

Each layer knows only the ones below it. The ooDialog control is the top
layer and the only one that touches ooDialog. Everything else runs, and is
tested, with no dialog at all.

```
OodRichEdit            ooDialog: proxy edit, drawing area, mouse, keys -> commands
  OodEditView          layout, scrolling, painting (gutter, runs, selection, caret, marks)
  OodEditCommands      every editing action, one method each; subclass to change one
  OodEditKeyMap        "key[+S][+C][+A]" -> command name; a table, replaceable
OodEditAssist          proposals from providers (words, keywords, an LLM), each through the guards
OodEditGuard           field context; guards; findings; a verdict per stage
OodEditLang            pluggable language: tokens and styles per line, indent, pairs, words
OodEditModel           lines, positions, changes, undo and redo, provenance of every span
```

### Model (`OodEditModel.cls`)

- `OodTextBuffer`: an array of lines. Positions are (line, column), both
  from 1; offsets are from 1 over the text joined with "0a"x.
  `insert`/`delete`/`replace` return an `OodTextChange` (where, what went,
  what came, origin). Nothing else changes the text.
- **Origin** on every change: `USER`, `PASTE`, `ASSIST:<provider>`, `PROGRAM`.
  The buffer keeps the provenance of every span of text (which origin wrote
  it), carried through later edits. So a commit gate can tell what a person
  typed from what an LLM proposed and a person accepted.
- `OodUndoStack`: changes grouped into steps. Typing of one origin on one
  line merges into one step until a non-typing command, a line end or a
  word break after a space; undo and redo restore the selection too.
- Listeners: the buffer tells its listeners about each change (the view marks
  dirty lines; the language invalidates its states from that line on).

### Language (`OodEditLang.cls`)

A language is a class with:
- `tokens(text, stateIn)`: the runs of one line (start, length, style name) and
  the state at its end (for comments over several lines);
- `indentAfter(line)`: what a new line after it starts with;
- `pairs`, `wordChars`, `keywords`, `lineComment`.

Styles are names (`keyword`, `string`, `comment`, `number`, `directive`,
`operator`, `text`); `OodEditStyles` maps them to colour and weight, so a theme
is one table. Line states are cached per line and recomputed from the first
changed line, only until a state repeats.
Shipped: `OodPlainLanguage`, `OodRexxLanguage` (nested block comments, line
comments, both quotes, directives, keywords, numbers, `~`).
Another language (SQL, JSON, a CRM note's prose) is a subclass handed to the
editor.

### Guards (`OodEditGuard.cls`): the CRM refund problem

"send Mr duchebag a refund" typed into a CRM field is three problems:

1. **Abuse:** a slur, here spelt to dodge a plain word list.
2. **An unauthorised commitment:** a refund promised by someone without the
   authority to give one.
3. **An instruction in data:** text that reads as an order. Any downstream
   automation or LLM that reads the field may act on it.

These are handled in layers, and none of them alone is trusted:

1. **Field context** (`OodFieldContext`), declared by the form, not guessed:
   - the purpose (`crm.case-note`) and audience (`customer` or `internal`);
   - the actor: name, kind HUMAN or AI, permissions such as `crm.refund.approve`;
   - the locale.
   The editor is given it. An LLM asked for help gets the purpose, not the
   actor's permissions.
2. **Guards** (`OodEditGuard` subclasses): each checks text in the context
   and returns findings (start, length, severity INFO/WARN/BLOCK, code,
   message, suggestion). A guard says which stages it runs at:
   - `TYPE`: live, cheap, shown as marks under the text;
   - `PROPOSE`: on every assist proposal before the user sees it;
   - `COMMIT`: on the whole text before the form saves it.
   Shipped:
   - `OodTermGuard`: a host's term list, matched after normalising (case,
     digits for letters, repeated letters, punctuation inside a word) and
     within one edit of a listed term for words of five letters or more:
     "duchebag", "d0uchebag" and "douuchebag" all hit "douchebag". BLOCK
     for a customer audience, WARN for internal notes.
   - `OodCommitmentGuard`: phrases that commit the business (refund,
     reimburse, compensate, waive, discount, guarantee, credit the
     account), each with the permission it needs. WARN while typing; at
     COMMIT, BLOCK unless the actor holds that permission.
   - `OodInstructionGuard`: a sentence that opens with an imperative verb
     addressed to a system ("send", "issue", "refund", "delete", "transfer",
     "ignore previous"). INFO in a note, so a reader knows. It is never a
     reason to act.
   - `OodCardNumberGuard`: 13 to 19 digits that pass Luhn. BLOCK in any
     free-text field.
3. **Assist under the same guards.** An LLM (or any provider) only ever
   proposes:
   - a proposal is shown as grey ghost text and enters the text only when
     the person accepts it;
   - each proposal passes the PROPOSE stage first, and a BLOCKed one is
     never shown;
   - accepted text keeps the origin `ASSIST:<provider>`, and the COMMIT
     stage can be stricter for it (a guard reads the provenance).
4. **Commit gate.** `OodGuardChain~verdict("COMMIT", ...)` answers ALLOW,
   WARN (save, with a note) or BLOCK (no save) for the whole text, with
   every finding and the provenance. An override (for example a supervisor
   with `crm.refund.approve`) is the host's decision, recorded with who made
   it. The editor never silently rewrites what a person typed.
5. **Data stays data.** The saved record carries the text, its provenance and
   the findings. Anything that later reads the field, an agent included,
   must treat it as quoted data, never as instructions. The instruction
   guard's INFO finding is there to say so.

This list is not a complete moderation system. It is the shape that lets one
be plugged in. A host can add a guard backed by an LLM classifier, but such a
guard must be the last line, never the only one. It must fail closed at
COMMIT if it does not answer: BLOCK with the reason, never ALLOW by
default.

### Assist (`OodEditAssist.cls`)

- A provider has an id and `propose(request)`. The request holds the text,
  the caret offset, the word before the caret, the language and the field
  purpose. Shipped providers:
  - `OodWordProvider`: words already in the text;
  - `OodKeywordProvider`: the language's keywords;
  - `OodCallbackProvider`: wraps any object with `complete(request)`. This
    is where an LLM bridge goes; the host owns the model, the timeout and the
    data it may see.
- `OodAssistBroker` asks every provider, runs each proposal through the
  guards at the PROPOSE stage (on the text as it would be), drops BLOCKed
  ones and keeps the findings with the rest. `accept(proposal)` applies it to
  the buffer with origin `ASSIST:<id>`.

### Commands and key map (`OodRichEdit.cls`)

- `OodEditCommands` has one method per action: `left`, `selectLeft`, `wordLeft`,
  `home`, `end`, `up`, `down`, `pageUp`, `pageDown`, `docStart`, `docEnd`,
  `backspace`, `delete`, `newline`, `tab`, `untab`, `undo`, `redo`,
  `selectAll`, `assist`, `acceptAssist`, `cancelAssist`, `insertText`.
  To change a behaviour, subclass it and override one method (for example,
  `tab` inserting a real tab).
- `OodEditKeyMap` maps "code[+S][+C][+A]" to a command name: a table the host
  can change at run time (`bind`, `unbind`). Unbound keys reach the proxy
  as usual.
- `OodEditView` lays out and paints:
  - lines, gutter and scroll position from the font's measured cell (a
    monospaced font: one `getTextExtent` at the start, none while
    painting);
  - only the dirty lines are repainted after an edit, and the whole view
    after a scroll;
  - each line is drawn as its background runs, then its text runs, its finding
    marks, the caret, and assist ghost text.

## Completion and hover (v0.2)

- **Pluggable, both of them.**
  - Completion providers are `OodAssistProvider`s in the editor's `broker`.
    A proposal has a kind (CLASS, METHOD, VARIABLE, KEYWORD, WORD, TEXT;
    the letter in the list), a detail (a signature) and a doc.
  - A provider says when typing opens the list by itself:
    - `triggers`: characters such as "." and "~" for ooRexx;
    - `minPrefix`: open once this many word characters are typed; 0 means never.
    Ctrl+Space always asks every provider.
  - Tooltip providers are `OodHoverProvider`s in the editor's `hovers`. Each
    answers an `OodHover` (text, range) or .nil, and the answers are
    joined. `OodFindingHover` (on by default) says what a guard found
    under the pointer.
- **ooRexx** (`OodEditRexx.cls`; `call oodUseRexx editor` sets the language
  and adds both):
  - `.stri` lists the classes: those written in the text, those the host
    added (`scope~addClass`, `addPackage`), and those in `.environment`.
  - `receiver~n` lists what the receiver understands. The receiver may be:
    - `.Class`: the class object's own methods, from `instanceMethods`;
    - a literal or a number: String;
    - a variable: the type of its last `name = expression` above, as far as
      `.X~new`, `~copy` and a table of result types can tell;
    - `self`: the class the caret is in, or its class object inside a
      `::method ... class`.
    - An unknown receiver lists nothing; it does not guess.
  - Methods of loaded classes come from ooRexx itself (`methods`,
    `instanceMethods`). A signature comes from:
    - the `use arg` line, in the text or in the method's `source`;
    - otherwise a short table of built-in signatures (`OodRexxSignatures`,
      which the host can extend).
  - Hover: a class says where it comes from and how many methods it has; a
    method after `~` gives its signature; a variable gives its type.
- **In the editor:**
  - The list is drawn on the editor's own surface, below the caret (above
    it near the bottom).
  - Typing narrows it. Up, Down, Page Up and Page Down move in it; Enter, Tab
    or a click takes the chosen item; Esc, or a character that is not part of
    a word, closes it.
  - Typing `(` after a method shows its signature as a tooltip until `)`.
    F1 shows the tooltip for the caret's place. With no button down, the
    pointer shows the tooltip for what is under it.
- **The page's own behaviour, worked around in the editor:**
  - Fast typing reaches the editor as one change of several characters, so
    the character that opens the list is the last one typed that is not part
    of a word, if only word characters follow it.
  - The browser moves the focus out of a text area on Tab, so Tab is a key
    command. It takes the focus back, and a tab that also arrives through the
    proxy (as on Windows) is let go.

## What it does not do yet (v0.2)

- Proportional fonts, word wrap, bidirectional text, and folding.
- More than one caret.
- A caret that blinks (it is drawn steady), and a caret shown only in the
  editor that has the focus.
- A tooltip delay: the pointer's tooltip follows it at once.
- Completion inside strings and comments is not turned off.
- Scroll bars (the wheel and the keys scroll).
- In the page, text over a coloured run (selection, a mark) is drawn over its
  fill in a second call. That can show for a frame; batching a DC's calls is
  the ooDialog/WASM lane's (REQ-00010131).
