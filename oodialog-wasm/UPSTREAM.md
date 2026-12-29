# ooDialog on WASM and Qt6: what is offered to ooRexx

Facts for whoever writes and reviews the RFE (Tom Dyer offered the work on
ooRexx-devel on 18 December 2026; Gil Barmwater is expected to write the
RFE). This page states what exists, what it was tested on, and what the
ooRexx project would have to decide. It is not the RFE.

- **Architecture:** Tom Dyer.
- **Code:**
  - ooDialog/WASM: Claude (Opus 5.5), with Claude (Fable 5.2) for some
    releases (see README.md).
  - Qt6 renderer: Claude (Opus 5.5) and Claude (Fable 5.2), in a chat of
    its own (`oodialog-qt6/`, Rasen Falcon sphere `oodialog_linux_qt6_gopher_sphere`).
  - ooRexx/WASM runtime: Josep Maria Blasco, on Tom Dyer's original
    WebAssembly port.
- **Written by:** Claude (Opus 5.5), 18 December 2026.

## What it is

Upstream ooDialog is about 11,700 lines of Rexx classes over a Windows DLL
(about 104,000 lines of C++), joined by 1,197 native entry points.

Both ports keep upstream's Rexx classes **unchanged** and replace only the
DLL. A generator (`tools/oodgen.rex`) reads upstream's `*.cls` from an SVN
checkout and points every `external "LIBRARY oodialog fn"` at a native layer
written in ooRexx (`src/oodWeb.cls`). That layer keeps the state the DLL kept,
and sends drawing and window work to a **renderer**:

| Renderer | Where | What it is |
|---|---|---|
| Browser | ooRexx/WASM, in the page | `src/oodialog-web.js`: dialogs and controls as DOM, drawing on canvases, Win32-style messages and WM_COMMAND events |
| Qt6 | Linux, native ooRexx | `oodialog-qt6/native/oodqt.cpp`: a C++ library, Qt on a thread of its own, every control a Qt widget; `oodialog-qt6/src/js.cls` puts it behind the same messages |

Windows is not touched: Windows keeps the real ooDialog DLL. A program that
runs on Windows ooDialog runs on these with no change to its source, as far
as the tests below reach. Existing programs keep `::requires "ooDialog.cls"`.

## How much of ooDialog

- The generated classes call 1,182 natives (`dist/natives.txt`); a few more
  of upstream's are replaced by plain Rexx in `src/patches.txt`.
- The layer provides **all 1,182** (since port v0.40.0, 19 Dec 2026; the last 16 were the
  deprecated CategoryDialog's and the developers' debugging hooks).
- Events: of the 185 keywords of upstream's connectXxxEvent tables, 150 are
  produced; 33 are accepted and never sent, because upstream's dispatch passes
  them to no method (or the control sends no such notice), as on Windows; 2 are
  accepted and not produced (re-bar AUTOBREAK, button DROPDOWN) (port v0.42.0).
- `winsystm.cls` is Windows itself rather than ooDialog. Of it, WindowsClipboard
  is provided on the renderer's clipboard, and RexxUtil's SysIni on .ini files
  (the Qt6 chat's files; port v0.43.0). From port v0.43.1 the file also has the
  Qt6 chat's WindowsManager, WindowObject and MenuObject over AT-SPI on D-Bus,
  for Linux desktops; a browser has no such service. Out of scope: the
  registry, Program Manager, the event log, and OLE.
- Upstream's sample sweep: on Qt6, 99 of upstream's 122 example programs show
  their dialogs. Of the other 23, 20 stop on `winsystm.cls` or OLE (Qt6
  sphere v0.16).

## What it was tested on

| | Browser (ooRexx/WASM 0.2.5, headless Chromium) | Qt6 (Linux) |
|---|---|---|
| Own tests, with expected output | 118 of 118 on each of Chromium, Firefox and WebKit, including printing (run 29 Dec 2026, port v0.43.2) | 88 of 88, offscreen and on X (Xvfb, xcb), renderer v0.21.0 against port v0.36.0/v0.37.0 (Qt6 sphere v0.16) |
| Demo page | 30 of 30 samples show a dialog, stop and leave nothing (19 Dec 2026, Chromium; also at a phone's width) | (no page) |
| A physical display | not yet | 13 of 13 on Tom's own desktop (kit 0.4, 10 Dec 2026) |
| Windows | not applicable: Windows keeps the real DLL | not applicable |

The tests drive the dialogs as a user would: clicks, keys, drags and drops,
pixels read off the canvas. Upstream's own example programs, unchanged and
run from an upstream checkout, are among them.

Since v0.43.0 the whole suite also runs on Firefox and WebKit (Playwright's
builds, headless): 118 of 118 on each of the three (29 Dec 2026, port v0.43.2).

Not yet: a real phone; the ooRexx Playground itself; Safari itself (WebKit
here is Playwright's Linux build); any browser on Windows or macOS.

## Upstream faults found on the way

The port reported three faults in upstream ooDialog. Josep Maria Blasco fixed
them in trunk r13953 (bug #2219):
- `EventNotification.cls`: a `return` after `reply`;
- `userStringDTP.rex`: leading zeros;
- `oovideo.rex`: a header comment that did not parse.

The port was then generated from r13953.

Two more, found on 19 December 2026 (they failed on Windows too), reported as
bug #2258 and fixed by Josep Maria Blasco in trunk r14160, with a test in
test/trunk r14161:

- `Edit~undo`, `Edit~canUndo` and `PropertySheetDialog~recalcPageSizes` ended
  in `!= 0`; in ooRexx `!` is a symbol, so the three always answered .false.
  (`recalcPageSizes` still answers .false: Windows answers 0 to
  PSM_RECALCPAGESIZES.)
- `MonthCalendar~setMonthDelta` sent `self~MCM_SETMAXTODAYWIDTH`, which no
  class defines, for `MCM_SETMONTHDELTA`.

The port is now generated from r14160, which also makes `connectDropFiles`
upstream's.

Three more, found on 21 December 2026 while running upstream's
`controls/ToolBar/customizeToolBar.rex` (not yet reported; they are in the
current trunk):

- `DynamicDialog~getNamedCtrlStyle`, the RC reader, calls `self~getCcStyle`
  for a re-bar, a status bar and a tool bar (DynamicDialog.cls lines 998, 1023,
  1042); the method is named `getCcCtrlStyle` (line 926). RcDialog stops on any
  .rc file with one of those controls. The port adds a `getCcStyle` that
  forwards (`src/patches.txt`).
- The RC reader takes a tool bar, re-bar and status bar only by the macro
  names `TOOLBARCLASSNAME`, `REBARCLASSNAME` and `STATUSCLASSNAME` (lines 657,
  706, 712); for the other controls it also takes the class's own name, such
  as `"SysListView32"`. Upstream's own `customizeToolBar.rc` writes
  `"ToolbarWindow32"`.
- `customizeToolBar.rex`: `onEndAdjust` takes `use arg id, tb`, but the DLL
  sends ENDADJUST with `(id, code, toolBar)` (tbnSimple, oodToolBar.cpp), so
  `tb~buttonCount` is sent to the notification code. One of the two is wrong;
  the documentation would say which.

## Licences

- **The ports' own files:** Common Public License v1.0, the licence of ooRexx
  and ooDialog, by Tom Dyer's decision of 3 December 2026. Their copyright
  line is "Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project"
  (Tom Dyer, 10 December 2026). The rest of upstream's header is kept,
  including its clause on the Rexx Language Association's name.
- **System images:** KDE Breeze icons, LGPL-3.0-or-later, kept as separate
  files with their notices; never embedded in CPL files (Tom Dyer,
  3 December 2026).
- **The ooRexx/WASM runtime** (Josep Maria Blasco's, `npm i oorexxwasm`):
  CPL and Apache 2.0, as its release states. It is not part of this offer.
- **polygon-clipping** (MIT): loaded by the runtime's `rexx.js`, so it comes
  with the runtime, not with the port.

## What it needs to build and test

- **Browser:**
  - Node 22 and `npm i oorexxwasm`, with the `oorexxwasm-web` release files;
  - an upstream ooDialog checkout;
  - `rexx tools/oodbuild.rex`.
  - The test tools (`tools/oodtest.py`, `oodsuite.sh`, `ooddemo.py`) are
    Python with Playwright, driving Chromium.
- **Qt6:**
  - Qt 6 (base, plus the SVG plugin for SVG images), CMake and a C++
    compiler;
  - native ooRexx;
  - its runner `tools/oodqt_test.rex` is ooRexx.

Two more, found on 29 December 2026 by the Qt6 chat (not yet reported; at
trunk r14451; they fail on Windows too). The report is
`notes/upstream-bug-trackbar-20261229.txt`:

- `TrackBar~selRange` reads a Directory's START index as `sr~start`, which is
  Object's own method, and raises 88.901 (DialogControls.cls line 1030).
- `TrackBar~setSelEnd` sends `min`, a variable that is not set; its argument
  is `max` (line 1034).

The port patches both from v0.43.2 (`src/patches.txt`, test `t59_trackbarsel`).

## How upstream builds ooDialog (Josep Maria Blasco, bug #2258, 19 Dec 2026)

ooDialog is part of the normal Windows build, with CMake. `ooDialog.cls` is
not a source file: the build makes it from about twenty smaller class files
by running `build_ooDialog_cls.rex` (in extensions/platform/windows/oodialog)
with the interpreter just built. The port's generator (`tools/oodgen.rex`)
reads the same class files. A trap: CMakeLists.txt spells one variable two
ways (`oodialog_source_classFiles` and `oodialog_source_classfiles`), so CMake
does not know `ooDialog.cls` depends on them; until that is fixed, delete
`ooDialog.cls` from the build's bin directory after changing a class file.

## What the ooRexx project would have to decide

These are the project's calls, not the offer's:

1. **Where it lives.** Beside ooDialog in SVN, as parts of it or as a project
   of its own. The browser renderer is one JavaScript file; the Qt6 renderer
   is a C++ library with its own CMake.
2. **Copyright holder.** The files name Tom Dyer, Rasen Falcon, Alchemy
   project. Files contributed to ooRexx usually name the Rexx Language
   Association. That is for Tom and the RexxLA to settle.
3. **Tooling.**
   - The browser tests are Python with Playwright and need Node. If the
     project wants Rexx-only tooling, the test runner would need porting; the
     tests themselves (`.steps` files and expected output) don't change.
   - The Qt6 runner is already ooRexx.
4. **Release.** On ooRexx-devel on 17 December, one reply was reluctant to
   release features that have not been tested "in the wild" for a couple of
   months. These ports are weeks old. Their tests are automated, plus Tom's
   own desktop run of the Qt6 kit; outside use so far is the public designer
   demo.
5. **The runtime coupling.**
   - The browser port is built and tested on ooRexx/WASM 0.2.5. Josep Maria
     Blasco keeps that runtime; changes to it are his.
   - A new runtime release means rerunning the suite. The port also runs,
     unchanged, on 0.2.4.
6. **Maintenance.** Upstream ooDialog changes have reached the port by
   regenerating from SVN: from r13513 to r13953, the generated `ooDialog.cls`
   differed by one line. Whoever maintains it would regenerate and rerun the
   tests on each upstream change.
7. **The additions.** Beyond upstream's classes, the port adds some things:
   - `connectDropFiles`: files dropped from the desktop. The same methods
     are being proposed for upstream Windows ooDialog by the Designer's lane,
     and the port will follow whatever names upstream settles on;
   - a file dialog that works on the browser's file system;
   - printing (`oodPrint.cls`): the program makes a PDF with the Alchemy
     PDF writer, and the page offers Print, Open and Save. ooDialog itself
     has no printing classes.

   They sit apart from upstream's classes (`--@add` in `src/patches.txt`,
   `src/oodExtras.cls`, `src/oodPrint.cls`), and could be left out of a
   first contribution.

## Where it is now

- **Code:** github.com/animatedads/oorexx. The ooDialog/WASM work is in
  `oodialog-wasm/`, the Qt6 renderer in `oodialog-qt6/`.
- **Pull requests:** #7 to #17 (up to port v0.40.0) were merged into main on
  19 December 2026, and #24 (port v0.40.1 to v0.42.1, including #18, #20 and
  #23) on 22 December 2026. Main carries layer v0.42.1, with Qt6 renderer
  v0.29.0 (#25).
- **Documentation:** this folder's README.md (every release, every
  difference from Windows, every known fault) and `oodialog-qt6/README.md`;
  spheres `oodialog_wasm_gopher_sphere` and
  `oodialog_linux_qt6_gopher_sphere` on Rasen Falcon.

Claude (Opus 5.5)
