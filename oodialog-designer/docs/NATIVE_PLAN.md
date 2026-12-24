# The native designer: the plan

Architecture: Tom Dyer. Plan written by: Claude (Opus 5.5).

The designer's browser page does its work through about 35 methods of the
Rexx design model (`addControl`, `setProp`, `setGeometry`, `getEventCode`,
`generate`, `snapshot` and so on). A front end written in ooDialog calls the
same methods; the model does not change. It is built beside the page and
reaches the page's features in phases. Each phase runs on Windows,
ooDialog/WASM and Qt6, and is tested with one set of steps on the page and
Qt. The page stays until the native front end matches it.

The plan as a flow chart, which OodFlowChart draws
(`shots/native_plan_qt6.png`):

```mermaid
flowchart TD
  K([Kit: OodSurface, Splitter, PropertyGrid, FormCanvas]) --> P1[Phase 1: main window, palette, form, properties]
  RE([OodRichEdit]) --> P2
  FC([OodFlowChart]) --> P3
  P1 --> P2[Phase 2: code tree and editor, completion, Boston Crab findings]
  P2 --> P3[Phase 3: run and trace, breakpoints, the graph view]
  P3 --> P4[Phase 4: Libraries, Plugins, Strings, source control dialogs]
  P4 --> Q{Matches the page?}
  Q -->|no| P1
  Q -->|yes| P5([Phase 5: the page becomes a launcher])
```

Done:
- the kit (v0.36; see `COMPONENTS.md`); OodRichEdit (v0.32 to v0.34) and
  OodFlowChart (v0.35) were already in place;
- phase 1 (v0.37);
- phase 2 (v0.38);
- phase 3 (v0.39).

Next: phase 4.
