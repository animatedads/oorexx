# Bringing the other parts into the native designer

- **Architecture:** Tom Dyer. The brief (12 Dec 2026): Muse is writing an
  XML editor and a JSON editor for the editor; the studio should show a
  class explorer; consider how to bring the other parts in.
- **Design and code:** Claude (Opus 5.5)
- **Written by:** Claude (Opus 5.5), 12 Dec 2026

This note says where each part goes in OodStudio, what it must provide, and
in what order. It extends `NATIVE_PLAN.md`, whose phases 1 to 3 are done.

## Three rules that every part follows

These rules are why the studio so far runs unchanged on Windows ooDialog,
ooDialog/WASM and Qt6.

1. **Only upstream ooDialog calls.** A part draws itself through a dialog's
   own controls and `getDC`. It does not call a port's extras or JavaScript.
2. **The model has no dialog.** Each part is a model class with no dialog
   (tested natively by a `tests/tNN` file) plus a thin host on the dialog
   (tested by one set of `tests/ood` steps on the page and on Qt).
3. **Hosts come in as mixins.** For example `OodSurfaceHost`,
   `OodRichEditHost`, `OodFlowChartHost`. The studio inherits them and owns
   the layout through `OodSplitter`.

## Where each part goes

| Part | Who | Where in the studio | State |
|---|---|---|---|
| Class explorer | Claude | under the property grid (right column) | **done, v0.42** |
| XML editor | Muse | the editor area, as a language of OodRichEdit, in a document of its own | **in, v0.43** (`JSONXML.md`) |
| JSON editor | Muse | the same | **in, v0.43** |
| Markdown editor | Muse | the same | **in, v0.46** (`MARKDOWN.md`) |
| svn and cvs plugins | Muse | Repository (phase 4), and the page's Repository... now | **in, v0.46** (`SCM_PLUGINS.md`) |
| Agent box (Claude Code, Codex, Gemini CLI, Cornerman) | Claude | under the class explorer, its own pane | **in, v0.49** (`AGENTBOX.md`) |
| Portability (Windows, Linux, the page) | Claude | Code, Portability... (a report); the plugin's findings in the page | **in, v0.52** (`PORTABLE.md`) |
| Documents (more than one text open) | Claude | tabs above the editor | next |
| Program view (the generated `.rex`) | Claude | a read-only Rexx document | with documents |
| Design source (the `::RESOURCE`) | Claude | a plain-text document in the design's own line format | with documents |
| Libraries, Plugins, Repository, Strings | Claude | dialogs from a Project menu (phase 4) | planned |
| Insert (snippets) and Ask | Claude | the Edit menu, into the editor | planned |
| Chart editing (Wrap in do...end, Delete) | Claude | the flow chart's own menu (OodFlowChart commands) | planned |
| Database Lab, Object Editor | ChatGPT / Claude | a Tools menu, each in its own window | when they have a native host |

## The class explorer (done, v0.42)

The model is `OodClassExplorer.cls`, with no dialog in it. It reads through
OodRichEdit's `OodRexxScope`, so the explorer, completion and tooltips always
agree. It has three groups:

- **This form:** the classes of the form's generated program, shown with what
  they subclass ("Shop (UserDialog)"). The group is built again whenever the
  design changes.
- **One group per library:** at present ooDialog.cls, found through
  `.UserDialog~package`. Phase 4 adds the design's own libraries here,
  through `addLibrary`.
- **ooRexx:** the classes in `.environment` that are not already in the
  groups above.

Choosing a class shows its own methods, with class methods marked "(class)",
and puts its declaration in the status line ("class DlgUtil ... (ooDialog.cls)").

Choosing a method:
- puts its signature in the status line (`.DlgUtil~screenSize`,
  `Shop~total(a, b)`);
- for a method of the form, opens its code in the editor;
- for one written by the designer (`defineDialog`, `init`), says so.

Method names are spelt as the library's source writes them: the model reads
the `::method` lines of the library and of the packages it requires. ooRexx
itself answers method names in upper case.

`tests/t20_classes` has 16 checks. `tests/ood/st04_classes` passes on both
runners.

## Muse's XML and JSON editors: what fits

OodRichEdit is built for this. A language is a class with no dialog, and the
editor takes any number of providers. For Muse's editors to drop in, each
should be:

1. **A language:** a subclass of `OodLanguage` (`OodEditLang.cls`) with:
   - `name` ("xml" / "json");
   - `tokens(text, stateIn)`, which answers `.array~of(runs, stateOut)`, where
     runs are `[startCol, length, styleName]` in order. The state carries
     what crosses line ends: inside a comment, CDATA, an open string, the
     nesting depth.
   - `indentAfter(line)`, `pairs`, `wordChars` and `lineComment`
     (`lineComment` is "" for both).

   It should use the editor's style names (`keyword`, `string`, `comment`,
   `number`, `operator` and the rest in `OodEditStyles`) and add its own only
   through `OodEditStyles~set`, so a theme covers every language.
2. **Providers, as wanted:**
   - an `OodAssistProvider` for completion (element and attribute names; JSON
     keys from a schema);
   - an `OodHoverProvider` (the path to the node under the mouse:
     `/order/line[2]/@qty`, `$.lines[1].qty`);
   - an `OodDropHandler` if a dropped file should do more than insert text.
3. **A check:** `check(text)` answering `OodFinding`s (`OodEditGuard.cls`),
   with the line, column and message of each error. The studio shows them
   the way it will show Boston Crab's findings for Rexx.
4. **An outline:** `outline(text)` answering a tree (an array of directories:
   NAME, LINE, CHILDREN). The studio shows it in the explorer's place while
   an XML or JSON document is in front. This reuses the explorer's tree, so
   it needs nothing more of Muse's than the data.
5. **One routine to attach it all,** as `oodUseRexx(editor)` does for Rexx:
   `oodUseXml(editor)` and `oodUseJson(editor)`.
6. **Tests:** `tNN` files that run natively with no dialog; any dialog test as
   `tests/ood` steps that the page and Qt runners both accept. On the Qt
   runner, choose tree items with `.ood-tv >> text=...` unquoted.

The studio picks the language by the document's file type, through a small
registry (`.OodLanguages~register("json", "oodUseJson")`), so neither editor
needs to know the studio.

## Documents: more than one text in the editor area (next)

The studio has one OodRichEdit. It will hold several documents, with a tab
strip (an upstream `createTab`) above it. A document is:
- a title;
- a language;
- its text, kept in its own `OodTextBuffer` with caret and scroll;
- where it saves: an event or method of the design, a file, or nothing
  (read-only).

Switching a tab swaps the buffer. There is one editor control, so nothing is
shown or hidden, which keeps to calls the page and Qt already pass.

The first documents:
- the event and method code (as now);
- **Program**, the generated `.rex`, read-only (the page's Program button);
- **File, Open file...** for any text, with the language chosen by its type;
- **Design source**: the `::RESOURCE oodDesign` text. This is the design's
  own line format (`form name=Order title=...`), not JSON. It is editable,
  and read back through `.OodDesign~fromSource` when it is saved.

## Phase 4 and the rest

Each of these is already a model with no dialog, used by the page:
- Libraries: `LibraryProviders.cls` (the page carries it in `site/`);
- Plugins: `OodPlugins.cls`;
- Strings: `OodNls.cls`;
- Repository: the source-control plugins of `OodPlugins.cls`.

The native work is one dialog each, opened from a **Project** menu, with the
same `tests/ood` pattern. Database Lab and Object Editor are separate
programs; the studio starts them from a **Tools** menu once they have a
native host, and until then says they are in the page.

## Order

1. Documents and tabs, with the Program view (Claude).
2. The language registry: done in v0.43 (`OodLanguages.cls`), with Muse's
   XML and JSON. Their `check` and `outline` (points 3 and 4 above) are
   still to come from Muse.
3. Phase 4 dialogs (Claude).
4. Tools launchers, as the Database Lab and Object Editor get native hosts.
