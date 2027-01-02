# ooDialog Designer — v0.111.0

Architecture: Tom Dyer. Code: Claude (Opus 5.5). README written by Claude (Opus 5.5).
It runs on ooDialog/WASM v0.23.0 (code: Claude (Fable 5.2); v0.21.0 for
designer v0.16, v0.7.0 up to v0.15; designer v0.19 also qualified on
v0.27.0, designer v0.24 on v0.28.2, designer v0.27 on v0.31.0) and on Josep Maria
Blasco's ooRexx/WASM runtime: 0.2.5 (trunk r13591, with CATCH, FINALLY and
THROW) since designer v0.23, and only 0.2.5 or later since v0.25. The graph
view parses event code with Josep Maria Blasco's Rexx Parser, which is part
of ooRexx since trunk r13591 (`parser.cls`, in the runtime's own library);
until v0.24 the designer carried a copy of its own release.

Licence: the designer's own files are under the Common Public License v1.0,
the licence of ooRexx (`CPLv1.0.txt`); copyright Tom Dyer. `NOTICE` says
which parts are others' and under what terms. Each file of the designer's
own carries ooRexx's notice at its top; `tools/licence.rex` puts it there,
and checks it:

    rexx tools/licence.rex . check


A drag-and-drop designer that writes ooDialog programs in ooRexx. You drop
controls on a form, select an event and type a few lines of Rexx; the
designer writes the whole program. It works in the manner of VisPro/REXX,
VX-REXX, DrDialog and GpfREXX.

Until now, the route to an ooDialog layout was a separate resource editor
such as ResEdit, which produces `.rc` and `.h` files (*ooDialog User Guide*,
chapters 4–5). Those files then depended on that editor's version and its
quirks. This designer needs no resource editor and no resource files.


## Try it and test it (v0.20)

You need Node.js 18 or later and a current Chrome, Edge or Firefox; for the
tests, ooRexx 5 as well. From this folder, with the built site in `site/`
(the zip sent out has it; from source, `tools/make.sh` builds it):

```
node site/serve.mjs
```

then open http://localhost:8000/designer.html (a plain file:// page cannot
work: ooRexx in the browser needs the isolation headers the server sends).
Pick an example under *Start from*, press **Run**, work the dialog. Drag
controls from the palette onto the form; to write a control's event code,
open the control in the tree beside the code pane, click one of its events
and type the code there.

The tests, with your ooRexx:

```
rexx tools/selftest.rex
```

It runs `tests/run_all.rex` (t01 to t10) and `tests/catchcheck.rex`. On
2026-11-22, from a folder whose path holds a blank: 10 of 10 and 9 of 9 on
ooRexx 5.3.0 (trunk 5f066c9, Linux); 9 of 10 on trunk at the 5.1.0 release
point (t09 needs `.JsonString~new`). On Windows, t07 to t09 are skipped (their
stand-in servers need a POSIX shell); run the examples under real ooDialog:

```
rexx tests\wincheck.rex site\examples
```

The browser scenarios (`python3 tools/dztest.py`, needing Python Playwright
and its Chromium) passed 22 of 22 against the same folder. v0.20 made
`tests/run_all.rex` run without a POSIX shell, and made it and t04, t06 to
t09 take a folder whose path holds blanks (both broke before).
## Database Lab (Alchemy test component)

Architecture: Tom Dyer. Code: ChatGPT (GPT-6) (package
oorexx_oodialog_database_lab and its page); merged and checked here by Claude
(Opus 5.5).

Both the Designer and Object Editor now have **Database Lab…** beside
**Libraries…**. The lab is a separate ooRexx/WASM session: the editor's own
reflection and source-compilation package is unaffected by NoSQLServer's
public class names. Its browser page is a view; the Alchemy package
`oorexx_oodialog_database_lab_v0.1/src/OodDatabaseLab.cls` owns decisions.

In that deliberately disposable lab you can create and reopen a named
file-backed NoSQLServer database, create typed tables with primary and unique
columns, inspect/edit an empty table's schema, list and preview rows, and
execute Alchemy NoSQLServer `INSERT`, `UPDATE`, `DELETE`, and `SELECT` (or one
supported SQL statement) with status, error, affected-row count and a bounded
result grid. Dropping a table and replacing an empty definition require
confirmation. Populated-table schema replacement is refused: NoSQLServer does
not yet support `ALTER TABLE` or a qualified migration API.

The test data is session-local, discarded on editor reload. No production
connection, native SQLite library or remote credentials are used. The
browser's writable SQLite backend is *not* faked: this works through the
Alchemy `FileDatabaseEngine`, `NoSQLServerSQL` and their own dependencies.

Build with `ESTATE_PACKAGES_DIR` containing the new Alchemy package and the
existing `nosqlserver_v0.92-dev1`, `alchemy_objects_v0.8` and
`oorexx_crypto_v0.1` dependencies. `tools/build.rex` invokes
`tools/database.rex`, which stages a flat versioned source closure into
`site/database-lab/` plus a manifest. The Object Editor's build copies it
from the Designer's built site. Without the Alchemy package, other editor
functions still build and the Database Lab panel reports that it was not
installed. No SQL business logic is duplicated in JS.

**Database graph (v0.12; graph by ChatGPT, branch
feature/oodialog-database-graph-v2-20261115, 183d8ac, merged here):** the
lab's *Database graph* tab draws the open database from the NoSQLServer
catalogue (`OodDatabaseLab~graphLines`, Database Lab v0.1.2): tables as
boxes with their columns, PK and UNIQUE marked; foreign keys as arrows
labelled with their ON DELETE action; a link table of two foreign keys as a
small junction; a box selects its table for the schema editor. With
`ObjectStore~graphLines` in its object lines, mapped objects are drawn
around their tables. For a **bound design** the designer fills those lines
itself (Claude, `src/OodBoundGraph.cls`): it maps the form's object class
over the form's databases in a session of its own, with the design's data
files, and puts the OBJECT and PART lines there; text the user typed there
is kept.

**Drag to connect (v0.14; ChatGPT, PR #3, Database Lab model v0.1.3):** in
the graph, a primary or unique key dragged onto a column of another table
(or clicked, then the column clicked) makes a real NoSQLServer foreign key
with the ON DELETE action chosen beside the graph (`OodDatabaseLab~
addRelationship`); the graph is redrawn from the catalogue, and a table of
two such keys becomes a junction. A drag from a column that is not a key
does nothing. A table is selected by clicking its title, since its column
rows are link targets.

Designer v0.17 is qualified against ooDialog/WASM v0.23.0 (branch
`oodialog-wasm`, 191da5a); every browser scenario, the Database Lab's
included, ran on it. (v0.16: v0.21.0 and v0.22.0.)

## What it writes

Plain upstream ooDialog, which runs unchanged on Windows ooDialog and on
ooDialog/WASM:

- a `UserDialog` subclass whose `defineDialog` makes the controls with
  `createXxx` and connects the events with `connectXxxEvent`;
- one accessor method per control, so event code reads
  `self~lcd~setText(counter)`. This is DrDialog's `Calculator.display.Text(counter)`
  written as an ooRexx object message;
- one method per event holding the code you typed (`on_b7_clicked`, ...).
  The form's OK and CANCEL events override `ok` and `cancel`; returning before
  the last line keeps the dialog open;
- the form's own methods (DrDialog's "global procedures"), e.g. `self~operate("+")`;
- the form's variables as `::attribute`s, which every thread shares. The OS/2
  tools could not do this: in VisPro, "global data is not automatically shared
  in REXX";
- **background events**: tick *its own thread* and the method replies at once
  and carries on, so the dialog keeps answering;
- **timer threads**: a non-visual control that ticks on a thread of its own;
- **tab strips with pages**: any control can sit on a page of a tab strip
  (`page` property). The program shows and hides the controls itself, then
  passes the event on to your own SELCHANGE code, if you wrote any;
- **list views**: columns (`Name:80|Role:84`, widths in dialog units),
  starting rows and extended styles;
- **tree views** (nodes `ooRexx|.Interpreter|.Extensions|..ooDialog`: the
  dots give the depth, and a node with children starts expanded), **track
  bars** (range and position) and **date pickers** (DATETIMECHANGE);
- **a menu bar**: menu items are non-visual controls, each with a menu
  (popup), text (`-` is a separator), checked/grayed flags and a CLICKED
  event. The bar is attached in `initDialog`; upstream keeps it as
  `self~menuBar`, and an item's accessor is its id
  (`self~menuBar~check(self~mnuGrid)`);
- **libraries**: the Libraries panel (shared with the Object Editor)
  connects to the Alchemy estate, a GitHub repository or local files. It
  installs the files ticked (v0.22: any number) with what their `::requires` reach and shows what it
  offers, found by reflection. "Use it here" adds a `::requires` to the
  program, and **▶ Run** carries the installed files with it;
- **a shared scope**: entries (a name and a Rexx expression) made once in
  `init` into `self~sharedScope`, a Directory. Any event method, on any
  thread, reaches them:

      expose sharedScope
      L = sharedScope["logging"]
      self~status~setText("Logging service:" L~serviceId)

- the design itself, as `::RESOURCE oodDesign` at the end of the same file.
  DrDialog kept its design in a `.RES` file; here one `.rex` is both the
  program and the design you reopen. `Open…` reads it back, event code
  included.

Every generated method is `UNGUARDED`, as the guide asks of event handlers
(4.3.2) and as upstream's own `execute`, `initDialog`, `ok` and `cancel` are.

## Where the decisions are made

`src/OodDesigner.cls` (ooRexx) owns the design: the model, the control
catalogue, the generator and the reader. The page (`site/designer.js`) only
displays the design and reports what the user did: a drop, a move, a property
typed or a line of code. Each of these is a message to an `OodDesign` object
in an ooRexx/WASM session. The object refuses what would break the program
and says why, for example a control named `execute` (a `UserDialog` method:
698 such names are taken from upstream by `tools/reserved.rex`), a style the
control does not take, an event the control does not have, or a line starting
`::`. JavaScript is used only for the browser's pointer and drag events.

The control catalogue is data (`::RESOURCE oodKinds`). A new control kind is
one `kind` line; a new code-insertion action is one `action` line.

## The designer

- **Palette:** drag onto the form, or click to add. Move and resize with the
  mouse (2-DU grid) or with the arrow keys (Shift resizes); Delete removes.
- **Properties:** name, geometry in dialog units, text, styles (only those
  the control takes), role OK/Cancel, list items (`a|b|c`), the page a
  control is on, and so on. Clicking a tab of a tab strip on the form shows
  that page while you design.
- **New in v0.17: resizable forms (ResizingAdmin, upstream's own).** The
  form's *resizable* box makes its class inherit ResizingAdmin and adds
  THICKFRAME; a grip shows in the form's corner. Every control then has
  *anchored to*: LEFT, TOP, RIGHT, BOTTOM (new controls: LEFT TOP; an older
  design with none is LEFT TOP too). An anchored edge keeps its distance
  from that edge of the form; both edges of an axis: the control
  stretches; neither: it keeps its place relative to the centre (CENTER).
  The selected control's anchored edges are marked in orange. The program
  gets `defineSizing`: `defaultSizing` STATIONARY LEFT/TOP with MYLEFT/MYTOP
  (size kept), and a `controlSizing` line only for a control that differs.
  A control on a tab page is pinned to its tab control, and tab controls
  come first. It runs unchanged on Windows ooDialog: the pins are
  upstream's. Not offered: PROPORTIONAL pins, pins to another control
  (other than a page's tab), minSize/maxSize other than the initial size.
- **New in v0.16 (ooDialog/WASM v0.21):**
  - **Up-down:** dropped right after an entry field, it takes that field as
    its *buddy*. The program calls `setBuddy` in initDialog, with no ALIGN
    style, so the up-down stays where it was drawn. With RIGHT or LEFT and a
    buddy, Windows and ooDialog/WASM both move it into the buddy's edge
    (oodialog-web.js does so since v0.21); that is offered, but then the
    form you designed is not the form that runs. (v0.16's README and commit
    said the page does not move it: wrong, corrected in v0.17.)
    With SETBUDDYINT, the buddy's data starts at the up-down's position
    (`execute` sets the field from its data after initDialog, so a
    `setPosition` there alone would be wiped). DELTAPOS:
    `pos, delta, id, hwnd, ud`. Renaming the buddy follows it; removing it
    is a problem in the list, not a failure.
  - **Month calendar:** SELECT and SELCHANGE (`startDate, endDate, id,
    hwnd`), drawn as the running one shows it (six weeks, Sunday first).
    Style NOTODAY only: one month, one selected day, as on the page.
  - **Tool tips:** a *tool tip* property on every visual control. The
    program makes one ToolTip (its id after the controls') and a tool per
    control with a tip; with languages, each tip is a text of the table
    (`<control>.tip`). A touch screen has no hover: a tip must not be the
    only place a thing is said.
  - **Track bar events:** DRAG and ENDTRACK (`info, hwnd`; the position is
    `.DlgUtil~hiWord(info)`, an action inserts it).
  - The page fits the window: the palette, the stage and the properties
    scroll in their own columns, and the code pane is always in view.
- **Variables:** the dialog's attributes; each first value is a Rexx expression.
- **Events view (VisPro's):** objects and their events on the left (● has
  code, ⇉ background); the code pane on the right. Drag a control's name onto
  the code pane and pick an action ("Set its text", "Add an item", ...) to
  insert the Rexx. `Insert…` does the same without dragging. When an event's
  method receives arguments, a new event starts with `use arg` and the
  argument names (for a list view's SELECTCHANGED: `id, item, state, list`).
- **Overview (v0.11, after Rony G. Flatscher's suggestion):** the tree starts
  closed, a bird's-eye view. Each control shows how many of its events have
  code ("3 ●"); ▸ opens it, and the selected control is open. Open all,
  Close all, and *With code only* (controls and events with code only).
  On the form, a control with code carries a small blue mark with its count,
  as DrDialog showed which parts had code; clicking the mark opens the
  control in the tree. **All code** shows every piece of code the user wrote
  in one pane, in the form's order (the form's events, each control's, then
  the form's methods), to scroll through; a heading opens that piece.
- **Graph view (Code | Graph | Both):** the selected event's or method's
  code drawn as blocks beside the code. IF has its THEN and ELSE side by
  side; DO, LOOP and SELECT hold their blocks; each kind has its own colour
  and a one-line explanation, for teaching. Drag a block from the palette into
  a gap, drag a block to move it, double-click to change its line, Delete,
  or wrap a THEN's single instruction in `do…end`. A control dragged onto a
  gap offers its actions, as on the code pane. Selecting a block selects its
  code; the caret in the code selects the innermost block. The code is the
  truth: every graph edit is an `OodGraph` operation (`src/OodGraph.cls`) that
  answers new code, which then goes through `setEventCode`/`setMethod` like
  typing does. Edits keep the code valid Rexx: a THEN, ELSE or WHEN keeps an
  instruction (deleting it leaves `nop`), WHEN and OTHERWISE stay in their
  SELECT, nothing goes before EXPOSE. Code that does not parse is reported
  and the graph waits until it does.
- **▶ Trace:** runs the program with a probe before each statement of every
  event and form method (`OodTraceFilter`; the saved program has none). A
  probe sits on its statement's own line, so line numbers stay, and (v0.11)
  it is a message, `.OodTraceProbe~step(...)`, not a CALL: a CALL would set
  SIGL and drop RESULT, so a traced run would see other values than an
  untraced one (found while checking Josep Maria Blasco's question about
  line numbers). Each
  step reaches the page with its method, block, thread and variables. The
  slider walks the steps: the method is shown, its block lit, the variables
  listed with those changed since the step before highlighted. While the
  dialog runs, its modal backdrop covers the page; the steps can be walked
  when it ends.
- **CATCH and FINALLY (v0.13, Rexx Parser 20261115, ooRexx RFE #31):** a
  DO, LOOP or SELECT's CATCH and FINALLY clauses are drawn under its body,
  each with its own body that blocks can be dropped into; they are moved
  with their block, deleted with their instructions, and probed when traced.
  The palette has *do … catch* and *do … finally*. ooRexx trunk has CATCH
  since r13514 and FINALLY by 2026-11-21 (git trunk 5f066c9 runs both); an
  ooRexx that does not know them reads both words as commands, running
  every clause. **v0.18:** whether an ooRexx knows them is asked of it, by
  compiling the lone clause (`catch syntax`, `finally`): one that knows it
  refuses it outside a block (errors 10.8, 10.12); one that does not
  compiles it as a command. Nothing is run. The revision is no guide: a
  build from git answers r0 (v0.13 to v0.17 compared it with 13514, and so
  would refuse a trunk built from GitHub). The designer refuses to run such
  code where the ooRexx does not know it (ooRexx/WASM 0.2.4 knows neither;
  0.2.5, trunk r13564, knows both, and there the code runs), and a program that uses them begins with the same question for
  each word, and refuses to start where the answer is no.
  Found from the text (`OodDesign~catchWords`); the graph shows the parse.
  Inserting a block now keeps its shape: its END, CATCH and FINALLY lines
  stand at its first line's level (they were indented two further).
- **Strings… (languages):** the texts the user sees, as `::RESOURCE` string
  tables, `::RESOURCE`'s first use. **Make translatable** names the base
  language; from then on each language is a `::RESOURCE strings.<language>`
  of `key = text` lines at the end of the program, and the program asks
  `self~nls(key)` for every text. The keys are `form.title`,
  `<control>.text`, `.items`, `.tabs`, `.columns` and `<item>.popup` (the
  first item of a menu). An entry field's text is data and stays as it is,
  and so does a separator. The base language's column *is* the design:
  editing it edits the property. The grid shows one column per language,
  with the untranslated cells marked and a count of what is left to do.
  **⇩** downloads a language as a plain `key = text` file for a translator,
  with the base text above each line; **⇧** reads it back and names any key
  the design no longer has. **New event string** adds a key of your own
  for event code, `self~nls("msg.count", n)`, where `%1`, `%2` take the
  values; **↵ code** puts the call at the caret.
  **Language** (in the bar) draws the design in that language and marks a
  text too long for its control (German is longer). **▶ Run** runs it in that
  language. A translation can also be made by hand in the saved `.rex`; the
  designer reads every table back, the base table included.
  The program takes its language from its argument (`rexx Contacts.rex de`),
  then `LC_ALL`, `LC_MESSAGES`, `LANG` (`C` and `POSIX` passed over;
  `de_AT.UTF-8` → `de_AT`, `de-AT` → `de_AT`), and `de_AT` falls back to
  `de`. A key a language lacks takes the base language's text; a key no table
  has shows as `<key>`. `%n` is replaced in one pass, so a value holding
  `%2` is put in as it is.
  The file is UTF-8. ooDialog on Windows takes ANSI text, so on Windows the
  program turns each text into Windows-1252 (Western European: German,
  French, Spanish, ...; a character it lacks becomes `?`). ooDialog/WASM takes
  UTF-8 as it is. Without languages the program is written as before, with
  literal texts.
- **The designer's own language (🌐):** every text the designer shows is in
  `src/OodUi.cls` as `::RESOURCE strings.en` and `strings.de`. That covers
  the bar, palette, properties, events, graph explanations, actions,
  Strings panel, trace, status lines and the model's refusals (`oodT(key,
  ...)` in `OodDesigner.cls` and `OodGraph.cls`). They are read by
  **`OodNls`** (`src/OodNls.cls`), which is also what every program the
  designer writes uses: the generator copies `OodNls`'s `nlsUse` and `nls`
  into the program from their own source (`Method~source`), so a program
  still needs no file but its own. Inherited, `.resources` would be
  `OodNls.cls`'s own, so the designer passes `OodUi`'s tables; in a program
  the copy's default, `.resources`, is the program's. The page reads the
  table in the chosen language once (`.OodUi~tableLines`, and `.OxUi`'s for the Libraries panel, through `site/oodnls.js`, shared with the Object Editor); its `T(key, ...)`
  is `nls`'s one-pass `%n`, ported to JavaScript because a page text is needed
  at once, not after a round trip. The language: the one chosen before (kept
  in the browser), else the browser's (`de-DE` → `de`), else English. A
  refusal shows the designer's own message, not ooRexx's "Incorrect call to
  method" around it. Another language is a `::RESOURCE strings.<language>`
  added to `OodUi.cls`; `tests/t04_ui.rex` checks it has every key, with the
  same `%n`. The German is Claude's (Opus 5.5) and wants a German speaker's
  reading.
- **Plugins… (optional extras):** `src/OodPlugins.cls` is the host; a
  plugin is an ooRexx class (a subclass of `OodPlugin`) in its own files,
  listed in `plugins/index.txt`, and none is loaded until it is switched on
  (the choice is kept in the browser). A plugin says what it provides
  (`diagnose`, `fix`, `assist`, `scm`), has its own texts (`::RESOURCE
  strings.<language>`, in the designer's language) and its settings; a
  setting of kind `secret` goes to the host's `OodSecrets` (this page's
  memory only, never saved, never shown again) and the plugin asks for it by
  name. Findings show under the code, with **Fix** where the plugin has
  one, and the graph marks their blocks. The Object Editor has the same
  panel and strip (`site/plugins.js`, shared).
  The plugins:
  - **Boston Crab** (`plugins/bostoncrab/`): Boston Crab's own ooRexx
    pitfall checks, `RexxPitfallChecker` (oorexx_slam_bostoncrab v0.26,
    `tests/PitfallChecker.cls`, copied into the site by the build, not into
    this source), P1–P4, with the fix for P1 and P2.
  - **Code assistance** (`plugins/assist/`, provides `assist`): **Ask…**
    beside the code. Through the estate's own AI providers: Anthropic
    (`AnthropicFetchMessageClient`, oorexx_ai_provider_anthropic v0.5,
    Haiku 5.5 unless set) or any OpenAI-compatible endpoint
    (`OpenAICompatFetchTransport`, openai_compat v0.6). The key is a secret
    setting, handed to the estate's Secret Broker by
    `plugins/common/OodBroker.cls` (`OodSecretsProvider`, the session secret
    provider; a server-brokered provider can take its place behind
    `SecretProviderBase`), and sent as a header from a variable for one
    request. It never changes the code: the proposal is shown beside the
    code, as a line diff or as **Graph** (both sides drawn as blocks by
    `OxGraph.preview`, changed blocks marked), with its model and cost, and
    **Apply** is enabled only when it compiles as a method body
    (`.Method~new`), has no `::` line and passes Boston Crab.
    **v0.15 (Rony's suggestion that AI can write ooRexxDoc):** a second kind
    of proposal, `DOC`: an ooRexxDoc comment for one member, written from
    its directive and body (`.oodPluginsHost~assist(id, task, code,
    context, "DOC")`). The task may be empty. Apply is enabled only when the
    answer is one `/** ... */` block (no `*/` before its end) or lines that
    all start with `---` (`docCommentError` in `AssistPlugin.cls`); a plain
    `/* */` comment, two comments, or a method body are refused with the
    reason. The Object Editor's **Document…** (beside **Ask…**, and in the
    class card for the class) uses it and writes the comment before the
    directive (`OxWorkspace~setDoc`).
  - **Git** (`plugins/git/`, provides `scm`): **Repository…**. GitHub's REST
    API from the page (contents and commits; token as a secret; a commit is
    sent with the blob it was opened at, so GitHub refuses it if the branch
    moved on), or the git command in a working copy outside a browser
    (commit, optional push; git's own credentials).
  - **Semantic Source Control** (`plugins/ssc/`, provides `scm`):
    **Repository…** on an SSC store's MCP endpoint (`source.get_package`,
    `source.objects_in`, `source.history`, `source.propose_edit`; bearer
    session from `auth.authenticate`, whose challenge your local
    authenticator signs). A commit cuts the file into its directives and
    proposes a new edition of each changed class, method, attribute,
    constant or routine against the revision it was opened at, for review;
    a stale base is left to the store's conflict branch; a new or removed
    piece is reported and not sent (`propose_edit` edits existing objects).
    Tested against a stand-in written to dev29's `MCP_COMMANDS.md` and
    `SemanticSourceMcpOperations`, not yet against a live store.

  A plugin that calls out names, in `plugins/index.txt`, the estate folders
  it needs on `REXX_PATH` (`paths =`); the page reads them before ooRexx
  starts (`OodPluginsPage.rexxPath`), since ooRexx reads `REXX_PATH` only
  then. The build lays the estate files out under `site/plugins/estate/`
  as the estate does, following each plugin's `::requires`, and lists them
  in its `files.txt`.
- **Bound dialogs (v0.9; v0.10 picks references and edits lists):** a dialog can edit one object instead of one
  table. The object is an instance of a class mapped over several tables
  with `::ANNOTATE` (oorexx_mapped_objects; its README explains why Access
  and Delphi were weak at this).
  - The form's properties name the object: its class and class file, the
    key it opens (none: a new object; the program's argument overrides it),
    and its databases (`ent=ent`: name=folder, beside the program unless
    absolute).
  - A control's **bound to** names an attribute:
    - an entry field (edits it);
    - a check box (a flag);
    - a text (shows it, and may follow a path such as `employer.name`);
    - a list view (`addresses:street,town`: one row per part, one
      attribute per column);
    - (v0.10) a combo box picks a reference (`employer:name`: a `one`
      part). It offers every object of the part's class, shown by the
      attribute, with an empty first entry for none. Labels that repeat
      get (2), (3), and the choice is found by its label, so a SORT
      combo box works too;
    - (v0.10) a push button adds or removes a list's parts (`add:lvAddresses`,
      `remove:lvAddresses`). Add makes a new object of the part's class,
      appends it, selects its row and puts the caret in its first field.
      Remove takes the selected part out of the collection: a part made in
      this dialog is dropped; one from the database is deleted at OK if the
      part is owned, and only its link goes if it is shared;
    - (v0.10) an entry field edits the selected row (`@lvAddresses.street`).
      When the selection moves, the fields go into the row's object and its
      cells, then the new row's values come in; with no row the fields are
      empty and disabled. OK saves the selected row before the commit. A
      list's own SELECTCHANGED (or a button's CLICKED) code still runs:
      the bound method calls it, so the event is not connected twice.
  - The program opens the object in a unit of work. OK puts the fields back
    and commits them in one transaction. A refusal from the database (a NOT
    NULL, a foreign key) is shown in a message, and the dialog stays open
    with the user's edits. A form event, **SAVED**, runs after a commit.
  - The example **A person over five tables** is Tom Dyer's Person:
    - its name from `ent.per`;
    - its phone from `ent.per_ext`;
    - its employer from `ent.com`;
    - its addresses through `ent.per_addr`.
  - In the page a run starts from the example database each time
    (`tools/data.rex` lays out the object layer, `data/People.cls` and
    `data/ent.sql` as `site/data`). What a run commits lasts as long as the
    run.
- **Program:** shows the ooRexx that will be written. **Save .rex**
  downloads it. **▶ Run** runs it with ooDialog/WASM in the same page.

The dialog-unit-to-pixel mapping is measured the same way as in ooDialog/WASM,
so the design and the running dialog match.

## Build, run, test

Needs Node 22 and `npm i oorexxwasm` (0.2.5 or later). The `oorexxwasm-web-0.2.5` release (or later) must
be unpacked somewhere, and ooDialog/WASM's `dist/` must be available. The
browser tests also need Python Playwright with Chromium.

    rexx tools/build.rex RUNTIME_DIR OODIALOG_WASM_DIST OBJECT_EDITOR_DIR ESTATE_PACKAGES_DIR
    node site/serve.mjs site --port 8080

`ESTATE_PACKAGES_DIR` holds the estate packages the plugins use, by their
folder names: oorexx_slam_bostoncrab_v0.26, alchemy_objects_v0.8,
oorexx_crypto_v0.1, oorexx_secret_broker_v0.2, oorexx_ai_access_v0.6,
oorexx_ai_provider_anthropic_v0.5, oorexx_ai_provider_openai_compat_v0.6;
and, for bound dialogs, oorexx_mapped_objects_v0.1 and nosqlserver_v0.92-dev1
(`REXX_PATH` must reach NoSQLServer's `src` while the build makes the example
database).
`tools/make.sh` and `tools/test.sh` run the build and `tests/run_all.rex`
with one machine's paths: a shell line only because `REXX_PATH` must be set
before ooRexx starts.

Then open `http://localhost:8080/designer.html`.

    REXX_PATH=src:tests rexx tests/t01_model.rex
    REXX_PATH=src:tests rexx tests/t02_graph.rex
    python3 tools/dztest.py

Python drives the browser in the second command only; everything the
designer decides is in ooRexx.

All the ooRexx tests, each in its own process, with a running log (how
Alchemy Autobuild runs them). t02 needs an ooRexx with `parser.cls` (trunk
r13591 or later, or ooRexx/WASM 0.2.5); on one without it, `run_all.rex`
skips t02 and says so, and t04 skips its one graph check:

    REXX_PATH=src:tests ESTATE_PACKAGES=ALCHEMY/packages rexx tests/run_all.rex .

With `ESTATE_PACKAGES` set, `run_all.rex` lays the plugins out with the
estate files they use (`tools/plugins.rex`) for t06–t09; without it, it uses
a built `site/plugins`, or skips them and says so. t07–t09 start their own
stand-in servers with node; under native ooRexx (no ADDRESS FETCH) their
network checks say SKIP, and t08's git-command checks still run.

## State (2027-01-02, v0.111.0)

The hex editor (Tom Dyer: EBCDIC, little endian, big endian) shows and takes words of 16, 32 and 64 bits with either end
first, beside any set of characters; finds a number by its value; turns the byte order round; makes EBCDIC ASCII and
back; reads UTF-16. A COBOL copybook names the fields of a file's records, and their values are
changed by name (`docs/HEX.md`). Code: Claude (Opus 5.6).

### v0.110.0

**Mended: letters typed right after a key could be lost.** Ctrl+End and, before the editor had done it, a letter: if there had
been typing just before, the letter was wiped. Now it goes in where the caret is then, in every editor with the code control. Texts in Windows-1252, ISO 8859-1, UTF-16 and EBCDIC are read and written as such
(`docs/EDITOR.md`, "Character sets"). In the comparison of two zip files, parts are taken over and changed
(`docs/COMPARE.md`, "Archives and documents"). Code: Claude (Opus 5.6).

### v0.109.0

**Mended: the editor took each byte for a character.** In a UTF-8 text Backspace or Delete next to a letter such as ö
took half of it and left a broken text, and caret, marks and clicks were beside the letters. It goes by
characters now (`src/OodCells.cls`, `docs/EDITOR.md`, "Characters"). PDF files are compared by their text; three tables are
merged by their key (`docs/COMPARE.md`). Larger parts of documents are read with oorexx_compress v0.1-dev6.
Code: Claude (Opus 5.6).

### v0.108.0

What differs in two tables is taken over from one to the other, by cell, row or column, and saved; only that is
written anew, every other byte stays. Zip files and documents (Word, PowerPoint, Excel, OpenDocument) are compared
by what is in them: a document's text, a workbook's sheets cell by cell. `oodcompare.rex -text` gives git a document's
text (`docs/COMPARE.md`, "Tables", "Archives and documents"). The zip reader is the estate's oorexx_archive, found through
ESTATE_PACKAGES. Code: Claude (Opus 5.6).

### v0.107.0

Three folders are merged: base, mine and theirs; what clashes is decided by a person, the result is written into a folder of
its own. Two tables (CSV, TSV) are compared cell by cell, rows by their key (`docs/COMPARE.md`). **Mended:
`oodcompare.rex` of v0.106 did not start at all**, so neither did git's difftool and mergetool through it;
`tests/t69_commands.rex` starts it now. Code: Claude (Opus 5.6).

### v0.106.0

Texts of gigabytes in the editor's window: only what is shown is read (`docs/LARGE.md`). Two files that are no text
are compared byte by byte and lined up, so that a byte put in moves nothing else (`docs/COMPARE.md`, "Bytes").
Code: Claude (Opus 5.6).

### v0.105.0

A file that is no text opens in the editor's window as bytes, in hexadecimal and as characters (ISO 8859-1 or
EBCDIC): typed over, put in, taken out, looked for, replaced; the values at the caret shown and typed anew; files of
gigabytes without waiting (`docs/HEX.md`). Mended: a second pane that was closed again could leave its picture
over a scroll bar. Code: Claude (Opus 5.6).

### v0.104.0

Spelling in the editor's window (F7): a program's comments and strings, a document's text; with the
Hunspell dictionaries that are on the machine, or the person's own (`docs/EDITOR.md`, "Spelling").
No dictionary comes with the package. Mended: in a browser a split bar could go further than the pointer
(found by the Qt6 chat; `tests/ood/sb01_drag`). Code: Claude (Opus 5.6).

### v0.103.0

Where a name is defined, where it is used, and renaming it with its uses: in C, C++, C#, Java,
JavaScript, TypeScript, Python, SQL, COBOL and JCL, as in ooRexx, in the editor's window
(`docs/FINDING.md`, "Names in other languages"). The comparison as code reads what stands in a template's
`${ }` and an f-string's `{ }` as code. A difference between two forms can be taken over from one to the
other and saved (`docs/COMPARE.md`, "Two designs"). Code: Claude (Opus 5.6).

### v0.102.0

A method, attribute, class or routine is renamed with its uses; each place says why it is taken or left to
the person (`docs/FINDING.md`, "Renaming"). Two forms are compared control by control, as they look
(`docs/COMPARE.md`, "Two designs"). Mended: `oodcompare.rex` opened its window only with the package's `src` on
REXX_PATH. Code: Claude (Opus 5.6).

### v0.101.0

The editor's window shows one text in two panes, side by side or one over the other. Two texts are
compared by what is in them: classes, methods, functions, paragraphs, each changed, renamed, moved or
only on one side, in eight languages and Markdown; also `oodcompare.rex -parts`. `docs/EDITOR.md`,
`docs/COMPARE.md`. Code: Claude (Opus 5.6).

### v0.100.0

An Android application can have more than one screen: `.Second~new` in an event opens a screen of the
project, `self~close` or the Back key goes back, and what was typed is kept. Run and the `.rxa` take all of
them. `docs/ANDROID.md`. Mended: the actions offered on an Android screen were an ooDialog control's; a
menu entry with no code made a program that could not run; on Qt6 the emulated phone's window was too small
and its buttons were outside it. Code: Claude (Opus 5.6). Not tried on a phone.

### v0.99.0

Letters and colours of an Android screen's views are properties: size, bold, colour, background, and the
screen's own background. The design canvas, the emulated phone and the program agree. `docs/ANDROID.md`.
Tried with `oorexx_android` 0.1-dev48. Code: Claude (Opus 5.6). Not tried on a phone.

### v0.98.0

An Android screen is drawn on the design canvas as the phone draws it, one tab page at a time; a group
box holds its controls in the generated program; a list view's rows are a property the program fills.
The screen designer's plugins are v0.1-dev24 (RPG, PL/I and screen members; KICKS), copied whole.
Mended: the three-way merge could take one repeated line out twice, or leave one in, where git does not.
On Qt6 the palette had chosen "Push button" at the start, so that the first click on the form placed one;
the form has the keys at the start now. A run ended with a dialog's OK, Cancel or X says no number.
`docs/NATIVE_ON_PHONE.md`: a design, not built, for ooDialog forms in native views on the emulated phone.
Code: Claude (Sonnet 5.6); the palette, the run's last word and that design: Claude (Opus 5.6). Not tried
on a phone.

### v0.97.0

The narrow (phone) layout is made easier to work in. Editor has Undo, Save and a row of the keys a
phone keyboard hides; Design has a row that moves, sizes and deletes the selection; a value typed in
Props is kept when the view changes; each tab keeps its view. Mended: Undo while a form event was open
closed the editor; a start with kept work
whose design file is gone failed. Code: Claude (Sonnet 5.6). Not tried on a phone.

### v0.96.0

v0.96: **The studio in a narrow window (a phone held upright).** Below 640 pixels of width the studio
shows one pane at a time, chosen by a row of buttons: Add, Design, Props, Editor, Output, More. It goes
to the pane the work needs (to Design to place a kind, to Editor from the outline, to Output at Run).
**Editor is the place to type**: it always has code open, a list over it chooses the event or method,
and the code is in a plain entry field, so that a phone's own keyboard, selection and paste work; Run it
is beside the list. The palette's rows are finger-sized, the properties' names readable. `docs/STUDIO.md`, last section.
Code: Claude (Fable 5.2).

- Reported by Tom Dyer from his phone (about 400 wide, 1200 high): the layout of panes side by side
  could not be used there. In a 400-pixel window the form and the code had no room.
- `OodSplitter~solo`; `OodStudioNarrow.cls`. The wide layout is unchanged.
- **Mended:** the property grid set its names' column once, from the width of its first paint.
- Not tried on a phone. The menu bar's width and the keyboard are the renderer's and the host's.
- Tests: nw01_narrow (Qt6 and the three browsers), t17 (solo).

### v0.95.0

v0.95: **The emulated phone under the Android app's own class, and five more views.** The emulated
phone now emulates the layer under `android.cls` (its two routines `AndroidBatch` and `AndroidEvent`),
so a screen runs on the `oorexx_android` package's own `.Android`, `.AndroidTabs` and `.AndroidTree`,
unchanged, on Windows, Linux and in the browser. A screen can have a **tab strip** with views on its
pages, a **list view** (a table), a **tree**, a **date**, entries in the **app's menu**, and labels
centred or to the right. `docs/ANDROID.md`. Code: Claude (Fable 5.2).

- Tried with `oorexx_android` 0.1-dev24: its four native samples run on the emulated phone as they are.
- `android.cls` is read from that package (`ANDROID_CLS`, or the estate); it is not copied into this one.
  Without it the studio runs the v0.94 stand-in, which has no tabs, tree, table, date or menu.
- **Mended:** Tools, Make an Android application wrote a failed command's trace into the output where
  there is no shell (the browser). A box with one button on the emulated phone was the system's, not the phone's.
- Not run on a phone.
- Tests: t54_androidwire, an02_android_views.

### v0.94.0

v0.94: **Screens for Android.** A form whose target is `android` is a screen for the ooRexx app on
a phone (`oorexx_android`, its `.Android` class): designed by drag and drop in dp, written as a
program of native views, laid out again by its anchors when the phone is turned or its keyboard
comes. Run shows it on an **emulated phone** (turned, with a keyboard, in five sizes) on Windows,
Linux and in the browser; in the studio on a phone it runs on the phone itself. Tools makes the
`.rxa` application. `docs/ANDROID.md`. Code: Claude (Fable 5.2).

- Not run on a phone yet: the emulated phone is the test here; the phone is the next one.
- Tests: t53_android, an01_android.

### v0.93.0

v0.93: **The editor as a place to work in.** A window of its own on the whole screen:
many texts on tabs, each with its own undo, marks and folds; a side pane with the
files, the names in the text, bookmarks, what was found, what was copied, macros,
templates and the files used last, each narrowed by typing; a map of the text; a
status line. From the studio with **Editor, Edit on the full screen** (F11), where
the project's code and documents are its files; or alone, `rexx oodedit.rex files`.
`docs/EDITOR.md`. Code: Claude (Opus 5.6).

- **Templates**: a name and Tab, then Tab from place to place; a person's own in a text file.
- Typing over (Insert), blanks shown, a line at column 80, the caret's line, the
  same word marked wherever it stands, larger and smaller letters.
- Macros are kept, and the files open the last time with their bookmarks.
- **Colours and names** for C and C++, Java, JavaScript, CSS, SQL, COBOL, JCL and Python.
- **Mended:** a Tab typed right after letters could count twice, when typing ran ahead of the screen.
- Tests: t52_editor, ew01_window, ew02_studio.

### v0.92.0

v0.92: **Compared as code, found as code.** A comparison can read both texts as
code: how lines are broken and indented, blanks, and what else a language says
does not matter (in Rexx the case of names and which quotes a string has) are no
differences; two programmers' layouts of one method show the one sign that
differs. Readers for Rexx, C and C++, Java, JavaScript, CSS, SQL, COBOL (from
cards too), JCL, Python, JSON, XML and plain text. Files of two folders that differ
in layout only say so; a merge does not call a new layout a conflict; the
command line has `-code` and `-nocomments`. Find takes a pattern as code as well:
`max($1, $2)` finds the call however it is written and `max($2, $1)` changes its
arguments over; and it looks everywhere, or only in or out of comments and strings.
`docs/COMPARE.md`, `docs/FINDING.md`. Code: Claude (Opus 5.6).

- "Replace this one" goes on to the next place when what was put there fits the
  pattern again.
- Tests: t51_source, cm04_code, fd01_code; `tests/relay.sh` runs all tests on a copy of
  the designer whose every program is laid out anew at random.

### v0.91.0

v0.91: **Finding.** Find and replace in the whole project or in a folder, with
the change shown before it is made and taken back after; a name's definition,
in the project or in what it requires; where a name is used, in strings as well;
every name of the project; back to where one was; any text file edited.
`docs/FINDING.md`. Code: Claude (Opus 5.6).

- **Mended:** dialogs that lost what they were opened with (ooDialog fills every control
  from its data attributes after initDialog): the comparison's options and its
  names (v0.90), the repository's file, the question to a code plugin, Insert,
  Plugins, a list to pick from, a Wire form. `tests/t50_dialogs.rex` looks at every
  dialog for it from now on.
- Tests: t49_findfiles, t50_dialogs, st30_find.

### v0.90.0

v0.90: **An editor and a comparison for programmers.** Tom Dyer's measure:
UltraEdit, UltraCompare and Visual SlickEdit. `docs/EDITOR.md` has the tools,
their keys and a table of what those three have and this has not yet;
`docs/COMPARE.md` the comparison. Code: Claude (Opus 5.6).

- **Compare** two files, or the form with its saved file, or a version from
  the repository with the form: side by side, both sides to edit, the parts that
  differ marked, blocks copied either way, only the differences on request,
  options for what counts, a patch or an HTML page.
- **Merge** three texts, the conflicts decided one by one, the result an
  editor. **Two folders**, their files compared or copied.
- `src/oodcompare.rex`: the same from the command line, with or without a
  window, and as git's difftool and mergetool.
- **The editor** (menu **Editor**): work on whole lines, a block of columns,
  several carets, folding, only the lines with a text, bookmarks, macros, Go to
  line. In every OodRichEdit, so in the documentation editor and the
  comparison as well.
- Tests: t46_compare, t47_edittools, t48_compareview; re07_tools, cm01 to
  cm03, st29_compare.
  Compared texts and folders are the studio's; the page has none of it.

## State (2026-12-29, v0.89.0)

v0.89: **Transactions, on AlchemyOS4 and on MVS alike.** At Tom Dyer's word:
what works on MVS should work on OS4 too. The view: Claude (Opus 5.6).

- **A new plugin, Transactions (CICS)** (`plugins/cics`): maps (BMS), COBOL
  with `EXEC CICS`, keyed files and a person at a terminal, from the project's
  documents. **Run** plays a script and says which line is not so; **Start**
  gives the terminal to the person; **System** changes between the two:
  - **AlchemyOS4**, its CICS/400, in the designer's own process: also on the
    page, with nothing to install;
  - **MVS**: KICKS for TSO on AlchemyOS3xx, on the person's own computer.
- **One script, one source.** The example (a customer file, its map, its
  program) runs unchanged on both. For AlchemyOS4 the program is adapted on its
  way in, and the report says how: a level 01 with a REDEFINES goes one level
  down, the map's record NAMEO is written NAMEI, a VSAM cluster of an IDCAMS
  job becomes a physical file with a key.
- **Example** puts it into a project. In its program one line is new against
  the screen designer's: the map is cleared before it is used (PF9 showed an
  empty form on AlchemyOS4, and what KICKS showed was luck).
- `oorexx_screen_designer` v0.1-dev19 (its Kicks.cls works MVS here).
- The studio and the page say "working ..." while a button is at it. A long
  detail gets the room that a short list does not need, few buttons leave the
  room to the input line, and the page's detail holds a 24-line terminal.
- Tests: t45_cics (23 checks, 26 with AlchemyOS3xx), st28_cics, `ptrans`.
- Not here: `HANDLE CONDITION` and what else AlchemyOS4's CICS has not; a job
  that is not IDCAMS; RPG and CL transactions, which AlchemyOS4 has and MVS not.

## State (2026-12-29, v0.88.0)

v0.88: **COBOL, and what a newcomer does first.** COBOL, RPG and screens:
Claude (Opus 5.6), lane screen-designer (`oorexx_screen_designer` v0.1-dev15,
taken in unchanged but for our licence notice); its COBOL/400: Claude (Fable
5.2). The rest: Claude (Opus 5.6).

- **COBOL on the programs tab**, now "Programs (RPG, COBOL, CL)". COBOL/400
  (`.cbl`) is checked, run and stepped in the studio and on the page. ANS COBOL
  (`.cob`) is compiled by IBM's compiler on AlchemyOS3xx, which needs that
  system on the computer; the deck for it can be punched anywhere.
- **An error says where.** A mistake in an event's code is said by its event
  and line, "btn1 CLICKED, line 2: Arithmetic overflow", with that event open
  and the line found, while the dialog runs and after it. Before: "ended, rc
  -6", and a line number of the generated program. The design works it out
  (`OodDesign~placeOfError`), for the page and the studio.
  Not covered: a message to an object that ooDialog itself answers with a box,
  such as `self~nosuch`; that box names the method, not the event.
- **The page:** a double click on a control opens its code, as in the studio; a
  double click on a kind adds one control, not two.
- **OodFlowChart v0.6.1:** the labels of two edges do not run into each other.
- Qt6 renderer v0.38.0 is what the Qt6 tests ran on.
- Tests: t44_errorplace, st27_error, the page scenario `newcomer`, and the
  lane's sd04_move, sd05_write and sd06_cobol. t02 needs no exception for the
  lane's plugins any more.

## State (2026-12-29, v0.87.0)

v0.87: **The 5250 in the browser, several switches, and power.** The network
view now stands on Steel Cage v0.1-dev4 (Claude (Opus 5.6), lane steel-cage),
whose AS/400 talks only on the virtual switch; it and the machines are used
unchanged. The view: Claude (Opus 5.6).

- **Terminals work on the page** as in the studio: `connect PROD`, then what
  goes into the fields, in their order: `QSECOFR; SESAME`. Enter is pressed, or
  a key that ends the line (`1; F3`). A 5250, or a 3270 (`PF3`, `PA1`). A hidden
  field shows as stars. No socket is opened on the computer.
- **The match 3am can be played in a browser**, judge and all.
- **Several switches:** a cable between two of them is a row and a line of its
  own. `NAME ring`, `NAME pair` (two AS/400s in a cluster) and
  `NAME terminals` give the cage's own.
- **Power** switches a machine off and on. **Cut / mend** is one button; a
  router has a cable for each leg, and the input line says which (`EDGE:1`).
- **The page's detail box no longer wraps**: an 80-column screen keeps its
  columns and scrolls sideways, as in the studio.
- `tools/wiretree.rex` says so when there are no built examples to copy.
- **One seam:** an AS/400's session asks the screen designer's
  `screenTerminal()` for the Terminal Machine, which looks in the estate's
  folders. A page has none, so the view gives it the cage's copy.
- Tests: t43_cage (48 checks, now without an estate, as on a page), and `pcage`
  signs on and solves 3am in each browser.

## State (2026-12-29, v0.86.0)

v0.86: **Virtual networks in the designer: Steel Cage on a tab.** The cage and
the AS/400: Claude (Opus 5.6), lanes steel-cage and as400-platform; switch,
router and clouds: Muse; bash: Claude (Opus 5.5); PowerShell and the machines:
Claude (Fable 5.2); 5250: ChatGPT; all used unchanged. This plugin: Claude
(Opus 5.6).

- **Plugin `cage`**, in the studio and on the page designer. A network is a
  project document NAME.cage; Open builds it. Its machines are the rows, the
  network is the chart, the input line is the chosen machine's keyboard, and
  Enter types. Cut, Mend and Spoil are for a cable; Step back undoes the last
  thing, Rematch everything. A .match hides a fault and has a judge.
- **An AS/400 in the network takes the project's own sources** (DDS, RPG, CL),
  so a program written on the RPG tab runs on a machine of a network.
- **On a page** the cage's 243 files come as one (1.5 MB compressed) when a
  network is first opened; nobody else loads them. A 5250 terminal needs
  sockets and works only in the studio on Linux; it says so.
- **Not in the sealed room:** the cage's own `cage.sh` runs it in a network
  namespace. Here it runs in the studio's process; the machines are emulated,
  their disks are in a temporary folder, and an AS/400 with a terminal listens
  at 127.0.0.1.
- **Enter in a view's input line** presses the button that the view names
  (`enterAct`, docs/PLUGINVIEWS.md).
- Tests: t43_cage (34 checks), st26_cage, the page scenarios `pcage` and
  `studiocage`.

## State (2026-12-28, v0.85.0)

v0.85: **AS/400 and MVS screens, and RPG programs, in the designer.** Code of
the two plugins: Claude (Opus 5.6), lane screen-designer
(`oorexx_screen_designer` v0.1-dev13, taken in unchanged but for our licence
notice). Terminal Machine: ChatGPT. The rest: Claude (Opus 5.6).

- **Plugins `screens` and `rpg`**, in the studio and on the page designer:
  display files (DDS, 5250) and BMS map sets (3270) drawn on forms, written,
  read back and checked on the estate's Terminal Machine; RPG III, RPG IV and
  CL checked, run and answered at their screens on the estate's Machine
  Interface emulator (`oorexx_asm_machine` v0.1-dev45), GDDM drawings as a
  sketch.
- **The page designer** did not ship `OodLanguages.cls`, which the RPG plugin
  requires: it could not be switched on there. It is shipped now.
- **A view's detail in the studio** has a fixed font, as on the page, so the
  columns of a screen stand under each other; a long one gets up to half of
  the pane (a 24-line screen had six lines). A view that shows prose can answer
  .false to `detailFixed` (the method is lane screen-designer's).
- **A view can show a place and stay** (`showDoc` with "HERE",
  docs/PLUGINVIEWS.md). Without it the document's tab opens, as before: Edit
  of the business rules wants that. On the page, a place in another document
  than the row's is no longer chosen in the row's.
- **Run and Stop** stand beside the examples, so they stay on the first row
  with every button shown.
- The studio's first load is 0.67 MB more (2.1 MB, compressed).
- Tests: sd01 to sd03 (the lane's own), st25_here, the page scenario
  `pterminals`, t40.

## State (2026-12-24, v0.84.0)

v0.84: **Undo and Redo, and the page designer opens with your work.** Code:
Claude (Opus 5.6).

- **Undo and Redo** in the page designer (buttons; Ctrl+Z, Ctrl+Y or
  Ctrl+Shift+Z on the form) and the studio (Edit; the same keys on the form).
  A text field and the code editor keep their own. A design keeps its own
  history (`OodDesign~undo`, `~redo`, `~noteChange`, class `OodHistory`), 100
  steps, each with words for what it undoes. Nudges of a control, and typing
  in one event's code, within two seconds are one step; nothing else is
  joined. The history ends with the page or the studio.
- **The page designer opens with the project it was left with**, and says so.
  Before, it opened empty, offered the kept project only in a menu, and wrote
  over it at the first change. New project and Open project... put the
  project aside: Project..., The project before this one. A program opened
  over a form of its name can be undone.
- Storage off or full: said, once.
- The page and the demo are built on ooDialog/WASM v0.43.1 (main), which
  sends the last mouse move of a drag; tested on the Qt6 renderer v0.33.0.
- **A refusal always has its own message.** ooRexx/WASM 0.2.5 does not keep the
  error's number from the garbage collector while the items of `RAISE SYNTAX
  ... ARRAY(...)` are evaluated: with a collection at that moment a refusal
  became "Unknown error number". 143 places in the designer and its plugins made the text
  there; now it is made first (`oodRefuse`, OodUi.cls). ooRexx/WASM 0.4.1 has
  the interpreter's own fix. t02 keeps the pattern out.
- From ooRexx/WASM 0.3.0 `.RexxInfo~platform` is NODE or BROWSER, not
  EMSCRIPTEN; the designer knows all three (`oodOnWasm`). run_all passes on
  0.2.5 and 0.4.1 under Node, and six page scenarios on 0.4.1. The page still
  ships 0.2.5, the one ooDialog/WASM is qualified on.
- Undo and Redo are small buttons, so that Run stays on the first row at 1280
  pixels.
- Tests: t42_undo, t02_graph (the pattern), the page scenarios `undo` and `studioundo`.

## State (2026-12-24, v0.83.0)

v0.83: **libraries: the ones there are, and the file you want.** Code: Claude
(Opus 5.6). Found by doing what the platformer example says.

- **The Alchemy index is made at each build** (`tools/build.rex`, with the
  Object Editor's `libindex.rex`), from the estate it is built against: 381
  libraries. The one shipped was made on 2026-11-14 and had 242; the game
  core was not in it. For the page designer and the studio.
- **Tools, Libraries in the studio lists a library's files** and installs the
  one chosen, with what it requires. Before, only its main file.
- A game program not saved yet finds the core in `lib/` of the folder it runs
  in; before, `/lib` was searched.
- Checked in the studio on the page: code assistance, with a stand-in for the
  provider: a proposal applied, one refused, the key kept nowhere.
- Tests: the page scenarios `studiolibs` (needs ESTATE_PACKAGES) and
  `studioassist`.

## State (2026-12-24, v0.82.0)

v0.82: **the pages load faster.** Code: Claude (Opus 5.6). Measured with 90 ms
of latency and 3 MB a second, as across the Atlantic (Chromium):

| Page | First visit | Opened again |
|---|---|---|
| studio.html | 9.7 s, now 3.6 s | 9.6 s, now 2.5 s |
| designer.html | 5.1 s, now 2.4 s | 4.9 s, now 2.0 s |

- The studio's files are one file, `site/studio-files.data` (made by
  `tools/build.rex`), not some 350 requests; both pages ask for everything
  they need at once, not one file after another.
- `oodserve.mjs` gives each file an ETag and answers 304 when the browser has
  it: before, a page opened again downloaded everything again.
- **The studio's file dialogs filter.** Their "Files of type" had the text
  '0' where the byte '0'x belongs, so every file was listed, on any platform.
- A file that cannot be fetched is said by name; before, the server's "Not
  Found" was taken for the file.

## State (2026-12-24, v0.81.0)

v0.81: **the studio on the page keeps your work, opens its examples, and its
plugins work there, not only switch on.** Code: Claude (Opus 5.6).

- **Files are kept.** Before, whatever was saved in `studio.html` was in
  memory and gone with the page. The studio now runs in a work folder of its
  own; each file made, changed or deleted there is kept in the browser
  (IndexedDB), also what a program run in the studio writes, and unsaved
  work. Files, in the bar: download one or all (.zip), upload, delete.
  Nothing leaves the browser. A file over 25 MB is not kept, and it says so.
  `src/OodPageFiles.cls` (the watch), `src/studiopage.rex`,
  `site/studio-work.js`.
- **File, Open an example... opened none**, on any platform: its folder was
  an attribute never set. All eight open and run. The bound one (People)
  brings its class and its database's SQL; a change saved in its database is
  there when the page is opened again. The platformer asks for the game core
  (Tools, Libraries), as before.
- **Storage Fabric in a browser**, and on macOS: it takes its digest with
  /usr/bin/sha256sum; where there is none the plugin gives it one in ooRexx.
- In a browser svn, cvs, git's command and the evidence reader say that they
  cannot run there, not that a setting is missing (`OodPlugin~inBrowser`).
- A form never saved and left unsaved is mentioned when the studio opens.
- Tests: st20, st22, st23 and st24 were marked "Native only" for no reason
  but the plugins' folder; they run on the page now. New: t41, the page
  scenarios `studiowork` and `studioexamples`. st05 opens a real example.
- Two tabs of the studio at once share the files: the last one saved stays.

## State (2026-12-24, v0.80.0)

v0.80: **the three tests that always failed, looked into: the studio page had
no plugins.** Code: Claude (Opus 5.6). st08, t27 and t30 had been carried from
release to release as "as before".

- **st08: no plugin worked in the studio on the page** (`studio.html`, the
  demo too). The studio looked for `../plugins`; the page has them in
  `plugins` beside it. Four of the 17 also need folders on REXX_PATH, which
  `studio.html` did not give. All 17 can now be switched on. Code,
  Portability... gives its report, and where there is no plugin the reason,
  not the word PLUGINHOST.
- **t27: Stop did not stop an agent when the designer runs on the npm
  ooRexx (WebAssembly under Node).** SysKill does nothing there and answers
  -1, which was not looked at: the box said stopped, the agent went on. The
  system's `kill` is now used where SysKill fails; the time limit too.
- **t30: the test was wrong, not the map.** It held the page to the map's
  Unix routines; the map promises none of them on the page.
- **Run, Stop could seem to hang** (st09, about 1 run in 18, v0.79 too): the
  run could end before "Stopping the run..." was written, which then covered
  "was stopped". It is written first now.
- A plugin whose folders are not on REXX_PATH says which folders.
- In a browser the agent box says at once that agents cannot run there.
- Tests: the page scenario `studioplugins` switches on every plugin as a
  person would; t06 has the REXX_PATH message.

## State (2026-12-24, v0.79.0)

v0.79: **the month calendar's default size, and the form drawn at the size it
runs at.** Reported by Tom Dyer. Code: Claude (Opus 5.6).

- **The default is 148 x 100 dialog units** (150 x 110 before). Measured, in
  units: ooDialog/WASM's page needs 87 x 97 (Chromium, WebKit and Firefox
  the same), the Qt6 renderer 136 x 98. Upstream's own sample says 147 x 105
  and then asks the control (`getMinRect`) and resizes it. Windows was not
  measured: no Windows here. Saved designs keep the size they were saved with.
- **A new action, "Give it the size it needs",** writes upstream's
  `getMinRect` and `resizeTo` for the calendar; use it in INIT.
- **The page designer drew every form 12.5% too tall.** It measured a
  dialog unit with its own page's line height (1.35), the running dialog uses
  the font's own: 2.25 pixels a unit down instead of 2.00. Drawn and run
  sizes are now the same, pixel for pixel, on the three browser engines.
- The page designer draws the calendar by the same rules as the running one;
  the studio's canvas draws the month's days, not an empty box.
- Tests: the page scenario `calsize` (failed before, 540 x 450 drawn and
  540 x 400 run) and the dialog test `ns02_calendar` (page and Qt6).

## State (2026-12-24, v0.78.0)

v0.78: **a drag in the studio ends where the button is let go.** Code:
Claude (Opus 5.6).
- **A quick drag could end short, in any browser.** ooDialog/WASM passes on
  one mouse move in 30 ms and may leave out the last; the studio's surfaces
  ignored the place a release carries. Now a release away from the last move
  told is a move first (`OodSurfaceLink~pointerUp`): the form canvas, the
  property grid, the splitter and the editor. Found by ns01_shell on WebKit,
  which failed about half its runs.
- **A click whose hand shook** (under 4 pixels) no longer puts an off-grid
  control on the grid: it is not a drag.
- **The studio on WebKit and Firefox**: its dialog tests run on both
  (OODTEST_BROWSER, with the port's v0.43.0 test runner), 32 of 33 on each,
  as on Chromium (st08 as before).
- OodFlowChart's own node drags have the same fault; they are the
  ooDialog/WASM chat's, and reported.

## State (2026-12-23, v0.77.0)

v0.77: **the page designer on Safari's engine and Firefox.** Code: Claude
(Opus 5.6).
- **`tools/dztest.py --browser chromium|firefox|webkit`** (or
  DZTEST_BROWSER). The first runs on WebKit and Firefox found faults in the
  page, now fixed:
  - the program's output pane was squeezed to 8 px beside a long graph
    (WebKit); it has a height of its own, 96 px, and the code gets the rest;
  - the first click after a drag and drop did nothing (WebKit sends it no
    pointerdown);
  - code typed, then a click or a drag in the tree: leaving the code box
    drew the tree again under the pointer. Firefox cancelled the drag, and in
    every browser a slow click was lost. Scenario `treeclick`.
- **Plugin views: Add a file…** gives a view a file from the person's
  computer. Without it the rule library's Classes could not be used on the
  page.
- The rule library's Classes, Kinds, Groups, Dependencies and Languages are
  each tested in the browser (`pviews`).
- WebKit here is Playwright's Linux build: Safari's engine, not Safari.

## State (2026-12-23, v0.76.0)

v0.76: **a plugin view's chart on the page designer.** Code: Claude
(Opus 5.6). `docs/PLUGINVIEWS.md`, "On the page".
- **The chart beside the detail**: a rule's graph, the rule library's class,
  kind, group and dependency graphs. A click on a node says what it is; Edit
  then selects its place in the rule's source.
- **`src/OodFlowSvg.cls`** (new) gives any OodFlowGraph as SVG text, with
  OodFlowChart's layout and style, unchanged. It needs no ooDialog, so a
  program can write a chart to a file too. Every word and id is escaped.
- t40_page_views 32 checks; pviews now also opens the Rule library view and
  puts a rule in a group.
- The page's credit line names the models that wrote the designer.

## State (2026-12-22, v0.75.0)

v0.75: **plugin views on the page designer.** Code: Claude (Fable 5.2).
`docs/PLUGINVIEWS.md`, "On the page".
- **A Views button on the page** opens the views the enabled plugins offer
  (the studio's plugin tabs): the list, the row's detail, the row's document,
  the input line and the buttons. The business rules views run there on
  ChatGPT's engine: a rule made, bound, typed and checked as typed, and its
  draft tested, in the browser.
- **The plugin is unchanged.** `OodPluginHost` gives the page a view's data
  as text (`viewLines`, `viewOpen`, `viewData`, `viewAct`, `viewDocText`,
  `viewChanged`, `viewClose`), with an `OodPageViewContext`; the page draws
  it. A view's chart is not on the page yet.
- **The page ships what a plugin with views requires** (OodPluginViews,
  OodFlowModel, OodEditLang, OodEditAssist, OodEditModel, OodEditGuard):
  without them the rules plugin could not be switched on in the page at all,
  and the page only said "switched off". It now says why.
- **Qualified on what `main` carries:** ooDialog/WASM v0.42.1 and the Qt6
  renderer v0.29.0 (40/40: ns01_shell passes since the Qt6 chat's v0.27).
- t40_page_views 24 checks; dztest scenario pviews.

## State (2026-12-19, v0.74.0)

v0.74: **on ooDialog/WASM v0.40.0 and Qt6 v0.25.0, with OodFlowChart
v0.6.0.** Code: Claude (Opus 5.5), designer chat; the port, the flow chart
and their tests: Claude (Opus 5.5) in the ooDialog/WASM chat; the Qt6
renderer: the Qt6 chat. Nothing of theirs was changed.
- **ooDialog/WASM v0.40.0** (all 1,182 natives; CategoryDialog; embedded
  dialogs destroyed by name): the page and the studio page are built on it
  (the build logs 0.40.0).
- **OodFlowChart v0.6.0** replaces the designer's copy of v0.1.0 (taken in
  at v0.35, not changed since): JSON, ER and class diagrams, SQL, tables and
  triggers, the Rexx tracer, the real SLAM store. The studio's code-flow
  chart, the overview and t16 run on it unchanged. Its own fc01_chart
  replaces the designer's older one, so the Qt6 renderer's dialect for it
  (tests/steps/fc01_chart.qt.steps, which expects v0.6.0's probes) matches.
- **Qualified:** native 39/39; ooRexx/WASM 37/39 (t27, t30 as before); page
  dialog tests 32/33 (st08 as before); Qt6 v0.25.0 39/40; page designer
  31/31. The Qt6 failure is ns01_shell: a click on the canvas does not
  select the OK button. It fails the same way on v0.72's code and on Qt6
  v0.24, so it is not this release's; reported to the Qt6 chat.

## State (2026-12-19, v0.73.0)

v0.73: **the rule editor on the engine's editor session; Test draft.**
Code: Claude (Opus 5.5). Engine: ChatGPT's `oorexx_business_rules`
v0.1-dev13 (`docs/RULES.md`, "The engine's editor session").
- **Each rule's kit holds the engine's `RuleEditorSession`** (dev12). The
  editor sends it only the span that changed; its `inspect` is the rule's
  check (status, place, what it expected, the graph), and its `completion`
  gives the candidates. The designer keeps no draft model of its own.
- **Test draft** runs a rule's tests on its source as it is typed, through
  the session's `runTests` (dev13), in the session's own temporary engine:
  nothing is saved and the revision does not move. Each test shows its
  draft result beside its saved one.
- **A new vocabulary makes the session again**, as the engine's contract
  asks; a draft over 8192 characters is a SOURCE_LIMIT check.
- The newest engine in the estate is laid out (dev13 to dev3); an engine
  before dev12 still works, without Test draft.
- t36_rules 77 checks (15 new); st22 presses Test draft.

## State (2026-12-14, v0.72.0)

v0.72: **the page and the demo on ooDialog/WASM v0.39.0, and the build
checks the port it is given.** Code: Claude (Opus 5.5). The flicker fix is
the ooDialog/WASM chat's (v0.39.0, PR #14 on animatedads/oorexx: a back
buffer per surface, shown in one step); nothing in the designer changed for
it.
- **Cause of the flicker seen on the public demo.** `tools/make.sh`'s
  default `OOD_DIST` pointed at a checkout left at ooDialog/WASM v0.31, so
  the page, the studio page and the demo bundle shipped v0.31, while the
  dialog tests ran v0.36. That was a build decision with no check behind
  it.
- **`tools/build.rex` now reads `OodDlg~module_version` from the
  `oodWeb.cls` it is given**, logs it, refuses anything older than 0.37.0
  (batched drawing), and warns below 0.39.0 (no back buffer).
- **Measured on the studio page** (frames in which a canvas visibly
  changed, per action): one click on the form 4 → 2, one click on a button
  4 → 1, a drag of 6 moves 25 → 6, v0.37 → v0.39.
- **Text sizes kept between paints.** `OodGfxCache` keeps each measured
  text's size per font (at most 4000, forgotten when a font is redefined),
  so a repaint asks the port for no text extents it has measured before;
  on the page each one was a call that answers and so ends a batch.
  t39_surface 17 checks.

## State (2026-12-14, v0.71.0)

v0.71: **the page designer gets the project: tabs, documentation pages and
code layout** (`docs/TABS.md`, "On the page"). Code: Claude (Opus 5.5).
- **Tabs on the page.** The page's forms and documentation pages are on
  tabs, as in the studio, kept in the same `OodProject` class in the
  session. A Project… menu has New form, Documentation of this form, New
  documentation page, Overview, Save project, Open project…, New project,
  and the project kept in this browser. Opened programs and examples go
  onto tabs.
- **One file for a project.** `OodProject~bundle` and `fromBundle` hold a
  project, its programs and its pages in one length-counted text, because
  a browser has no folder to keep them in.
- **Code layout… on the page.** Lay out this code, lay out all the code,
  your layout, and the project's layout, all through `OodLayout`.
  `OodLayout~formatDesign` is new and the studio's Lay out all calls it,
  so the two cannot differ. `OodLayout~chosen` takes the person's choice
  as an argument, because the page keeps it in the browser.
- **Model additions:** `OodProject~summary`.
- **Tests:**
  - `t33_project` has 29 checks: bundle round trip, refusals, summary.
  - `t35_layout` has 24 checks: `formatDesign`.
  - The dztest scenario `project` covers the page.

Plugin views on the page come next (v0.72).

## State (2026-12-14, v0.70.0)

v0.70: **less flicker: one event, one paint.** Code: Claude (Fable 5.2).
Reported from the public demo. Measured on the page, a single click on the
form made the design canvas erase and redraw itself three or four times
(the focus leaving, the focus arriving, the selection, the studio's
answer). On the page every drawing call is a message to the browser, so
each erase could be seen.
- **One paint per event.** While a surface's event is handled, a redraw is
  only noted, and each surface is painted once when the event ends
  (`.OodSurfaceLink~hold` and `unhold`).
- **No paint for a focus that does not show.** A control is painted for the
  keyboard focus only when the focus changed and its drawing differs with
  it. The form canvas and the split bars say theirs does not.
- **Measured after:** a click paints the canvas once (was three to four), a
  drag paints once per mouse move (was nine for six moves), and opening an
  event's code no longer paints the canvas at all.
- **What is left** is inside one paint: the erase and the redraw are
  separate messages. Curing that needs the renderer to present a paint in
  one step, which is ooDialog/WASM's side.
- **Tests:** `t39_surface`, 13 checks.

## State (2026-12-14, v0.69.0)

v0.69: **the public demo, lighter and cleaner.** Code: Claude (Fable 5.2).
- **gzip in `oodserve.mjs`.** Rexx, script, text and wasm files and the
  runtime's image are compressed for a browser that accepts it, each packed
  once. The studio needs about 4.5 MB over the wire where it needed about
  17 MB.
- **No stray scroll-bar thumbs.** A control the studio puts away is now
  also moved out of the dialog. On the page, a scroll bar one pixel square
  still showed its thumb as a grey dot.
- **`tools/wiretree.rex`** no longer nests the plugins twice on a second
  build, which doubled part of the studio's download.

## State (2026-12-14, v0.68.0)

v0.68: **rule dependencies, on the engine's plans** (`docs/RULES.md`).
- **Dependencies mode** in the Rule library: which rule needs which rule's
  result first, across languages. The engine's plan for the chosen rule
  (its order, or the circle or unknown rule that stops it), the engine's
  dependency graph on the chart, Depend, and Run plan.
- **Result bindings.** A binding's root may be a rule's result
  (`RULE:age`), and its getter a chain (`value,items`), so FEEL can feed
  Datalog and Datalog's answers can feed FEEL.
- **The designer orders nothing.** Planning, cycle detection and blocked
  consumers are ChatGPT's engine (dev7 and later; dev10 is used when the
  estate has it).
- **The library's buttons are the mode's own**, so the row of six is never
  full.
- **Tests:** `t38_rule_dependencies` has 34 checks; `t36` and `t37` pass on
  dev10; `tests/ood/st24_rule_dependencies` passes on Qt6.

Code for v0.68: Claude (Fable 5.2). Earlier versions: Claude (Opus 5.5 and
Fable 5.2), as each entry says.

## State (2026-12-13, v0.67.0)

v0.67: **a fix, reported from the public demo.** In the studio, changing
the form's width or height in the property grid said "No control named
form". The bridge treated the form's `w` and `h` as a control's geometry,
which has been the case since v0.37. Dragging the form's corner on the
canvas failed the same way, but silently. Both now set the form's size.
`t18_studio` has three new checks covering this.

## State (2026-12-13, v0.66.0)

v0.66: **the studio on the page, and a demo bundle** (`docs/DEMO.md`).
- **The studio in the browser.** `studio.html` runs `oodstudio.rex`, the
  designer written in ooDialog itself, under ooDialog/WASM: the same Rexx
  as on Qt6. `tools/make.sh` lays out its files (`site/studio`,
  `studio-files.json`). A landing page, `index.html`, links the designer
  page, the studio and, when present, ooDialog/WASM's samples.
- **`oodserve.mjs`.** This is Josep Maria Blasco's `serve.mjs` (Apache
  2.0) with three changes:
  - `--tls`: a self-signed certificate made at start, its key in memory
    only. Browsers isolate a page only over `https://` or on localhost, so
    another machine needs it.
  - `--name`: an extra host name in the certificate.
  - `--log`: one line per request.
- **`tools/demo.rex`.** It packs the bundle, with a `start.sh` that runs it
  as a systemd unit on a node. The demo on newyork1 was made this way.
- **Tests:** the dztest scenarios `studio` and `tls`.

## State (2026-12-13, v0.65.0)

v0.65: **the rule library, on the engine's class resolution** (`docs/RULES.md`).
- **Rule library tab.** Tom Dyer's three dimensions of a rule, each as
  ChatGPT's engine (dev6) resolves it. **Show** cycles the modes:
  - **Classes**: the application's classes, loaded from a classes file and
    not changed. For a chosen class: each slot, the rule selected, every
    candidate with its owner, state and reason, and the class hierarchy on
    the chart. Run object runs every rule that applies to an object.
  - **Kinds**: native rule classes, such as EligibilityRule < DecisionRule
    < Rule.
  - **Groups**: a rule can be in several groups. The chart is the engine's
    group graph.
  - **Languages**: rules by language, with each plugin's own description.
- **Editing the set.** Classes file, Associate, Group and Kind change the
  rule set. Every view of the set hears the change, and the Business rules
  tab gained a Kind column.
- **The designer resolves nothing.** Inheritance, overrides and conflicts
  are the engine's, including PROTECTED_RULE and ambiguous inheritance.
- **Engine versions.** The newest engine in the estate is used: dev6, else
  dev3. With dev3 the library says what it needs.
- **Tests:**
  - `t37_rule_library` has 58 checks against dev6.
  - `t36_rules` passes against both dev3 and dev6.
  - `tests/ood/st23_rule_library` passes on Qt6.

## State (2026-12-13, v0.64.0)

v0.64: **business rules, on ChatGPT's engine** (`docs/RULES.md`).
- **Business rules tab.** The project's rules (`NAME.rules`), each with its
  language, check, tests and revision. The chosen rule's graph is on the
  chart beside the list, with the path its last run took. Buttons: New
  rule, Edit, Run (on objects typed in the input line), Run tests, Bind,
  Add test.
- **The source on its tab.** The language plugin supplies the source's
  colours, its completion and its check as it is typed. An INVALID source
  is marked red where the plugin says.
- **Rule runs tab.** The engine's monitor. A program run in the studio
  uses the same engine and vocabulary (`.local["OOD.RULES.ENGINE"]` and
  `.local["OOD.RULES.BINDINGS"]`).
- **The engine is used as published.** ChatGPT's `oorexx_business_rules`
  v0.1-dev3 is unchanged, and the designer has no parser of its own for a
  rule language. Tests run on an engine of their own, as the engine's
  README asks.
- **Plugin views can now:**
  - give the chart a graph (`graph(n)`, `graphEvent`);
  - ask for a project document on its tab (`showDoc`).
  
  The documentation editor takes a document's language from its kit.
- **Tests:**
  - `t36_rules` has 60 checks and passes natively and on ooRexx/WASM.
  - `tests/ood/st22_rules` passes on Qt6.

## State (2026-12-13, v0.63.0)

v0.63: **code layout, chosen, not imposed** (`docs/LAYOUT.md`).
- **Rules.** A layout file of 15 rules: indent width or tabs, what indents
  (DO, END, SELECT, THEN, continuations, a method's body), labels, comments,
  keyword case, a blank after commas, blank lines, trailing blanks. A rule
  or value that is not known is refused, naming its line.
- **Six layouts shipped** (`layouts/`): the designer's own, ooDialog's
  sources, capitals, small letters, tabs, and END with the body. Your own go
  in `~/.ood-layouts`.
- **The choice.** The project's layout (`layout use=` in its `.oodproj`
  file), else the person's (`OOD_LAYOUT` or `~/.ood-layout`), else the
  designer's own. Code > Code layout... chooses: Use it for me, Use it for
  this project.
- **Laying out.**
  - Code > Lay out this code (one edit, so Undo takes it back), and Lay out
    all the form's code.
  - `tools/oodlayout.rex` from the command line, with `--check` for a
    commit hook and `--write` to change the files.
- **Never changes meaning.** Only blanks, keyword case, comma blanks and
  blank lines change. The code's signature is checked after every layout,
  and a layout that would change it is refused.
  - Trial: the designer's 44 class files laid out as ooDialog's sources;
    all compiled, the suite passed, and a second run changed nothing.
- **Tests:**
  - `t35_layout` has 21 checks.
  - `tests/ood/st21_layout` passes on ooDialog/WASM and Qt6.

## State (2026-12-13, v0.62.0)

v0.62: **plugin views, and the estate's fabrics on tabs**
(`docs/PLUGINVIEWS.md`), for testing programs that use the estate's parts.
- **The contract.** A plugin's own kind of tab, drawn from data:
  - its columns, rows, the chosen row's detail, an input line and up to six
    buttons;
  - no ooDialog code in the plugin (`src/OodPluginViews.cls`);
  - Tools > Plugin views... opens one.
- **Queue Fabric** (`plugins/queues`):
  - queues and their depths, a queue's packages and traffic;
  - New queue, Put, Get, Delete queue;
  - the same manager a program run in the studio uses
    (`.local["OOD.QUEUE.MANAGER"]`); its triggers redraw the tab while the
    program works.
- **Storage Fabric** (`plugins/storage`), through its own command service:
  - objects, virtual paths, metadata and copies;
  - Add a file, Find, Unpublish (it never deletes a file or a copy).
- **Inspector Clouseau** (`plugins/clouseau`): snapshots of the running
  program, the design, or an object in `.local`, with each object's class,
  methods and slots. It observes only.
- **Layout.** Panes a tab puts away are sized to one pixel and redrawn with
  erasing: both renderers kept an owner-drawn control's old drawing.
- **Tests:**
  - `t34_views` has 26 checks, native and WASM.
  - `tests/ood/st20_views` runs on Qt6: a queue made and fed from the tab,
    then by the program run in the studio; a file added to the catalogue;
    a snapshot of the design.

## State (2026-12-13, v0.61.0)

v0.61: **the agent box on the documentation** (`docs/TABS.md`), so writing
the documentation does not start from nothing.
- **When the box works on the page:** on a document's tab, and beside a form
  when the documentation was the editor last used. Its asks are then:
  - **Write**: the page as the task says;
  - **Draft**: the page drafted from the form's program, with no task
    needed;
  - **Question**: an answer about the page and the form.
- **What the agent is given:** the page (`page.md`) and the program of the
  form it documents. It answers the whole page in a `````markdown` block,
  so the page's own ``` examples stay inside it.
  - Missing, unclosed or empty pages are refused.
  - Apply puts the page in the document, on every tab that shows it; Put
    back undoes it.
- **The agent box plugin:** new kinds `PAGE` and `PAGEASK`. Cornerman, which
  reads code, is not asked first for a page.
- **Tests:**
  - `t27_agentbox` has 93 checks.
  - `tests/ood/st19_docagent` (native only): on Qt6, Draft writes the
    page, it is applied, shown beside the form and saved with the project.
- Plugin views move to v0.62.

## State (2026-12-13, v0.60.0)

v0.60: **tabs in the native studio** (`docs/TABS.md`). A 20-panel
application and its documentation no longer share one screen.
- **What can go on a tab.**
  - Each form of the project, in a mode: the form and its code, the code
    only, or the form with its documentation beside it.
  - Each document of the project.
  - The overview: the forms and which form opens which, on the chart. A
    click on a form opens its tab.
- **Menus.**
  - View: the modes, next, previous and close tab, the project's forms and
    documents, and the overview.
  - Project: New form, New document.
  - File: Open project and Save project.
  - New and Open put a form on a tab of its own.
- **One design, many views.** `OodDesign` tells its listeners after every
  change (`modelChanged`); refused changes are not told.
  - `OodProject` (`src/OodProject.cls`) holds the forms and documents, and
    reads and writes the `.oodproj` file.
  - Every tab of one form shows the one design, and every view of one
    document the one text. A change on one tab is on all of them, and a tab
    with unsaved changes is marked `*`.
- **Layout.**
  - A pane a mode puts away is sized to nothing and redrawn with erasing,
    not hidden. Hiding misbehaved on both renderers: Qt6 showed a re-shown
    tree view empty, and the page left an owner-drawn layer behind.
  - A split squeezed below its least sizes keeps its sizes for later.
- **Plugin views:** proposed in `docs/TABS.md`, so the game and PCB editors
  can add tabs of their own.
- **Fixes:**
  - The Code menu's separator had the same id (375) as Set up the
    component.
  - A repository version of a form the project has opens in its place.
- **Tests:**
  - `t33_project` (18 checks, native ooRexx and WASM).
  - `tests/ood/st18_tabs`, on ooDialog/WASM and Qt6: documentation typed
    beside the form appears on the document's own tab and in the saved
    file, and the overview is drawn.

## State (2026-12-13, v0.59.0)

v0.59: **components in the page designer's palette** (`docs/PREPACKAGED.md`).
- **Palette.** The page's palette has a Components heading under the kinds.
  It lists the components that run under ooRexx/WASM (logon panel, mainframe
  screen). The evidence reader is native only (`runs=native`), so the page
  does not offer it. Drag a component onto the form, or click it to place it
  below what the form already has.
- **Builders drawn from the descriptor.** Each `setting` line now says its
  kind, label and choices (`choice`, `text`, `residency`, `check`, `panel`,
  `users`). The page draws its setup form from them.
  - Both the page's form and the native ooDialog builders hand their values
    to one settings class per component: `OodLogonSettings`,
    `OodMainframeMap`, `OodReaderSettings`. These are plain ooRexx, with no
    ooDialog.
  - That class checks the settings (endpoint, residency, plain, screen map,
    sign-on panel) and applies them. The two builders cannot disagree.
- **Add a user** (logon panel, users file). The password goes into the
  session's HMAC-SHA-512 and its field is cleared at once. Only the users
  file's `user:1:salt:tag` line is kept, among the page's run files.
- **Properties.**
  - A component shows Set up… and Data map….
  - The form has `residency`, and the Data map button once it has a
    component.
  - The tree shows each component's own events, ready for code.
- **Page runs.** These are given `OodComponent.cls`, the component's runtime
  and samples, its plugin's estate files under `/home/rexx/estate`, and
  `ESTATE_PACKAGES` pointing there.
- **Tests:**
  - `t31_components` has 55 checks, including the drawn builder through the
    settings classes and Add a user.
  - The new `dztest` scenario `components`: a logon panel and a 3270 screen
    from the page's palette, a refused setting, a user added, the data map,
    then a run that logs on and reaches ACCOUNT SUMMARY with the balance
    read into the form.

## State (2026-12-13, v0.58.0)

v0.58: **the evidence reader, SLAM (or a model) in place**
(`docs/PREPACKAGED.md`).
- **Evidence reader** (plugin `reader`): a document, a question and its
  choices, then Ask.
  - **SLAM engine.** The estate's SLAM reader (Boston Crab v0.61) answers on
    this computer: only what the document supports, with how firmly. Where
    the document does not support an answer, it says CANNOT TELL with each
    choice's standing.
  - **Command engine.** A model command (for example `claude -p`) is given
    the same on standard input. Its endpoint and residency are declared, and
    a UK form refuses a US endpoint when the program is made and when it
    runs.
  - The SLAM reader runs as a child process with the package's environment.
    It needs native ooRexx and the estate. Its vocabulary is compiled once
    into the temporary folder, never into the estate.
- **The `local:` endpoint scheme** (a program on this computer) is LOCAL in
  the data map.
- **Example:** `examples/components/ReaderDemo.rex`. The SLAM reader will
  not say Molly was found in the bush, because the story never says so.
- **Tests:**
  - `t32_reader` has 13 checks. The SLAM and command checks are native
    only, and are skipped and said so under ooRexx/WASM.
  - `tests/ood/st17_reader` (Native only) passes on the Qt6 runner: data
    map, then a run to the answer "Tim the rabbit [SUPPORTED (inferred, not
    settled)]".
  - `tools/dialogtests.rex` now gives the Qt6 runner `ESTATE_PACKAGES`.

## State (2026-12-12, v0.57.0)

v0.57: **components, prepackaged elements from the plugins**
(`docs/PREPACKAGED.md`). These are Tom Dyer's brief: custom controls with
something behind them, each with its own builder, made through the plugin
infrastructure. Unlike a quick-app generator, every component declares
where its data goes, and the declaration is checked.
- **The contract.** A plugin's `<id>-component.txt` holds its descriptor:
  the class and file of its runtime, its events, the members it places
  (role, kind, place, text) and the member events it handles.
  - Placed from the palette, a component puts its members on the form and
    an object of the new kind `COMPONENT` in the tray.
  - The design keeps a copy of everything the program needs, so it is made
    without the plugin.
  - The generated program requires `OodComponent.cls` and the runtime, and
    makes the object in `initDialog`.
  - A handled member event calls the component, then forwards to the user's
    code for that event. The component's own events (LOGGEDON, SCREEN, ...)
    are the user's methods.
- **The rules.**
  - No secret in a setting: a `secret://` reference is accepted, a value is
    refused.
  - Every endpoint has a residency. The form has one too (`ANY`, `LOCAL`,
    `UK`, ...). An endpoint whose residency does not match the form's is
    refused when the program is made, and again when it runs.
  - Every connection is TLS unless it is to this computer. A plain
    connection elsewhere needs `plain=test`.
  - **Project > Data map** lists every endpoint: what flows over it, where
    it goes, and how it is protected.
- **Logon panel** (plugin `logon`):
  - It checks the user against a directory, a simple bind through the
    estate's Identity Directory LDAP client, or against a users file of
    salted HMAC-SHA-512 lines, made by `tools/oodusers.rex`, which reads the
    password from standard input.
  - The password is dropped from the field once checked and never kept. A
    refusal says only "Refused.", and the panel shuts after three.
  - `credentials` hands the user and password to one other component, once.
- **Mainframe screen** (plugin `mainframe`):
  - An IBM 3270 screen as an object data source, through the Terminal
    Machine's TN3270 wire (ChatGPT).
  - The host is either `tn3270s://` or recorded screens (`scripted:`).
  - It signs on with the logon panel's user, using its own steps (`wait:`,
    `field:N=%u`, `enter`).
  - Its screen map (`NAME@row,column,length`) is read into the object
    (`mf~field("BALANCE")`) and shown in members the builder places.
  - It has Enter, PF3 and a command line.
- **Example:** `examples/components`, the bank demonstration. Log on as TOM:
  the mainframe screen signs on as TOM and shows the account. It runs on
  ooDialog/WASM and the Linux Qt6 renderer.
- **Tests:**
  - `t31_components` has 44 checks, natively and under ooRexx/WASM. They
    run the TN3270 wire against the recorded screens.
  - `tests/ood/st16_components` (data map, builder, a run from log-on to
    the account screen) passes on both runners.
- **Defect reported, Terminal Machine:** `TN3270LiveSession.cls` does not
  parse: three CR bytes where `\r` was (REQ-00011095). The component drives
  the TN3270 wire and transports directly until it is mended.

## State (2026-12-12, v0.56.0)

v0.56: **parity batch 6, the last of `docs/PARITY.md`**: libraries,
graph editing and autosave. Every row of the page's features is now done in
the native studio, or left out by choice and marked so (drag and drop from
the palette and onto the graph).
- **Tools > Libraries from providers...** is the page's Libraries panel on
  the Object Editor's shelf (`LibraryProviders.cls`, in `site/`). It has
  three providers:
  - the files on this computer (`OOD_LOCAL_LIBRARIES`, else
    `~/ood-libraries`);
  - the Alchemy estate on this computer, when `ESTATE_PACKAGES` is set;
  - the Alchemy catalogue over the network. This one needs ADDRESS FETCH:
    it works on ooDialog/WASM, and natively it says why it cannot.

  Install puts a library, and what its ::requires reach, in `lib/` beside
  the design. Use also adds its ::requires to the design. As on the page,
  **Read the whole tree from GitHub** finds every library in a GitHub
  provider's repository with one request: for the Alchemy provider, the
  whole estate. **Add a GitHub repository** (owner/repo[@branch]) makes any
  repository a provider. The shelf's files are the Object Editor's
  (`object-editor/src` beside this folder in the branch, copied into `site/`
  by `tools/build.rex`). Natively, `REXX_PATH` must reach one of the two. If
  neither is there, Tools > Libraries says why it cannot open.
- **Code > Insert a block... / Change the block... / Wrap the block in
  do...end / Delete the block** are the page's graph editing, on
  `OodGraph`'s own operations. They act on the block chosen on the graph,
  else on the caret's line. When the caret is on an IF line, Wrap wraps its
  THEN. The caret moves to the first changed line, so the next operation
  acts on what just changed.
- **Autosave:** `<file>.recovery` is written 1.5 seconds after a change
  (a design with no file gets one in the temporary folder). At start, the
  status line says when it is newer than the design.
  File > Recover unsaved work opens it. Saving, or leaving with nothing
  unsaved, deletes it.
- **Object Editor v0.8.2:** `LibraryProviders.cls` loads `fetch.cls` only
  when a provider first goes to the network. Native ooRexx has no
  `fetch.cls`, and it can now use the local providers. Its t01 passes
  natively (73 of 73) and t02 under ooRexx/WASM (29 of 29).
- **Fixed:** ooDialog's `execute` calls `setData` after `initDialog`. With
  auto-detection on, this emptied the multi-line code field of the new
  block dialog and the languages field of the Strings dialog. Both dialogs
  now call `noAutoDetection`.
- **Tests:** `tests/ood/st13_graphedit`, `st14_recovery` and
  `st15_libraries` pass on both runners.

## State (2026-12-12, v0.55.0)

v0.55: **parity batches 4 and 5, the repository and languages**
(`docs/PARITY.md`, rows 29-32).
- **File > Repository...** works through whichever source-control plugin
  holds the design's folder (git, SSC, and Muse's svn and cvs). It shows
  the status, a line diff of the open file against the last commit, and
  the log, and it commits. The diff routine moved to
  `OodStudioBridge.cls` so that the studio and the dialog share it.
- **Project > Strings...** sets the design's languages and each key's text
  per language. It exports a file for a translator and imports it back.
- **Project > Show in the next language** shows the form in the next
  language. Run then runs the program in that language.
- **Help > Designer language** switches the designer itself. The menu is
  relabelled in place from the key each item was built with. The palette,
  tree, grid and step buttons follow.
- **Tests:**
  - `tests/ood/st11_repository` (a stand-in source-control plugin written
    by the test) passes on both runners.
  - `tests/ood/st12_languages` passes on both runners.
  - t18 has new diff and language checks.
- **Fixed in test:** rebuilding the menu on a language change left the
  page's menu bar in English. The items are now relabelled in place.

## State (2026-12-12, v0.54.0)

v0.54: **parity batch 3, plugins, findings and Ask** (`docs/PARITY.md`).
- **Tools > Plugins...** switches each plugin on or off and shows its
  summary and settings. A secret goes from a password field into the
  host's secret store and is never shown again.
- **Findings:** each plugin that diagnoses (Boston Crab) reads the open
  code when it is opened or kept. Its findings go in a pane beside the
  output. Code > Fix a finding applies the first fix, or the one chosen;
  double-clicking a finding also works. Code > Check the code reads it
  again.
- **Code > Ask...** lists every plugin that assists. Natively that
  includes the agent box. The proposal is shown beside the code, with its
  model, cost and notes. Apply is offered only when the plugin passed it.
  The plugin asked last is chosen again next time.
- **Tests:** `tests/ood/st10_plugins` passes on both runners. It switches
  Boston Crab on, fixes its P1 finding, and asks a stand-in assistant
  (written by the test, as the page's tests stand one in for a provider)
  and applies the answer. `tools/wiretree.rex` now also carries the
  laid-out plugins for the studio's plugin host.
- **Fixed:** a control character from an unescaped `\v` in a code
  generator of mine (caught by the compile before it shipped).

## State (2026-12-12, v0.53.0)

v0.53: **parity batch 2, the form and the run** (`docs/PARITY.md`). The
native studio now does what the page does here:
- **The form:**
  - a menu bar drawn under the title, from the menu items;
  - a tray under the form for timers and menu items (a chip chosen shows
    its properties);
  - DrDialog's code marks (a click opens the control's first event with
    code);
  - a red line under a text too long for its control.
- **The run:**
  - an output pane under the code: the program's say and its errors;
  - Run, Stop: a plain run carries the trace's probe points, each asking
    whether Stop was chosen, so even a loop ends (HALT), and the dialog
    ends too;
  - Code > Show the code only, the graph only, or both;
  - a step slider beside < Step, Step >.
- **Not ported, by choice:** dragging a kind from the palette onto the
  form. Clicking a kind and then the form, or double-clicking a kind, does
  the same, and a native list box is no drag source on all three runners.
- **Tests:**
  - `t18_studio` (24 checks): the chrome.
  - `tests/ood/st09_formrun` passes on both runners: tray, mark, views,
    output, Stop of a looping run, a trace on the slider.
  - `st03_trace` reads the program's say from the output pane now.
- **`tools/dialogtests.rex`:** every dialog test on both runners with what
  each needs laid out: the plugins, one folder for the Wire and database
  tests, and the agent box's paths. The other designer chat found four of
  my tests failing on its machine because of missing setup; with this tool
  they run anywhere the two runners do:

      rexx tools/dialogtests.rex . ESTATE_PACKAGES_DIR OODIALOG_WASM_DIR QT6_DIR both

  Its progress goes through oorexx_logging. A test whose header says
  "Native only" is not run on the page.

## State (2026-12-12, v0.52.0)

v0.52: **portability between Windows, Linux and the page**
(`docs/PORTABLE.md`). Architecture: Tom Dyer. Design, code and table:
Claude (Opus 5.5).
- **The map** (`plugins/portable/portable.txt`, 60 entries). It covers:
  - ooRexx's Windows extensions: `winsystm.cls`, with its DDE Program
    Manager, and `orexxole.cls`;
  - RexxUtil's Windows-only and Unix-only functions;
  - all 50 functions of ooRexx's Unix extensions (`rxunixsys`);
  - SysQueryProcess choices that exist on one platform only;
  - shells and paths.

  Each entry gives what each other platform has instead (D-Bus where that
  is the answer) and whether one class could cover all three platforms.
- **The plugin `portable`:**
  - a finding at an item's first use, and "again: see line N" after;
  - targets as a setting;
  - two certain fixes: SysWinVer becomes SysVersion, and SysGetpid()
    becomes SysQueryProcess("PID");
  - comments, strings, compound tails and messages are not counted.
- **Code, Portability...** in the studio shows the generated program's
  report, and **`tools/portcheck.rex`** gives it for any files.
- **Tests:**
  - `t30_portable` passes 36 of 36. It includes the map checked against the
    ooRexx it runs on: Windows-only routines are absent on Linux and
    Unix-only ones present (r13938).
  - `tests/ood/st08_portability` passes on the Linux Qt6 renderer.
  - portcheck finds 52 items in upstream's 48 Windows OLE/RexxUtil samples,
    and nothing in their comments or strings.
- **Not done:** the compatibility library itself, whose specification is
  the map's `portable` lines. On Linux and in the page it needs the Qt6
  renderer and ooDialog/WASM, which other chats own. The D-Bus routes are
  named, not run.

## State (2026-12-12, v0.51.0)

v0.51: **the database side in the native designer** (`docs/DATABASE.md`).
It all comes through a new optional plugin, `database`, which the studio
loads only when it is wanted.
- **Tools > Database Lab** opens ChatGPT's native Database Lab (v0.2, as
  its README asked) on a disposable root. `tests/ood/db01_lab` passes on
  both runners.
- **Bound designs run from the studio.** The object class must be beside
  the design. A missing database is made from `<folder>.sql` beside it.
  The program runs under its full name, so it finds both.
  `tests/ood/db02_bound` runs the People example on both runners.
- **Wire lists fed from a table.** In the Wire studio, a VirtualList has
  data rows: database, table, key, subject, from and date. At Run the list
  is the table, in key order, with identities like `per:2`.
  `examples/wire/people` and `tests/ood/wi04_dbwire` show it on both
  runners.
- **Tests:** `t29_database` (21 checks).

## State (2026-12-12, v0.50.0)

v0.50: **the Wire studio, phase 2** (`docs/WIRE.md`). A Wire application
is now designed in the manner of VisPro/REXX:
- **The studio:** File > Open a Wire application opens the Wire studio
  (`plugins/wire/OodWireStudio.cls`). The studio loads its class only then,
  so the designer still starts with no Wire.
- **What the Wire studio shows:**
  - the structure as a tree;
  - the chosen element's properties in the designer's property grid;
  - its events;
  - an event's behaviour in OodRichEdit, drafted from Wire's own
    scaffold.
- **Its buttons:**
  - Commit checks the behaviour with Wire's own draft checks (its entry
    point, no other directive) and that it compiles, then binds it.
  - Run shows the application on the ooDialog renderer, with what was
    committed.
  - Save writes the `.wire` file and a behaviour class file beside it.
    The bindings are `-- wire.bind` lines and each behaviour is a method.
- **The model:** `plugins/wire/OodWireDesign.cls`, tested with no dialog
  by `t28_wire_design` (20 checks).
- **Dialog tests:** `tests/ood/wi03_studio` (element, event, typed
  behaviour, Commit, a property set, Run, Save) and `st07_wire` (the
  studio's menu) pass on both runners.
- **Two defects in Wire's runtime, worked around, reported (REQ-00010885):**
  - `commitBehaviourDraft` always fails: its spec's metadata is
    `.collection~new`, an abstract class. A commit here runs Wire's draft
    checks, then binds with `bindBehaviour`; the design keeps the source.
  - Wire's controller needs a result from each behaviour, and its
    scaffold returns none. The run adds `return .nil` after the committed
    source.
- **Fixed on the way:**
  - OodRichEdit: Enter on a blank line in ooRexx raised an error (`word(0)`).
    A check was added to `t12`.
  - The studio started with no file failed: an attribute never set
    answers its own name, not `.nil`.

## State (2026-12-12, v0.49.0)

v0.49: **the agent box** (`docs/AGENTBOX.md`). The coding agent the person
already uses sits in a box in the native designer and helps when asked:
Claude Code, Codex or Gemini CLI, with the estate's Cornerman Code-Assist
first. Architecture: Tom Dyer. Design and code: Claude (Opus 5.5).
- **The plugin:** `plugins/agentbox`, with one adapter file per agent
  (`agents.txt`: a new agent is a file and four lines). Each agent runs as
  its own program in its read-only mode, in a scratch folder holding the
  task, the code and the program. Its stream is read line by line, and each
  line goes into the box through oorexx_logging. Stop ends its processes.
  There is a time limit and Claude Code's budget.
- **Its manners** (`AgentManners`): it starts only when asked, one ask at a
  time, and never changes the code. Apply takes a proposal only when it
  compiles, has no `::` line, passes Boston Crab and is for the code as it
  still is; Put back undoes Apply. It shows three lines of notes and says
  what failed once, with the remedy (sign in, the setting, the budget).
- **Cornerman first:** Code-Assist indexes the program and says where the
  open method is defined and what uses it. The agent is given that as
  evidence, by the estate's rule of asking the estate before writing.
- **In the studio:** the box sits under the class explorer: the agent, the
  task, Code / Comment / Question / Stop, its lines, Apply / Put back and
  Show. `OodStudioBridge~agentContext` and `agentMember` give the agent the
  page's context. The studio, the bridge and OodUi answer `module_version`.
- **Tests:** `t27_agentbox` passes 83 of 83: stand-ins for the three agents
  in their real stream formats, the real `claude`, `codex` and `gemini`
  signed out, and the real Code-Assist. `t18_studio` passes 20 of 20.
  `tests/ood/st06_agentbox` passes on the Linux Qt6 renderer v0.23.0, as do
  the other 15 `tests/ood` programs. run_all passes 27 of 27. All of this
  ran on ooRexx 5.3.0 r13938.
- **Not done:** no signed-in agent answered here (no account on this
  machine). Stop ends processes on Linux only. The page's browser tests
  were not run here. An MCP server of the designer's own, for an agent in a
  terminal, is the next part. `docs/AGENTBOX.md` gives the reasons.
- `tools/plugins.rex` copies a plugin's `.txt` data files too
  (`agents.txt`). assist, git, ssc and wire lay out as before.

## State (2026-12-12, v0.48.0)

v0.48: v0.47 as published by Autobuild had the first cut of the MailReader,
which rewrote ChatGPT's MailReader behaviour. A published version cannot be
replaced, so the correction is v0.48: a message chosen goes to Wire's own
`WireMailReaderBehaviour` (with `WireSelectionProjection`,
`WireEventSubjectProjection` and `WireElementTarget`), unchanged, and
`tools/plugins.rex` lays out all of Wire's ooRexx runtime for the wire
plugin. Nothing else changed.

## State (2026-12-12, v0.47.0)

v0.47: **Alchemy Wire on ooDialog, phase 1** (`docs/WIRE.md`).
Wire Direct Linux had stalled: its GTK4 renderer was never built or run
natively. Its renderer is now ported to ooDialog.
- **`src/OodWireDefinition.cls`:** the `.wire` and XML formats, loaded as
  the C loader loads them.
- **`src/OodWireRenderer.cls`:** the ABI-4 renderer contract on plain
  ooDialog. It drives Windows ooDialog, the page and the Qt6 renderer.
- **The plugin `wire`:** `plugins/wire` brings in Wire's own ooRexx runtime
  from the estate unchanged (model, controller, event port, Builder session,
  binding compiler). It composes a Wire application the way the C demo
  host did.
- **The examples:** ChatGPT's MailReader runs unchanged, with Wire's own
  `WireMailReaderBehaviour` for a message chosen. A Greeter adds a
  TextInput and a Button.
- **Tests:** `t26_wire` (20 checks) runs native and WASM.
  `tests/ood/wi01_mailreader` and `wi02_greeter` pass on both runners: a
  selection by stable identity, the next window of 200,000 messages, and a
  button and text input.
- **Fixed:** `tools/plugins.rex` now follows the `::requires` of a
  plugin's own files, and lays out all of Wire's runtime for the wire
  plugin.
- **Next phases:** a Wire design mode in the studio (behaviour drafts in
  OodRichEdit), structure editing, then the web path.

## State (2026-12-12, v0.46.0)

v0.46: **Muse's Markdown, svn and cvs** (`docs/MARKDOWN.md`,
`docs/SCM_PLUGINS.md`).
- **Markdown in the editor:** `src/OodEditMarkdown.cls`, registered in
  `OodLanguages` for `.md`. Muse's 148 checks run as `t23_markdown`.
  `tests/ood/re06_markdown` passes in a live editor on both runners.
- **svn and cvs source-control plugins:** `plugins/svn`, `plugins/cvs`,
  laid out and indexed. Muse's 76 checks against stand-ins run as
  `t24_scm_plugins`.
- **The real tools:** the new `t25_scm_real` drives both plugins against
  svn 1.14.3 and cvs 1.12.13 in scratch repositories. 24 of 24 checks pass,
  and each tool's half is skipped where it is not installed.
- **The git plugin:** listing a folder that held a `.cls` failed. Muse
  found it. It is fixed, with a check in `t08_git`.

## State (2026-12-12, v0.45.0)

v0.45 is the first batch toward **every feature of the page in the native
designer**. The full list of page features and their state in the studio
is in `docs/PARITY.md`.
- File, Open an example...
- Code, Insert an action... (opens on the open event's control and inserts
  a line).
- Code, Event on its own thread.
- Code, All code... and Program... (read-only, with Rexx colours).
- Project, Variables..., Shared scope... and Libraries (::requires)...
- New file: `src/OodStudioDialogs.cls`.

**Tests:** `tests/ood/st05_project` passes on ooDialog/WASM v0.36.0 and Qt6
v0.17.0.

## State (2026-12-12, v0.44.0)

v0.44: Muse's JSON and XML files are under the designer's licence, the
Common Public License v1.0, copyright Tom Dyer (Tom Dyer's decision). The
three files carry the notice; NOTICE and `docs/JSONXML.md` say so. Nothing
else changed.

## State (2026-12-12, v0.43.0)

v0.43, **JSON and XML in the editor**: Muse's work (`docs/JSONXML.md`).
- Muse's `OodEditJson.cls` and `OodEditXml.cls` are in `src/` as delivered.
  Their 103 checks run as `tests/t21_json_xml`.
- `tests/ood/re04_json` and `re05_xml` type into a live OodRichEdit on
  ooDialog/WASM v0.36.0 and Qt6 v0.17.0.
- The editor now keeps the indent when the page sends a line end together
  with the keys typed after it.
- New `OodLanguages.cls` chooses a language by file type, with its test
  `t22_languages`.

## State (2026-12-12, v0.42.0)

v0.42, **a class explorer in the studio** (`docs/STUDIO.md`), and
`docs/INTEGRATION.md`: how Muse's XML and JSON editors, documents, phase 4
and the page's other parts come into the native designer.

The explorer sits under the property grid, with its model in the new
`OodClassExplorer.cls`. It lists the form's classes, ooDialog.cls's and
ooRexx's. Each class shows its own methods with their signatures, and a
form method opens its code. Two new tree pictures: library and class.

**Tests:** `t20_classes` (16 checks). `tests/ood/st04_classes` passes on
ooDialog/WASM v0.36.0 and Qt6 v0.17.0.

## State (2026-12-11, v0.41.0)

v0.41, **pictures in the studio's tree** (`docs/STUDIO.md`, phase 2). They
are 16 x 16 icons drawn by a new ooRexx tool, `tools/icons.rex`, into
`src/icons/`, and loaded through ooDialog's own `ImageList`:
- a window for the form, a button for a control;
- a bolt for an event (amber with code, grey with none);
- lines for the methods, a diamond for a method, a plus for "New method...".

They show on ooDialog/WASM v0.36.0 and Qt6 v0.17.0.

## State (2026-12-11, v0.40.0)

v0.40, **the studio's tree, made plainer** (`docs/STUDIO.md`, phase 2):
- events are named in words (Click, not CLICKED);
- an event or method with code is bold with its number of lines,
  "Click (3 lines)", and follows the typing (no more `*` marks);
- a form or control without code is closed; choosing it opens it.

`st02_code` and `st03_trace` choose items by their new names; all ten dialog
tests pass on ooDialog/WASM v0.36.0 and Qt6 v0.17.0.

## State (2026-12-11, v0.39.0)

v0.39, **the native designer, phase 3: run and trace** (`docs/STUDIO.md`).
- Beside the editor, the open method's flow chart (OodFlowChart, built by
  the new `OodCodeFlow.cls` from OodGraph's parse).
- A Run menu:
  - Run and Trace run the generated program in the studio's own
    interpreter, on a thread of its own;
  - breakpoints, set on the chart or on the caret's line, stop a traced
    program in a dialog of their own (Continue, Run to the end);
  - after a trace, the steps are walked with each block lit and its
    variables in the grid.
- The trace probe now sends its steps to `.local["OOD.TRACE"]` when it is
  set, else to the page as before.

**Tests:** `t19_codeflow` (22 checks). `tests/ood/st03_trace` passes on
ooDialog/WASM v0.36.0 and Qt6 v0.17.0 with one set of steps.

## State (2026-12-11, v0.38.0)

v0.38, **the native designer, phase 2: code** (`docs/STUDIO.md`). The
studio has a tree of the form, its controls, their events and the form's
methods, and the code editor (OodRichEdit with ooRexx colours, completion
and tooltips). Its completion knows the design's own methods.
- Choosing an event (or double-clicking a control) opens its code.
- "(new method)" adds a method.
- Code goes back to the design through `setEventCode` and `setMethod`.

`tests/ood/st02_code` passes on ooDialog/WASM v0.36.0 and Qt6 v0.17.0 with
one set of steps.

## State (2026-12-11, v0.37.0)

v0.37, **the native designer, phase 1** (`docs/STUDIO.md`):
```
rexx oodstudio.rex [designer program]
```
A main window in ooDialog editing the same design as the page through the
same model. It has:
- a menu bar (File, Edit, Layout, Help);
- the palette;
- the form (OodFormCanvas), whose changes go through the model's
  `setGeometry`;
- the properties (OodPropertyGrid), whose changes go through `setProp`, with
  the model's refusals shown;
- splitters and a status line.

Save writes the same program the page writes.

**Tests:** `t18_studio` (17 checks) tests the bridge. The `st01_studio`
dialog test (palette, place, edit, move, save, exit, read back) passes on
ooDialog/WASM v0.36.0 and Qt6 v0.17.0 with one set of steps.

**Changed:** a dialog's Escape. The object-level `cancel` that OodRichEditDlg
and OodSurfaceDlg gave the dialog (v0.34–v0.36) ran the class's `cancel`
with `run()`, and that hung in ooRexx/WASM. A dialog now says so itself:

```
if self~richEditTookEscape then return 0
forward class (super)
```

`surfaceTookEscape` does the same for the kit's controls.

## State (2026-12-11, v0.36.0)

v0.36, **the native designer's kit**: the first pieces of the designer
written in ooDialog itself (`docs/NATIVE_PLAN.md`, `docs/COMPONENTS.md`).
- **OodSplitter**: panes a user resizes by dragging bars. A tree of splits,
  keep rules (FIRST, SECOND, RATIO), limits, and controls anchored in panes.
  It follows the dialog's resizes.
- **OodPropertyGrid**: name and value rows by category, edited in place by
  pluggable editors (text, number, choice, yes/no, colour). The listener can
  refuse a change, with a reason.
- **OodFormCanvas**: the form being designed. Select, move on a grid, resize
  by handles, select with a band, resize the form, keys, align. Every change
  is offered to the listener first, and items are drawn by pluggable
  painters.
- **OodSurface / OodSurfaceDlg**: what they share (drawing, the mouse, the
  keys, Escape), which any owner-drawn control can use.
- **Tests:** `t17_components` has 65 checks. The `ns01_shell` dialog test
  (the three together) passes on ooDialog/WASM v0.36.0 and on Qt6 v0.17.0
  with one set of steps.

## State (2026-12-11, v0.35.0)

v0.35, **OodFlowChart v0.1.0 taken in as a common control**, beside OodRichEdit
(Tom Dyer's decision). It was written by the ooDialog/WASM chat (PR #8 of
animatedads/oorexx, 2db0d89); `docs/FLOWCHART.md` is its README.
- The six classes are in `src/` (`OodFlowChart`, `OodFlowView`,
  `OodFlowLayout`, `OodFlowMermaid`, `OodFlowModel`, `OodFlowSources`), with
  the demos `flowdemo.rex` and `slamwatch.rex`.
- **It runs on Qt6.** Its PR said it had not been run there. Under the Qt6
  renderer v0.17.0 (offscreen) it draws and behaves as in the page: the
  three dialog tests `tests/ood/fc01_chart`, `fc02_flowdemo` and
  `fc03_slamwatch` pass on ooDialog/WASM v0.36.0 and on Qt6 with one set of
  steps. The PR's own page tests could not run under Qt because their steps
  check pixels with JavaScript and use selectors only the page knows.
- `tests/t16_flowchart.rex` (its model test, 18 checks) is in `run_all`.
- The rich editor's dialog host also gained `connectDropFiles` support
  (files from the desktop), for the ooDialog feature proposed to RexxLA.

## State (2026-12-11, v0.34.0)

v0.34, **OodRichEdit v0.3.0: scrolling, search and replace, drop targets**
(sections of the same names in `docs/RICHEDIT.md`):
- **Scrolling**: scroll bars kept in step, their events, the wheel (Shift:
  sideways), Ctrl+Up/Down, dragging past an edge, the caret only with the
  focus, matching brackets.
- **Search and replace**, on unless `searchEnabled` is turned off: a find
  bar drawn on the editor (Ctrl+F, Ctrl+H, F3, Alt+A, regex/case/word
  toggles). Done by a pluggable `OodSearchHandler`; the default,
  `OodRexxSearch`, uses ooRexx's own `rxregexp.cls`.
- **Drop targets**, pluggable `OodDropHandler`s: text, objects, file names,
  and for ooRexx a dropped `.cls`/`.rex` becomes a `::requires`. The
  selection can be dragged within an editor and between editors; other
  controls can drop through the host's `richEditDropAt`.
- **Fixed on the way**: Escape in an editor closed the whole dialog (it is
  also IDCANCEL); keys typed straight after Ctrl+H were lost.
- **Tests**: t14_search (37 checks), t15_scroll_drop (35), and
  tests/ood/re03_scroll_find_drop (scroll to the end, replace `old` with
  `new` from the bar, drag a line into the other editor), which passes on
  ooDialog/WASM v0.36.0 and on the Linux Qt6 renderer v0.17.0 with the same
  steps; re01 and re02 still pass on both.

## State (2026-12-11, v0.33.0)

v0.33, **OodRichEdit v0.2.0: pluggable completion and tooltips** (the
"Completion and hover" section of `docs/RICHEDIT.md`):
- **Completion providers** gain a kind, a detail and a doc, and say when typing
  opens the list (`triggers`, `minPrefix`).
- **Tooltip providers** are a new plug point (`OodHoverProvider`,
  `OodHoverBroker`). `OodFindingHover` is on by default.
- **ooRexx support**, `OodEditRexx.cls` (`call oodUseRexx editor`):
  - `This = .stri` lists `.String` and `.StringTable`.
  - `.String~n` lists `new`, `nl` and `null`: the class object's own methods,
    read from ooRexx itself.
  - `x~` lists x's methods, with x's type taken from its assignment.
  - `self~` lists the methods of the class the caret is in.
  - Classes and methods written in the text come with signatures from their
    `use arg` lines; the host can add its own classes.
  - Tooltips describe classes, method signatures and variable types.
- **The editor**:
  - The completion list and the tooltip are drawn on its own surface.
  - Typing narrows the list. Up, Down, Page Up and Page Down move in it;
    Enter, Tab or a click take an item; Esc closes it.
  - `(` shows the method's signature until `)`.
  - F1 shows the tooltip for the caret's place, and the pointer shows the one
    for what it rests on.
- **What the page did, and what changed for it:**
  - Fast typing arrives as one change of several characters: the trigger
    rule now reads a whole change.
  - The browser moves the focus out of the proxy on Tab: Tab is now a key
    command, and a tab that also arrives through the proxy is let go.
- **Tests:**
  - t13_assist: 55 checks, no dialog.
  - tests/ood/re02_assist: types `This = .stri` Enter `~n` Tab, then F1, and
    gets `This = .String~new` and the tooltip "variable This: an instance of
    String".
  - re01_editor still passes.
  - Both pass unchanged on ooDialog/WASM v0.36.0 and on the Linux Qt6 renderer
    v0.17.0.
Results: run_all 13/13 (ooRexx/WASM 0.2.5), t12 and t13 native too,
licence check PASS. Windows not run.


## State (2026-12-11, v0.32.0)

v0.32, **OodRichEdit** v0.1.0: a rich editor written with upstream ooDialog
calls only, the first piece of the designer's move to ooDialog (Tom Dyer's
decision, 11 Dec 2026). Design: `docs/RICHEDIT.md`.
- Layers, each knowing only those below it; all but the last run with no
  dialog:
  - `OodEditModel.cls`: lines, positions, changes, undo and redo, and the
    provenance of every span (USER, PASTE, ASSIST:<provider>, PROGRAM).
  - `OodEditLang.cls`: a pluggable language (`tokens`, `indentAfter`,
    `keywords`...), `OodPlainLanguage`, `OodRexxLanguage`, and style tables.
  - `OodEditGuard.cls`: the field's declared context (purpose, audience,
    actor and permissions); guards at three stages (TYPE, PROPOSE, COMMIT);
    term, commitment, instruction and card-number guards; a verdict. "send Mr
    duchebag a refund" is BLOCKed at COMMIT for the slur and for the refund
    the worker has no permission to give.
  - `OodEditAssist.cls`: providers (words, keywords, a callback where an LLM
    goes). Every proposal is vetted by the guards before it is shown; an
    accepted one carries its provider as origin; a WARN on such text becomes
    a BLOCK at COMMIT.
  - `OodRichEdit.cls`: overridable key map and commands, the view (gutter,
    highlighting, selection, marks, caret, ghost text).
  - `OodRichEditDlg.cls`: the dialog binding (requires ooDialog.cls). The
    surface is an owner-drawn push button with connectDraw (upstream's own way
    to paint a control that survives being covered); typing comes through a
    small edit control, the input proxy, so every keyboard layout, IME and the
    platform's clipboard work.
- The input proxy's protocol was the hard part, and the page found both
  faults:
  - A reset after each change lost typing that was still queued.
  - Reading the proxy before a command took in typing done after that key.
  - Now a handler never reads ahead. The proxy is moved, not written, after a
    command, and is written only when a selection appears or goes, or the
    caret leaves typing it still holds.
- Tests:
  - t12_richedit: 87 checks, with no dialog.
  - tests/ood/re01_editor.rex: two editors in one dialog, typed into by the
    platform's own keyboard. Its .steps and .expect pass unchanged on
    ooDialog/WASM v0.36.0 (`oodtest.py --tree src`) and on the Linux Qt6
    renderer v0.17.0 (`oodqt_test.rex`, built here, offscreen).
  - Windows not run.
- Also in v0.32: Libraries' Use replaces a bare-name ::requires of the same
  file (`useRequire`, found with Muse's Crate Crasher), and the external
  cratecrasher scenario.
Results: run_all 12/12 (ooRexx/WASM 0.2.5), t12 87/87 native too, dztest
27/27 on ooDialog/WASM v0.36.0, licence check PASS.


## State (2026-12-10, v0.31.0)

v0.31, no flicker in a game's drawing area:
- v0.30's Platformer flickered in the page: read just before the browser
  paints, 70-87 of 300 frames lacked the player. `<area>_redraw` cleared the
  area to white and then DRAW drew on it; each GDI call is its own message
  from the worker, drawn at once, so the screen could show the white alone.
  Windows can show the same gap, more briefly.
- New drawing-area property **erase** ("clear before DRAW", on by default,
  and on for a design from before v0.31): off, `_redraw` neither makes the
  white brush nor clears, and DRAW must paint every pixel itself.
- `OodGameRenderer~draw(dc, area, commands, background)` (OodGame.cls
  v0.1.1): with a background colour it draws the commands, then fills only
  the parts of the area none covers (`gaps`: the area cut into bands at every
  rectangle's top and bottom), so each pixel is painted once a frame. The
  commands go first, so a moving player is drawn at its new place before its
  old place is filled. The fill uses the area's own rectangle class
  (`area~clientRect~class`), as OodGame.cls does not require ooDialog.cls.
- The Platformer has erase off and a white background: 0 of 300 painted
  frames lack the player, and the platformer scenario now checks that.
  The ooDialog/WASM lane has the report (REQ-00009903); batching a DC's calls
  there would help any program that clears first, but this one no longer
  depends on it.
- t11 32/32 (gaps: 20 random scenes, every pixel painted exactly once); t01
  135/135 (erase on, off, refused, round trip).
Results: run_all 11/11, dztest 26/26 on ooDialog/WASM v0.35.0 (a35ccc2),
licence check PASS. Not run: Windows, Qt6.


## State (2026-12-10, v0.30.0)

v0.30, the Platformer example on ChatGPT's game core (oorexx_game_core
v0.1-dev3, lane oorexx-game-development; asked for in REQ-00009847):
- **src/OodGame.cls** (v0.1.0), the designer's game pieces, shipped with the
  page and ::required by a game program:
  - `OodGameRenderer~draw(dc, area, commands)` paints the core's draw
    commands (`[appearance, x, y, width, height]`, pixels, top-left origin)
    as filled rectangles: ground green, brick dark red, reward yellow, spent
    grey, player blue, any other appearance magenta. One brush per colour,
    kept; the DC's own brush is put back.
  - `OodGameKeys~new(input, .Keyboard)` polls ooDialog's
    `.Keyboard~getAsyncKeyState` each tick and presses or releases the core's
    LEFT (left arrow, A), RIGHT (right arrow, D) and JUMP (up arrow, space,
    W) on a change, so a held key stays held with no key-repeat wait. The
    program passes `.Keyboard`: OodGame.cls does not require ooDialog.cls, so
    it cannot name that class itself (the first browser run failed on it).
  - `oodGameLoad(.context~package, folder)` finds the core's Input.cls under
    the program's `lib/` (wherever Libraries installed it: lib/alchemy/ from
    the estate, lib/local/ from files handed in), loads it into the program's
    package, and answers its path, or "" when it is not there.
- **Platformer** example: a drawing area, a 0.05 s timer that polls the keys,
  advances the core 3 ticks of 1/60 s and redraws, and a coin label. The
  level is three screens wide: ground, a row of bricks 56 px up to climb (a
  jump rises 68 px), and the coin above them, out of reach from the ground.
  With no core installed, INIT says to install it with Libraries… and the
  timer does nothing.
- t11_game (new, 25 checks): the renderer and the keys against stand-ins;
  with the core, the core itself, and the Platformer's own INIT, TICK and
  DRAW code run headless in a package named as the program would be, with
  the core in that folder's lib/local/: a scripted run climbs the bricks and
  takes the coin. Without the core (Autobuild has no oorexx_game_core yet)
  13 checks run and the rest say SKIP. run_all finds the core in
  `ESTATE_PACKAGES` (the newest oorexx_game_core_v*).
- New scenario platformer: run with no core (the message box), hand the
  core's three files to Libraries, install Input.cls (its ::requires bring
  the other two), run again: the level is drawn and holding the right arrow
  moves the player. The pixel reads retry: a redraw reaches the canvas as
  several messages from the worker, so a read can land between the white
  and the player. The same gap may show as flicker on a slow machine.
- tools/licence.rex: a relative ROOT (".") cut the names it reported short
  and did not match the files it leaves out; ROOT is now made a full path.
Results: run_all 11/11 (t11 25/25 with the core), dztest 26/26, licence
check PASS. Also qualified, after submission, on ooDialog/WASM v0.35.0
(a35ccc2): dztest 26/26. Flicker measured (scenario platformer logs it): read
at requestAnimationFrame, 87 of 300 painted frames on v0.31.0 and 70 of 300
on v0.35.0 lack the player, because each GDI call is its own message from the
worker and the page draws it at once. Reported to the ooDialog/WASM lane
(REQ-00009903) with a proposal to apply a DC's calls together; the designer
does not work around it. Not run: the Qt6 renderer and Windows (upstream ooDialog's
`.Keyboard~getAsyncKeyState` is the same call; untested there).


v0.29, the pieces a game made with the designer needs (ChatGPT's lane
oorexx-game-development, Tom Dyer's direction):
- **Drawing area** (kind DRAWAREA): a white rectangle (createWhiteRect, reached
  with newStatic) whose DRAW event gets a device context and the control:
  `use arg dc, area`. The generated `<name>_redraw` clears it with one white
  brush (fillRect over its clientRect: ooDialog/WASM's clearRect does
  nothing), runs DRAW, and frees the DC; it runs once when the dialog is up,
  and wherever the program calls it, e.g. a timer's TICK. DRAW is not
  connected to a Windows message, so it never runs on a background thread
  (the code pane does not offer one). Its actions: redraw, a pen, a filled
  rectangle, a line, text. ooDialog's rectangle fills with the brush only with
  a sixth argument, "FILL".
- **KEYDOWN** on the form: `connectKeyPress("on_form_keydown", "ALL")` in
  initDialog, before INIT; `use arg key, shift, control, alt, info`.
- **Mover** example: a red box the arrow keys move, redrawn by a 0.05 s timer.
  New scenario mover: the box is drawn, four right arrows move its left edge
  (27 to 47 pixels), two left arrows move it back part of the way.
- **Stop** stayed under a modal dialog's backdrop and could not be pressed (the
  fault Josep Maria Blasco found in ooDialog/WASM's own page in November). The
  button now sits above it, and the end of a run calls the runtime's cleanup()
  and removes what an older runtime leaves, tool tips included. Scenario
  mover presses Stop over the backdrop.
Results: t01 130/130, run_all 10/10, dztest 25/25, licence check PASS. Not
run: the Qt6 renderer (its source names every call used; no build here now)
and Windows.


v0.28: the Object Editor is under the CPL 1.0 too (Tom Dyer, 2026-12-07;
its v0.8.0), so NOTICE says the Object Editor files this package carries
are. `tools/licence.rex` takes its file list from `licence.lst` beside a
package when there is one (the Object Editor has one); without it, the
designer's own list, as before. Its header comment had a "/*" in an example
pattern, which ooRexx reads as a nested comment: the tool did not parse
until that was reworded. dztest 24/24, run_all 10/10, licence check PASS.


v0.27: qualified on ooDialog/WASM v0.31.0 (a54e45c). That release moved its
KDE Breeze icons (LGPL 3+) out of oodWeb.cls (CPL) into oodKdeIcons.txt,
and a host now loads five files from one folder: ooDialog.cls, oodWeb.cls,
ooShapes.cls, oodPrint.cls, oodKdeIcons.txt. The build copies the five (and
stops, naming the file, if one is missing: v0.31.0 or later is needed), with
COPYING-ICONS and SOURCE.txt beside them; the page loads the five. Without
oodKdeIcons.txt nothing fails: a message box shows an emoji instead of its
icon, so no test noticed. New scenario msgicon: the C button calls
infoDialog, and the message box must show the KDE information icon; it
fails with the file removed. ooDialog/WASM is under the CPL 1.0 since its
v0.29.0 (NOTICE updated). Results: dztest 24/24, run_all 10/10, licence
check PASS; Object Editor v0.7.0 (the same five files) t01 73/73, t02 29/29,
oxtest 13/13.


v0.26: Autobuild's ooRexx is now 5.3.0 beta r13762 (Tom Dyer, 2026-12-03;
its systemd override sources the workstation's rexxenv.sh, so Autobuild and
the workstation tests share one runtime configuration). That ooRexx has
parser.cls, so t02 runs there again instead of being skipped. run_all now
logs which Rexx Parser it found ("1.0 20261126" on trunk; "0.7 20261122" in
ooRexx/WASM 0.2.5), and so which tree API OodGraph reads. Note: ooRexx also
finds parser.cls through PATH, not only REXX_PATH.


v0.25 (Tom Dyer's decisions of 2026-12-03):
- Licence: the Common Public License v1.0, as ooRexx; copyright Tom Dyer.
  `CPLv1.0.txt` (ooRexx's, byte for byte), `NOTICE`, and ooRexx's notice at
  the top of each of the designer's 53 own files (`tools/licence.rex`).
  ChatGPT's Database Lab files are left to that lane. ooDialog/WASM's
  `oodWeb.cls` carries KDE Breeze icons (LGPL 3 or later): the build now
  copies their `COPYING-ICONS` and `SOURCE.txt` beside it.
- The Rexx Parser is ooRexx's own `parser.cls`; `vendor/rexx-parser` and
  `site/rexx-parser` are gone. Two of its APIs are in use: ooRexx/WASM 0.2.5
  has the parser from before its 1.0; ooRexx trunk has had 1.0 since
  2026-11-26 ("the cut of the tree API"). In 1.0 SELECT's `whenThenInstructions`
  is `whenSections` and `otherwiseSequence` is `otherwiseInstructions`, and
  FINALLY moved from `catchSections` to `finallySection`. OodGraph asks
  each node which names it answers to (three routines), so it reads both.
  A parse error is now USER REXX.PARSER.ERROR, raised by THROW: SIGNAL ON
  SYNTAX does not see it. OodGraph traps it (`condition("A")` is the error
  object: code, line, message), and the Object Editor's OxDocs (v0.6.0) does too.
- ooRexx/WASM 0.2.4 is no longer supported (no `parser.cls`).
- Autobuild runs ooRexx 5.3.0 r13196 (August 2026), which has neither THROW
  nor `parser.cls`: there t02 is skipped, and says so, until its ooRexx is
  trunk 17d0d8c3 or later (Tom Dyer).
- Results: t02 50/50 on ooRexx/WASM 0.2.5 and on native trunk 17d0d8c3
  (parser 1.0); run_all on trunk 5f066c9 and on the 5.1.0-point build skips
  t02 and says why. On ooRexx/WASM 0.2.5: run_all 10/10, dztest 23/23,
  Object Editor t01 73/73, t02 29/29, oxtest 13/13. The 5.1.0-point build
  fails t09 (no .JsonString); so did v0.24.


v0.24: the Boston Crab plugin (0.9.0) takes RexxPitfallChecker from Boston
Crab v0.26, which adds P5: a value put in RESULT, then a CALL (or a message
sent as an instruction), then RESULT read. The plugin's `message` used to
send every rule it did not name to P4's text, so P5 would have been shown
as P4, with a line number in place of the loop variable. P4 and P5 now have
their own texts (English and German), and a rule a later checker adds is
shown under its own name. t06 has four new checks. Qualified on
ooDialog/WASM v0.28.2 (8064406) and ooRexx/WASM 0.2.5: dztest 23/23,
run_all 10/10, Object Editor oxtest 13/13. ooDialog/WASM's new
`oodPrint.cls` is not copied: only a program that prints requires it, and
the designer generates none.


v0.23: qualified on ooRexx/WASM 0.2.5 (trunk r13591), now the build's default
runtime (`tools/make.sh`, `tools/test.sh`); only the seven runtime files
change (ooRexx.js, ooRexx-worker.js, rexx.js, rexx.wasm, rexx.data,
js-realm.js, polygon-clipping.umd.min.js; 0.2.5's optional debugger is not
copied). On it: dztest 23/23, its catch scenario taking the path where Run goes
ahead (C still clears, the FINALLY body runs); run_all 10/10; selftest PASS
with catchcheck 9/9 in the runtime (its NOTE, a LOOP left after its CATCH,
"1 c2", is the same on native trunk). The Object Editor on 0.2.5: t01 73/73,
t02 29/29, oxtest 13/13. On 0.2.4 the designer still refuses CATCH code and
says why (v0.22 results). The designer keeps its own Rexx Parser
(20261115, `vendor/`, `site/rexx-parser/`) rather than 0.2.5's `parser.cls`.
Changing would end support for 0.2.4 and for native ooRexx builds without
`parser.cls`, which include the trunk build here. It would also change how
a parse error arrives: as USER REXX.PARSER.ERROR raised by THROW, where the
graph now traps SYNTAX.


v0.22: **Libraries…** lists a library's files as checkboxes, not a radio
group, so several class files are imported at once: the main file is
ticked at first; Install installs each ticked file with what it requires and
shows what each offers under its name; "Use it here" adds a ::requires for
each (the panel is the Object Editor's, v0.5.0). Test: `dztest.py libmulti`.
`tools/make.sh` took two inputs from stale default paths: ooDialog/WASM from
an old copy on this branch (the newkinds and resize scenarios failed) and the
Rexx Parser 20261105, which knows neither CATCH nor FINALLY (graph, trace,
assist and catch failed). Its defaults are now the ooDialog/WASM v0.27
checkout and the parser 20261115 the package vendors.

v0.22: the browser test's catch scenario assumed the page's ooRexx refuses
CATCH. On ooRexx/WASM 0.2.5 (trunk r13564), which knows CATCH and FINALLY,
Run goes ahead, and the scenario failed (21 of 22, reported by the
ooRexx/WASM maintainer). It now takes either answer: a refusal that says
why, or a run in which pressing C runs the FINALLY body. The second path
waits for 0.2.5 to be published here. The text no longer gives 0.2.4 a
revision: its README says SVN trunk r13268 and `.RexxInfo~revision`
answers 13268 in both its npm package and the web zip used here (files
dated 2026-10-14); the maintainer gives r13344.

v0.21: the "Try it" text said to double-click a control for its event code;
the designer has no such action. Corrected.

v0.20: `tools/selftest.rex`; `tests/run_all.rex` sets REXX_PATH and the
directory from Rexx (no `cd ... && VAR=... rexx`), so it runs under Windows
cmd too, and skips t07-t09 there with the reason; run_all, t04 and t06-t09
take folders whose paths hold blanks.

v0.19: `tests/catchcheck.rex` corrected (above); qualified on ooDialog/WASM
v0.27.0 (fafd2c2) and on the Qt6 renderer v0.15.0 (5cc1c57, its pinned
oodialog-wasm e2e7899): 6 of 6 offscreen and on Xvfb.

v0.18: CATCH and FINALLY asked of the ooRexx, not read from its revision;
the month calendar's default 150x110 DU; `tests/qt` run on the Qt6 renderer
(6 of 6 offscreen and on Xvfb); `tools/mkpkg.rex` in the package.


On ooDialog/WASM v0.23.0 (191da5a). A package is made with
`rexx tools/mkpkg.rex PREVIOUS_PACKAGE_DIR NEW_VERSION` (from v0.18): it
copies the last package, refreshes what changed, adds new files of src,
plugins, tests, tools and data (v0.16's package lacked `tools/pkgcheck.rex`
when this was done by hand), sets integration.json's version and publish
path, and runs pkgcheck. `tools/pkgcheck.rex PACKAGE_DIR` is run
before a submission: the folder, integration.json's version and publish
path, `module_version` and this title must agree (v0.15 passed its tests at
Autobuild but was not published: its publish path still named v0.14).


- `tests/t01_model.rex`: 119 of 119 checks pass under ooRexx/WASM in Node. They
  cover generation, a byte-identical round trip through the `::RESOURCE`,
  background and timer threads, renames that rewrite `self~old` (and move a
  tab's pages), fifteen refusals, the tab page handler, list-view columns and
  rows, the menu bar, tree depth and expansion, track bar and date picker,
  actions, `module_version`, and (v0.13) CATCH and FINALLY found, the
  program's guard, and the refusals; (v0.16) the up-down: buddy taken on
  drop, its opts, `setBuddy`, range and position, the buddy's first data,
  DELTAPOS; the month calendar's SELECT; the track bar's DRAG; one ToolTip
  and its tools (quotes doubled); a round trip; a missing buddy, the
  up-down as its own buddy and a two-line tip refused; a renamed buddy
  followed, a removed one a problem; a tip as a language key, and none for
  a control with no tip; (v0.17) a resizable form: ResizingAdmin and
  THICKFRAME only when resizable, the default pins, all four anchors
  stretching, RIGHT BOTTOM moving with its size kept, CENTER, no line for a
  control left at LEFT TOP, a round trip, a bad anchor and a resizable
  other than 0/1 refused, a page's control pinned to its tab and the tab
  first, an older design read as LEFT TOP.
- `tests/t02_graph.rex`: 50 of 50 checks pass. They cover block kinds,
  nesting and labels; insert, delete, move (within and between slots),
  replace and wrap; the refusals (into a THEN's single instruction, a block
  into itself, a WHEN or OTHERWISE out of its SELECT, a SELECT's last WHEN);
  `nop` left behind; the probes; the traced Calculator (every method on
  the line it has untraced); the same code run traced and untraced gives
  the same SIGL and RESULT; (v0.13) CATCH and FINALLY clauses and their
  bodies, insert before a DO's first CATCH and into a FINALLY, delete and
  move, probes, a LEAVE out of FINALLY refused by the parser, and inserted
  blocks keeping their shape; a bad parse.
- `tests/t03_nls.rex`: 55 of 55 checks pass. They cover the keys; German set,
  caseless, and the base column setting the property; event strings and
  their refusals; the program (`self~nls`, the tables, the entry field left
  as data, the program parsing); a byte-identical round trip; a hand edit of
  the base table read back; export and import (unknown keys reported);
  renames and removals carrying the keys; a menu renamed for all its items;
  a language taken out. The generated language support is also run without
  a dialog: German by argument, `de_AT` → `de`, `de-AT`, an unknown language,
  a key German lacks, `%1`/`%2`, a value holding `%2`, a `%` that is no
  argument, an empty base text, `<key>`, `LC_ALL`/`LC_MESSAGES`/`LANG` with
  `C` passed over, and UTF-8 to Windows-1252 (`ß`, `ö`, `€`, `…`).
- `tests/t04_ui.rex`: 16 of 16 checks pass. de has every key of en (506),
  no other, with the same `%n`; every key the page and graph use is in the
  table (the files are read); every control kind and all 38 actions have
  their label; `de-DE` gives German, `fr` English; refusals from the model
  and from the graph come in the language chosen.
- `tests/t06_plugins.rex`: 20 of 20 checks pass: the index, nothing loaded
  until switched on, refusals, Boston Crab's findings in order with line,
  rule and fix, the fixes, a fix that no longer applies, messages and the
  catalogue in German, secrets held and only their names shown, switching
  off. `REXX_PATH` needs Boston Crab's `tests/` for `PitfallChecker.cls`.
- `tests/t07_assist.rex`: 40 of 40 checks pass, against a stand-in for both
  providers (`tests/fixtures/assist_mock_server.mjs`, started and stopped by
  the test): no key, no proposal; the key shown only as "(set)", its name
  only in the store; Anthropic and OpenAI proposals with model and cost;
  a P1 pitfall, a body that does not compile and a `::` line refused; prose
  with no code block; the key sent as `x-api-key` and as a bearer, never
  with the other provider's request; a wrong key; German notes; (v0.15) the
  DOC kind: a `/** */` comment passes, an empty task is the standard one, a
  plain `/* */` comment, two comments and a method body are refused, an
  unknown kind fails, and `docCommentError` on `---` lines and blank lines.
- `tests/t08_git.rex`: 31 of 31 checks pass: GitHub's API against a stand-in
  (`github_mock_server.mjs`): list, open, status, commit, a commit from a
  blob the branch moved past refused, a new file, a message that is a
  number sent as text, history and an earlier version, the bearer and API
  version; and the git command on a repository made by the test (quotes in
  the message, nothing to commit, a moved branch, German).
- `tests/t09_ssc.rex`: 24 of 24 checks pass against a store stand-in
  (`ssc_mock_server.mjs`): no endpoint, no object, no session; the package
  and its source unit; one changed method proposed, a second edit built on
  the first; a new and a removed method reported and not sent; the unit
  moved on; a stale base answered with the store's conflict branch; history
  and an earlier revision; the bearer and `Mcp-Name` on each call; German.
- `tests/t05_fresh.rex`: the model used with nothing set up, as a program
  outside the page uses it: the first refusal comes in German under
  `LANG=de_DE.UTF-8`. (It found an `::attribute` never set answering its own
  name, not `.nil`. The refusal checks of t01–t03 now also demand Error
  93.900 with the designer's message; before, any error passed. With the
  bug put back they fail 19 times.)
- `tests/t10_binding.rex`: 44 of 44 checks pass, covering:
  - the program a bound design writes: the store, the session, the object
    opened by key, the fields' first values, a flag, a path shown, a list of
    parts, and validate with its one commit, the SAVED event and the
    refusal message;
  - the round trip;
  - what is refused (a class name that is not a symbol, a database not
    name=folder, a path on an entry field, a list bound without its
    attributes);
  - the problems listed (columns against attributes, no databases, bound
    controls with no object);
  - (v0.10) the reference picker (its choices, the current one, the chosen
    one written back, unique labels); Add and Remove (a new object of the
    part's class, the current row cleared before a row goes, a new part
    dropped); the row fields (empty at first, loaded and saved with the
    selection, saved before the commit, never written to the object
    itself); the user's own SELECTCHANGED and CLICKED called from the bound
    methods and kept by the round trip; their refusals and problems (a
    button naming no bound list, no SINGLESEL, Add without row fields);
  - an unbound design written as before;
  - German.
- `tools/dztest.py`: 23 of 23 scenarios pass in headless Chromium, on
  ooDialog/WASM v0.27.0 and ooRexx/WASM 0.2.4 (v0.22; 23. **libmulti**: a
  library's files are checkboxes, the main one ticked; none ticked turns
  Install off; two ticked are installed and shown under their names, and
  Use adds a ::requires for each. 19. **catch** takes either answer from
  the page's ooRexx. 22. **resize**, v0.17: no anchor while the form
  is fixed; resizable ticked, the grip shown; a list anchored to all four
  edges and an OK button to RIGHT BOTTOM, their edges marked; in the run,
  the dialog made 120 px wider and 80 px taller: the list grows by exactly
  that and its corner stays, the button moves by exactly that and keeps its
  size. 21. **newkinds**, v0.16: an up-down dropped after
  an entry field takes it as buddy; a month calendar drawn; a tip set; the
  code mark of the narrow up-down beside it; in the run, the buddy starts
  at 3, the up arrow makes it 4 and DELTAPOS reports it, a day picked runs
  SELECT with that date, and the tip shows on hover):
  1. **hand:** a dialog built with the mouse (drop, rename, styles,
     variable, drag-an-action, move and resize), then run. The event code sees
     the variable and the field, and INIT's text survives `execute`.
  2. **calculator:** the RPN calculator from the EDM2 *Dr. Dialog Review*,
     reopened from its own file. The round trip in the browser is
     byte-identical. Run, `12 Enter 30 +` gives 42 and `6 *` gives 252.
  3. **threads:** a background job runs while Ping is pressed three times
     (all three counted while it works), and the timer thread ticks.
  4. **refuse:** a `UserDialog` method name and a `::` line are refused, with
     the reason shown.
  5. **saveopen:** a downloaded program is the same text, and reopening it
     gives the design back.
  6. **views:** the Contacts example (tab strip, list view, menu). Its pages
     switch while you design, and the page property is set. In the run, the
     list view's event fires, the Notes page shows, the menu adds a row and
     Exit cancels.
  7. **gadgets:** tree view, track bar and date picker drawn while
     designing; in the run, the tree's SELCHANGED fires and the track bar
     reads 30.
  8. **libraries:** in the Calculator, the Alchemy logging framework is
     installed and used, and `logging = .LogService~new("calculator")` goes
     into the shared scope. In the run, the INIT event shows
     "Logging service: calculator" through `expose sharedScope`.
  9. **graph:** the Calculator's `operate` drawn (3 IFs, a SELECT with 3
     WHENs and an OTHERWISE); a SAY dragged in, changed, moved, deleted
     (the code back as it was); the caret lights its block; a THEN wrapped
     and saved; bad code reported and recovered; the three views.
  10. **trace:** the Calculator traced: `1 Enter 2 +` still gives 3; 31 steps
     recorded; the last is in `operate` with its block lit and ANSWER = 3;
     step 1 is the INIT event; the steps walk after the run.
  11. **languages:** Contacts into German in the Strings grid (10 keys,
     the separator left out), an event string with `%1`, the translator's
     file out and back, the design shown in German (title, tabs, menu) with
     "Schließen und beenden" marked as too long, then run in German: the
     title, the ß, the menu, "5 Personen". Back to English, then reopened
     from its source with both languages, byte-identical.
  12. **ui_de:** the designer switched to German: bar, palette, a status with
     `%1`, the properties, a refusal from `OodDesigner.cls` in German, the
     action menu, the graph's explanation and block kind, the Strings
     panel; still German after a reload; then English again.
  13. **plugins:** Boston Crab switched on in the Plugins panel; a P1 trap
     typed into an event is found, its graph block flagged, fixed with Fix
     and saved; still on after a reload (a P2 found); the message in
     German; switched off.
  14. **assist:** code assistance switched on, the stand-in's address and a
     key given (the key nowhere in the page or its storage afterwards);
     **Ask…** on an event: a proposal that passes, as a line diff and as
     graphs, applied to the event and the program; a pitfall proposal that
     cannot be applied; the panel and its reasons in German.
  15. **source:** the git plugin over a GitHub stand-in: the design committed
     as a new file, changed (the change shown) and committed again, its
     history, the first version opened back; a commit after someone else's
     refused.
  16. **bound:** the People example:
     - its round trip and its binding in the form's properties;
     - run, with Tom's name, phone, employer and both addresses from five
       tables;
     - an emptied name refused in a message ("NOT NULL constraint failed:
       per_name"), with the dialog still open;
     - (v0.10) the employer picked in the combo box (none, Anduin, WU
       Wien); a row selected, its fields shown; Remove; Add, the new row
       filled in its fields and its cells written when the selection moves;
     - a new name and phone, the new employer, the kept and the added
       address saved in one commit (the removed one gone), closing with OK,
       with the SAVED event saying so.
  17. **overview (v0.11):** the Calculator's tree starts closed with each
      control's count of coded events; the marks on the form, and one that
      opens its control; Open all; With code only; All code with one heading
      a piece in form order, and a heading that opens its piece.
  18. **labgraph (v0.12):** the People tables made by SQL in the Database
      Lab; the bound People design's object lines filled in (OBJECT PERSON,
      its LINK part); five boxes and per_addr as a junction; the Person
      object outlined; ON DELETE labels; a box selects its table; text the
      user typed in the object lines kept.
  19. **catch (v0.13):** *do … finally* dragged from the palette is drawn
      with its CATCH and FINALLY; a SAY dropped into the FINALLY body; CATCH
      explains itself; the program starts with its guard; Run refused,
      saying why.
  20. **labdrag (v0.14):** on the real ooRexx model, three tables with no
      foreign keys; a drag from a column that is not a key makes nothing;
      customers.id dragged onto customers_sales.customers_id and sales.id
      onto customers_sales.sales_id make two foreign keys and a junction;
      a row with no parent is then refused by NoSQLServer.
- `tests/database_lab_dom.cjs` (ChatGPT): 30 interaction checks pass
  (`npm install --no-save jsdom@27` first).
- `tests/database_lab_chromium.cjs` (ChatGPT): 2 pointer drags on a model
  stand-in pass in Chromium (`npm install --no-save playwright`; it starts
  `/usr/bin/chromium`).
- `tests/gen/Calculator.rex`, `Contacts.rex` and `Gadgets.rex` (generated)
  also pass the ooDialog/WASM harness, `oodtest.py`, with their `.steps`
  files. They were generated by designer 0.3.0 and never since: the Qt6
  renderer's contract test (which runs them) has only ever run 0.3.0's
  output. Hence:
- `tests/qt/` (v0.18): `make.rex` writes `NewKinds.rex`, `Resizer.rex` and
  `Catcher.rex` with this designer's generator, every time it is run; their
  `.steps` (the Qt player's dialect) and `.expect` are written by hand from
  what the events must say. NewKinds: an up-down and its buddy (DELTAPOS
  `3 1`), the track bar's DRAG (`hiWord(info)` 30) and ENDTRACK, a month
  calendar's SELECT (day 15), a tool tip. Resizer: a resizable form whose
  program measures itself before and after a +120 +80 px resize (the list
  grows 120 80, OK moves 120 80). Catcher: CATCH and FINALLY behind the
  guard (`caught 41.1`, `finally`). On 2026-11-21 all three and the three
  `tests/gen` programs passed on the Qt6 renderer (oodialog-qt6 v0.14.0,
  f350653, built here against ooRexx trunk 5f066c9 from GitHub, Qt 6.4.2),
  6 of 6 offscreen and 6 of 6 on an X server (Xvfb, `xcb`):
  ```
  rexx tools/oodqt_test.rex PATH/tests/qt/NewKinds.rex PATH/tests/qt/Resizer.rex PATH/tests/qt/Catcher.rex
  ```
  (from oodialog-qt6, with its README's environment). The first run found
  that the month calendar's default 120x96 DU was too small for Qt's
  calendar, which then cut off Saturday and took no clicks; upstream's own
  sample uses 147x105. The default was 150x110 from v0.18 and is 148x100
  from v0.79.
- `tests/catchcheck.rex` (v0.13) checks that an ooRexx runs CATCH as the
  graph and the guard expect: a SYNTAX condition caught with its object, the
  matching CATCH chosen, an unnamed condition going out; it reports what a
  CATCH on a LOOP does, and FINALLY after a normal end, after a CATCH, with
  LEAVE, and before an uncaught condition goes out. Which checks run is
  asked of the ooRexx (v0.18), as the guard does. On git trunk 5f066c9
  (Linux), 2026-11-21: 9 of 9 (v0.19). v0.18's run was 7 of 8, and its
  README called the failure an ooRexx observation. That was wrong; the
  fault was the check's. A RAISE without RETURN is an EXIT: it ends the
  whole program and raises the condition in the program's caller, so no
  trap or CATCH in the program sees it (`RaiseInstruction.cpp`: "the
  default is handled like an EXIT"). RAISE ... RETURN ends the routine and
  raises it in its caller; THROW (RFE #31) stays in its routine. The check
  now raises USER from a called routine with RETURN, and a new one THROWs
  in the block; both are caught. The same behaviour of RAISE was seen on
  trunk at the commit that created `releases/5.1.0` (41385194, which
  answers 5.2.0) and on ooRexx/WASM 0.2.4. That 5.1.0-point build does
  not know CATCH, and run in a CATCH block it ran CATCH as a shell command
  (`/bin/sh: CATCH: not found`): the guard's reason, seen.
- `tests/wincheck.rex` is the Windows ooDialog check: it loads the
  Calculator, Threads, Contacts and ContactsDE (English and German) examples, shows each with
  `executeAsync`, presses their buttons with `Button~click` (BM_CLICK) and
  makes 31 checks; the 7 ContactsDE checks run it in German and on Windows
  expect the ß as Windows-1252 `DF`x. It has been sent to CODEX-PC (REQ-00003589). On
  ooDialog/WASM 18 of 24 pass: `executeAsync` there takes no events until
  `endAsyncExecution`, so the clicks arrive late. That is a limit of
  ooDialog/WASM, not of the designer. The ContactsDE ß check also fails
  there, because the port's `oodtest.py` reads files as Latin-1: the button
  gets `C383C29F`x, which is UTF-8 twice. The designer page reads its files as
  UTF-8 and shows the ß, and the languages scenario checks it. With the 6
  `executeAsync` failures that makes 24 of 31.
- Not yet run on Windows: the Windows-1252 conversion assumes the ANSI
  ooDialog of the 4.2 line; the ContactsDE checks confirm it or not.
- Pitfall lint (Boston Crab v0.26 `rexx_pitfalls.rex`, with P5): clean on
  the code, the plugins, the tests and the tools (38 files, v0.24).
- Not yet run on Windows ooDialog. The generated code uses only documented
  upstream API (`createXxx`, `connectXxxEvent`, `newXxx`, `setData`/`getData`,
  `isDialogActive`, `start`, `SysSleep`, `UserMenuBar`, `insertColumn`,
  `addRow`, `addSequence`, `TreeView~add`, `initRange`).

## Not yet

- Bound dialogs:
  - a list is edited in fields below it, not in its cells (ooDialog/WASM
    v0.15 has in-place cell editing; Windows ooDialog's is the label only);
  - a picker offers every object of the class (`session~all`): no filter,
    no search, so a large table loads whole;
  - the designer does not check a binding against the class (the program
    does, when it opens the object: every problem at once);
  - a date picker cannot be bound yet.

- Overview: the code in All code is read-only (edit a piece by opening it).
- Database graph: labels can overlap where edges cross (an EXT label over
  an ON DELETE label; a part's label under the junction box; the PERSON
  outline's title under the ADDRESS outline). Reported to ChatGPT's lane.
- Object Editor: CATCH/FINALLY blocks in its graph wait for an ooRexx/WASM
  runtime that has them (the Rexx Parser 20261115 reads them).
- Document… writes from the member's own code only: the model is not shown
  the classes it calls, so a comment can say less than a person would.
  The designer's own methods have no Document… yet (its program is written
  by the designer; a comment there would need a place in the program
  format).
- Controls: images, and the rest of what ooDialog/WASM v0.23 ports (status
  bar, scroll bar, tool bar, re-bar, drawing with connectDraw and custom
  draw, the file dialogs as actions).
- Up-down: no ALIGN placement (by design: see above); HORIZONTAL is not
  offered (the page draws it vertical).
- Month calendar: one month, one day; no day states (bold days) yet.
- Tool tips: one fixed text per control; no NEEDTEXT, no balloon.
- Tab pages as ControlDialogs. A page here is a set of controls shown and
  hidden; the tab strip is a strip, with its controls placed beside it, not
  over it (Windows draws controls over a tab control in z-order).
- Undo, copy and paste, and alignment tools.
- The designer's language: a new
  dialog's title and a new control's text ("My Dialog", "Button") are
  English.
- Languages: tree nodes and list-view rows are data and are not translated;
  the language is chosen when the dialog is made, not switched while it
  runs; Windows text beyond Windows-1252 (Cyrillic, Greek, CJK) needs
  ooDialog's code page or a Unicode ooDialog.
- Graph: no drop into a THEN or ELSE holding one instruction (wrap it
  first); no live stepping while the dialog's backdrop is up; a trace's
  variables are shown as strings (objects by `objectName`).
- Exporting `.rc` for RcDialog users.
- A rename does not rewrite the text of strings, only `self~name` references.
- In the runtime, item text may not contain `|`, and text properties are one
  line.
