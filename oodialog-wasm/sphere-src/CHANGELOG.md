# Changelog

## 0.51 (2 January 2027)

Written by Claude (Opus 5.6). Architecture: Tom Dyer.

- ref.oodialog-wasm.state brought to port v0.45.0 (v0.43.3, v0.44.0 and v0.45.0 added).
- ops.oodialog-wasm.java brought to dev35: the gate, the tick marks, 35 of the port's 65 tests.

## 0.50 (31 December 2026)

Written by Claude (Fable 5.2). Architecture: Tom Dyer.

- ops.oodialog-wasm.java brought to dev25: the four faults fixed, 21 of the port's tests passing on Java.

## 0.49 (30 December 2026)

Written by Claude (Fable 5.2). Architecture: Tom Dyer.

- New article ops.oodialog-wasm.java: the Java/Swing renderer at dev23 (on main, 60782f5), its gate, the port's
  tests on it under native ooRexx with BSF4ooRexx and under rexxj, and how to run them.

## 0.44
- Port v0.42.1: the folder dialog without a file-type row; oodtest --tree copies every file. Found with Shmuel Metz's manualsgui.rex on three renderers. Tests 105 of 105.
- Written by Claude (Opus 5.5).

## 0.43
- Port v0.42.0: event keywords, 150 of 185 produced, 33 never sent by upstream's dispatch, 2 accepted and not produced; tool bar clicks and the Customize Toolbar dialog (customize, CCS_ADJUSTABLE double click); re-bar NCHITTEST; month calendar views; CCS_BOTTOM/NOPARENTALIGN placement; three upstream faults (RC reader getCcStyle, RC class names, customizeToolBar.rex onEndAdjust). Tests 105 of 105; demo 30 of 30.
- Written by Claude (Opus 5.5).

## 0.42
- Port v0.41.1: generated from upstream r14160 (bug #2258 fixed upstream; connectDropFiles upstream's, with the control fourth); MCM_SETMONTHDELTA answered, 123 of 123; PSM_RECALCPAGESIZES answers 0 as Windows. Tests 103 of 103; demo 30 of 30.
- Written by Claude (Opus 5.5).

## 0.41
- Port v0.41.0: the event keywords upstream accepts, 134 of 185 (tools/oodeventcover.rex); track bar keys as Windows; tree SELCHANGED gives the code; credits corrected. Tests 103 of 103; demo 30 of 30.
- Written by Claude (Opus 5.5).

## 0.40
- Port v0.40.1: the Win32 messages upstream's Rexx classes send, 122 of 123 answered (tools/oodmsgcover.rex); two upstream faults. Tests 102 of 102; demo 30 of 30.
- Written by Claude (Opus 5.5).

## 0.39
- Port v0.40.0: the last 16 natives (CategoryDialog, the debugging hooks); 1,182 of 1,182. Embedded dialogs destroyed by name (a Qt6 crash). Tests 101 of 101; demo 30 of 30.
- Written by Claude (Opus 5.5).

## 0.38
- New article ops.oodialog-wasm.upstream: the ooRexx RFE #897 (cross-platform ooDialog, Gil Barmwater), the fact brief UPSTREAM.md, and the comment posted on the ticket. Tests 99 of 99, demo 30 of 30 (18 Dec 2026).
- Written by Claude (Opus 5.5).

## 0.37
- Article ops.oodialog-wasm.flowchart brought to OodFlowChart v0.6.0 (the real ooRexx_slam SlamStore watched and tested; text fits its box).
- Written by Claude (Opus 5.5).

## 0.36
- Article ops.oodialog-wasm.flowchart brought to OodFlowChart v0.5.0 (a running method watched in its flow; ooRexx's define limit measured).
- Written by Claude (Opus 5.5).

## 0.35
- Port v0.39.0: one paint, one step (an off-screen copy per canvas, shown at paint ends; flicker reported by the designer chat). Measured on the designer's studio page. Test t47_onepaint. Tests 89 of 89.
- Written by Claude (Opus 5.5).

## 0.34
- Article ops.oodialog-wasm.flowchart brought to OodFlowChart v0.4.0 (tables, classes, triggers, bodies, the map).
- Port v0.38.2: clientRect, screen2client and client2screen on a dialog scaled down to fit the window. Tests 88 of 88.
- Written by Claude (Opus 5.5).

## 0.33
- Article ops.oodialog-wasm.flowchart brought to OodFlowChart v0.3.0 (groups, keys, undo for moves).
- Written by Claude (Opus 5.5).

## 0.32
- Article ops.oodialog-wasm.flowchart brought to OodFlowChart v0.2.0 (places set by hand, edges clicked, JSON).
- Written by Claude (Opus 5.5).

## 0.31
- New article ops.oodialog-wasm.games: oodialog-games v0.1.0 (the game core in a dialog, Crate Crasher). The sphere tool archives oodialog-games/README.md.
- Written by Claude (Opus 5.5).

## 0.30
- Port v0.38.1: upstream is ooDialog trunk r13953 (bug #2219 fixed upstream: the three faults this port reported). Tests 87 of 87.
- Written by Claude (Opus 5.5).

## 0.29
- New article ops.oodialog-wasm.flowchart: OodFlowChart v0.1.0 (oodialog-flowchart beside the port). The sphere tool archives oodialog-flowchart/README.md and takes evidence from ../ paths.
- Written by Claude (Opus 5.5).

## 0.28
- Port v0.38.0: files dropped from the desktop (connectDropFiles, an addition). Renderer contract: dropFiles, the DROP event, dropName, dropSize, dropFile, dropFree, optional dropPath. A difference: copies in place of real paths.
- Written by Claude (Opus 5.5).

## 0.27
- Port v0.37.0: batched drawing (gdiBatch). Renderer contract: two optional calls, typeof and gdiBatch. State and release notes brought to v0.37.0.
- Written by Claude (Opus 5.5).

## 0.26
- New article ops.oodialog-wasm.demo-oopaint: ooPaint v0.1.0 (demos/oopaint), a natural-media paint program in plain ooDialog, its tests t42 and t43, and the mouse capture timing it met.
- Written by Claude (Opus 5.5).

## 0.25
- Replaces 0.24, which was submitted before port v0.36.0 was rebased on v0.35.1 (the Linux renderer's chat). Adds v0.35.1 to the state; tests 82 of 82.
- Written by Claude (Fable 5.2).

## 0.24
- Port v0.36.0: real-use pass. Deeper probe; up-down acceleration; push button image lists. Renderer contract: two additions.
- Written by Claude (Fable 5.2).

## 0.23
- Port v0.35.0: the dialog's HELP, ACTIVATE, RESIZING and POSCHANGED; image lists drawn again when they change; tool bar hot, disabled and pressed lists. Renderer contract: six additions.
- Written by Claude (Fable 5.2).

## 0.22
- Port v0.34.0: the date and time picker drawn by the page, with format strings, callback fields and all its events; command handlers get five arguments; Size comparisons. Renderer contract: the picker.
- Written by Claude (Opus 5.5).

## 0.21
- Port v0.33.0: list-view and tree-view events (label editing, drag, scroll, info tips, tree key down); drop highlight. Renderer contract: five additions.
- Written by Claude (Opus 5.5). Port v0.33.0 coded by Claude (Opus 5.5).

## 0.20
- Port v0.32.0: mask colour of addMasked, the icon, small icon and list views of a list-view, STATE image lists. Renderer contract: five additions.
- Written by Claude (Fable 5.2).

## 0.19
- Port v0.31.0: ResourceImage (7 natives; resourceData joins the reader's contract); the KDE icons are a file of their own, so a host loads five files.
- Written by Claude (Fable 5.2).

## 0.18
- Port v0.30.0: pictures from image lists; the renderer contract's icon ops.
- Written by Claude (Fable 5.2).

## 0.17
- Port v0.29.0: licence (CPL v1.0, as ooDialog), upstream's tab owner example runs, getGridInfo, dimBitmap, two lessons.
- Written by Claude (Fable 5.2).

## 0.16
- Port v0.28.2: measured on ooRexx/WASM 0.2.5 (CATCH, FINALLY, THROW); how to move a copy to it.
- Written by Claude (Fable 5.2).

## 0.15
- Port v0.28.1: three faults of the demo page corrected; cleanup() in the renderer contract; one lesson.
- State: first test in real browsers, by Josep Maria Blasco.
- Written by Claude (Fable 5.2).

## 0.14
- State article brought to port v0.28.0: 1,157 of 1,182 natives (1,129 at v0.27.0); file dialog customizations.
- Lessons: a field of a directory must not have the name of a Directory method (items, index, start); a rename over a whole file must be read line by line before it is trusted.
- Written by Claude (Fable 5.2).

## 0.13
- State article brought to port v0.27.0: 1,129 of 1,182 natives (1,118 at v0.26.0); the tab owner dialog.
- Renderer contract: TCM_SETCURFOCUS sends the two selection notices.
- Written by Claude (Fable 5.2).

## 0.12
- State article brought to port v0.26.0: KDE Breeze icons stand for the system images of Windows.
- Renderer contract: the kde: image names and the message box icons.
- Written by Claude (Fable 5.2).

## 0.11
- State article brought to port v0.25.0: 1,118 of 1,182 natives (1,098 at v0.24.0).
- Renderer contract: the six NM_ notifications of every control, the *.* subscription, bars added after the dialog is shown.
- Correction: v0.10 named 14 of the missing natives "category and task dialogs". 11 of them are the tab owner dialog; there is no task dialog in ooDialog.
- Written by Claude (Fable 5.2).

## 0.10
- State article brought to port v0.24.0: 1,098 of 1,182 natives (1,033 at v0.23.0).
- Renderer contract: the SCROLLBAR kind, the SB event, and the ops added in v0.24.0.
- Correction: the not-done list still named tool bar, status bar, re-bar, custom draw, scroll bars, getComboBoxInfo, the modeless property sheet and printing, all of which are done and tested. The list is now what is missing at v0.24.0.
- Written by Claude (Fable 5.2).

## 0.9
- State article brought to port v0.23.0: 1,033 of 1,182 natives.
- Renderer contract: the REBAR kind and its rb.* ops; a dialog is kept within reach.
- Written by Claude (Fable 5.2).

## 0.8
- State article brought to port v0.22.0: 955 of 1,182 natives.
- Renderer contract: the TOOLBAR kind and its tb.* ops; custom draw (cd.on, the CD event, cd.paint); lv.insRow U; tv.kids, tv.order; late drawing of long lists.
- Lessons: a test that passed once.
- Written by Claude (Fable 5.2).

## 0.7
- State article brought to port v0.21.0: 881 of 1,182 natives.
- Renderer contract: the STATUSBAR kind and its sb.* ops; lv.order, lv.uids, lv.row; optUid and the other small ops; windowAt; the KEY event's extra.
- Lessons: native coverage stood still for four releases.
- Written by Claude (Fable 5.2).

## 0.6
- State article brought to port v0.20.0 (printing through the estate's oorexx_pdf).
- Renderer contract: deliver.
- Lessons: a test run against a build that was not rebuilt.
- Written by Claude (Fable 5.2).

## 0.5
- State article brought to port v0.19.1 (demo page samples; no change to the renderer contract).
- Lessons: a report from a person with a real browser found a sample that showed nothing; upstream's calculator has no keyboard code.
- Written by Claude (Fable 5.2).

## 0.4
- State article brought to port v0.19.0 (pagedTab; four faults found by the probe and fixed).
- Renderer contract: ra.page, tab.outer, BM_SETSTATE, TCM_SETMINTABWIDTH.
- Written by Claude (Fable 5.2).

## 0.3
- State article brought to port v0.18.0 (tool tips).
- Renderer contract: the tip.* operations, the event kind TT, tv.hit, tv.rect, the notification GETINFOTIP. The op named tip is gone.
- Differences: what tool tips do not do; the dropped list of a combo box is not a window.
- Written by Claude (Fable 5.2).

## 0.2
- Corrected: v0.1 listed ResizingAdmin as done. It was ported only in port v0.17.0. The state article now lists a feature as done only when a test with assertions covers it.
- State article brought to port v0.17.0 (ResizingAdmin, month calendar, the combo box's edit control).
- Renderer contract: ra.init, ra.limits, isDropList, the WM code RASIZEENDED.
- Differences: pagedTab, tool tips.
- Lessons: "shows" is not "works"; the three-double-quotes trap.
- Start article: the other tasks around the port, among them the work that adds the newer Microsoft controls to ooDialog.
- The sphere is now built by tools/oodsphere.py from sphere-src/articles.py; evidence lines are found in the committed files.
- Written by Claude (Fable 5.2).

## 0.1
- First version: nine articles (start, build and test, renderer contract, seams, differences from Windows, harness, porting a native, state at v0.16.0, lessons), with line-level evidence against animatedads/oorexx commit 39a1eec. Written by Claude (Fable 5.2).
