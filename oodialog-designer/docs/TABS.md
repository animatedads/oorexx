# Tabs: a project's forms, code, documentation and overview (v0.60, v0.61)

Architecture: Tom Dyer. Code: Claude (Opus 5.5).

## Why

A 20-panel application, with its documentation open, will not fit on one
screen of the studio. Its forms, their code, their documentation and the
project's map now each go on a tab of their own. A change made on one tab
shows on all of them.

## What a tab is

| Tab | What it shows | Modes |
| --- | --- | --- |
| a form | one form of the project | **The form and its code** (the studio as before), **The code only** (the form put away), **The form with its documentation** (the documentation beside it) |
| a document | one Markdown document of the project, the whole width | none |
| Overview | the project's forms and which form opens which, on the chart; a click on a form opens its tab | none |

- **View** menu: the modes, Next tab, Previous tab, Close this tab, the
  project's forms, this form's documentation on a tab, the project's
  documents, and Overview.
- **Project** menu: New form, New document.
- **File** menu: Open project, Save project. File, New makes a new form on a
  tab of its own. File, Open opens a program on a tab of its own; a
  `.oodproj` file opens as a project.
- A tab whose form or document has changed and is not saved is marked `*`.

## One design, many views

- **Designs.** `OodDesign` tells its listeners after every change that
  succeeds: `listener~modelChanged(design, what, args)`.
  - The methods that change a design are named once (`OodDesign~mutators`).
    At load, each is wrapped by one method that calls it, then tells the
    listeners. A change made inside another change is not told separately.
  - A refused change (a syntax condition) is told to nobody.
  - A listener that fails is skipped; it cannot stop the change or the other
    listeners.
  - `revision` counts the changes.
- **Projects.** `OodProject` (in `src/OodProject.cls`, no ooDialog) holds
  the forms (`OodProjectForm`: a design, its file, whether it has changed)
  and the documents (`OodProjectDoc`).
  - Each form listens to its design and tells the project
    (`projectChanged`). The studio listens to the project, so tab marks and
    the overview follow.
- **Documents.** A document's views register with it. Text typed in one view
  is given to the document, which tells every other view.
  - Example: the documentation beside a form, and the same document on its
    own tab.
- **Same object, so no copying.** Every tab of one form shows the one
  `OodDesign`, and every view of one document the one `OodProjectDoc`.

## The agent box on the documentation (v0.61)

Documentation that nobody has to start from nothing gets written. When the
agent box works on a page, its three asks change:

| Ask | What it does |
| --- | --- |
| **Write** | The page as the task says, for example "add a section on what Logon checks". A task is needed. |
| **Draft** | The page drafted from the form: what it is for, its controls, its events, the data it reads and writes. No task is needed. |
| **Question** | An answer about the page and the form. |

- **When the box works on the page:**
  - on a document's tab;
  - on a form's tab with its documentation beside it, when the
    documentation was the editor last used.
  - The buttons are named for what the box works on.
- **What the agent is given:**
  - the page as it is now (`page.md` in the run's folder);
  - the program of the form the page documents (`program.rex`), and that
    form's controls as context.
  - For a project's own document, the project's forms are the context.
  - Cornerman Code-Assist, which reads code, is not asked first.
- **What it answers:** at most three lines of notes, then the whole page in
  one block opened by a line `````markdown` and closed by a line `````` ``.
  Four back quotes are used so the page's own ``` examples stay inside it.
  - A block that is missing, never closed, or empty is refused.
  - The prompt tells the agent to say only what the form and its program
    show.
- **Apply, Put back and Show:**
  - Apply puts the checked page into the document, and so onto every tab
    that shows it.
  - Put back undoes it, unless the page has been typed into since.
  - Show opens the page to read, as Markdown.
- **Kinds.** The agent box plugin has two new kinds, `PAGE` and `PAGEASK`
  (`plugins/agentbox/AgentCore.cls`).

## The project file

`<name>.oodproj` uses the designer's line format; file paths are relative
to the project file:

    project name=Bank
    form name=Logon file=Logon.rex doc=Logon
    form name=Accounts file=Accounts.rex
    doc name=Logon file=Logon.md

Save project writes the project file, every changed form's program and every
changed document.

## The overview

- **Links.** A form opens another when its code makes one (`.Accounts~new`).
  The project's `overview` gives that as Mermaid, drawn on the studio's
  chart (`OodFlowChart`).
- **Next, when the flowchart component's own release is merged** (the
  flowchart chat, v0.3 and v0.4):
  - its groups can box forms by area;
  - its database diagrams can show what a bound form edits.

## Layout

- **Splits.** Modes set the studio's splits. A pane given no room is put
  away: it is sized to nothing and redrawn with erasing.
- **Not hidden.**
  - The Linux Qt6 renderer showed a hidden, then shown, tree view empty.
  - ooDialog/WASM draws an owner-drawn control on a layer of its own, which
    hiding leaves on the page; a redraw with erasing at no size empties
    that layer. (Reported to the ooDialog/WASM chat.)
- **Sizes kept.** A split squeezed below its least sizes keeps its sizes for
  when it has room again (`OodSplit~layout`). A tree made narrow on one tab
  is as wide as it was on the next.

## Plugin views (v0.62: see docs/PLUGINVIEWS.md; first proposed here)

A plugin can offer a kind of tab of its own: a world canvas, a PCB board, a
tile map. It would not be a second development environment, but a view of
the same project.

- **Offering views.** A plugin answers `views`: one "kind TAB label" line
  each.
- **Opening a view.** `openView(studio, kind, item)` answers a view object.
  The item is the form or document it is for, or the project.
- **What a view object does:**
  - `attach(surface)`: it draws on the studio's plugin surface, an
    owner-drawn control like the form canvas. It gets that surface's mouse,
    wheel and keys (`OodSurface` events).
  - `detach`: when its tab is left or closed.
  - It listens to the design or the project (`modelChanged`,
    `projectChanged`), so its tab follows changes made on any other tab, and
    other tabs follow its own.
  - `label` gives the tab's text; `dirty` says whether its own data has
    changed.
- **What it can use.** The property grid shows what the view says is chosen
  (`properties`), and the tree shows its objects (`treeLines`).

## Tests

- `t27_agentbox`, now 93 checks:
  - a page with its own ``` example kept whole;
  - its notes;
  - a missing, empty or unclosed page refused;
  - a page asked for with no task;
  - a question about a page needing one;
  - a run that writes `page.md` and the page prompt.
- `tests/ood/st19_docagent` (native only, Qt6): on a form's documentation
  tab, Draft (a stand-in Codex) writes the page; it is applied, shown beside
  the form too, and saved with the project.

- `t33_project` (18 checks, native ooRexx and ooRexx/WASM):
  - the change bus: one notice per change, none for a refusal, a failing
    listener skipped;
  - the project's forms and documents;
  - one document in two views;
  - the overview's links as a chart;
  - the project written and read back.
- `tests/ood/st18_tabs` (ooDialog/WASM and the Qt6 renderer):
  - a two-form project opened;
  - documentation typed beside the form, then shown on its own tab with the
    typed line;
  - the overview drawn;
  - a mode refused on a document's tab;
  - a new form on its tab;
  - the project saved, the documentation's file holding the typed line.

## Not yet

- The page designer (`site/designer.js`) keeps one form; its tabs come after
  the native studio's.
- Autosave keeps a recovery file for the form on the shown tab only.
- Plugin views: done in v0.62, drawn from data (docs/PLUGINVIEWS.md).
