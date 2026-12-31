# OodStudio: the native designer, phases 1 and 2

Architecture: Tom Dyer. Code: Claude (Opus 5.5).

```
rexx oodstudio.rex [designer program]
```

A main window in ooDialog that edits the same design as the browser page,
through the same model (`OodDesign`). It is built from the kit in
`COMPONENTS.md`.

| part | what it does |
|---|---|
| menu bar | **File**: New, Open..., Save, Save as..., Exit. **Edit**: Delete, Select all. **Layout**: align left, top, right and bottom, same width and height, snap to grid. **Help**: About. |
| palette (a list box) | Choose a kind, then click on the form to place it (Esc cancels). A double click places it at the top left. A menu item or a timer has no place on the form: choosing it adds it at once. |
| form (OodFormCanvas) | Select, move, resize, band select, resize the form, arrow keys. Every change goes to `setGeometry`, which keeps controls inside the form, and the canvas follows the design. |
| properties (OodPropertyGrid) | With one control selected: its properties (`propNames`), with the designer's own labels. x, y, w and h are numbers; checked, groupstart, resizable, erase, enabled and grayed are yes/no; role is a choice. Otherwise: the form's properties. Each change is the design's `setProp` (or `setGeometry`), and its refusal is shown under the rows. |
| status line | What was done, or what to do next. |
| splitters | Palette \| form \| properties, each bar draggable. The window can be resized. |

The title shows the form's name, the file, and `*` when the design has
unsaved changes. Save writes `design~generate`, the same program the page
writes, which the page and `OodDesign~fromSource` read back.

`OodStudioBridge` (`OodStudioBridge.cls`) is the part with no dialog. It
gives the canvas its items and the grid its properties, and turns their
changes into the design's calls. `tests/t18_studio.rex` tests it with 17
checks.

`tests/ood/st01_studio` goes end to end, with one set of steps for the page
and Qt:
- open a written design;
- choose Check box in the palette and click on the form;
- set its text in the grid;
- drag the button;
- File, Save; File, Exit.

The program then prints the design and the saved file read back.

## Phase 2: code (v0.38)

Below the form, a tree and the code editor:

- **The tree** lists the form and each control, then the form's own
  methods and "New method...". Under each, its events in words (Click,
  Double click, Opening, Key pressed; the ooDialog name is in the status
  line when one is opened). An event or method with code is **bold**, with
  its number of lines, "Click (3 lines)"; one with none is plain. The item
  follows the typing: it turns bold, and its count changes, as code is
  typed (v0.40). A form or control with code is shown open; one without is
  closed, and choosing it opens it and selects it on the form. (Until v0.39
  an event with code was marked `*`, and only when the tree was built
  again.)
- **Pictures** (v0.41): a window for the form, a button for a control, a
  bolt for an event (amber with code, grey with none), three lines for the
  methods, a diamond for a method and a green plus for "New method...".
  They are 16 x 16 icons in `src/icons/`, drawn by `tools/icons.rex` (ooRexx:
  shapes smoothed with 4 x 4 samples a pixel, written as 32-bit .ico with
  alpha), which Windows ooDialog, ooDialog/WASM and Qt6 all load
  (`.Image~getImage`, `ImageList~addIcon`, `setImageList`). If they cannot
  be read the tree has no pictures and works as before. On the page and Qt
  the bolt's colour changes when the tree is next built, not as code is
  typed: ooDialog/WASM's `TreeView~modify` keeps a new picture index but does
  not draw it (REQ-00010455).
- **Opening code.** Choosing an event opens its code in the editor and
  selects its control on the form. A double click on a control on the form
  opens its first event. "(new method)" asks for a name (an InputBox) and
  opens an empty method.
- **The editor** is OodRichEdit with ooRexx (`oodUseRexx`): colours,
  completion and tooltips. Its scope is read from the design's generated
  program, so completion knows the form's methods and accessors. The status
  line shows the method's line (`::method on_btn1_clicked`) and the
  arguments ooDialog passes it.
- **Keeping the code.** It goes back to the design (`setEventCode`,
  `setMethod`) when another event or method is opened, and on Save. The
  design cleans it as the page does (trailing blanks, a line starting with
  `::` refused with the design's reason).
- Escape goes to the editor first (its list, tooltip or find bar), then the
  canvas and the grid.

`tests/ood/st02_code` covers it:
- choose the button in the tree, which opens it, then Click;
- click in the editor and type a line;
- the tree's item becomes "Click (1 line)";
- File, Save; File, Exit.

It checks that the tree had 11 nodes, and that the code and an existing
method read back from the saved file.

## Phase 3: run, trace, breakpoints and the graph (v0.39)

Beside the editor, the open method's **flow chart** (OodFlowChart). It is
built from the code by `OodCodeFlow` (`src/OodCodeFlow.cls`, no dialog),
which reads it with OodGraph (Josep Maria Blasco's Rexx Parser):

- Each block is a node, numbered as OodGraph numbers it, so a trace step's
  block is a node. `S` is the start (the method's name) and `E` the end.
- Blocks in a body follow one another.
- IF is a decision: yes goes to its THEN; no goes to its ELSE, or to what
  follows.
- SELECT goes to its first WHEN. Each WHEN is a decision; its no goes to the
  next WHEN, the OTHERWISE's body, or what follows. The OTHERWISE itself is
  not drawn.
- A DO with a repetitor, and LOOP, go into their body ("again"); the body's
  end goes back to them, and they go out ("done") to what follows. A plain
  DO is its body.
- RETURN, EXIT and SIGNAL (not SIGNAL ON or OFF) go to the end.
- Code that does not parse is one note, with the parser's message.

A click on a node puts the caret on its line. The chart is built again when
code is opened and before each run.

**The Run menu**

- **Run** generates the program and runs it in the studio's own interpreter,
  on a thread of its own (`.Routine~new`, then `call`). The status line says
  when it ends and its result, or its error.
- **Trace** does the same with the program the page traces
  (`generate(.OodTraceFilter~new)`): a probe before each statement of every
  event and form method. The probe's routine now sends each step to the sink
  in `.local["OOD.TRACE"]` when there is one (an `OodTraceSink`), else to
  the page as before. While it runs, the open method's block is lit on the
  chart.
- **Toggle breakpoint** acts on the node chosen on the chart, else on the
  block on the caret's line (`OodCodeFlow~blockAt`). Only a body's blocks
  have a probe, so only they can stop the program. The chart's own
  right-button menu sets them too. Breakpoints are kept by method and block
  number, so a change to the code can move them. **Clear breakpoints**
  removes them all.
- **At a breakpoint** the traced program's own thread opens a dialog: where
  it is, and the variables (`*` before those changed since the step before).
  **Continue** (Enter or Escape) goes on; **Run to the end** passes every
  breakpoint after it. The dialog is a dialog of its own because on the page
  the running program is modal, so the studio cannot be used until the
  program ends.
- **After a trace** the last step is shown. **Previous step**, **Next step**
  and the `< Step` and `Step >` buttons walk the steps:
  - the step's method is opened;
  - its blocks before the step are marked as visited and its block as
    current;
  - the caret goes to its line;
  - the grid shows the variables, read only, with those that changed first.

  **End the trace** puts the grid back to the form. At most 5000 steps are
  kept; the status line counts any more.

`tests/t19_codeflow` (22 checks) tests the chart's shape, `blockAt`, and the
sink fed by a traced method run natively: the steps, the variables, what
changed, the breakpoints, Run to the end and the limit.

`tests/ood/st03_trace` covers it:
- a breakpoint on the caret's line;
- Run, Trace;
- the program's button, which stops twice in the loop: Continue, then Run to
  the end;
- close the program;
- `< Step`.

It passes on ooDialog/WASM v0.36.0 and Qt6 v0.17.0 with one set of steps.

## The page's panels as menus and dialogs (v0.45)

The studio now has a Code menu and a Project menu, plus an example opener
in File. These are the page's buttons and side panels, as dialogs
(`src/OodStudioDialogs.cls`):
- **Code, Insert an action...:** VisPro's actions on a control
  (`actionsFor`). It opens on the open event's control with its first
  action chosen. The action is inserted as a line of its own, as the page
  inserts it.
- **Code, Event on its own thread (on/off):** `setEventThread`. The
  status line says what changed. The code's header shows "(its own
  thread)", and so does All code.
- **Code, All code...** and **Program...:** read-only OodRichEdit views
  with Rexx colours.
- **Project, Variables...** and **Shared scope...:** name = value lists.
  **Libraries (::requires)...:** a list of files. Each is a dialog over the
  design's own methods; it answers the design's reason when it refuses one
  ("Name 0 must start with a letter or _").
- **File, Open an example...:** the page's eight examples, from
  `site/examples/`. The example opens as a new design, so Save as asks
  where to write it.

`tests/ood/st05_project` covers them all on both runners. See `PARITY.md`
for every page feature and its state.

## The class explorer (v0.42)

Under the property grid there is a class explorer: a second tree, with the
model in `OodClassExplorer.cls` and no dialog in it. It has three groups:
- **This form:** its classes, shown with what they subclass;
- **ooDialog.cls:** its public classes and those it imports;
- **ooRexx:** the rest of `.environment`'s classes.

Choosing a group opens it. Choosing a class lists its own methods, with
class methods marked "(class)", and shows its declaration and library in
the status line. Choosing a method shows its signature; a method of the
form opens its code. The form group is built again whenever the design
changes. See `INTEGRATION.md`, which also covers how Muse's XML and JSON
editors, documents, and phase 4 come in.

`tests/t20_classes` has 16 checks. `tests/ood/st04_classes` passes on
ooDialog/WASM v0.36.0 and Qt6 v0.17.0.

## The agent box (v0.49)

Under the class explorer: the coding agent the person uses (Claude Code,
Codex, Gemini CLI), with Cornerman Code-Assist first, asked about the code
in the editor. See `AGENTBOX.md`.

| control | id | what it does |
|---|---|---|
| agent (combo box) | 180 | the agents of `plugins/agentbox/agents.txt`; choosing one keeps it and puts the caret in the task |
| task (multi-line edit) | 181 | what the person wants |
| Code, Comment, Question | 182-184 | an ask: a new body, an ooRexxDoc comment, an answer only |
| Stop | 185 | ends the agent's processes |
| lines (list box) | 186 | one line as the agent works, its notes (three), what failed |
| Apply / Put back | 187 | the checked proposal into the editor; Put back undoes it until you type |
| Show | 188 | the proposal or the answer, in a window, when pressed |

Splitter: bar 126 between the explorer and the box. `tests/ood/st06_agentbox`
passes on the Linux Qt6 renderer. It is native only: the page cannot start
the agents.

## Code, Portability... (v0.52)

The portable plugin's report on the program the design writes:
- what ties it to Windows or to Unix;
- what each other platform has instead;
- the portable library it would need.

It opens in a read-only text view, and its line numbers are the program's
own. The plugin is found as the agent box finds plugins (`OOD.PLUGINS`,
`OOD_PLUGINS`, `site/plugins`, `plugins/`). `tests/ood/st08_portability`
covers it. See `PORTABLE.md`.

## Not done yet

- Boston Crab findings in the editor (the page shows them); the event
  thread setting (background) is not in the studio yet.
- Run and trace:
  - a program that is still running cannot be stopped from the studio;
  - the open method's chart is not rebuilt while typing (only on open and
    run);
  - in the layout, a loop's back edge can cross the node after the loop;
  - a bound design's data files are not set up for a run, as the page sets
    them up;
  - on the page, the program's window is hidden while the breakpoint dialog
    is open (ooDialog/WASM's nested modal dialogs).
- Libraries, Plugins, Strings, source control and the bound-data settings:
  phase 4.
- A control's styles (`opts`) are edited as text, with the allowed words in
  the help line, not as check boxes.
- Undo.
- Copy and paste.
- Tab order.
- Menu items and timers are added but not listed anywhere yet.

## A narrow window: one pane at a time (v0.96)

The studio's panes stand side by side. In a window 400 pixels wide (a phone held upright) the form and the
code have no room at all: the test `tests/ood/nw01_narrow` shows it. So below 640 pixels of width the
studio shows **one pane at a time**, and a row of buttons under the tabs chooses it:

| Button | Pane |
|---|---|
| Add | the palette, its rows large enough for a finger. Touch a kind: the studio goes to Design, and the next touch on the form places it |
| Design | the form (on a documentation tab the document, on a plugin's tab its view). Under a form a row moves the selection by a grid step (arrows), sizes it (W-, W+, H-, H+) and deletes it (v0.97) |
| Props | the properties of what is selected; the names keep 45 % of the width. A value typed and not entered is kept when another view is chosen (v0.97) |
| Editor | where code is typed. See below |
| Output | what the program said; the trace's slider and step buttons are here. Run goes here |
| More | the outline, the graph, the findings, the classes, the agent box, the documentation, the plugin view. From the outline, an event or a method opens in Editor |

**Editor, the place to type.** It always has code open: what was open, else the first event of the
selected control (one that has code before one that has none), else the form's. Over the code a list
names every event of the form and its controls and every method; those with code have a star. Choosing
one opens it, and what was typed before is kept first. Beside the list is **Run it**.
The code stands in a plain multi-line entry field, not in the studio's drawn editor: on a phone the
on-screen keyboard, the selection handles and paste belong to real entry fields, and a drawn editor has
none of them. What is typed goes to the design when another view, another event, Run or Save is chosen,
as one edit (Undo takes it back). More → *Editor: with colours* shows the drawn editor in its place.

Beside the list are also **Undo** and **Save** (v0.97). Over the field is a row of the keys a phone
keyboard hides: `~` `.` `::` `"` `'` `(` `)` `=` `||` `--` and Tab (two blanks). On ooDialog/WASM the text
goes in at the caret; the Qt6 renderer (v0.39) replaces in one-line fields only, so there it goes at the end.

Each tab keeps the view last chosen on it (v0.97).

The chosen button's text is in brackets. The status line has the whole width and two lines.
Nothing of the wide layout is lost: its splits keep their places and come back when the window is wider.

- Code → *One pane at a time when the window is narrow* (the rule above), *One pane at a time (phone)*, *All panes*.
- `OOD_STUDIO_LAYOUT=phone` (or `wide`) in the environment fixes it at the start.
- A host that knows its screen can set `studio~startSize = .array~of(width, height)` before `execute`.

How it is made: `OodSplitter~solo` names a pane; that pane is laid out in the whole area and the others, with
the split bars, are put away. `OodStudioNarrow.cls` is the studio's part.

**Not in the designer's hands:** the menu bar of ooDialog/WASM does not wrap, and its ten menus need about
410 pixels; the on-screen keyboard and how the window is resized for it are the host's. Both are reported to
their lanes. Not tried on a phone.
