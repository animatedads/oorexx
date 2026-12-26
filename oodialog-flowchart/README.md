# OodFlowChart: a flow chart control for ooDialog — v0.6.1

- **Architecture:** Tom Dyer. The brief was a flow chart control that:
  - shows charts read from a file format, and charts built as object graphs;
  - colours each step and decision as a run goes;
  - has plug-in pop-up behaviour on a click, for breakpoints and state;
  - lets us interrogate a SLAM's graph in real time.

  For v0.4 Tom added: map a database design against the flow chart, and take an object graph of methods and attributes, the flow inside a method, and a database's structure with its foreign keys and triggers as flow control nodes.
- **Design and code:** Claude (Opus 5.5).
- **Written by:** Claude (Opus 5.5), 11 December 2026; v0.2.0, v0.3.0 and v0.4.0 on 13 December 2026; v0.5.0 on 15 December 2026; v0.6.0 on 17 December 2026; v0.6.1 by Claude (Opus 5.6) on 24 December 2026.

## New in v0.6.1: edge labels that do not run into each other

- An edge's label is now 0.62 along its first segment, on its outer side: left of a segment that goes left, else right. It was at the middle, always to the right, so the labels of two edges out of one decision could overlap ("condition" and "true" did).
- A label on a level segment stands above the line; the line ran through it.
- `fit` leaves room for a label that reaches past the chart's side.
- Found, and the placement worked out, by Claude (Opus 5.6) in the designer chat, for its `OodFlowSvg`.
- Test: `tests/labels.rex`, native, no window needed. The old placement fails 2 of its 3 overlap checks.

## New in v0.6.0: a real SLAM, watched and tested

The brief said the chart should let us interrogate a SLAM's graph in real
time. Until v0.5 the SLAM demo ran on a simulated store. Now it runs on the
real one too: ooRexx_slam's `SlamStore` (v0.1r2), unchanged.

```
rexx bin/slam.rex ingest slam.db SOURCE-FOLDER
```
```
rexx slamwatch.rex slam.db #00E6
```

- Run the first command in the SLAM package. `REXX_PATH` and `LD_LIBRARY_PATH` are as ooRexx_slam's
  `integration.json` gives them, with Rexx/SQL built by
  `oorexx_rexxsql_backend_v0.1/tools/build_rexxsql.sh`.
- `SlamStore` needs Rexx/SQL and SQLite, so this is native ooRexx and Qt6.
  The browser has neither, so there the demo keeps its simulated store.
- **Record a test on an edge.** Right-click an edge and choose **Record a
  passed test** or **Record a failed test**. It writes a `lesson` to the store,
  with its reason, or a `record` if the store has no `lesson`. The edge turns
  TESTED, its score changes, and the chart reads the store again in place,
  so breakpoints and marks stay. **Pass best way** in the demo does this to
  the centre's best way out.
- **Live** no longer asks a real store to `tick`; only the simulation has
  one. A real store changes when SLAM, or this chart, writes to it.
- The simulated store has `record` too, so the same menu works in the browser.

Also: **text fits its box.** The font does not shrink below 5 pixels, so in a
chart zoomed far out the text was wider than its boxes and ran into its
neighbours. Each line is now cut to fit, ending in "...":
- a plain node shows only the lines that fit its height;
- a table or class cuts its title and each column at the box's edge;
- rows closer together than the text is tall show their bands without text.

Zoom in and the full text returns.


## New in v0.5.0: a running method, watched

v0.4 drew a method's flow. v0.5 watches the method run in it: each clause
lights its node as it runs, the method waits at a breakpoint, and it can be
stepped a node at a time.

```rexx
chart~watch(row)      -- row: a METHOD row of a class diagram (OodFlowRexx~classes)
...                   -- objects of the class made from now on run a traced copy
chart~unwatch         -- the method as it was
```

In the chart, right-click a method row of a class diagram and choose
**Watch**. The method's flow opens. Right-click a node to set a breakpoint.
When the method waits there, use **Step** (F6, or the menu) to go to the
next node and wait again, or **Continue** (F5) to run on to the next
breakpoint. **Stop watching** is in the same menu. The listener is told:
- WATCHING and UNWATCHED, with the method;
- PAUSED and RESUMED;
- TRACE, with each result ooRexx's trace gives, and "left NAME" when the method returns.

How (`OodFlowTracer`, in OodFlowRexx.cls), all in plain ooRexx:
- The method's source gets `TRACE R`: after its EXPOSE when it starts
  with one, on the same line, so the line numbers stay the flow's.
- That copy is made a method (`.Method~new`, in the original's package, with
  its guarded, private and protected settings) and put in the class with
  `define`.
- `.TRACEOUTPUT`'s destination is set to the tracer. ooRexx 5.1 and later
  hand it a `TraceObject` for each line; its `makeString` is the line.
- Each `n *-*` line lights the node of line n. Two nodes made from one line
  (an IF and the clause after its THEN) are told apart by the clause's text.
  END, THEN, ELSE and NOP light nothing.
- The chart's `reached` waits at a breakpoint, or at every node while
  stepping. The traced method's thread waits inside the tracer's `lineout`.

Limits, measured, of ooRexx itself:
- `define` changes the method for objects made after it. Objects that already
  exist keep the method they had. A mixin does not override a class's own
  method, and `setMethod` and `run` are private, so they cannot be reached from
  outside. So: watch first, then make the objects. The demo does this.
- A method waiting at a breakpoint holds its thread. Run what is watched on a
  thread of its own (`start`), not on the dialog's, so that the dialog can
  still take Continue.
- `.TRACEOUTPUT` is one for the whole program. While a method is watched,
  trace from elsewhere also reaches the tracer, which passes over everything
  outside the watched method's `>I>`...`<I<`.


## New in v0.4.0

**Nodes with rows.** A node may carry rows (`OodFlowRow`): a table's columns, or a class's attributes and methods. It is drawn as a box with:
- a title band;
- a line a row, in three columns: marks (PK, FK, UK; + - # ~ and $ for a member), the name, and the type;
- a line between a class's attributes and its methods.

A click on a row selects it, and the listener is told ROW with the row's name. Up and Down move through the rows. New node kinds are TABLE, CLASS and TRIGGER (drawn as a hexagon, Mermaid's `{{ }}`).

**Edges between rows, with a relation.** `graph~addRowEdge(from, fromRow, to, toRow, relation)`. An edge's `relation` is "" for the flow, or one of these:

| Relation | Means | Drawn as |
|---|---|---|
| FK | a foreign key, from its column to the column it points at | crow's foot at the column, bar at the key |
| ER | an erDiagram relationship (its `ends` kept as written, `\|\|--o{`) | the ends as written |
| INHERITS, REALIZES | subclass to superclass | hollow triangle |
| HAS | composition or aggregation | diamond at the owner |
| USES, CALLS | one class names another | thin, grey-blue |
| FIRES | a table to its trigger | orange |
| READS, WRITES | a trigger to the tables its body touches | blue, red |

FK, INHERITS and REALIZES point up: the layout puts the table or class pointed at above. An edge from or to a row leaves at the row's height, from the side facing the other node. Between two nodes one above the other it goes round their right side, or the left when that is nearer, and steps past any node in its way. READS and WRITES do not decide where tables go: they are routed like loops.

**Readers.**
- `OodFlowSql`: SQL DDL, the part of SQLite and PostgreSQL a design is written in.
  - CREATE TABLE: column types, PRIMARY KEY, NOT NULL, UNIQUE, REFERENCES, table constraints.
  - ALTER TABLE ... ADD: a column, or a constraint such as a foreign key.
  - CREATE TRIGGER: BEFORE, AFTER or INSTEAD OF; INSERT, UPDATE [OF] or DELETE; WHEN; a BEGIN ... END body or EXECUTE FUNCTION.
  - A foreign key with no column named points at the parent's primary key.
  - Anything else (indexes, views, inserts) is passed over.
- A trigger's body becomes a flow chart of its own:
  - WHEN is a decision at the top, and each statement is a step;
  - each step's touches say what it writes (INSERT INTO, UPDATE ... SET columns, DELETE FROM) and reads (FROM, JOIN);
  - the trigger has one edge to each table it touches, WRITES when it writes it.
- Mermaid `erDiagram`: entities, attributes with keys and comments, aliases, relationships with their ends. `classDiagram`: classes, members with visibility, `$` and `*`, `<<annotations>>`, generics, and the relations `<|--`, `..|>`, `*--`, `o--`, `-->`, `..>`, `--` (also written the other way round). `OodFlowMermaid~read` sends either here by its first word.
  - Both are written back: a graph's `diagram` (FLOW, ER or CLASS) says which form.
  - Triggers and their links, which erDiagram has no form for, go in `%% ood:` comments.
- `OodFlowRexx~classes(package or array of classes)`: live ooRexx classes as a class diagram.
  - The rows are attributes, constants and methods, in the order the source has them, spelt as it spells them (ooRexx keeps names in upper case).
  - INHERITS goes to a superclass and to mixins in the chart; USES goes to other classes in the chart that the methods name.
- `OodFlowRexx~flow(source, title)`: Rexx source as a flow chart. IF, DO loops (with LEAVE and ITERATE), plain DO blocks, SELECT/WHEN/OTHERWISE, RETURN, EXIT, RAISE, SIGNAL, CALL, SAY and USE ARG are understood.
  - Up to three plain clauses go in one box.
  - Comments, continuations and THEN on the same line are understood.
  - Each node's data is its line number, and `nodeForLine` finds the node for a tracer.

**Bodies: drill-down.**
- A double click on a row or node with a body opens the body in the same chart: a method's flow (made from its source the first time), or a trigger's. Enter does the same for the selected row or node.
- A band at the top shows where you are ("< Back  OodFlowGraph.addNode"). A click on it, or Backspace, goes back up, to the same zoom and place.
- The listener is told OPENED and CLOSED.

**Mapping a flow against a database.**
- A flow step names what it reads and writes:
  - in Mermaid, `%% ood: reads STEP table.column ...` and `%% ood: writes STEP table` (a table alone means every column);
  - in code, `node~addTouch("WRITES", "orders.status")`;
  - in JSON, `"touches"`.
- `OodFlowMap~new(flowGraph, dbGraph)` links the two graphs. Set it as the flow chart's `map`, and the database chart as its `mapView`.
- When a step is reached by a run, or clicked, its columns light in the database chart: blue read, red written, and the rest cleared.
- `map~stepsFor("orders.status")` answers the steps that use a column.

**JSON** keeps all of it: `"diagram"`, each node's `"rows"` (with a row's own `"body"`), `"body"` and `"touches"`, and each edge's `"relation"`, `"fromRow"`, `"toRow"` and `"ends"`.

**A port fix found on the way** (ooDialog/WASM v0.38.2). On a dialog wider than the browser window, which the port scales down to fit:
- `clientRect` gave screen pixels, while the control's canvas is in the dialog's own pixels, so the chart filled only part of its control;
- `screen2client` and `client2screen` did not allow for the scale.

Both now use the dialog's own pixels. The new port test `t46_scaledrect` checks them.

## New in v0.3.0

- **Groups.** Mermaid's `subgraph ID [Title] ... end` becomes a group, drawn as a box with its title round its nodes. Groups may be inside groups.
  - A node goes in the subgraph where it is first written. One written before the subgraph and used inside it stays where it was.
  - The layout keeps a group's nodes together in each rank, and moves other nodes sideways out of the box.
  - Groups are kept in JSON (`"groups"`, and each node's `"group"`) and written back as subgraphs in Mermaid.
- **Keys**, when the chart has the focus (a click gives it):
  - the arrows select the next node that way;
  - Home fits the chart;
  - + and - zoom;
  - F5 is Continue;
  - Shift+F10 or the menu key opens the menu;
  - Ctrl+Z undoes the last move.

  The keys are connected once for the dialog with `connectKeyPress`. Each key goes to the chart that has the focus, so typing in another control is left alone. The listener is told SELECT.
- **Undo for moves.** Each drag is remembered, up to 50. Ctrl+Z, or "Undo the last move" in the menu, puts the node back: pinned where it was, or handed back to the layout if the layout had placed it. The listener is told UNDONE.

## New in v0.2.0

- **Places set by hand.** Dragging a node moves it and pins it there: a new layout keeps it in place, and every edge that touches it runs straight between the two nodes' nearest sides. The listener is told MOVED. The menu has "Let the layout place it" for one node, and "Lay out again (forget places set by hand)" for the chart. Pinned places are saved as `"at"` in JSON and as `%% ood: at ID x y` in Mermaid.
- **Edges can be clicked.** A click within 5 pixels of an edge selects it, drawn blue, and tells the listener EDGE, with the edge as the node argument. Over an edge the menu asks the inspectors' new methods: `edgeMenuItems(chart, edge)`, `performOnEdge(chart, edge, command)` and `clickedEdge(chart, edge, x, y)`. The built-in inspector offers "Mark as taken" and "Clear the mark"; `OodFlowSlamInspector` offers "Show this edge's scores".
- **JSON.** `OodFlowJson.cls` reads and writes charts as JSON, `ood-flow/1`, with ooRexx's own `json.cls`. JSON keeps what Mermaid cannot: each node's and edge's `data` (any JSON value, such as a SLAM's output with its concept references), weights, tiers, places set by hand, breakpoints and marks. `fc~loadFile` and `fc~saveFile` choose the form by the file's extension: `.json`, or Mermaid for anything else.
- The demo's **As JSON** button puts the chart into the edit as JSON, and **Draw** reads either Mermaid or JSON.

## What it runs on

The control runs unchanged on Windows ooDialog, ooDialog/WASM in the browser and the Linux Qt6 renderer, because it uses only upstream ooDialog calls:
- it is drawn on an owner-drawn push button (`connectDraw`, `getDC`, pens, brushes, `drawLine`, `rectangle`, `drawPie`, `writeDirect`, `getTextExtent`);
- it takes the mouse through `.Mouse` events;
- its menu is a `.PopupMenu`.

It is built the same way as OodRichEdit. Diamonds and parallelograms are filled row by row with lines, because ooDialog has no polygon call.

It has been tested in ooDialog/WASM (headless Chromium) and on the Qt6 renderer (v0.21.0, Qt 6.4.2, offscreen, ooRexx 5.3.0 built from GitHub's ooRexx/ooRexx). It has not been run on Windows.

## Layers

Each layer knows only the ones below it. Only `OodFlowChart.cls` needs ooDialog: everything else runs, and is tested, with no dialog.

```
OodFlowChart.cls    the control: the owner-drawn button, the mouse, the pop-up menu,
                    reached() and the breakpoint gate; OodFlowChartHost, a mixin for the dialog
OodFlowView.cls     style (colours by kind, state, tier), zoom and pan, hit test, painting;
                    inspectors: the plug-ins asked what a click and the menu do
OodFlowSources.cls  charts from objects: any object graph; a SLAM store's neighbourhood;
                    OodFlowSlamInspector
OodFlowRexx.cls     (v0.4) live ooRexx classes as a class diagram; Rexx source as a flow;
                    (v0.5) OodFlowTracer: a running method watched in its flow
OodFlowSql.cls      (v0.4) SQL DDL: tables, keys, foreign keys, triggers and their bodies
OodFlowLayout.cls   layered layout (Sugiyama): loops, ranks, waypoints, ordering, placing, routes;
                    boxes of rows, edges row to row
OodFlowMermaid.cls  Mermaid's flowchart text, read and written
OodFlowDiagrams.cls (v0.4) Mermaid's erDiagram and classDiagram, read and written; %% ood: lines
OodFlowJson.cls     JSON (ood-flow/1), read and written, with json.cls
OodFlowModel.cls    nodes, rows, edges, groups, the graph (with versions), the map, the gate
```

## Using it

```
::class MyDialog subclass UserDialog inherit OodFlowChartHost
::method defineDialog
  self~defineFlowChart(100, 4, 4, 300, 200)
::method initDialog
  fc = self~flowChart(100, .OodFlowMermaid~readFile("order.mmd"))
  fc~listener = self                       -- flowEvent(chart, event, node, detail)
::requires "OodFlowChart.cls"
```

- **Nodes.** Each node has:
  - a kind: START, END, STEP, DECISION, IO, SUB or NOTE (drawn as an ellipse, box, diamond, parallelogram, double-sided box or flag);
  - a text, which may span lines;
  - a state: CURRENT, VISITED, FAILED, PAUSED, or a word of the program's own;
  - a breakpoint flag;
  - `data`: any object of the program's.
- **Edges.** Each edge has:
  - a label;
  - a kind: YES or NO, taken from the label;
  - a weight from 0 to 1, drawn as its thickness;
  - a tier: TESTED, PRIOR or NONE, drawn as its colour;
  - a state: TAKEN is drawn orange.
- **Changes.** A change to what is drawn counts up `graph~version`. A change that needs a new layout also counts up `graph~structure`. A new state does not lay the chart out again.
- **The mouse:**
  - a click selects a node or an edge and asks the inspectors;
  - the right button opens the inspectors' pop-up menu, for a node, an edge or the chart;
  - dragging a node moves it and pins it there;
  - dragging the background moves the chart;
  - the wheel zooms;
  - a double click on the background fits the chart to the control.
- **Listener events:**
  - CLICK;
  - EDGE, with the edge as the node argument and "fromId toId" as detail;
  - MOVED, with the new x y in chart units as detail;
  - COMMAND, told when a menu item is chosen;
  - PAUSED and RESUMED;
  - INFO, from inspectors.

### From a file: Mermaid's flowchart form

Most tools and LLMs already write Mermaid's flowchart form, so it is the file format:
- `flowchart TD` or `LR`;
- the shapes `[ ] ( ) { } [/ /] [[ ]] ([ ]) (( )) > ]`;
- the links `--> --- -.-> ==>`, with a label written `|label|` or `-- label -->`;
- chains, and `&`;
- `style X fill:#rgb`.

Our own additions sit in Mermaid comments, so other tools pass over them:

```
%% ood: breakpoint P Q
%% ood: state A CURRENT
```

`OodFlowMermaid~write(graph)` writes a chart back out, breakpoints and states included.

### From objects

`.OodFlowObjectSource~new~build(root)` walks objects from a root. It asks each object for `flowKind`, `flowText` and `flowNext` when the object has them. The node's `data` is the object itself.

### Plug-ins: inspectors

`fc~inspectors` is a list that is asked in order. Each inspector answers three messages:
- `clicked(chart, node, x, y)`: answer `.true` to say the click is dealt with;
- `menuItems(chart, node)`: an array of `"command label"` strings, with `"-"` for a separating line;
- `perform(chart, node, command)`.

The built-in `OodFlowBreakInspector` gives:
- Set or Remove breakpoint;
- Mark as current, visited or failed;
- Clear the mark, and Clear all marks;
- Fit to the window;
- Continue, while a program is paused.

### Watching a running program

`fc~reached(id)` is the hook for a program being watched: an interpreter's steps, or a SLAM task's turns.
- The node becomes CURRENT, the one before VISITED, and the edge between them TAKEN.
- At a node with a breakpoint, the calling thread waits on the chart's gate until Continue is chosen or `fc~resume` is sent.
- `fc~restart` clears the marks.

Call `reached` from the program's own thread, never from the thread that handles the dialog's events. That thread must stay free to deliver the Continue.

## A SLAM's graph, live

`OodFlowSlamSource~new(store, depth, fanOut)~build(node)` shows the neighbourhood of a SLAM node: its ways in, and its ways out to a depth.
- The store can be ooRexx_slam's `SlamStore`, or anything that answers `successors`, `entriesInto` and `canonOf` as it does.
- Each edge is as thick as its score. Tested edges are dark; edges with only a prior are grey.
- `refresh(graph)` reads the store again and changes the graph in place, so breakpoints and marks stay while SLAM writes to the store.
- `OodFlowSlamInspector` adds two items to the menu:
  - Centre on this node;
  - Show its ways out (each edge's score, tier, tests and count).

`slamwatch.rex` shows this against a simulated store whose tests go on while you watch. With Live on, the chart follows the store every second. Run task walks the best way out of each node, as a task's turns do, stops at breakpoints, and moves the chart along when it walks out of sight.

**On "brain surgery".** Reading the graph is safe: `SlamStore` is only queried. Stopping SLAM itself at a breakpoint needs SLAM's own task loop to call `reached` once per turn. That is a change to SLAM, which belongs to the SLAM lane, so it is not made here. Until then the chart watches SLAM and does not stop it.

## Demos and tests

Demos:
- `flowdemo.rex`: write Mermaid on the left, then Draw, set breakpoints and Run.
- `slamwatch.rex`: the live SLAM neighbourhood.
- `rexxwatch.rex` (v0.5): a class diagram of two small classes, read live.
  - **Watch total** opens `Basket~total`'s flow, with a breakpoint on the "big line?" decision.
  - **Run** makes a basket on a thread of its own and totals it. The method waits at the breakpoint.
  - **Step** and **Continue** move it on; the result of each clause shows below the chart.
  - **Stop watching** puts the method back.
- `dbdemo.rex` (v0.4): three panes side by side.
  - Left: SQL. **Draw** puts it in the right-hand chart; it also reads erDiagram, classDiagram or JSON.
  - Middle: an order process, a flow chart. Click a step, or **Run** it, and the columns it reads and writes light on the right.
  - Right: the database. Double-click the trigger to see its body.
  - **Classes** shows the chart's own model classes, read live from ooRexx; double-click a method to see its flow.

To run the model tests, from this directory:
```
rexx tests/model.rex
```
They make 46 checks, with no dialog: the parser, the writer, the layout, both sources, the gate, structure versus state, JSON, places set by hand, edge hits, groups, and (v0.4) the SQL reader (tables, keys, foreign keys, a trigger and its body), erDiagram and classDiagram (read, and written and read again), live classes, Rexx flow, the map, JSON with rows, foreign keys placing the parent above, and row edges leaving at their rows; and (v0.5) the tracer: nodes lit in order, objects made before watch and after unwatch untouched, where TRACE R goes. They pass on ooRexx/WASM 0.2.5 and on native ooRexx 5.3.0.

Tests in the ooDialog/WASM harness, run from `oodialog-wasm/`:
```
python3 tools/oodtest.py --tree ../oodialog-flowchart ../oodialog-flowchart/tests/ood/fc01_chart.rex
```
- `fc01_chart` checks:
  - fills by kind, and a `style` fill;
  - a click selects a node and is told to the listener;
  - a run on its own thread stops at the breakpoint from the file;
  - VISITED and PAUSED fills;
  - Continue from the pop-up menu;
  - a breakpoint set from the menu is drawn.
- `fc04_edit` drags a node and checks that it stays where it was put, clicks an edge and marks it TAKEN from its menu, then saves the chart as JSON and reads it back with the place kept. It is browser only, like fc01.
- `fc05_keys` checks a group's box is drawn, that a click gives the chart the focus and Down selects the node below, and that a dragged node goes back with Ctrl+Z. It is browser only.
- `fc06_db` (v0.4) has a flow chart beside a database read from SQL, and checks:
  - a clicked step lights the column it writes red, and a column read blue;
  - a clicked row tells which steps use it;
  - a double click opens the trigger's body, and its band is drawn; a click on the band closes it;
  - live classes are drawn; a clicked method row and Enter open the method's flow; Backspace closes it.

  It is browser only.
- `tests/slamreal.sh SLAM_PACKAGE_DIR` (v0.6, native ooRexx) makes a SLAM database of this control's own source with SLAM's own `ingest`, and runs `tests/slamreal.rex` on it: 9 checks against the real `SlamStore`.
  - The centre node and its text come from the store.
  - Its ways out are the store's best, in the store's order.
  - An untested edge is PRIOR, with its score as its label.
  - A passed test makes the edge TESTED 1 of 1 in the store, and in the chart once the chart reads the store again.
  - A failed test makes it 1 of 2.
  - Breakpoints stay through a refresh.
- `fc09_slamreal` (v0.6, Qt6 and native only; not in the browser suite) runs `slamwatch.rex` on a copy of the database named by `OODFC_SLAMDB`, centred on its busiest node: Pass best way, then Live on and off.
- `fc08_watch` (v0.5) runs `rexxwatch.rex`:
  - Watch, then Run to the breakpoint;
  - Step to the next node;
  - Continue to the breakpoint in the next pass of the loop, then Continue to the end;
  - Stop watching, and Run again without a pause.

  The expected output lists each pause.
- `fc07_dbdemo` runs the database demo: Draw, Run, Classes, As JSON and Draw again. It also runs on Qt6.
- `fc02_flowdemo` and `fc03_slamwatch` run the demos. fc02 also writes the chart as JSON and draws it again. The demo's chart now has a subgraph. Their steps are in the form both harnesses read, so they also run on Qt6, from `oodialog-qt6/`:
```
rexx tools/oodqt_test.rex --tree ../oodialog-flowchart ../oodialog-flowchart/tests/ood/fc02_flowdemo.rex ../oodialog-flowchart/tests/ood/fc03_slamwatch.rex ../oodialog-flowchart/tests/ood/fc07_dbdemo.rex
```
- `fc01_chart` reads the drawing's pixels and works out click points with JavaScript in the page, so it runs only in the browser. A Qt run of it would need a Qt dialect file in `oodialog-qt6/tests/steps/`, which is the Qt6 lane's.

## Not done yet (v0.5)

- Scroll bars (the chart moves by dragging and the wheel).
- Curved edges.
- Edges routed round group boxes: they cross a box's border where they must.
- Folding a group to one box, or a class to its title.
- Row edges between two nodes side by side run straight across. They do not step round a node between them, as edges between nodes one above the other do.
- A live database connection read for its design. ooRexx/WASM has no database; on native ooRexx it would read the catalogue (sqlite_master, information_schema).
- Watching a method of an object that already exists (see the limits above).
- The trigger body reader takes one statement a step; IF and CASE inside a statement stay in the step's text.
- Mermaid's erDiagram has no row ends. A foreign key written as Mermaid comes back as an entity relationship; JSON keeps the columns.
- A run on Windows.
