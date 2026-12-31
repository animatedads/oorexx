# Plugin views: a plugin's own tab (v0.62)

Architecture: Tom Dyer. Code: Claude (Opus 5.5). Queue Fabric and Storage
Fabric: ChatGPT. Inspector Clouseau: the estate.

## Why

When a program uses the estate's parts (a queue manager, a storage
catalogue), testing it means seeing those parts while it runs and acting on
them. A plugin can now put such a part on a tab of the studio, beside the
forms. It is a view of the same studio, not a second environment.

## The contract

A view is drawn from data, so the plugin has no ooDialog code. It is tested
without a dialog, and it looks the same on Windows, Linux Qt6 and the page.

- **The plugin** (an `OodPlugin`, listed in `plugins/index.txt` with
  `provides = view`) answers:
  - `views`: an `.array` of `.array(kind, label)`;
  - `openView(kind, context)`: an `OodPluginView` (`src/OodPluginViews.cls`).
- **The context** answers `design`, `project`, `runDialog` (the program
  running in the studio, or .nil), `runFolder` and `language`. It has no
  ooDialog code (`OodStudioViewContext`).
- **The view** answers:

| Method | What it gives |
| --- | --- |
| `label` | the tab's text |
| `columns` | `.array` of `.array(title, width)` |
| `rows` | `.array` of rows, each an `.array` of cells |
| `detail(n)` | the text under the list for row n (0: none chosen) |
| `enterAct` | (v0.86) the id of the button that Enter in the input line presses; "" (the default): Enter does nothing |
| `detailFixed` | (v0.85) .true, the default: the studio shows the detail in a fixed font, so columns stand under each other; .false: in the normal font. The page always uses a fixed one |
| `actions` | the buttons, at most eight: `.array(id, label)` |
| `act(id, n, input)` | one button, given the chosen row and the input line; answers the status line's text |
| `inputCue` | what the input line is for |
| `refresh`, `close` | its data read again; its tab closed |
| `chosenRow` | set after an action to choose a row, such as the queue it made |
| `changed` | the view calls it when its data changes on its own, and the studio draws the tab again |
| `graph(n)` | (v0.64) an `OodFlowGraph` for row n, or .nil. When there is one, the studio puts it on the chart beside the view and puts the form away |
| `graphEvent(event, node, n)` | (v0.64) a click on that chart; answers the status line's text |
| `doc(n)` | (v0.64) a project document for row n, or .nil. The studio edits it in the view's pane, between the detail and the buttons, with the document's own kit |
| `showDoc` | (v0.64) set after an action to `.array(doc, start, length)`: the studio opens that project document on its tab and chooses the span. `.array(doc, start, length, "HERE")` (v0.85): when the view already shows that document (`doc(n)`), the span is chosen there and the person stays in the view, the keyboard in the input line; when it does not, as without "HERE" |

- **The studio.**
  - **Opening a view.** Tools > Plugin views... lists the views of every
    plugin that offers them. A chosen view opens on its own tab, or the
    tab it already has.
  - **The tab.** It shows the list over the detail, the input line and the
    buttons.
  - **The input line.** Each view keeps its own input line. It has the
    keyboard when the tab is shown, and again after each button.
- **Estate packages.** A view's estate packages are found where the plugins
  were laid out (`plugins/estate/...`), else in `ESTATE_PACKAGES`.
  `oodEstateUse` puts them on `REXX_PATH`; the plugin then loads them into
  its own package.

The proposal in REQ-00011309 had the view draw on a surface of its own. This
is the data-driven form: lists and buttons cover the three views here. A
view that must draw (a world canvas, a PCB) can still have a surface. That
is to agree with the game and PCB work.

## The views

### Queue Fabric (`plugins/queues`)

- **The tab:** its queues with ready, in-flight and total depths and
  capacity. A queue's detail is its waiting packages and its last traffic.
- **The buttons:** New queue, Put, Get, Delete queue and Refresh.
- **The manager it shows:** `.local["OOD.QUEUE.MANAGER"]`.
  - A program run in the studio uses that manager, or puts its own there.
  - When there is none, the view makes one in memory and puts it there.
- **Live drawing:** the queue's triggers (PUT, GET, CLAIM, ACK, NACK,
  EXPIRE, DEAD_LETTER) draw the tab again while the program works.
- **Principal:** it acts as "admin", or as `.local["OOD.QUEUE.PRINCIPAL"]`.
  A refusal shows on the status line with its code.
- **Packages:** `oorexx_queue_fabric_v0.9-dev10`, with Alchemy Objects v0.8
  and crypto v0.1.

### Storage Fabric (`plugins/storage`)

- **How it works:** through the Storage Fabric's own command service
  (`StorageCommandService`, as its storage CLI does).
- **The tab:** objects with their names, sizes, virtual paths and copies.
  An object's detail is its digest, metadata and copies.
- **The buttons:** Add a file, Find, All, Unpublish and Refresh.
  Unpublish removes one virtual path; it never deletes a file or a copy.
- **The state root:** `STORAGE_CLI_STATE_ROOT`, else `storage-fabric-test` in
  the run folder.
  - Its node is "designer"; its local copies are DISPOSABLE.
  - A program run in the studio finds the same service in
    `.local["OOD.STORAGE.SERVICE"]`.
- **Package:** `oorexx_storage_fabric_v0.1-dev24-zoning2`. Its SHA-256 is
  the system's (`sha256sum`).

### Inspector Clouseau (`plugins/clouseau`)

- **Snapshots** of:
  - **The run:** the program running in the studio,
    `.local["OOD.RUN.DIALOG"]`.
  - **The design.**
  - **From .local:** an object in `.local` named in the input line.
- **The tab:** each object with its class, superclass, methods and the slots
  Clouseau found, with the snapshot's warnings and findings.
- **Observation only:** Clouseau's probes stay off, and ooRexx's own package
  is not followed.
- **Package:** `oorexx_inspector_clouseau` (authority v1.4.2).

### Transactions (`plugins/cics`, v0.89)

- **A script** is a project document that ends in `.kicks` or `.cics`, in the
  form of the screen designer's `Kicks.rex`: `job`, `map`, `program`, `file`,
  `transaction`, then `screen`, `enter`, `send`, `shows`, `shows not`,
  `refused`. The files it names are project documents.
- **Two systems, one interface** (`CicsSystem` in `CicsScript.cls`): `setUp`,
  `start`, `fields`, `enter`, `send`, `rows`, `close`. The runner does not know
  which it has.
  - `CicsOs4.cls`: AlchemyOS4, from the same folder of classes as Steel Cage
    (`plugins/cage/CageClasses.cls`). A new system for each Run or Start.
  - `CicsMvs.cls` and `CicsDesk.rex`: a process beside the studio that keeps
    MVS and the terminal, and is asked through files in a temporary folder. It
    ends with the view. It needs `AOS_HOME`, `AOS_VOLUMES` and `AOS_WORK`, or
    the same three in the settings of the programs plugin; `AOS_WORK` with the
    overlay `40-kicks` and an `aos.state`. TK5's volumes are not written.
- **Time**, measured on two processors: the example's script takes about half
  a minute on AlchemyOS4 and about a minute on MVS.
- **One change at run time** (`cicsQuickly`): the platform keeps the storage of
  every program after a run, 5 MB for each EXEC CICS as well, which was 5 of
  the 7 seconds of a turn. The view tells it that those keep nothing.
  Reported to its lane.

### Screens and programs in RPG, COBOL and CL (`plugins/screens`, `plugins/rpg`, v0.85; COBOL v0.88)

- **Whose:** lane screen-designer, `oorexx_screen_designer` v0.1-dev24. Its
  README and sphere describe the buttons.
- **Packages:** `oorexx_terminal_machine_v0.22-candidate27`,
  `oorexx_asm_machine_v0.1-dev76` (with its `isa/ibm-*.isa`),
  `oorexx_pl1_interpreter_v0.45`, Alchemy Objects v0.8, crypto v0.1. `tools/plugins.rex` lays them out.
- **A new release of the plugins:** copy its two folders over ours (without
  `index-entry.txt`), then `rexx tools/licence.rex .`

### Networks (`plugins/cage`, v0.86)

- **What it shows:** Steel Cage, `oorexx_steel_cage_v0.1-dev4`, with the
  machines of `oorexx_steel_cage_machines_v0.1-dev9`. The model's format is in
  the cage's README.
- **New:** `NAME` gives a small network to start from; `NAME shop`,
  `NAME hybrid`, `NAME ring`, `NAME pair`, `NAME terminals` or `NAME 3am` one
  of the cage's own.
- **Typing:** a line for the chosen machine, or `MACHINE: line` for any.
- **At a terminal** (5250, 3270): `connect NAME`, then the texts for the input
  fields in their order, separated by `;`, and at the end a key if it is not
  Enter. An empty part leaves its field as it is. The cage's own form,
  `KEY row column text / row column text`, works as well.
- **Cables:** Cut / mend and Spoil work on the chosen machine's cable. A
  machine with several asks which (`EDGE:1`); between two switches the cable
  is a row (`CORE1-CORE2`).
- **Its classes** are 14 estate folders put in one (`CageEstate.cls` says why
  and which). A new version of a package: change its folder there, run t43.

## Layout

- **Put away, not hidden.** A pane a tab puts away is sized to one pixel and
  redrawn with erasing.
  - Both renderers keep an owner-drawn control's drawing where it was until
    it is drawn again.
  - Not zero by zero: Qt warns of every paint of a control of no size, and
    those warnings had hidden a failed step's message in the runner's log.

## Tests

- `t34_views` (26 checks, native ooRexx and ooRexx/WASM), on the plugins as
  laid out:
  - **Queue Fabric:** a queue made; text put; the rows' depths; the detail;
    a program's own put redrawing the tab; get; delete refused while the
    queue holds a package, then done.
  - **Storage Fabric:** a file added at a virtual path; its row and detail;
    Find; Unpublish.
  - **Clouseau:** the design and an object in `.local`, with its class and
    methods.
- `tests/ood/st20_views` (native only, Qt6):
  - **Queue Fabric:** a queue made from the input line, and text put. Then
    the program, run in the studio, puts on the same manager, and the tab
    shows two packages.
  - **Storage Fabric:** a file added to the catalogue.
  - **Clouseau:** a snapshot of the design.
  - The view is chosen without its list's window: on the offscreen platform
    the studio is not made active again when a modal window closes.

## Not yet

- The page designer (`site/designer.js`) has no plugin views.
- A view's project file line (to reopen it with the project).
- A drawing surface for a view (see above).

## On the page (v0.75)

Code: Claude (Fable 5.2).

The page designer (`designer.html`) shows the same views, from the same
plugins, with no change to a plugin.

- **The Views button** is shown when an enabled plugin offers a view. It
  opens a panel: the views to choose from, the list, the row's detail, the
  row's document when the view has one, the input line and the buttons.
- **The view decides everything.** `OodPluginHost` (`src/OodPlugins.cls`)
  gives the page a view's data as text, and the page (`site/plugins.js`)
  draws it:

| Method | What it gives |
| --- | --- |
| `viewLines` | the views on offer: plugin, kind, label |
| `viewOpen(plugin, kind, project, design)` | the view's key, `plugin/kind`; the view already open is kept |
| `viewData(key, n)` | lines `label`, `cue`, `col`, `act`, `row`, `chosen`, `detail`, `doc` for row n |
| `viewAct(key, id, n, input)` | one button: the row to choose now and the status text |
| `viewDocText(key, n, text)` | the row's document typed into; the view checks it as typed |
| `viewChanged(key)` | 1 once after the view's data changed on its own; the page asks every 1.5 s and draws again |
| `viewRefresh(key)`, `viewClose(key)` | its data read again; the view closed |

- **Fields.** A line's fields are separated by TABs. In a field `\` is
  `\\`, a TAB `\t` and a line end `\n` (`oodPageField`).
- **The context** is an `OodPageViewContext`: the page's project
  (`.local["OOD.PAGE.PROJECT"]`), the form shown, no running dialog (the
  page runs a program in a session of its own), the plugins' folder as the
  run folder.
- **The chart (v0.76).** A view's `graph(n)` is drawn beside the detail.
  `viewChart(key, n, picked)` gives it as SVG text, made in Rexx by
  `src/OodFlowSvg.cls` with the flow chart's own layout and style, so the
  shapes, places and colours are the studio's. Edge labels sit further along
  their edges than on the studio's chart, where they can overlap.
  `viewNode(key, n, id)` tells the view of a click (`graphEvent`) and gives
  its status text; a node can also be reached with Tab and pressed with
  Enter. `viewAct` adds a start and a length when the view shows a place in
  the row's document, and the page selects it. A node's body is not opened
  on the page.
- **Add a file (v0.77).** A page has no folder of its own, so "Add a file…"
  puts a file from the person's computer in the folder the views read
  (`viewFile(key, name, text)`) and its name in the input line. The rule
  library's Classes file takes one that way. A file of a plugin or a rule is
  never written over; a name is letters, digits, spaces, dots, dashes and
  underscores; at most 1,000,000 characters.
- **Which views run on the page** depends on the plugin: the business rules
  views do (ChatGPT's engine runs under ooRexx/WASM); Storage Fabric says it
  needs native ooRexx.
- A plugin that cannot be switched on now says why on the status line
  (before v0.75 it only said "switched off").
- Tests: `tests/t40_page_views.rex` (34 checks, native and ooRexx/WASM);
  browser scenario `pviews` in `tools/dztest.py`.
