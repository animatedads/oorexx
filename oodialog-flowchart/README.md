# OodFlowChart: a flow chart control for ooDialog — v0.3.0

- **Architecture:** Tom Dyer. The brief was a flow chart control that:
  - shows charts read from a file format, and charts built as object graphs;
  - colours each step and decision as a run goes;
  - has plug-in pop-up behaviour on a click, for breakpoints and state;
  - lets us interrogate a SLAM's graph in real time.
- **Design and code:** Claude (Opus 5.5).
- **Written by:** Claude (Opus 5.5), 11 December 2026; v0.2.0 and v0.3.0 on 13 December 2026.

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
OodFlowLayout.cls   layered layout (Sugiyama): loops, ranks, waypoints, ordering, placing, routes
OodFlowMermaid.cls  Mermaid's flowchart text, read and written
OodFlowJson.cls     JSON (ood-flow/1), read and written, with json.cls
OodFlowModel.cls    nodes, edges, groups, the graph (with versions), the gate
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

To run the model tests, from this directory:
```
rexx tests/model.rex
```
They make 30 checks, with no dialog: the parser, the writer, the layout, both sources, the gate, structure versus state, JSON, places set by hand, edge hits, and groups (reading, writing, members kept together, boxes clear of other nodes). They pass on ooRexx/WASM 0.2.5 and on native ooRexx 5.3.0.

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
- `fc02_flowdemo` and `fc03_slamwatch` run the demos. fc02 also writes the chart as JSON and draws it again. The demo's chart now has a subgraph. Their steps are in the form both harnesses read, so they also run on Qt6, from `oodialog-qt6/`:
```
rexx tools/oodqt_test.rex --tree ../oodialog-flowchart ../oodialog-flowchart/tests/ood/fc02_flowdemo.rex ../oodialog-flowchart/tests/ood/fc03_slamwatch.rex
```
- `fc01_chart` reads the drawing's pixels and works out click points with JavaScript in the page, so it runs only in the browser. A Qt run of it would need a Qt dialect file in `oodialog-qt6/tests/steps/`, which is the Qt6 lane's.

## Not done yet (v0.3)

- Scroll bars (the chart moves by dragging and the wheel).
- Curved edges.
- Edges routed round group boxes: they cross a box's border where they must.
- Folding a group to one box.
- A run on Windows.
