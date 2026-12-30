<!-- In the designer: OodFlowChart v0.1.0 from the ooDialog/WASM chat's PR #8
     (animatedads/oorexx, oodialog-flowchart/README.md at 2db0d89), taken into
     the designer as a common control beside OodRichEdit (Tom Dyer, 11 Dec 2026).
     Architecture: Tom Dyer.  Code: Claude (Opus 5.5), ooDialog/WASM chat.
     Qt6 runs and the shared tests: Claude (Opus 5.5), designer chat. -->

# OodFlowChart: a flow chart control for ooDialog — v0.1.0

- **Architecture:** Tom Dyer. The brief was a flow chart control that:
  - shows charts read from a file format, and charts built as object graphs;
  - colours each step and decision as a run goes;
  - has plug-in pop-up behaviour on a click, for breakpoints and state;
  - lets us interrogate a SLAM's graph in real time.
- **Design and code:** Claude (Opus 5.5).
- **Written by:** Claude (Opus 5.5), 11 December 2026.

## What it runs on

The control runs unchanged on Windows ooDialog, ooDialog/WASM in the browser and the Linux Qt6 renderer, because it uses only upstream ooDialog calls:
- it is drawn on an owner-drawn push button (`connectDraw`, `getDC`, pens, brushes, `drawLine`, `rectangle`, `drawPie`, `writeDirect`, `getTextExtent`);
- it takes the mouse through `.Mouse` events;
- its menu is a `.PopupMenu`.

It is built the same way as OodRichEdit. Diamonds and parallelograms are filled row by row with lines, because ooDialog has no polygon call.

Tested in ooDialog/WASM, in headless Chromium, and (since designer v0.35)
under the Linux Qt6 renderer v0.17.0, offscreen: the designer's
`tests/ood/fc01_chart`, `fc02_flowdemo` and `fc03_slamwatch` run with one
set of steps on both. It has not been run on Windows.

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
OodFlowModel.cls    nodes, edges, the graph (with versions), the gate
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
  - a click selects a node and asks the inspectors;
  - the right button opens the inspectors' pop-up menu;
  - dragging the background moves the chart;
  - the wheel zooms;
  - a double click on the background fits the chart to the control.
- **Listener events:**
  - CLICK;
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

In the designer the demos are in `src/`, the model test is `tests/t16_flowchart.rex` (in `run_all`), and the dialog tests are in `tests/ood/`, with one steps file for ooDialog/WASM and Qt6:
- `fc01_chart`: a click on a node told to the listener; a run on its own thread waiting at the breakpoint from the file; Continue chosen from the node's menu; a breakpoint set from the menu; the nodes' states printed at the end. The menu is opened by a button that calls the chart's own `contextMenu` at the node, because neither steps runner has a right button yet; the menu itself is the chart's.
- `fc02_flowdemo` and `fc03_slamwatch` run the demos.

The ooDialog/WASM chat's own page tests (branch `oodialog-flowchart`) also check pixel colours with JavaScript; those run in the page only.

```
python3 tools/oodtest.py --tree /path/to/oodialog-designer/src /path/to/oodialog-designer/tests/ood/fc01_chart.rex
```

## Not done yet (v0.1)

- Dragging nodes by hand, and keeping their places.
- Clicking an edge.
- Scroll bars (the chart moves by dragging and the wheel).
- Mermaid's subgraphs drawn as boxes (their nodes are kept).
- A JSON form for charts.
- Curved edges.
- Keyboard use.
- Runs on Windows.
