# Markdown in the editor

- **Architecture:** Tom Dyer
- **Markdown design and code:** Muse (Meta Muse). Muse wrote everything
  from "Muse's README" on, as delivered on 12 Dec 2026.
- **Taking it into the designer (this first part):** Claude (Opus 5.5)

## Taken into the designer (v0.46)

- **Files:**
  - `src/OodEditMarkdown.cls`, Muse's code, with the designer's licence
    notice (CPL 1.0, copyright Tom Dyer; Tom Dyer's decision) above
    Muse's header;
  - Muse's test as `tests/t23_markdown.rex`, with only its name changed.
    Muse's 148 checks pass natively and on ooRexx/WASM.
- **Registered:** `OodLanguages` picks markdown for `.md`, `.markdown` and
  `.mkd` files.
- **Live:** `tests/ood/re06_markdown` types `See [use](#us` into a real
  OodRichEdit. The heading-anchor list offers `use-it`, and Enter takes
  it. It passes on ooDialog/WASM v0.36.0 and Qt6 v0.17.0, which closes
  Muse's gap "Not yet run in the live Designer".
- **Pairs:** `"[]()"`, used for bracket matching only. Same-character pairs
  (quotes, backticks, asterisks) cannot be matched, so leaving them out was
  right.
- **The plugin entry Muse proposed:** not needed. Languages are chosen by
  `OodLanguages`, not loaded as plugins.

---

# Muse's README


Highlighting and completion for Markdown (.md) files in OodRichEdit, the
Designer's advanced editor control. One language (`OodMarkdownLanguage`)
and one completion provider (`OodMarkdownCompletion`), plugging into the
editor's existing language and assist infrastructure exactly as the
ooRexx, JSON and XML languages do.

Architecture: Tom Dyer. Language/assist infrastructure: Claude (Opus 5.5).
Markdown design and code: Muse (Meta Muse), at Tom's invitation.

## Files

| File | What it is |
|---|---|
| `OodEditMarkdown.cls` | `OodMarkdownLanguage`, `OodMarkdownCompletion`, `::routine oodUseMarkdown` |
| `test_markdown.rex` | Headless tests (148 checks), no dialog |
| `README.md` | This file |

The class file requires `OodEditLang.cls` and `OodEditAssist.cls` (at the
end of the file, estate idiom) and belongs alongside the other editor
classes. Nothing in the Designer package was changed to make it.

## How to use

Mirror `oodUseRexx`: hand the editor to the routine and it sets the
language and puts the completion provider first in the broker's list. The
routine answers the language object.

```rexx
call oodUseMarkdown(editor)
...
::requires "OodEditMarkdown.cls"
```

## Style mapping

Only the editor's existing style names are used (a new name would render
as plain text colour). Highlighting is CommonMark-flavoured and
line-based: block constructs are recognised from the line, inline
constructs left to right within it, so whichever starts first wins (a
code span shields emphasis markers inside it, emphasis shields its
content as one run).

| Construct | Style |
|---|---|
| ATX heading (`#` to `######`, whole line) | `directive` |
| Fence line, info string included; closing fence | `operator` |
| Fenced code content, indented code, inline code | `string` |
| Bold, italic, strikethrough (markers included) | `keyword` |
| Inline HTML tag (`<b>`, `</b>`, `<?...?>`, `<!DOCTYPE ...>`) | `keyword` |
| Link/image brackets and parentheses, list markers, task checkbox, blockquote pipes in tables, horizontal rule, setext `=` underline, table delimiter row | `operator` |
| Link text, image alt text, reference label, link title | `string` |
| Link destination, autolink (`<https://...>`, `<name@host>`) | `number` |
| Blockquote `>` markers, HTML comment `<!-- ... -->` | `comment` |
| Everything else | (gap: renders as `text`) |

Two constructs carry state over lines, in the language's state string:
a fenced code block (`fence` plus the fence character and run length,
for example `fence`3` or `fence~4`, so only a closing fence of the same
character and at least that length ends it, and an unclosed fence runs
to the end of the document), and an HTML comment (`comment`). A backtick
fence whose info string contains a backtick does not open, as in
CommonMark, so inline code at the start of a line stays inline.

Emphasis follows simplified flanking rules: an opener may not be
followed by a blank, a closer may not be preceded by one, and underscore
emphasis may not open or close inside a word, so `snake_case_name` stays
plain where `a*b*c` emphasises. Backslash escapes of punctuation are
literal everywhere, in and out of link text.

Indent: after a list item, the next line aligns under the item text
(the checkbox of a task item counts as content, so it aligns under the
checkbox); after a blockquote line, the quote markers are returned as
the indent, so the quote keeps going. An empty item or empty quote ends
the list or quote instead. `indentAfter` only says what the next line
starts with, as with the ooRexx language.

Pairs: `"[]()"`. Quotes, backticks and asterisks are not included: how
`pairs` is consumed was not in the editor sources available while
writing this, so whether a same-character pair is supported is unknown,
and an unsupported entry could misbehave. One edit if it is supported.

## Completion behaviour

The provider (id `markdown`) checks the request's language first and
stays silent for any other, has `minPrefix` 0 (Ctrl+Space always works),
and never throws on malformed, mid-typing text. It opens by itself after
a `#` typed in a link destination. Nothing is proposed while the caret
is inside a fenced code block or an HTML comment.

- Inside a link destination starting with `#` (`[text](#` plus the typed
  prefix): the document's heading anchors, kind `WORD`, detail the
  heading text, in document order. Anchors are GitHub-style slugs of the
  ATX headings: rendered text (links reduced to their text, emphasis and
  code markers off) lowercased, punctuation dropped, blanks as hyphens,
  underscores kept, duplicate headings suffixed `-1`, `-2` and so on.
  Headings inside fenced code or HTML comments are not harvested. The
  proposal replaces the typed prefix with the slug; the `#` is already
  there. An anchor exactly as typed is not proposed to itself.
- Inside a reference link (`[text][` plus prefix, or a shortcut
  `[prefix` on Ctrl+Space): the reference labels defined in the
  document (`[label]: destination`), kind `WORD`, detail the
  destination, in document order. Matching is caseless with blanks
  collapsed, as CommonMark matches labels; the label is proposed as
  written in its definition, and the first definition of a label wins.
  Nothing is offered in image alt text (`![`).

Harvesting runs the language's own state machine over the document, so
fences and comments are honoured exactly as highlighting honours them.

## Test record

`test_markdown.rex`, run headlessly under local ooRexx 5.3.0 from a
folder containing the new file plus `OodEditLang.cls`,
`OodEditAssist.cls`, `OodEditModel.cls` and `OodEditGuard.cls` copied
from the Designer sources (v0.41): **148 checks, all pass, exit 0**.
Coverage: heading levels and non-headings; fence open/inside/close for
both fence characters, info strings, longer and shorter closing fences,
unclosed fences; indented code; inline code including double backticks;
bold, italic and strikethrough in both marker kinds, nesting as one run,
snake_case, escapes; inline, image, reference and collapsed links,
titles, angle destinations, autolinks, malformed links; reference
definitions; list markers, task checkboxes, non-lists; blockquotes
including nested; rules, setext underline, table delimiter rows and
pipes; HTML comments over lines, inline tags against comparisons;
indent after list, task and quote lines; anchor harvesting, slug rules,
duplicate suffixes, fence and comment exclusion; reference-label
harvesting, first-definition-wins, caseless matching; silence for other
languages and inside fences; and the `oodUseMarkdown` wiring against a
fake editor.

The provider and language themselves do not touch the guard classes;
proposals still pass through the editor's guards at PROPOSE, as every
provider's do.

## Proposed plugins/index.txt entry

For the Designer owner to consider; nothing was edited. One plugin, in
the format of the existing entries:

```
plugin markdown
  class = OodMarkdownPlugin
  main = markdown/OodEditMarkdown.cls
  files = markdown/OodEditMarkdown.cls
  provides = languages completion
  title.en = Markdown for the editor
  title.de = Markdown im Editor
  summary.en = Highlighting and completion for Markdown files: headings, fences, emphasis, links and tables, with heading anchors and reference labels from the text itself.
  summary.de = Hervorhebung und Vervollstaendigung fuer Markdown-Dateien: Ueberschriften, Codebloecke, Hervorhebungen, Verweise und Tabellen, dazu Ueberschrift-Anker und Referenzmarken aus dem Text selbst.
```

`OodMarkdownPlugin` does not exist yet: the deliverables are the
language and provider classes plus the `oodUseMarkdown` routine, and the
plugin-loader interface was not among the sources available here. The
entry therefore assumes either a thin wrapper class of that name
(calling the routine) added by the Designer owner, or a loader that can
take language/provider files directly. That is the one integration piece
this submission cannot settle on its own, exactly as with the JSON/XML
plugin.

## Honest gaps

- Not yet run in the live Designer or the WASM playground: headless
  tests only. Highlighting in a real OodRichEdit, the completion popup,
  and pair insertion are unexercised.
- Line-based, so block context is approximated. A `---` line is always a
  horizontal rule, even under a paragraph where CommonMark reads a
  setext heading underline, and the setext heading text line itself is
  styled as ordinary text; only the `=` underline is marked. Indented
  code (four or more blanks) cannot be told from list continuation, and
  a list or quote marker after any indent is read as a list or quote, so
  a deeply indented item highlights as an item rather than as code.
  Table delimiter rows are recognised by shape alone, and every `|` in
  a line is an operator, table or not.
- Emphasis is one run with simplified flanking, not the CommonMark
  delimiter stack: nesting is not separately styled, a link or code span
  inside emphasis is part of the emphasis run, and some edge cases
  (triple markers, emphasis across link text) colour approximately.
- A shortcut reference `[text]` is not styled as a link, since whether
  it is one depends on a definition elsewhere; bare URLs are not
  linkified, as in CommonMark. Reference definitions with the title on
  the following line are not read. Footnotes (`[^1]`) are not specially
  handled.
- Headings inside blockquotes are neither styled as headings nor
  harvested for anchors, and setext headings are not harvested. Slug
  generation drops non-ASCII letters, so a heading with accented letters
  anchors imperfectly; GitHub keeps them.
- Inline HTML is recognised by tag shape only: attributes are not
  separately styled, and a tag-shaped comparison (`a <b and c> d`) colours
  as a tag, as CommonMark would also parse it.
