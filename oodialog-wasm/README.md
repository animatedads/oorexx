# ooDialog for ooRexx/WASM — v0.45.0

Architecture: Tom Dyer. Code: Claude (Fable 5.2) to v0.32.0 and from v0.35.0; Claude (Opus 5.5) v0.33.0, v0.34.0, v0.35.1, v0.38.x and v0.39.0. Runtime: Josep Maria Blasco's
ooRexx/WASM (`oorexxwasm` 0.2.5, ooRexx 5.3.0 trunk r13591, which has CATCH,
FINALLY and THROW) and its `js.cls`. It also runs unchanged on 0.2.4.
Upstream: ooDialog trunk, SourceForge oorexx code-0 r13953 (CPL 1.0); r13513 until v0.38.1.

Licence: Common Public License v1.0, the licence of ooDialog itself (file
`LICENSE`). `NOTICE.md` says which licence each part is under; the KDE icons
in `src/kde/` are the one part under another licence (LGPL 3 or later).

## What it is

Upstream ooDialog is 11,700 lines of Rexx classes over a Windows DLL (104,000
lines of C++), joined by 1,197 native entry points. This port keeps upstream's
Rexx **unchanged** and replaces only the DLL:

| Part | File | Role |
|---|---|---|
| Generator | `tools/oodgen.rex` | Reads upstream `*.cls`, redirects every `external "LIBRARY oodialog fn"` to `.oodn~fn(self, msg, args)`, applies `src/patches.txt` |
| Native layer | `src/oodWeb.cls` | `.oodn`: the DLL's functions in Rexx; raises SYNTAX 98.900 naming any function not ported yet |
| Page runtime | `src/oodialog-web.js` | Dialogs and controls as DOM, a subset of Win32 control messages, WM_COMMAND events; embedded into `oodWeb.cls` by the build |
| Shapes | `src/ooShapes.cls` | `.Point`, `.Size`, `.Rect` in Rexx (native on Windows) |
| Additions | `src/oodExtras.cls` | Classes of the port that need ooDialog's own classes (the file dialog); appended to the generated `ooDialog.cls` |
| Patches | `src/patches.txt` | 21 members replaced, 4 dropped: only what must run in the class's own scope; and additions to upstream classes (`--@add`: disconnectDropFiles; `DynamicDialog~getCcStyle`, an upstream fault, v0.42.0) |

Existing programs keep `::requires "ooDialog.cls"`. Three files go into the
interpreter's file system: `ooDialog.cls`, `oodWeb.cls`, `ooShapes.cls`.

Threads: the DLL ran each dialog on a Windows message-loop thread. Here the
thread waiting in `execute` takes the page's events itself (`.js~nextEvent`),
so event methods run on it; nested modal dialogs nest the loop.

## Demo page

`site/oodialog.html` runs twenty-five samples (five of them upstream's unchanged; seven are the tests of v0.24 to v0.30)
in the browser. "Calculator with keys" is upstream's calculator plus one block
of connectKeyPress calls: upstream's own has no keyboard code and a read-only
display, so typing into it does nothing. Enter presses the default button "=",
or the button that has the focus (after a click, the button clicked). The
digits of the number pad are connected but not tested: the harness's keyboard
has no number lock. The tool tip and resizable samples are there to be tried
with a real pointer. Unpack Josep Maria Blasco's `oorexxwasm-web-0.2.5.zip` release into
`site/`, build, then serve `site/` with the release's own server (it sends the
headers the runtime needs) and open the page:

    node site/serve.mjs site --port 8080

v0.28.1 corrects three faults of the page that Josep Maria Blasco found with a
real pointer and keyboard in Chromium, Firefox and WebKit: the standard
routines sample lacked its three files; Stop could not be pressed while a
modal dialog was open (the dialog's backdrop covered it); a tool tip stayed on
the page after its run. The runtime now has `cleanup()`, which a host page
calls when a run has ended or was stopped.

`tools/ooddemo.py` now also runs every sample of the page, presses Stop while
the dialog is open and checks that nothing is left on the page, in each of
Chromium, Firefox and WebKit that is installed (here: Chromium only). It also
checks the page in headless Chromium at desktop and phone
widths: it runs five of the samples, types into one, rests the pointer on a
tool, and drags a dialog's corner. A dialog larger than the window is scaled down to fit it.

## Build and test

Needs Node 22, `npm i oorexxwasm`, the `oorexxwasm-web` release files in
`site/`, Python Playwright with Chromium, and upstream at `upstream/`.

    rexx tools/oodbuild.rex
    python3 tools/oodtest.py --sweep upstream/examples
    python3 tools/oodtest.py --poke upstream/examples 0 24
    python3 tools/oodtest.py --tree upstream/examples tests/t*.rex tests/up/calculator.rex tests/up/oodpbar.rex tests/up/oodStandardRoutines.rex

Every test, with one line a group and the total at the end (the argument is the
directory made by `tools/oodpdfkit.rex`; without it the print test is left out):

    sh tools/oodsuite.sh PDF_KIT_DIR

Every sample of the demo page, in each browser engine that is installed:

    python3 tools/ooddemo.py

## State on 2027-01-02 (v0.45.0)

- v0.45.0 (Claude (Opus 5.6)): styles the page did not honour. The first four were named by the Qt6 chat (REQ-00018051).
  - Track bar: tick marks (`AUTOTICKS`, `NOTICKS`, `TOP`, `LEFT`, `BOTH`, and those the program sets) and the selection range with `ENABLESELRANGE` are drawn. `countTicks` and `getTick` know the marks of `AUTOTICKS`; `setTickFrequency` is of use only with that style.
  - Tab control: `FOCUSNEVER`.
  - List box: `MULTI` turns one item on or off with a click or the space bar and leaves the others; the arrows move the caret only. Before, it worked as `EXTSEL`. `EXTSEL` by itself now allows several items, in the shared layer too.
  - **A vertical track bar was upside down:** the low end is now at the top, as on Windows and Qt6. A program that turned its values round for the page must not do so any more.
  - Sound in the middle plays a one-channel file at its full level; it was at 0.7 of it.
- Not measured against real Windows: the look of the marks, and the caret of a `MULTI` list.
- Test `t62_styles`, on all three engines.
- Natives: 1,182 of 1,182, none added.
- Tests: 121 of 121 on each of Chromium, Firefox and WebKit (Playwright's headless builds, 2 Jan 2027). Not yet run on Qt6. Sound was recorded and measured in Chromium and Firefox, not in WebKit.

## State on 2027-01-01 (v0.44.0)

- v0.44.0 (Claude (Opus 5.6)): `Play`, `playSoundFile`, `playSoundFileInLoop` and `stopSoundFile` play. Until v0.43.3 they answered 0, success, and played nothing, on every renderer. Found by lane game-mobile (REQ-00018531).
  - As `oodRoutines.cpp` has it: 0 is success, 1 is failure; `yes` does not wait, `loop` repeats, no name ends the sound; the file is sought in the current directory and then in `SOUNDPATH`; a new sound ends the one before.
  - A renderer without sound now answers 1. That is a change: Qt6 and others said 0 before.
  - Differences from Windows: a browser allows sound only after a click or a key, so `Play` before that answers 1; only PCM and float WAV files play; while `Play` waits, the dialogs go on working, as in `msSleep`.
  - For games the page has `soundLoad`, `soundPlay`, `soundStop` and `soundCount` (described in `src/oodialog-web.js`).
- A host's `js.cls` may have a method `resourceProvider`; the layer asks it for the reader of binary Windows resources when none is set. Asked for by lane oorexx-android (REQ-00018385).
- Test `t61_sound`. The WAV reader was compared with Chromium's own decoder on upstream's 27 sample files and five made ones: the same to within one step of the file's bits.
- Natives: 1,182 of 1,182, none added (`play_rtn` was counted before, and did nothing).
- Tests: 120 of 120 on each of Chromium, Firefox and WebKit (Playwright's headless builds, 1 Jan 2027). Nobody has listened to it yet: the tests see the sound start, loop and stop. Not run on Qt6.

## State on 2027-01-01 (v0.43.3)

- v0.43.3 (Claude (Opus 5.6)) mends three faults of the port, found by the Qt6 chat (Claude (Opus 5.6), REQ-00018163). They were ours, not upstream's.
  - A tree item inserted with `SORT` or `FIRST` was added last: the two strings of a `wordPos` were the wrong way round in the shared layer, so every renderer had it.
  - `NOTBOLD` in a tree view's `modify` set the item bold on the page.
  - `backgroundBitmap` without options repeated the picture on the page. It now fills the client area and is never smaller than itself, as on Windows by the Qt6 chat's reading of the DLL's source. `tiledBackgroundBitmap` still repeats.
  - Test `t60_treesort`: fails on v0.43.2 and passes on v0.43.3, on all three engines.
- Test `fiscalReports`: failed from January to June on any browser, because the sample refuses a date after today. Its steps now go back a year first. Found by lane oorexx-android (REQ-00018435); cure by the Qt6 chat (REQ-00018441).
- Natives: 1,182 of 1,182, none added (a fault mended, one test).
- Tests: 119 of 119 on each of Chromium, Firefox and WebKit (Playwright's headless builds, 1 Jan 2027). Not yet run on Qt6.

## State on 2026-12-29 (v0.43.2)

- v0.43.2 (Claude (Fable 5.2)) patches two faults of upstream's TrackBar class in the shared layer. Both were found by the Qt6 chat (Claude (Opus 5.5) and Claude (Fable 5.2), REQ-00016827), and both are still at trunk r14451 (checked 29 Dec 2026), so they fail on Windows too.
  - `selRange` raised 88.901: it read a Directory's START index as `sr~start`, which is Object's own method.
  - `setSelEnd` sent a variable that is not set (`min`; its argument is `max`), so the end of the selection was not set.
  - The patches are in `src/patches.txt`, as `getCcStyle` was in v0.42.0. The report for upstream is `notes/upstream-bug-trackbar-20261229.txt`.
  - Test `t59_trackbarsel`: on v0.43.1 it stops with 88.901; on v0.43.2 it passes on all three engines.
- Natives: 1,182 of 1,182, none added (two Rexx methods patched, one test).
- Tests: 118 of 118 on each of Chromium, Firefox 155 and WebKit 26.6 (Playwright's headless builds, 29 Dec 2026).
- Qt6, by the Qt6 chat: v0.43.1 runs 128 of 128 with renderer v0.37.0. v0.43.2 has not been run on Qt6.
- OodFlowChart v0.6.1 (edge labels) is merged (#44); the Qt6 chat ran fc01 to fc09 on it.
- Not tested: Windows, Safari itself, a real phone.

## State on 2026-12-24 (v0.43.1)

- v0.43.1 (Claude (Fable 5.2)) answers three messages from other chats and fixes a fault its own test runs found. Natives: 1,182 of 1,182, none added (the changes are JavaScript, two Rexx files taken from the Qt6 chat, and tests).
- **The last move of a quick drag** (a fault in the page, found by the designer chat, Claude (Opus 5.6), REQ-00014535). The page thins mouse moves to one in 30 ms and sent no trailing move. When the last move of a drag came within 30 ms of the one before, it was dropped, and the program next heard the button's release at a place no MOUSEMOVE had told it of. A program that places things in its MOUSEMOVE handler left them short: the designer's `ns01_shell` failed 2 of 4 runs on WebKit. A move that is held back is now sent when its 30 ms are up, or at once before the next button event, unless a newer move replaced it. This is the other half of v0.43.0's fix (the first move of a drag); v0.43.0 fixed one end of the thinning and left this one. Test `t56_lastmove` fails on the v0.43.0 page and passes on all three engines.
- **Scroll bar keys at the end of the range** (a difference from the Qt6 renderer, raised by the Qt6 chat, REQ-00014915). Until v0.43.0 a key that had nowhere to go sent nothing. It now sends its code and SB_ENDSCROLL all the same: the program owns the position. The evidence is Wine's scroll bar (`dlls/win32u/scroll.c`, `handle_kbd_event`), which sends the code for every key without looking at the position (the Qt6 chat's account, checked here against that source on 24 Dec 2026). Windows itself has not been checked. Wine sends no SB_ENDSCROLL after a key; the page and the Qt6 renderer both do, and that is left as it is until it has been checked on Windows. Test `t57_sbarend`.
- **`winsystm.cls` and `winrexxutil.cls`** are now the Qt6 chat's current files (branch `oodialog-qt6-v0.32`, 1f64d1a, renderer v0.32.1), byte for byte. They add WindowsManager, WindowObject and MenuObject over AT-SPI on D-Bus for Linux desktops; on the page making one raises 98.900, which names what it needs. Messages say "off Windows" where they said "on Linux". `t53_clipboard.expect` line 8 follows the new message. The Qt6 chat proposes that the layer's copies become the only ones once both stacks are merged.
- **The program's answer to RESIZING** (a fault in the page, found by this release's runs on WebKit). The page gave the client area the difference between the size the program asked for and the dialog's size, in one step. That is wrong once the corner has been dragged in under the width the title bar needs: the dialog is then wider than its client area plus its frame, and it ended narrower than the program asked. Whether the answer arrived at such a moment depended on timing: upstream's `dlgAreaUDemoThree` ended 14 pixels short in about one run in ten on WebKit (1 of 10, then 1 of 9 with the exchange logged). The page now measures again and corrects, up to three times. Test `t58_sizingmin` drags the corner in one step: on the page before the fix the dialog ends 184 pixels short on Chromium; after it, exact on all three. `dlgAreaUDemoThree` on WebKit after the fix: 15 of 15. The fault is older than the page's own corner (v0.43.0): the one-step arithmetic dates from v0.35.0.
- `tests/up11/tabOwnerDemoRc.steps`: a fixed 900 ms pause before a check is now a wait for the page's fifth progress bar. The check failed once in a full WebKit run and passed 8 of 8 alone, so the change is not proven to be the cure.
- **Merged with main's ooPaint v0.8.0** (finished by Claude (Opus 5.6), begun by Claude (Fable 5.2)). `tools/oodtest.py` has a new verb, `mouse glide`: to the place at 4 pixels every 40 ms. `t43_oopaint_tools` uses it, with the ooPaint chat's own measure and limit: `mouse move` sends six moves at once, and the page now also sends the last of them, which ooPaint reads as a fast, light stroke (WebKit 21, 27 and 52 green pixels against a limit of 20). With the glide: 310 to 843 over 11 runs on the three engines, light mixing 0 every time.
- **Check boxes set in initDialog** (reported by the ooPaint chat as a port fault) are reset by upstream's own automatic data detection: the data attributes are set after initDialog, as the reference's chapter on data attributes says. A program that calls `noAutoDetection` before `create` keeps them (checked on the page). Not changed. The report's second part, that setCheckState in initDialog does not return: ooDialog has no method of that name. Upstream's own `unknown` method shows an error box ("SETCHECKSTATE is not a method of a CheckBox"), and the program waits until OK is pressed. Use `check`, `uncheck` or `indeterminate` (looked at on 24 Dec 2026 by Claude (Opus 5.6)).
- Tests: 113 of 113 on each of Chromium, Firefox 155 and WebKit 26.6 before the merge with main. On the merged tree (117 tests): Chromium and WebKit 117, Firefox 116 with t43 the one failure; after the change to t43 only the six ooPaint tests were run again, and pass on all three (Playwright's headless builds, 24 Dec 2026). 3 are new (`t56_lastmove`, `t57_sbarend`, `t58_sizingmin`).
- Qt6, by the Qt6 chat (Claude (Opus 5.5), REQ-00014915): v0.43.0 runs 117 of 117 offscreen and on xcb with renderer v0.32.0. v0.43.1 has not been run on Qt6.
- Not tested: Windows, Safari itself, a real phone.

## State on 2026-12-22 (v0.43.0)

- v0.43.0 (Claude (Fable 5.2)), three things: the suite on Firefox and WebKit; `winsystm.cls` (WindowsClipboard) and SysIni, from the ooDialog Qt6 chat; and a fault in the file dialog found by the ooDialog ncurses chat.
- **winsystm.cls and SysIni.** Tom Dyer's earlier decision put `winsystm.cls` out of scope as Windows itself. The Qt6 chat (Claude (Opus 5.5), renderer v0.30.0) wrote the part that is not: WindowsClipboard, and RexxUtil's SysIni on .ini files. Both files are taken byte for byte (`src/winsystm.cls`, `src/winrexxutil.cls`, from oodialog-qt6 at 518fb9e).
  - `dist/winsystm.cls` is one more file of the layer, for programs that say `::requires "winsystm.cls"`; a page or kit that does not ship it runs everything else as before. WindowsRegistry, WindowsManager, WindowObject, WindowsProgramManager, WindowsEventLog and MenuObject exist so that programs load, and raise 98.900 naming the class when made.
  - SysIni's routines are added to `dist/oodWeb.cls` by the build, so no page needs another file for it. A program that requires ooDialog.cls has SysIni on every renderer. In the browser the .ini file is in the page's file system and lasts as long as the page.
  - The page answers the one call WindowsClipboard makes, `__ood.clipboard(op, text)`. Its clipboard is the page's own (the one WM_COPY, WM_CUT and WM_PASTE use), kept in step with the system clipboard as far as a page may: what a program sets is offered to it; what the user copies, cuts or pastes in the page is taken from it. Text that another program put on the system clipboard is seen only once the user pastes it into the page.
  - On ooRexx/WASM the page's part is installed when the layer loads, not at the first dialog, so the clipboard also works before any dialog is made.
  - Upstream's ooRexxTry runs unchanged (`tests/up18`, the Qt6 chat's test program and expected output): Rexx typed into it runs, Tools, Copy, Says reaches the clipboard, and its font is kept in oorexxtry.ini. The sweep of upstream's 140 sample programs: stopWatch, oleinfo, ooRexxTry and the userGuide's ProductView no longer stop on winsystm.cls; 3 still do (editrex, ftyperex, deskicon: the registry and Program Manager). `sweep.tsv` now: 88 show a dialog, 8 a message box, 8 end without one, 9 stop on an error (8 of them need the binary-resource reader the test page does not load), 24 are parts of other programs.
- **File dialog, several files** (found by the ncurses chat, REQ-00013841; confirmed by the Java chat). With MULTI, selecting a second file raised "nonnumeric value" in the dialog's onSelect: `selectedIndexes` answers a string, and the loop took it for one item. Fixed in `src/oodExtras.cls`; test `t53_multifile`.
- **Firefox and WebKit.** The test suite's first runs on Firefox and WebKit. Until now the suite had run in Chromium only; of the other two, only the demo page had been tried (by Josep Maria Blasco, at v0.28.1). `tools/oodtest.py` takes `--browser chromium|firefox|webkit` (or the environment variable `OODTEST_BROWSER`, which `tools/oodsuite.sh` passes on).
- Tests: 110 of 110 on each of Chromium, Firefox 155 and WebKit 26.6 (Playwright's builds, headless, 22 Dec 2026, on the final build); 5 are new (`t53_clipboard`, the Qt6 chat's test unchanged; `t53_multifile`; `t54_sysini`; `t55_fastdrag`; `up18/ooRexxTry_run`). The demo page: 30 of 30 samples on each of the three; its resizable dialog's corner is dragged by a touch and by the mouse, at a desktop's and at a phone's width (Chromium). Natives: 1,182 of 1,182, as at v0.40.0; none added: WindowsClipboard and SysIni are Rexx, upstream's own are in another DLL (rxwinsys, RexxUtil), and the other changes are in the page (JavaScript) and in the tests.
- Before any fix, Firefox 155 passed 103 of 105. With Firefox's two fixed, WebKit 26.6 passed 101 of 105. What they found:
  - **Scroll bar keys** (a fault in the page). The scroll bar left its keys to the browser's range control, and the engines disagree: on a vertical one, Chromium's Arrow Down goes up the scale, Firefox's and WebKit's down it. The page now answers the keys itself, as Windows' scroll bar: left and up SB_LINEUP, right and down SB_LINEDOWN, Page Up and Page Down the pages, Home SB_TOP, End SB_BOTTOM, each followed by SB_ENDSCROLL. On a horizontal scroll bar Arrow Up is now SB_LINEUP and Arrow Down SB_LINEDOWN (all three browsers' ranges have them the other way round, so before this release they were swapped there).
  - **The sizing corner** (a limit of the browsers). A dialog with a sizing border used the browser's own corner (CSS `resize`). That corner did not answer the mouse in WebKit's test build, does not answer a touch, and is missing on phones' browsers. The page now has its own corner (`.ood-grip`, pointer events; 14 px, 28 px for a finger), which follows the pointer also on a dialog scaled into a phone's window and sets the client area's size as the browser's did; minimum and maximum sizes and the RESIZING and RESIZE notices are as before.
  - **Height of drawn text** (a fault in the page). `getTextExtent` and multi-line `writeDirect` text took a font ascent of 0 for "no answer" and used 10; WebKit answers 0 when the context's baseline is the top. A line of text measured twice its height there, so the flow chart's labels sat about 5 px high. Font heights are now measured from the alphabetic baseline.
  - **Top and bottom baselines** (a difference between engines). Chromium and Firefox take them from the em square, WebKit from the font's ascent and descent, which put WebKit's text up to 2 px lower. Text is now drawn at the em square's place in WebKit too, within a pixel.
  - The test tool read every program as Latin-1, which garbled a UTF-8 program's non-ASCII text; it now reads UTF-8 as UTF-8 and anything else byte for byte. ooRexx's beep() writes a BEL to standard output here; the tool leaves it out of the comparison.
  - Two test steps were tied to Chromium and are now engine-neutral: `t51_events` clicked the middle of a list box (a different item in each engine; it now selects by name), and `t50_messages` compared a font family with its quotation marks (WebKit answers it without).
  - **A fast drag seen as a click** (a fault in the page, found on WebKit). The page thins mouse moves to one in 30 ms. A pointer that hovered to a place, pressed and moved on within 30 ms had its first move with the button down dropped; with a single move, the program saw a press and a release and no drag. The flow chart's `fc05_keys` failed that way about once in six runs on WebKit, never seen on the other two. A move whose buttons differ from the last one sent is now never dropped. Test `t55_fastdrag` sends the four events within a millisecond: it fails on the page before the fix in Chromium ("seen: down up") and passes after it on all three. `fc05_keys` on WebKit after the fix: 12 of 12.
  - **A test that depended on an engine's speed** (a fault in the test). ooPaint takes pressure from the pointer's speed. `t43_oopaint_tools` sent its strokes' points with no pause, so the paint a stroke picked up depended on how fast an engine delivered the events: WebKit gave 15 to 189 green pixels from run to run against the test's floor of 40, and failed the final run. The strokes of the mixing check are now made at a set pace (150 ms a point); WebKit then gives 480 to 661, Chromium 426, Firefox 504. The demo is unchanged.
- Not tested: Safari itself and a real phone. WebKit here is Playwright's Linux build, which shares Safari's engine but is not Safari.
- Correction to the v0.42.1 entry below: its "Qt6 offscreen: 81 of 93" (in the v0.42.0 text) was a run against Qt6 renderer v0.28.0. The Qt6 chat's renderer v0.29.0 passes 110 of 110 with this layer, offscreen and on xcb (22 Dec 2026).
- Upstream: the three faults found on 21 December are checked against trunk (repository at r14256) and written up for reporting in `notes/upstream-bug-rc-toolbar-20261222.txt`. The reference documents ENDADJUST as (id, notifyCode, toolBar), so of the DLL and `customizeToolBar.rex` it is the sample that is wrong.

## State on 2026-12-21 (v0.42.1)

- v0.42.1 (Claude (Opus 5.5)): two faults found running Shmuel Metz's `manualsgui.rex` (github.com/shmuelmetz/Tools, src/) unchanged on the browser, Qt6 and ncurses renderers, at his request on ooRexx-devel.
  - SimpleFolderBrowse and BrowseForFolder showed the file dialog's "Files of type: Text Files (*.txt)" row. Windows' Browse For Folder has no file types: the folder dialog now has a "Folder:" field and no type row (`OodFileDialog`, folder mode, `src/oodExtras.cls`).
  - `tools/oodtest.py --tree` copied only the file types on its two lists, so a tree's `.pdf` files were silently missing. It now copies every file, unknown types as bytes.
- manualsgui on the browser: 200 rows listed, emptied and refilled with 100; SELECTCHANGED; ACTIVATE by double click; ResizingAdmin (the dialog grew 112 x 87 px and the list by the same, the Close button kept its place at the corner); the owned modal Settings dialog; simpleFolderBrowse and fileNameDialog, both cancelled; Close. Natives: 1,182 of 1,182, none added (the fix is in Rexx).
- Tests: t09_filedialog, t15_shell, t33_customize and up/oodStandardRoutines rerun and pass.

## State on 2026-12-21 (v0.42.0)

- v0.42.0 (Claude (Opus 5.5)): the last event keywords upstream's DLL invokes. Of the 185 keywords of upstream's connectXxxEvent tables: 150 produced (v0.41.1: 134); 33 accepted and never sent, because upstream's own dispatch (processTBN, processRBN) passes them to no method, or (tool bar DBLCLK) the control sends no such notice, so Windows never sends them either; 2 accepted and not produced: the re-bar's AUTOBREAK (the page does not break bands by width) and the button's DROPDOWN (no ooDialog method makes a split button; one can only come from a binary resource). See "Events the classes connect (v0.42.0)". Natives: 1,182 of 1,182, as at v0.40.0; this release adds none, because it produces events, and the Customize Toolbar dialog, through natives already there (`tb_customize` was answered with 0 and now opens the dialog).
- ToolBar~customize opens the Customize Toolbar dialog, an ooDialog dialog (`OodTbCustomize` in `src/oodExtras.cls`, so every renderer that draws ooDialog controls draws it), and a double click off the buttons of a `CCS_ADJUSTABLE` tool bar opens it, as on Windows. The order of its notices follows Wine's comctl32 (`toolbar.c`), which is where Windows does not document it.
- A tool bar or re-bar with `CCS_BOTTOM` sits at the bottom of the dialog, and one with `CCS_NOPARENTALIGN` or `CCS_NORESIZE` in its own rectangle; all were at the top before.
- MonthCalendar: the year, decade and century views (the title goes up a view, a cell down one), `getCurrentView`, `setCurrentView`, and VIEWCHANGE.
- connectToolBarEvent and connectReBarEvent answer .true, and raise 93.915 for a keyword upstream does not know, as upstream (they answered 0 to anything).
- Upstream faults found (reported for upstream):
  - `DynamicDialog~getNamedCtrlStyle` (the RC reader) calls `getCcStyle` for a re-bar, a status bar and a tool bar; the method is `getCcCtrlStyle`, so RcDialog stops on any .rc with one of them. Patched here with an added `getCcStyle` that forwards (`src/patches.txt`).
  - The RC reader knows a tool bar, re-bar and status bar only by `TOOLBARCLASSNAME`, `REBARCLASSNAME`, `STATUSCLASSNAME`, where for the other controls it also takes the class's own name (`"SysListView32"` ...). Upstream's own `customizeToolBar.rc` writes `"ToolbarWindow32"`. Not patched: the test copies the .rc with the macro name.
  - `customizeToolBar.rex`'s onEndAdjust takes `(id, toolBar)`; the DLL sends ENDADJUST as `(id, code, toolBar)` (tbnSimple), so the sample asks the code for its buttonCount and stops in that method.
- Tests: 105 of 105 in headless Chromium (new `t52_barevents`, and `up17/customizeToolBarRc`, upstream's sample run from its .rc); demo page 30 of 30. Qt6 offscreen: 81 of 93, the failures of v0.41.1 and `t52`, which needs the renderer to produce these events and the calendar's views (the Qt6 lane's). The Customize Toolbar dialog is ordinary ooDialog controls, so a renderer draws it as it draws any dialog.

## Events the classes connect (v0.42.0)

| Control | Keyword | Arguments |
|---|---|---|
| ToolBar | CLICK, RCLICK, RDBLCLK | (id, code, command id or 0 off the buttons, point on the page, toolBar); the answer is taken. In Wine's order: a left click on a button gives RELEASEDCAPTURE, then the button's command, then CLICK |
| ToolBar | RELEASEDCAPTURE | (id, toolBar) |
| ToolBar | BEGINADJUST, ENDADJUST, TOOLBARCHANGE, CUSTHELP | (id, code, toolBar), from the Customize Toolbar dialog |
| ToolBar | QUERYINSERT, QUERYDELETE | (id, index, tbButton, toolBar); .true allows it. Without .true for the first QUERYINSERT the dialog does not open (upstream's note on customize) |
| ToolBar | INITCUSTOMIZE | (id, toolBar); .false: no Help button |
| ToolBar | GETBUTTONINFO | (id, index, 127, tbButton, toolBar); the program fills the TbButton and answers .true, from index 1 until it answers otherwise; the buttons not on the tool bar are offered |
| ToolBar | DELETINGBUTTON | (id, command id, toolBar), when the dialog removes or moves a button |
| ReBar | NCHITTEST | (id, band index + 1 or 0, point in the re-bar, "NOWHERE", reBar), at most every 50 ms while the pointer moves over it; the answer changes nothing here |
| ReBar | RELEASEDCAPTURE | (id, reBar), when a band's gripper, pressed, is let go |
| MonthCalendar | VIEWCHANGE | (new, old, id, hwnd); views month, year, decade, century |

Accepted and never sent, as on Windows: the tool bar's CHAR, DBLCLK, KEYDOWN, LDOWN, TOOLTIPSCREATED, BEGINDRAG, DRAGOUT, DRAGOVER, DROPDOWN, DUPACCELERATOR, ENDDRAG, GETDISPINFO, GETINFOTIP, GETOBJECT, HOTITEMCHANGE, MAPACCELERATOR, RESET, RESTORE, SAVE, WRAPACCELERATOR, WRAPHOTITEM; the re-bar's AUTOSIZE, BEGINDRAG, CHEVRONPUSHED, CHILDSIZE, DELETEDBAND, DELETINGBAND, ENDDRAG, GETOBJECT, HEIGHTCHANGE, LAYOUTCHANGED, MINMAX, SPLITTERDRAG. `tools/oodeventcover.rex` counts a keyword the layer's tables name, so it reports 184 of 185 and does not tell these apart.

Test: `tests/t52_barevents`.

## State on 2026-12-19 (v0.41.1)

- v0.41.1 (Claude (Opus 5.5)): generated from upstream trunk r14160 (it was r13953). From r13953 to r14160 the Rexx classes changed in five files, ignoring the licence URL in every header:
  - Josep Maria Blasco fixed the two faults the port found (bug #2258, r14160, with a test in test/trunk r14161): `Edit~undo`, `Edit~canUndo` and `PropertySheetDialog~recalcPageSizes` compare with `<> 0`, and `MonthCalendar~setMonthDelta` sends `MCM_SETMONTHDELTA`. The page now answers MCM_SETMONTHDELTA (the arrows step by it; MCM_GETMONTHDELTA gives it): 123 of 123 messages answered (`tools/oodmsgcover.rex`).
  - `PropertySheetDialog~recalcPageSizes`: Windows always answers 0 to PSM_RECALCPAGESIZES (JM, on Windows 10.0.26100 in upstream's CI), so the layer answers 0 as well (v0.40.1 answered 1), and the method answers .false.
  - `connectDropFiles` is upstream's: `EventNotification` defines it through `en_connectWmEvent` (WM_DROPFILES), and the event method gets (files, point, id, control). The port's own definition is gone; `en_connectWmEvent` sends it to the port's drop code, which now passes the control's object (or .nil) fourth. `disconnectDropFiles` stays an addition.
  - `DeprecatedClasses.cls` line 741 (`id =` for `i =`), and `ApplicationManager` gets `::constant pkg (self~package)`; both run here unchanged.
- The C++ changed too (other upstream work); no `external` came or went, so the natives are the same: 1,182 of 1,182; this release adds none.
- Upstream's examples are still r13953's: only the ooDialog folder was taken (from the SVN server over HTTPS).
- Tests: 103 of 103 in headless Chromium (`t50` now shows undo answering 1 and the month delta); demo page 30 of 30. Qt6 offscreen: 81 of 92, the same failures as at v0.41.0.

## State on 2026-12-19 (v0.41.0)

- v0.41.0 (Claude (Opus 5.5)): the events upstream's connectXxxEvent methods accept. New tool `tools/oodeventcover.rex` (ooRexx, logging through oorexx_logging) reads upstream's keyword tables (keyword2lvn, keyword2tvn ... in oodMessaging.cpp) and lists, method by method, each keyword and whether the layer's own table has it. Before (v0.40.1): 110 of 185. Now: 134 of 185. The 51 left: the tool bar's 34 and the re-bar's 15 (both accepted, not produced, as before), the button's DROPDOWN (split buttons are not drawn), the month calendar's VIEWCHANGE (it shows months only) and none else. See "Events the classes connect (v0.41.0)". Natives: 1,182 of 1,182, as at v0.40.0; this release adds none, because it produces events through natives already there.
- Changed: a tree-view SELCHANGED method's eighth argument is now the notification code, 4294966894 (TVN_SELCHANGED, unsigned, as upstream gives it); it was the word SELCHANGED. A track bar moved by its keys moves as Windows' does (left and up go down), not as the browser's range.
- Credits corrected under v0.39.0 and "One paint, one step": Claude (Fable 5.2), in the designer chat, found the flicker and made designer v0.70; the figures in this README are this chat's own; the designer chat's Claude (Opus 5.5) measured its studio page before and after.
- Tests: 103 of 103 in headless Chromium (new `t51_events`); demo page 30 of 30. Qt6 offscreen: as at v0.40.1, plus `t51`, which needs the renderer to send these events and a Qt steps file (the Qt6 lane's).

## Events the classes connect (v0.41.0)

`rexx tools/oodeventcover.rex [--missing]`. Produced from v0.41.0, with the
arguments upstream's DLL gives:

| Control | Keyword | Arguments |
|---|---|---|
| ListView | CHANGING, INSERTED, DELETE, DELETEALL | (id, hwnd, notify code, listView); CHANGING comes before a selection changes |
| ListView, TreeView | KEYDOWNEX | (vKey, shift, control, alt, info, control, id); info as upstream's, "numOn capsOff lShift scrollOff" |
| ListView | SELECTFOCUS | as SELECTFOCUSCHANGED |
| TreeView | SELCHANGING | (id, old, oldData, new, newData, action, treeView, code); with willReply, .false keeps the old selection: the page moves back, and the events of the change and of the move back are not sent |
| TreeView | DELETE | with willReply (id, item, treeView, userData), else (id, item, treeView); one for the item and each below it, and for every item on deleteAll |
| Tab | KEYDOWN | (id, vKey, tab) |
| Button, CheckBox, RadioButton | HOTITEM | (id, entering, button): the pointer comes over it or leaves |
| ListBox (made with KEYINPUT) | KEYDOWN | (wParam, lParam): the key in the low word, the caret's index in the high, as upstream (undocumented there) |
| TrackBar | UP, DOWN, PAGEUP, PAGEDOWN, TOP, BOTTOM | (wParam, lParam), the TB_ code in the low word; the page size is a fifth of the range until it is set, as Windows |
| StatusBar | CLICK, DBLCLK, RCLICK, RDBLCLK | (id, code, part from 1, point, statusBar); the answer is taken, as upstream |
| StatusBar | SIMPLEMODECHANGE | (id, code, statusBar) |
| MonthCalendar | RELEASED | (id, hwnd), when the pointer is let go on it |

Test: `tests/t51_events`.

## State on 2026-12-19 (v0.40.1)

- v0.40.1 (Claude (Opus 5.5)): the messages upstream's own Rexx classes send. Many control methods upstream writes in Rexx as one Win32 message through a generic native (`self~sendWinIntMsg(self~TCM_GETCURSEL, 0, 0)`). A message the page did not answer gave 0 and did nothing, silently. New tool `tools/oodmsgcover.rex` (ooRexx, logging through oorexx_logging) lists each such message, class by class, and whether the page or the layer answers it. Before: 84 of 114 control messages answered, and the 9 dialog-level and common-control messages not counted. Now: 122 of 123. See "Messages the classes send (v0.40.1)". Natives: 1,182 of 1,182, as at v0.40.0; this release adds none, because it answers messages sent through natives already there.
- Two upstream faults found (they fail on Windows too), reported for upstream:
  - `Edit~undo`, `Edit~canUndo` and `PropertySheetDialog~recalcPageSizes` end in `!= 0`. In ooRexx `!` is a symbol, so `x != 0` compares `x || " !"` with `0` and is never true: the three always answer .false.
  - `MonthCalendar~setMonthDelta` sends `self~MCM_SETMAXTODAYWIDTH`, a constant no class defines (`MCM_SETMONTHDELTA`, 0x1014, is meant); the call stops with "not a method". This is the one message left unanswered.
- `sendWinIntMsgH` answers a handle, as upstream (it answered a number).
- Tests: 102 of 102 in headless Chromium (new `t50_messages`); demo page 30 of 30. Qt6: the renderer answers its own messages, so `t50` shows which it does not yet (notice to the Qt6 lane); the rest of its suite is as at v0.40.0.

## Messages the classes send (v0.40.1)

`rexx tools/oodmsgcover.rex [--missing]` reads the generated `dist/ooDialog.cls`,
finds every `send...Msg(self~CONSTANT, ...)`, resolves the constant, and checks
it against the cases of `ood.msg` in `src/oodialog-web.js` (by control kind) and
the `code == N` tests of `wb_sendWinIntMsg` in `src/oodWeb.cls` (dialog-level).
Answered in v0.40.1:

- Edit: copyText, cutText, pasteText (the page keeps the copied text for paste,
  and offers it to the system clipboard where the browser allows; a page cannot
  read the system clipboard without the user's leave), firstVisibleLine,
  lineScroll, getMargins and setMargins (as padding), undo and canUndo (one
  level: the text before the last run of typing, as Windows' one level).
- ComboBox: getFirstVisible, get and setHorizontalExtent.
- ListBox: selectRange, deselectRange (multiple selection), columnWidthPx= (kept;
  the list shows one column).
- TrackBar: setTickAt, getTick, countTicks, clearTicks, the tick frequency (kept;
  no tick marks are drawn).
- ListView: get and setHoverTime (kept), itemsPerPage, scroll, spacing and
  smallSpacing (fixed values, 75 x 70 and 80 x 20).
- TreeView: indent and indent= (pixels a level, drawn), sortChildren (by text;
  TVI_ROOT, 0xFFFF0000, or no item sorts the top level), visibleItems.
- DateTimePicker: get and setMonthCalFont (kept).
- MonthCalendar: setMaxSelection (one day is the only count: 1 answers .true).
- Every control: useVersion, usingUnicode, useUnicode (comctl32 version 6).
- Dialogs: setControlFont (the handle in its fourth argument is now honoured),
  ensureVisible (a dialog partly off the page comes back on it),
  PropertySheetDialog restartWindows and rebootSystem (execute then answers
  ID_PSRESTARTWINDOWS 2 or ID_PSREBOOTSYSTEM 3 after Ok), recalcPageSizes.

Test: `tests/t50_messages`. Not tested: the move of ensureVisible (only its
answer), and the property sheet's restart answers.

## State on 2026-12-19 (v0.40.0)

- v0.40.0 (Claude (Opus 5.5)) ports the last 16 natives: every one of the 1,182 that upstream's classes call is now in the layer. See "CategoryDialog (v0.40.0)" and "Debugging hooks (v0.40.0)". Natives: 1,182 of 1,182 (1,166 at v0.39.0): the 4 of CategoryDialog and the 12 test hooks.
- Fix found on the way, on Linux: a dialog's embedded dialogs (ControlDialogs, CategoryDialog pages) are now destroyed by name before the dialog itself. They were only marked ended, and Qt6 crashed (segmentation fault) on the next dialog of the program. In the browser removing the dialog removed them, so nothing showed there.
- `getControlHandle(id, hDlg)` now takes its second argument, the handle of the dialog to look in, as upstream does; it was ignored.
- `.DlgUtil~version` names upstream r13953 (it still said r13513).
- Tests: 101 of 101 in headless Chromium (new `t48_catdlg`, `t49_testhooks`); demo page 30 of 30. On Qt6 (offscreen) `t49` passes and `t48`'s radio-button dialog runs to the same output; `t48` needs a Qt steps file for its combo box and tab steps, which is the Qt6 lane's.

## State on 2026-12-14 (v0.39.0)

- v0.39.0 (Claude (Opus 5.5)): one paint appears in one step; see "One paint, one step". Claude (Fable 5.2), in the designer chat, found the flicker on the designer's demo page and made designer v0.70, which cut the designer's own repaints. The figures in "One paint, one step" were measured by this chat (Claude (Opus 5.5)); the designer chat's Claude (Opus 5.5) measured the studio page before and after, on port v0.37 and v0.39 with designer v0.72. Natives: 1,166 of 1,182, as at v0.38.2; this release adds none, because it changes when drawing is shown, not what ooDialog offers.

## State on 2026-12-13 (v0.38.2)

- v0.38.2 (Claude (Opus 5.5)) fixes a dialog wider than the browser window, which the port scales down to fit. `clientRect` answered screen pixels while a control's drawing canvas is in the dialog's own pixels, so an owner-drawn control drew on only part of itself; it now answers the control's own pixels. `screen2client` and `client2screen` now allow for the scale. Found by the flow chart control's database demo (`oodialog-flowchart/dbdemo.rex`, 600 dialog units wide). New test `t46_scaledrect`. Natives: 1,166 of 1,182, as at v0.38.1; this release adds none, it is a fix.

- v0.38.1 (Claude (Opus 5.5)) moves upstream from ooDialog trunk r13513 to r13953. Between them only Josep Maria Blasco's fixes for the three upstream faults this port reported (bug #2219) changed: `EventNotification.cls` (`return` after `reply`), `userStringDTP.rex` (leading zeros only) and `oovideo.rex` (its header comment). The generated `ooDialog.cls` differs by that one line. Tests: `up12/PropertySheetDemo` now expects no error after a tree drag; `up13/userStringDTP` (its copy of the sample is r13953's) types 10:30, a lone 0, and "10:", which is still refused; new `up16/oovideo` (the sample runs; it did not parse). r13953 was fetched by ALCHEMYFETCH (REQ-00010971, export.tar.gz SHA-256 e76de8f0...0a6779).

- v0.38.0 (Claude (Opus 5.5)) takes files dropped from the desktop: `connectDropFiles`, an addition (upstream ooDialog has no file drop). See "Files dropped from the desktop". Demo page sample "Drop files from the desktop".

- v0.37.0 (Claude (Opus 5.5)) batches drawing calls: a frame drawn between getDC and freeDC reaches the page in one call and appears whole. ooPaint's full repaint (44 commands, 12,161 marks) went from 11.3 s to 5.9 s; 4,000 drawing calls from 1.76 s to 0.45 s. See "Batched drawing".
- ooPaint v0.1.0 (Claude (Opus 5.5), the Linux renderer's chat) is in `demos/oopaint`, with tests t42 and t43; `tools/oodsuite.sh` now runs them with their own directory.

- v0.35.1 (Claude (Opus 5.5)) fixes three things that stopped upstream samples on Linux (oodialog-qt6), found by its sweep; see "v0.35.1".

- Natives ported: 1,182 of 1,182 at v0.40.0 (1,166 of 1,182, 98.6%, from v0.31.0 to v0.39.0). v0.38.0 added none: its
  two methods are additions that upstream does not have, so they are not among the
  1,182. v0.37.0 added none: it
  changes how drawing reaches the page, not what ooDialog offers (see "Batched
  drawing"). v0.36.0 added none: it
  is a pass of real use over upstream's examples (see "Real-use pass"), which
  made two natives that answered nothing do their work. v0.35.0 added none: it
  produces the dialog's last unproduced events and finishes image lists (see
  "Dialog events"). No event that a program can connect is left unproduced.
  v0.34.0 added none: it
  draws the date and time picker itself and produces its events (see "Date and
  time picker"). v0.33.0 added none: it
  produces list-view and tree-view events that were connected and never sent
  (see "List-view and tree-view events"). v0.32.0 added none: the
  16 that are missing are not planned or have no defined behaviour (see
  "ResourceImage"). It made `addMasked`, `setView`, `setStateImage` and the STATE
  image list, which answered and drew nothing, draw (see "The rest of image
  lists"). v0.31.0 added 7:
  `ResourceImage` (see "ResourceImage", which also lists the 16 still missing).
  v0.30.0 added none: the
  natives of image lists were there and answered, but nothing was drawn; this
  release draws the pictures (see "Pictures from image lists"). v0.29.0 added 2:
  `MonthCalendar~getGridInfo` and `dimBitmap` (see "v0.29.0"). v0.28.0 added 28: the
  program's own controls in a file dialog (see "File dialog customizations"). v0.27.0 added 11: the
  tab owner dialog (see "Tab owner dialog"). v0.26.0 added none: it is
  the release that makes KDE Breeze icons stand for the system images of Windows
  (see "System images"). v0.25.0 added 20: user
  messages, the notifications every control has, the up-down reply, buttons from a
  stem, bars made after the dialog is shown, `.Window`, the public routines (see
  "Natives added in v0.25.0", which also lists the 64 still missing). v0.24.0 added 65: the scroll bar
  control, the property sheet's page management, the date-time picker's range and
  month calendar settings, and 30 scattered over the classes (see "Natives added in
  v0.24.0"). v0.23.0 added 78: the re-bar (see
  "Re-bar"). v0.22.0 added 74: tool bar and custom draw (see "Tool bar" and
  "Custom draw"). v0.21.0 added 192 (see "Natives added
  in v0.21.0" for what each family does, and which of them do nothing).
  12 of the 43 added in v0.18.0 accept their call and do nothing (see "Tool
  tips"). (The total was given as 1,181
  in v0.16.0 and v0.17.0; `dist/natives.txt` has 1,182 lines. It fell from 1,196 because 12
  natives are now plain Rexx in `src/patches.txt`.)
- Tests: 89 of 89 pass in headless Chromium, on ooRexx/WASM 0.2.5 (`tests/t01`..`t35`, `t37`..`t41` and `t45`..`t47` with expected output, `t42`..`t44` with their own checks, the binary resource tests `tests/res/t07_resdialog_binary` and
  `tests/res/t36_resimage`,
  four unmodified upstream samples: `calculator.rex`,
  `oodpbar.rex`, `oodStandardRoutines.rex`, and the tutorial
  `employee11tab.rex`, a four-page property sheet from an .rc file, in which
  an employee is added and then found on the list page, and
  `ticketWizard.rex`, a Wizard 97 walked with Next, a refusal and Back,
  `oodraw.rex` (each of its seven drawings started and interrupted),
  `oowalker.rex` (the sprite walks), `oograph.rex` (bitmaps scrolled in),
  `mouse/dragNdrop.rex` (a row dragged with a real mouse from one list-view to
  another), `mouse/mouseWheel.rex` (the wheel scrolls the edit control), the two
  in-place editing examples (`subitem.editing/editControl.rex`,
  `dropDownListComboBox.rex`: a cell is edited and kept, another cancelled),
  the tutorial's `employe9.rex` (list box tab stops), the two month calendar
  examples (`SimpleMonthCalendar.rex`, `PaidHolidays.rex`), three ResizingAdmin
  examples (`basicResize.rex`, `augmentedResize.rex`, `gbStationary.rex`: the
  dialog is resized and each pinned control is checked),
  `dropDownComboBox.rex` (in-place editing with an editable combo box) and the
  tutorial's `drawing3.rex` and `drawing5.rex`; and the three
  programs written by ooDialog Designer v0.3.0, in `tests/designer`).
- Sweep of all 140 upstream example programs (`oodtest.py --sweep`, results in
  `sweep.tsv`), each run from its own directory. Last run at v0.43.0 in Chromium, on the
  build before the mouse-move fix (which changes nothing the sweep does):
  - 88 show their dialog (82 at v0.36.0). One of them, `sysinfo/sysinfo.rex`,
    shows its dialog and then reports an error.
  - 8 show only a message box.
  - 8 run to the end.
  - 9 stop on an error. 8 need a reader of binary Windows resources (a
    `.dll` or `.res` that upstream builds on Windows and that is not in the
    source tree). `AnimalGame.rex` stops because its `res\AnimalGame.dll` is
    not in the source tree.
  - 24 are components: parts of the user guide's Order Manager, which name
    their files from the program's directory and fail the same way on Windows
    when started alone.
  - 3 are outside ooDialog (7 at v0.36.0): `editrex.rex`, `ftyperex.rex` and
    `winsystem/deskicon.rex` need the Windows registry or the Program
    Manager, which `winsystm.cls` here refuses with error 98.900 naming the
    class.
  - None stops at a native not ported.
- Windows file names: `site/oodfiles.js` (`oodFiles.windowsNames(files)`, called
  by the page before `rexx.run`) lets `::requires "support\View.rex"` and
  `call "OrderMgr\RequiresList.rex"` find `Support/View.rex`. The programs are
  not changed: the file is given once more under the name as written
  (`tests/t16_winnames`).
- Depth probe (`oodtest.py --poke`, results in `poke.tsv`): the 70 examples
  that show a dialog or a message box are used automatically (tabs, rows,
  check boxes, lists, edits, menus, every button, then closed; last full run
  at v0.36.0, on its final build, with the deeper probe of v0.36.0). Of 90 (91 when `BinaryMenuBar.rex` shows its dialog), 86 come through (87 at v0.35.0 with the shallower probe: `sample.rex` is now seen to start two examples that cannot run, `AnimalGame.rex`, whose .dll upstream builds on Windows, and `oovideo.rex`, which is broken upstream) with no error, no unhandled Windows
  message and a clean end (`oograph.rex` did not end in one run of four at
  v0.22.0 and ended in the run at v0.23.0; its own test passes). None connects an event
  this layer does not produce (4 at v0.34.0, 5 at v0.33.0, 12 at v0.32.0; `poke.tsv` names the events since v0.33.0). 3 have a problem, each named in `poke.tsv`, and
  none of them is a fault of this layer's own code: 2 are components started
  alone (`TabOwnerDemo.rex` or `BinaryMenuBar.rex`, one of the two in a run, by timing, needs a reader of binary resources; `sample.rex` stopped at ResourceImage until v0.30.0 and is clean now), and
  `sysinfo.rex` needs OLE and so does not end. The run at v0.19.0 found four
  faults of this layer, all fixed in it: a ControlDialog did not take its
  owner from its init argument; calcDisplayRect did not adjust the rectangle
  it was given, so pages placed the Windows way sat at the dialog's corner
  (`oodListViews.rex`, a "shows" of the sweep); a button's getImageList
  answered the list instead of a directory; a button's state was not ported. `oovideo.rex`
  failed on an unmatched `/*` at line 44 of the upstream file itself (r13513; fixed in r13953).
  The probe proves the absence of errors, not that results are right.
- Working, each asserted by a test: UserDialog; RcDialog (upstream's own .rc
  parser); push button, check box, radio button, group box, static text and
  frames, edit, list box, combo box, progress bar; list-view (report view,
  check boxes, selection), tree-view, tab; up-down with buddy, track bar,
  date-time picker; menu bars (UserMenuBar, template methods, insert, check,
  enable, command events); fonts (createFontEx, setFont) and control colours;
  bitmap buttons, static images, `.Image~getImage`, loadBitmap (BMP, PNG, GIF,
  JPEG, ICO files, read by Rexx and shown by the page); connectKeyPress and
  connectFKeyPress; FileNameDialog (open, save, type filters, sub-directories)
  over the file system of the WASM machine: it is itself an ooDialog
  UserDialog, class OodFileDialog in `src/oodExtras.cls`; the shell dialog
  classes on top of it: OpenFileDialog and SaveFileDialog (file types and type
  index, title and labels, folder, default extension, ALLOWMULTISELECT and
  PICKFOLDERS, `advise` with onFileOk, which shows the dialog again when it
  answers anything but S_OK, `setFilter` with includeItem) and BrowseForFolder
  (getFolder, getItemIDList, getDisplayName; the path stands for the item id
  list). COM calls answer S_OK. Not done: the other CommonDialogEvents, the
  CommonDialogCustomizations controls, roots such as CSIDL_PRINTERS (the
  dialog browses the WASM machine's folders); PropertySheetDialog
  with UserPSPDialog and RcPSPDialog pages (wizards: Back, Next and Finish with
  wizBack, wizNext, wizFinish, setWizButtons, querySiblings; header and
  watermark images are not drawn; tabbed sheets: pages made when
  first shown, killActive, apply, queryCancel, setCurSel, getResult);
  control~connectEvent; UserControlDialog (a dialog inside its owner, on its
  own thread, placed with setWindowPos); tool tips (see "Tool tips");
  image lists (kept and counted by the controls; item icons are not drawn);
  a sizing border (THICKFRAME) with connectResize, connectMove and
  connectSizeMoveEnded; track bar DRAG and ENDTRACK events; data attributes of
  up-down, track bar and tab (found by the probe);
  data attributes and dlgData. stems; the connectXxxEvent methods of those
  controls; MessageDialog and the routines built on it; InputBox, IntegerBox,
  PasswordBox, MultiInputBox, ListChoice, MultiListChoice, CheckList,
  SingleSelection, TimedMessage.
- Written but not asserted by a test: RcControlDialog, ResControlDialog and
  ResPSPDialog (the last two go to the resource reader), ScriptMenuBar (menu from an .rc file),
  PopupMenu show/track and the context-menu event, lb~addDirectory.

## v0.35.1

Faults found by the Linux renderer's sweep of upstream's samples (oodialog-qt6), each fixed here because the fault is in this port, not in the renderer.

- `BinaryMenuBar~new(.nil, id)` makes an empty menu bar that the program fills with `insertPopup`, as upstream does. The port asked for a reader of binary resources first and stopped without one. Now no reader is needed when the source is `.nil` or left out. Its menu item "Exit" has id IDOK, and `connectAllCommandEvents` connects it to a method `exit` the dialog does not have; the port called that and nothing happened. Now a connection of IDOK, IDCANCEL or IDHELP to a method the dialog has not runs the default `ok`, `cancel` or `help`, so Exit closes the dialog with Ok, as the sample says. Upstream's `menus/BinaryMenuBar.rex` and `tutorial/employe9menuDyn.rex` come up (tests `up15/BinaryMenuBar`, `up2/employe9menuDyn`).
- An image list's handle is `identityHash` in hex. On a 64-bit interpreter that number has up to 20 digits and `d2x` failed at the default 9. `il_handle` sets `numeric digits 20`. Upstream's `examples/imageButton.rex` comes up (test `up15/imageButton`).
- `LB_SETITEMHEIGHT` and `LB_GETITEMHEIGHT` (0x1A0, 0x1A1) are answered: the height of a row, in pixels, the one set or the one drawn. Upstream's `customizeToolBar.rex` divides by it, and the unanswered `0` stopped it.
- The contract of a reader (`resourceProvider`) takes TOOLBAR, STATUSBAR and REBAR kinds too; `oorexx_win_resources` v0.3 gives them. With it, upstream's `toolBar.rex` and `customizeToolBar.rex` show their tool bars on Linux.

## Drawing

A device context is a canvas of the page laid over the dialog's client area or
over one control; it takes no pointer events, so the control under it works.
Ported: getDC / getWindowDC / getControlDC, createPen (styles and widths),
createBrush (solid, hollow, the six hatches), objectToDC, fontToDC, drawLine,
rectangle, drawArc, drawPie, drawAngleArc, drawPixel, getPixel, fillRect,
fillDrawing (a flood fill), write, writeDirect, writeToWindow, fontColor,
opaqueText / transparentText, setTextAlign, getTextExtent, clearRect and the
redraw calls, and `connectDraw`: the draw method is asked when the dialog is
shown and when the program redraws the control. Colours are the palette indexes
ooDialog uses. Differences from Windows: what is drawn stays (Windows loses it
when the window is repainted); lines are anti-aliased, so a flood fill can
leave a thin rim; a bitmap brush is a plain colour.

Bitmaps: setBitmapPosition / getBitmapPosition (the AnimatedButton class walks
its sprite with them), getBitmapSize (from the file's header), drawBitmap,
scrollButton, scroll, scrollBitmapFromTo, resizeControl, moveControl and
winTimer. Not done: dimBitmap and the bitmap of a button that came from a
binary resource.

## One paint, one step (v0.39.0)

v0.37.0 sent drawing to the page in batches. A batch went whenever the program
made a call that answers, such as `getTextExtent` or creating a pen, so that
the calls stayed in order. A paint that erases, then picks a pen and draws,
reached the page in pieces, and the page showed each piece as it came. A
form's background could be seen erased before its controls were drawn back:
flicker. Claude (Fable 5.2), in the designer chat, found it on the studio
page: one click on the form drew it 3 to 4 times, and each drawing could be
seen half done.

Each drawing canvas now has an off-screen copy, and every drawing call draws on
the copy. The page shows the copies on their canvases, all in one step, when
the program says a paint is done (`gdiShow`):

- at freeDC;
- after each event the program handles (in the event loop, in a sleep, and
  while a menu or message box is open);
- in the event loop every 0.2 s, so a thread that keeps its DC is seen to draw;
- at msSleep.

A batch sent to keep calls in order no longer shows anything. Reads such as
`getPixel`, flood fill and scrolling read the copy: what was drawn, shown or
not. A paint that goes on for longer than 250 ms is shown then, and every
250 ms after, so a long paint is still seen to progress; ooPaint's full repaint
takes about 6 s. A renderer written before v0.39.0 has no `gdiShow`. The
native layer asks once, with `typeof("gdiShow")`, and if it is missing sends
only the batches, which that renderer shows as before.

Measured by this chat (Claude (Opus 5.5)) on the designer's studio page
(ooDialog Designer v0.69, built here against this port), counting the pictures
the form canvas showed, frame by frame. The designer chat's Claude (Opus 5.5)
measured its own before and after, on port v0.37 and v0.39 with designer v0.72:

| | v0.38.2 | v0.39.0 |
|---|---|---|
| A click on the form (five clicks) | 3 to 7 pictures | 1 |
| Dragging a button, 6 moves | 37 pictures, 5 to 8 a move | 6, one a move |

New test `t47_onepaint`. A paint erases red, asks for a text's size, works for
150 ms, then paints green. The page records the pixel every frame, and must
never have shown the red; it does on v0.38.2. A second paint works for 700 ms
in the middle, and there the red must be shown, after 250 ms.

## Batched drawing (v0.37.0)

Every drawing call used to cross from the worker to the page by itself (about
0.45 ms each). A drawing call that answers nothing (drawLine, rectangle, the arcs
and pies, drawPixel, fillDrawing, fillRect, write and writeDirect) is now queued,
and the queue goes to the page in one call, `gdiBatch`:

- before any other call to the page, so drawing keeps its order with everything
  else (a getPixel, getTextExtent or drawAngleArc, which answer, see what was
  drawn before them);
- at freeDC, so a frame drawn between getDC and freeDC appears whole (before,
  a game's frame could be seen half drawn);
- after each event the program handles, in the event loop every 0.2 s (a thread
  that keeps its DC is seen to draw) and at msSleep;
- at 500 calls.

The queue is one object with guarded methods: two threads may draw at once, and
it keeps its lock while it sends, so their batches cannot overtake each other.
A renderer that has no `gdiBatch` (one written before v0.37.0) is asked once,
with `typeof("gdiBatch")`, and then gets one call each as before.

Measured on Chromium, ooRexx/WASM 0.2.5: `tests/t44_gdibatch` draws 3,000
rectangles and 1,000 lines in 0.45 s (1.76 s at v0.36.0; 2.2 s with batching
turned off in the renderer); ooPaint's full repaint, 44 commands and 12,161
marks, in 5.9 s (11.3 s at v0.36.0). What is left is Rexx: the natives and the
painting model, not the crossing. The pictures are the same: two runs of one
build differ as much as runs of the two builds (ooPaint's wet paint depends on
the clock).

## Files dropped from the desktop (v0.38.0, an addition)

Upstream ooDialog cannot take a file dragged from the desktop: the DLL never calls
`DragAcceptFiles` and has no handler for `WM_DROPFILES`. The port adds two methods to
`EventNotification`, so every dialog has them:

```
self~connectDropFiles("onDrop")     -- the method; "onDropFiles" if left out
self~disconnectDropFiles

::method onDrop unguarded
  use arg files, point, id          -- .array of file names, .Point, control ID
```

- `files`: the names of the files dropped, in the order given. In the browser a page
  cannot learn a file's real path, so each file is copied into ooRexx's file system as
  `/drop/N/name` (N counts the drops) and the copy's name is given. The copies stay
  there until the program deletes them. A folder dropped is left out.
- `point`: where the drop was, in the dialog's client area, in pixels.
- `id`: the control under the point, or 0 for the dialog's own area.

The drop goes to the innermost connected dialog under the pointer (a control dialog
in a tab takes it before its parent, as Windows gives WM_DROPFILES to the window that
accepts files). Files held over any other part of the page are refused, so the
browser does not open them in place of the page. The bytes cross to Rexx in pieces of
768 KiB; t45 drops a file of 2,000,000 bytes and checks every byte.

For a renderer: op `dropFiles` (1 on, 0 off); the event `("DROP", id, n, "x y count")`;
the calls `dropName`, `dropSize`, `dropFile(n, i, at, len)` (base64) and `dropFree(n)`.
A renderer whose files are on a real disk (Qt) may also answer `dropPath(n, i)`: then the
file's own name is given and nothing is copied. See the renderer contract in the sphere.

The same two methods are proposed for upstream (the Designer's lane is writing the
feature request and the Windows change); if the request settles on other names or
arguments, the port follows it. Not tested here: a real drag from a desktop (the
tests dispatch DragEvents with a DataTransfer in Chromium).

## CategoryDialog (v0.40.0)

The 4 natives of the deprecated CategoryDialog: `createCategoryDialog`,
`getXxxDataPage`, `setXxxDataPage` and `sendMessageToCategoryControl`. The
deprecated PropertySheet class, a CategoryDialog whose pages a tab control
chooses, runs with them. Test: `tests/t48_catdlg` (radio buttons in the WIZARD
style, the DROPDOWN style, and a PropertySheet).

Upstream makes each page a child window from a template of its own, and the
page's messages go to the dialog's Rexx object. Here each page is a dialog
state (`OodDlg`) of its own, with its own key, template and controls, whose
Rexx object is the category dialog. It shares the dialog's WM_COMMAND and
WM_NOTIFY tables, so a page's button runs the method connected on the dialog.

- While a page is defined, from `createCategoryDialog` to `startChildDialog`,
  the dialog's `oodPeer` is the page's. The `createXxx` and `connectXxx` calls of
  the page's method go to the page; `startChildDialog` sets it back.
- `newXxx(id, page)`, and `newXxx(id)` for the current page, find a page's
  control, then the dialog's, as upstream does. A page number of 0 or over 9000
  means the dialog itself.
- The dialog's data (`getData`, `setData`, the data stem) covers the data
  attributes of every page.
- Pages are made hidden; upstream's `initDialog` shows the first.
- A page number that is not a page raises 93.900; a dialog not yet made, 98.900.

## Debugging hooks (v0.40.0)

The 12 `test` methods (and `zTest` of a list-view, the routine `routineTest`)
are hooks the ooDialog developers change while they debug. Each now prints what
upstream r13953 prints, where that means something off Windows, and answers
what upstream answers. `routineTest` prints and answers the caller's package
name. Two do Windows-only work upstream and here only answer: `mouse_test`
(upstream adds double clicks to the window's class; the page always sends
them) and `bff_test` (upstream asks the Windows shell for a folder's name).
Test: `tests/t49_testhooks`.

## ResizingAdmin

A dialog class that inherits ResizingAdmin is resizable and its controls follow
it. `defineSizing` is called at the end of the dialog's init. Ported from
oodResizableDialog.cpp: controlSizing, controlLeft / Top / Right / Bottom,
defaultSizing, defaultLeft / Top / Right / Bottom, useDefaultSizing, the pin
types PROPORTIONAL, STATIONARY, MYLEFT, MYTOP, the edges LEFT, TOP, RIGHT,
BOTTOM, XCENTER, YCENTER, pinning to the dialog or to another control,
minSize and maxSize (the minimum is the initial size unless changed),
noMinSize, noMaxSize, wantSizeEnded. The arithmetic is upstream's, done in the
page. pagedTab (since v0.19.0): the ControlDialogs named as pages of a tab
control take its display area whenever it changes size, and a page that has
its own sizing definition is laid out too (`tests/t18_pagedtab`, a program of
this project: upstream's only user of pagedTab, `TabDemo.rex`, needs a reader
of binary resources).
Until v0.17.0 this class was not ported at all: its examples showed their
dialog, which the sweep counted, but the dialog could not be resized by its
rules. Resizing with DlgAreaU and connectResize (`tests/t13_resize`) is a
different mechanism and worked before.

## Tool bar

A ToolBar is a real control: a row of buttons along the top of the dialog
(`tests/t23_toolbar`, which follows upstream `toolBar.rex`; upstream's own
needs its compiled `toolBar.dll`). TbButton with command ID, text, style,
state, item data and bitmap ID; addButtons, insertButton, buttonCount,
commandToIndex, indexTocommand, getButton, getButtonText, setButtonText,
checkButton, enableButton and the six isButton... questions; addString (a
button's text may be an index into those strings). A click on an enabled
button is a command, as a push button's: connect it with connectButtonEvent.
A CHECK button toggles; a CHECKGROUP button is the one checked of its run.

Not done: images. addBitmap, loadImages, changeBitmap, setBitmapSize and the
four image lists are kept and answered, and a button shows its text only.
The tool bar's events and customize: see "Events the classes connect
(v0.42.0)". The Customize Toolbar dialog lists the buttons by their text.

## Custom draw

customDrawControl for a list-view and a tree-view, with LvCustomDrawSimple
and TvCustomDrawSimple. Upstream `customDrawListview.rex` (1,000 rows) and
`treeViewCustomDraw.rex` run unchanged as tests (`tests/up10`): the rows'
text colour, background and font are checked, after a check box is ticked,
after the list is scrolled to its end, and after the selection moves.

The page cannot wait for the program while it draws, as Windows does. It
draws, then sends the rows in view to the program, and paints them when the
answer comes: a row may show for a moment in the default colours. Only the
rows in view are asked about, as on Windows. The stages are ITEMPREPAINT
and, for a list-view row whose reply has CDRF_NOTIFYSUBITEMDRAW,
SUBITEMPREPAINT for each column. Custom draw for other controls raises an
error, as upstream does.

Three things these two examples brought with them:
- Filling a long list was slow: 1,000 full rows took 24 seconds, because the
  list was drawn again for each row. A list of more than 100 rows is now
  drawn when changes pause; the same fill takes 0.6 seconds.
- The tree-view's itemInfo answered a directory. Upstream answers a stem
  (`info.!Text`, `info.!State`, `info.!Image` ...). It does now, with the
  image indexes and item data of the item. sortChildrenCB is ported.
- A program opens data files by names written in strings, in any case
  (`"treeViewCustomDrawi.inp"` for `treeViewCustomDrawI.inp`).
  `site/oodfiles.js` 0.2.0 gives the interpreter those names too.

(Until v0.23.0 this example's Close button was out of reach: see "A dialog
is kept within reach".)

## A dialog is kept within reach

The page has no desktop to move a window on. A dialog larger than the window
is scaled down to it and centred (as before). Since v0.23.0 a dialog that
fits, but whose place puts part of it outside the window, is moved in by as
little as is needed: a resource script's x and y are meant for a large
screen. Both are done when a dialog is first shown and again when the window
changes size, for example when a phone is turned (`tests/t24_fit`; the
harness step `viewport WIDTH HEIGHT` changes the window).

## Re-bar

A ReBar is a real control: bands along the top of the dialog, each holding
another control of the same dialog (`tests/t25_rebar`: a tool bar, a combo
box and an edit in three bands on two rows; upstream has no re-bar example).
ReBarBandInfo with child, text, style, item data, id and width; insertBand,
setBandInfo, getBandInfo, deleteBand, moveBand, showBand, getBandCount,
idToIndex, setBandWidth, maximizeBand, getRect, getBarHeight, getRowCount,
getRowHeight, hitTestInfo, setBkColor, setTextColor. The control in a band
works as it does anywhere: a tool bar button there is still a command.
Styles drawn: BREAK (a new row), HIDDEN, HIDETITLE, NOGRIPPER.

Kept and answered back, and nothing drawn from them: a band's other sizes
(cxMinChild, cyChild, cxIdeal, cxHeader ...), image index, background
bitmap and chevron; the bar's image list, colour scheme and extended style.
The user cannot drag a band. NCHITTEST and RELEASEDCAPTURE are produced
(v0.42.0); AUTOBREAK is accepted and not produced.
minimizeBand, pushChevron, setPalette, setWindowTheme and sizeToRect do
nothing.

## Real-use pass (v0.36.0)

The sweep proves that a dialog appears and the probe used a few controls. Neither
saw an error inside an event method (it is reported and the dialog goes on, with
no "Error n.n" line), and neither looked at the dialogs. v0.36.0:

- **The probe is deeper** (`tools/oodtest.py --poke`). It now also double-clicks
  and right-clicks rows and tree items, clicks column headers, edits a label,
  uses radio buttons, track bars, date pickers and tool bar buttons, presses
  F1, opens the dialog's context menu and picks a menu item, and uses the
  controls of a dialog that an action opens (one level). It reports errors
  inside event methods (`handler-error`), every diagnostic line of the layer
  (`layer:`), and controls with no size or wholly outside the dialog
  (`layout`). With `OODPOKE_SHOTS=DIR` it saves a picture of each example.
- **All 89 pictures were looked at** (contact sheets of nine).

Found and fixed:
- **`UpDown~getAcceleration` answered an empty array and `setAcceleration` did
  nothing** (upstream's `upDown.rex` failed on "Change Acceleration"). They
  keep the array of SECONDS and INCREMENT now; the default is Windows' own
  (0, 1), (2, 5), (5, 20). A click steps by the first increment; a button
  held steps ten times a second after half a second, by the increment of the
  last row whose seconds have passed. Test: `tests/t41_udaccel`.
- **A push button did not draw its image list** (`Button~setImageList`;
  upstream's `imageButton.rex` and `useTools.rex` showed bare buttons). The
  six pictures are for normal, hot, pushed, disabled, default and stylus hot;
  the alignment and margins are used; `getIdealSize` includes the picture;
  setting the button's text keeps it. Test: `tests/up15/imageButton`.

Looked at and left, with the reason:
- `incrementalSearch.rex`: its list is empty because it lists
  `C:\Windows\System32`, which is not there.
- `SimpleUpDown.rex`: the up-down lies over its edit. It has no RIGHT or LEFT
  style, so Windows leaves it where the program put it too.
- `employe7.rex`, `employe8.rex`: the labels are drawn straight on the
  background bitmap. Windows draws a grey box behind each label.
- `oovideo.rex` did not parse at r13513: its header comment opened `/*` twice and
  closed once. Fixed upstream in r13953 (bug #2219); it runs (`tests/up16`).

After the pass the probe names no fault of the port in any example.

## Dialog events, and the rest of image lists (v0.35.0)

| Event | Connected by | Arguments (as upstream's DLL) |
|---|---|---|
| HELP | `connectHelp` (default `onHelp`) | id of the focused control, "WINDOW", x, y, 0, the control (or the dialog) |
| ACTIVATE | `connectActivate` (`onActivate`) | ACTIVE, CLICKACTIVE or INACTIVE; the other dialog's handle; the focused control's handle; isMinimized. Must reply |
| RESIZING | `connectResizing` (`onResizing`) | a Rect (the whole dialog, in the page), the edge. On `.true` the dialog takes the Rect as the method left it |
| POSCHANGED | `connectPosChanged` (`onPosChanged`) | 0, 0 (upstream gives the address of a WINDOWPOS, which a program cannot read) |

- **HELP**: F1 in a dialog that connected it. Without `connectHelp`, F1 is the
  Help button (command 9), as before.
- **ACTIVATE**: one top-level dialog is active. A click in another, or the
  focus going there, sends INACTIVE to the old one and ACTIVE or CLICKACTIVE to
  the new one. When the active dialog closes, the one in front becomes active.
  Each dialog answers on its own thread: the order of the two messages is not
  fixed.
- **RESIZING**: sent while the user drags the sizing corner. The edge is
  always BOTTOMRIGHT: the page has one sizing corner. The browser's corner sets
  its own size on every pointer event, so the limit may flicker while dragging;
  the program's rectangle holds when the drag ends.
- A method name left out is upstream's default for every `connect...` of the
  dialog (before, a name left out raised an error).
- **An image list that changes after a control was given it** (`add`,
  `addMasked`, `remove`, `removeAll`) is drawn again by every control that
  still uses it.
- **Tool bar**: the hot, disabled and pressed image lists are drawn (pointer
  over a button, a disabled button, a button held down). A list that was not
  given falls back to the normal one.

Tests: `tests/t39_dlgevents`, `tests/t40_ilmore`, upstream's
`dlgAreaUDemoThree.rex` unchanged (`tests/up14`: its `onResizing` holds the
dialog at its first size). The harness step `mouse` takes an offset with a sign
as measured from the element's right or bottom edge (`-4` inside, `+30` outside).

Not done: `add(image, mask)` with a mask bitmap; overlay images; arranging the
tiles of an icon view; the context id of HELP (always 0); HELP for a menu item.

## Date and time picker (v0.34.0)

The picker is drawn by the page. Until v0.33.0 it was the browser's own date
input, which could not show a format string. It now shows any Windows format
string (`setFormat`): `d dd ddd dddd`, `M MM MMM MMMM`, `y yy yyyy`, `h hh H HH`,
`m mm`, `s ss`, `t tt`, quoted text, and callback fields (`X`, `XX`, ...). Without
a format the style decides, as Windows in English (United States): SHORT and
CENTURY `M/d/yyyy`, LONG `dddd, MMMM d, yyyy`, TIME `h:mm:ss tt`.

Keys, as Windows: Left and Right move between fields; Up and Down change the
field, which wraps inside itself (December + 1 is January of the same year);
digits type a number; A and P set the half of the day; F4 or Alt+Down opens
the calendar; F2 with CANPARSE lets the user type a text; Space with SHOWNONE
ticks the box. Styles: LONG, SHORT, CENTURY, TIME, CANPARSE, SHOWNONE, UPDOWN, RIGHT.

| Event | Arguments (as upstream's DLL) | Answer |
|---|---|---|
| DATETIMECHANGE | dateTime, valid, id, hwnd, code, dtp | |
| FORMATQUERY | field, size, id, hwnd, code, dtp | set the Size to the widest text |
| FORMAT | field, dateTime, id, hwnd, code, dtp | the field's text (under 64 characters) |
| KEYDOWN | field, dateTime, vKey, id, hwnd, code, dtp | the new DateTime (default method `onWmKeyDown`) |
| USERSTRING | dateTime, text, id, hwnd, code, dtp | a DateTime, or `.nil` for no date (SHOWNONE) |
| DROPDOWN, CLOSEUP, SETFOCUS, KILLFOCUS | id, hwnd, code, dtp | |

`code` is the notification code as upstream's DLL gives it, an unsigned
32-bit number (DTN_FORMATA is 4294966540). `getDateTime` answers `.nil` when the
SHOWNONE box is clear, and `setDateTime(.nil)` clears it. `closeMonthCal` closes
the calendar.

Two faults found on the way, both fixed in v0.34.0:
- **Command handlers got two arguments; upstream gives five**: wParam, lParam,
  id, notify code, and the control object (`.nil` for a menu item). A handler
  that read its id (`use arg info, hwnd, id`, as `fiscalReports.rex` does) got
  the string `ID`. This changes every connected command event.
- **`.Size` had no comparisons and no `equateTo`.** They are those of upstream's
  native class (ooDialog 4.2.2, `size_compare`): `= \= < <= > >=` compare areas,
  `== << <<= >> >>=` compare both sides. A Size compared with something that is
  not a Size answers as Object does (upstream's raised an error).

Tests: `tests/t38_dtpevents` (every event, the format string, SHOWNONE, UPDOWN,
the calendar); upstream's `fiscalReports.rex` and `userStringDTP.rex`, unchanged
(`tests/up13`). `t05` and `t26` now type into the page's picker.

Found in upstream and fixed there in ooDialog r13953 (bug #2219): `userStringDTP.rex`
stripped zeros from both ends of each number it read, so "10:30" became 01:03.
It now strips only leading zeros, keeps a lone 0, and still refuses "10:".

Not done:
- The calendar is the page's own, not a MonthCalendar control: `getMonthCal`
  answers `.nil`, and the MonthCalendar style and colours are kept, not used.
- Month and day names are English; Windows takes them from the user's locale.
- (The dialog's HELP, ACTIVATE and RESIZING came in v0.35.0.)

## List-view and tree-view events (v0.33.0)

The probe of upstream's examples now names each event that a program connects
and the port does not produce (`poke.tsv`). At v0.32.0 there were 22 such
connections in 12 examples. v0.33.0 produces these:

| Control | Event | Arguments (as upstream's DLL) |
|---|---|---|
| list-view | BEGINSCROLL, ENDSCROLL | id, dx, dy, listView, isBegin |
| list-view | BEGINDRAG, BEGINRDRAG | id, item, "x y", isLeftButton, listView |
| list-view | BEGINEDIT | id, item, editControl, listView; with willReply, `.false` stops the edit |
| list-view | ENDEDIT | id, item, text (`.nil` when cancelled), listView; the text is kept only when the handler (willReply) answers `.true` |
| list-view | DEFAULTEDIT | none called; the edited text is kept |
| list-view | GETINFOTIP | id, item, text, maxLen, listView; the answer is the tip |
| tree-view | KEYDOWN | id, virtual key, treeView |
| tree-view | BEGINDRAG, BEGINRDRAG | id, item, "x y", treeView; with willReply: id, item, Point, treeView, userData |
| tree-view | BEGINEDIT | id, item, treeView; with willReply: id, item, editControl, treeView, userData, and `.false` stops the edit |
| tree-view | ENDEDIT | id, item, text (or id, item when cancelled); the text is kept. With willReply: id, item, text or `.nil`, treeView, userData, and the text is kept on `.true` |
| tree-view | DEFAULTEDIT | none called; the edited text is kept |

- **Label editing** needs the `EDIT` style (`LVS_EDITLABELS`, `TVS_EDITLABELS`).
  F2, a click on the label of the item that was already selected, or
  `edit(item)` starts it; Enter or leaving the field ends it, Escape cancels.
  `endEdit` ends it from the program.
- **Drag** starts after the pointer moves 4 pixels with a button down.
  Upstream's own `defTreeDragHandler` runs unchanged: it polls the mouse, draws
  the drop target (`dropHighlight`), opens a folder after a second and moves
  the item. Test: `tests/up12/PropertySheetDemo` (upstream's example).
- **Tree-view**: `dropHighlight`, `dropHighlighted`, `makeFirstVisible`, the
  `INDROP` state of `itemInfo`, and `firstVisible` (the first item in view;
  before it answered the first root).
- Tests: `tests/t37_lvtvevents` (every row of the table), `tests/up9/oodListViews`
  (upstream's example, now with label edit and info tips),
  `tests/up12/PropertySheetDemo`.

Found in upstream and fixed there in ooDialog r13953 (bug #2219), the port's
upstream since v0.38.1: `defTreeDragHandler` did `reply 0` and ended with
`return 0`, so ooRexx raised Error 98.936 after every drop, on Windows too.

Not done:
- The edit control passed to BEGINEDIT is `.nil`; the field is the page's own.
- `defListDragHandler` moves icons with `setItemPos`; the page's icon view
  lays itself out, so the item does not move.
- Still connected and not produced (10 connections in 6 examples): the
  date-time picker's FORMAT, FORMATQUERY, KEYDOWN, DROPDOWN, KILLFOCUS,
  SETFOCUS and USERSTRING; the dialog's HELP, ACTIVATE and RESIZING.

## The rest of image lists (v0.32.0)

No native added. Test: `tests/t35_imagelists` (pictures made by
`tests/t35_imagelists.files/gen.py`).

- **Mask colour.** `imageList~addMasked(image, cRef)`: the pixels of the colour
  `cRef` are transparent. The colour goes to the page with the picture; the
  page makes a copy of the image without those pixels (a canvas), once for an
  image and a colour. The test reads the pixels back: the corner is
  transparent, the middle is not.
- **Views of a list-view.** `ICON`: tiles from left to right, the picture of
  the NORMAL image list above the label. `SMALLICON`: the small picture beside
  the label, from left to right. `LIST`: a column from top to bottom, then the
  next column. `REPORT` as before. The test measures where the rows are in
  each view.
- **STATE image list of a list-view.** With the `CHECKBOXES` style its
  pictures are the check box: picture 0 not checked, picture 1 checked; a click
  on the picture checks and sends the event. Without the style, an `LvItem`'s
  `stateImageIndex` n shows picture n - 1.
- **STATE image list of a tree-view.** `setStateImage(item, n)` shows picture n
  before the item's own picture (as Windows: picture 0 is not used).

Not done:
- An image list that changes after it was given to a control (`add`,
  `remove`): the control keeps the pictures it was given. Give the list again
  with `setImageList`.
- `add(image, mask)` with a mask bitmap; overlay images.
- The disabled and hot image lists of a tool bar.
- `getItem` does not answer the state image index of a row.
- Arranging and dragging the tiles of an icon view; `LIST` does not scroll
  sideways by whole columns.

## ResourceImage (v0.31.0)

7 natives; 1,166 of 1,182 are ported. Test: `tests/res/t36_resimage`, over
`images.dll`, a real binary made by llvm-rc and lld-link from `images.rc` (a
24-bit bitmap, an 8-bit bitmap with a colour table, an icon of two sizes, a
cursor). The test checks that the browser decodes each picture, its size, and
the colours of the two bitmaps.

`.ResourceImage~new(file)`, `~new(dialog)` and the old `~new(file, dialog)`;
`getImage(id, type, size, flags)`, `getImages(ids, ...)`, `isNull`,
`systemErrorCode`, `handle`, `release`.

The port still does not read .dll or .res files itself. The reader that is
plugged in (`.oodn~resourceProvider`, see "Binary resources") answers one more
message:

    resourceData(library, type, id)   ->   .nil, or the bytes of that resource

`type` is the number of the resource type: 1 cursor, 2 bitmap, 3 icon, 12
cursor group, 14 icon group. `id` is a number. The native layer makes a .bmp,
.ico or .cur file of the bytes and gives it to the page. With
oorexx_win_resources the message is four lines (see the class `Reader` in the
test).

- Bitmap: the resource is a .bmp file without its first 14 bytes; the layer
  writes them.
- Icon, cursor: of the sizes in the group, the one nearest the width asked for
  is taken (32 if no size is given), and of those the one with most colours.
- A ResourceImage of a dialog that is not a ResDialog stands for ooDialog.dll.
  Its four icons (IDs 11 to 14) are the KDE application icon; it has no other
  picture.
- A file that is not there: `isNull` is true and `systemErrorCode` is 126. A
  resource that is not there: a null Image, and `systemErrorCode` is 1814.
- Without a reader, `getImage` raises an error that says a reader is needed.
- Not done: the flags argument is ignored; a resource named by a string, not a
  number; a size for a bitmap (it keeps its own size).
- Upstream's examples that use ResourceImage name .dll files that upstream
  builds on Windows (`res.mak`); those binaries are not in the examples tree,
  so the examples still stop there.

Still missing at v0.31.0 (16), and why; all 16 are ported in v0.40.0:
- `catdlg_*` (4): CategoryDialog. Not planned then (reasons under "v0.29.0").
- The `*_test` debugging hooks, `routineTest` and `lv_zTest` (12): they have
  no defined behaviour.

## The KDE icons are a file of their own (v0.31.0)

Until v0.30.0 the build put the KDE icons into `dist/oodWeb.cls`. They are
under the LGPL and that file is under the CPL, so they are now apart:
`dist/oodKdeIcons.txt`, data only, with its own licence lines at the top.
`oodWeb.cls` reads it from its own directory the first time a system image is
asked for.

**A host that loads the port must now load five files, not four:**
`ooDialog.cls`, `oodWeb.cls`, `ooShapes.cls`, `oodPrint.cls`,
`oodKdeIcons.txt`, all in one directory. Without `oodKdeIcons.txt` nothing
fails: there are no system images, and a message box has no icon.

## Pictures from image lists (v0.30.0)

Test: `tests/up11/icons`; also `tests/up11` (upstream's tab owner example).

Until v0.29.0 an image list was kept and answered, and no control drew from
it. Now:

- **ListView**: `setImageList(list, SMALL | NORMAL)`; the picture of a row is
  the image index given to `addRow`, `add`, `insert`. Rows are drawn from the
  SMALL list, or from the NORMAL one if there is no SMALL list.
- **TreeView**: `setImageList(list)`; `insert(..., image, selectedImage)`. The
  selected item shows its selected picture.
- **Tab**: `setImageList(list)`; the image index of `insert` and `addFullSeq`.
- **ToolBar**: `setImageList(list)`; the bitmap index of each `TbButton`.
- **StatusBar**: `setIcon(image, part)`.
- An image added to an image list may be one bitmap of several pictures side
  by side, as Windows allows: a 64 x 16 bitmap added to a 16 x 16 list is four
  pictures. `getCount` now answers the pictures, as Windows does; before it
  answered the images added. A null image is not added and answers -1.
- Not done at v0.30.0 (v0.32.0 did the first three; see "The rest of image lists"): the mask colour of `addMasked` (the picture is drawn with its
  background), the STATE list of a list-view or tree-view, pictures in the
  icon views of a list-view, a picture changed after the item was made
  (`setItemImage`, `modify`), the disabled and hot lists of a tool bar.

## v0.29.0

2 natives; 1,159 of 1,182 are ported. Tests: `tests/t34_gridinfo`,
`tests/up11/tabOwnerDemoRc`.

- `MonthCalendar~getGridInfo(info)`: the dates, rectangle and name of a part
  of the calendar: CONTROL, NEXT, PREV, FOOTER, CALENDAR, HEADER, BODY, ROW,
  CELL. The page shows one calendar, so INDEX above 1 answers false.
  Upstream's DLL reads WHAT wrongly (RECT gives the name, NAME the rectangle,
  and only one of the three is answered); here each word asked for is
  answered.
- `dimBitmap`: Windows paints the bitmap onto the button in steps, as a grid
  of growing squares. Here it is painted once, whole.
- Upstream's `TabOwnerDemo.rex` now runs. It takes its pages from
  `TabOwnerDemo.dll`, which is not in the source tree; the same dialogs are in
  `rc\TabOwnerDemo.rc`. `tests/up11/tabOwnerDemoRc.rex` changes two things in
  a copy of the program (the page classes become RcControlDialog and get the
  `.rc` file) and runs the copy through all its tabs.
- Two faults that this example showed, both in dialogs that `fit()` had scaled
  down to the window: a page dialog made later was measured in the scaled
  pixels, so it came out smaller than the first pages; and the tab's rectangle
  was answered in scaled pixels, so the page was put in the wrong place. A
  dialog inside a scaled one now takes its units, and a tab answers its
  rectangles, in the dialog's own pixels. Other rectangle answers of a scaled
  dialog are still in screen pixels.
- Licence: see the top of this file and `NOTICE.md`. `dist/ooDialog.cls` now
  begins with ooDialog's own licence header, word for word; until v0.28.2 the
  generator replaced it by three lines of its own, which was a fault.

Still missing at v0.29.0 (23; 16 since v0.31.0, which ported `ri_*`), and why:
- `ri_*` (7): ResourceImage, needs the reader of binary resources.
- `catdlg_*` (4): CategoryDialog. Not planned (ported after all in v0.40.0). One Rexx object owns several
  dialog templates there, which the native layer's one-template-per-dialog
  state does not hold; upstream has deprecated the class and no upstream
  example uses it.
- The `*_test` debugging hooks, `routineTest` and `lv_zTest` (12): they have
  no defined behaviour.

## File dialog customizations (v0.28.0)

28 natives; 1,157 of 1,182 are ported. Test: `tests/t33_customize`.

A class that inherits `CommonDialogCustomizations` beside `OpenFileDialog` or
`SaveFileDialog` puts its own controls into the dialog. The port's file dialog
is itself an ooDialog dialog (`OodFileDialog` in `src/oodExtras.cls`), so the
controls are ordinary ooDialog controls drawn below the file type.

- Controls: `addCheckButton`, `addComboBox`, `addEditBox`, `addMenu`,
  `addPushButton`, `addRadioButtonList`, `addSeparator`, `addText`,
  `enableOpenDropDown`; items of a container with `addControlItem`; a label
  for several controls with `startVisualGroup` and `endVisualGroup`.
- Values, before the dialog, while it is shown (from an event method) and
  after it: `isChecked`, `check`, `uncheck`, `setCheckButtonState`,
  `getEditBoxText`, `setEditBoxText`, `getSelectedControlItem`,
  `setSelectedControlItem`, `getControlState`, `setControlState`,
  `getControlItemState`, `setControlItemState`, `setControlItemText`,
  `setControlLabel`, `removeControlItem`.
- Notices to the object given to `advise`: `onCheckButtonToggled`,
  `onButtonClicked`, `onItemSelected`, `onControlActivating` (before a menu
  opens).
- A menu is a button that opens a pop-up menu. The Open button's own list
  (`enableOpenDropDown`) is a small button beside it; choosing an item is
  Open with that item, as on Windows.
- Answers are the HRESULT numbers of Windows: 0, 2147942487 (E_INVALIDARG:
  no such control, or an ID in use), 2147549183 (E_UNEXPECTED: a control
  added while the dialog is shown), 2147500037 (E_FAIL: nothing selected).
  As on Windows, `removeAllControlItems` and `removeControlItem` for a radio
  button list answer 2147500033 (E_NOTIMPL).
- `makeProminent`: Windows puts the control beside the Open button; here it
  is drawn first.
- The dialog grows by one row for each control. A dialog with very many
  controls is taller than a phone screen; the page then scales it down.

## Tab owner dialog (v0.27.0)

11 natives; 1,129 of 1,182 are ported. Test: `tests/t32_tabowner`.

A dialog that inherits `TabOwnerDialog` has tab controls whose pages are
control dialogs. Upstream does not document these classes and its DLL still
prints debugging lines for them; this port follows the DLL's source.

- `.ControlDlgInfo~new(owner, managed, title, size)` and its `managed=`,
  `title=`, `size=`: given as owner data to a control dialog, it makes the
  dialog a managed page with that title and size.
- `.ManagedTab~new(tabID, pages, opts, startPage)`: the tab ID is a number or
  a symbol of the global `.constDir`. opts names the notices the owner wants:
  SELCHANGE, SELCHANGING, SETACTIVE, KILLACTIVE.
- `.TabOwnerDlgInfo~new(tabs)` and `add`: given as owner data to the owner.
- The owner labels each tab with its pages' titles and makes the start page.
  A page is made the first time its tab is chosen, over the tab's display
  area. Choosing a tab asks the page (`tabPageKillActive`,
  `tabPageSetActive`) or, if asked for, the owner (`tabOwnerKillActive`,
  `tabOwnerSetActive`); the set-active answer 0 accepts and another page's
  number sends the selection there. `tabOwnerSelChange` and
  `tabOwnerSelChanging` are sent if asked for.
- `getTabPage(tabID, pageIndex)`.
- Ok and Cancel of the owner go to `tabOwnerOk` and `tabOwnerCancel`: every
  page gets `endExecution`, then the owner ends with initCode 1 or 2.
- `Tab~focus(index)` now sends SELCHANGING and SELCHANGE, as Windows does.
- As upstream, a page's `execute` runs after its `initDialog` and sets the
  controls from the page's data attributes. Text put into a data-connected
  control in `initDialog` is therefore replaced.
- Pages may be UserControlDialog (tested), RcControlDialog (tested) or
  ResControlDialog (needs the reader of binary resources; not tested).
- RcControlDialog pages are tested since v0.29.0 (`tests/up11`).
- Not done: an owner that is a ResDialog does not start its tabs.
  `wantNotifications` is ignored.

## System images: KDE Breeze icons (v0.26.0)

The page has none of the images of Windows. KDE Breeze icons stand for them.
Test: `tests/t31_kdeimages`.

- `.Image~getImage(id, type)` and `.Image~fromIDs(ids, type)` answer a KDE
  icon for the `IDI_` and `OIC_` icons (application, hand, question,
  exclamation, asterisk, winlogo) and for the 26 `OBM_` bitmaps (close, the
  arrows, reduce, zoom, restore, check ...). The ID may be the number or the
  symbol. The same number means another image for another type, as on
  Windows: 32512 is IDI_APPLICATION as an icon and nothing as a bitmap.
- A message box shows the KDE icon for its ERROR, WARNING, QUESTION or
  INFORMATION icon. Before, it showed an emoji.
- The pressed (`...D`) and inactive (`...I`) bitmaps are the same picture as
  the normal one.
- Cursors (`OCR_`, `IDC_`) are not images here: the page asks the browser for
  a cursor by name, and the browser draws the cursor of the desktop it runs
  on.
- `src/kde-icons.map` says which icon stands for which image. To change one,
  edit that file, then, from this directory:

rexx tools/oodkde.rex PATH_TO_A_CLONE_OF_KDE_BREEZE_ICONS COMMIT

rexx tools/oodbuild.rex

- Licence. The 20 SVG files in `src/kde/` are unchanged copies from
  https://github.com/KDE/breeze-icons (commit 7e5fae79, 2026-11-17), GNU LGPL
  version 3 or later; `src/kde/COPYING-ICONS` is their licence text and
  `src/kde/SOURCE.txt` their origin. The build puts them, base64 encoded, into
  `dist/oodWeb.cls`.

## Natives added in v0.25.0

20 natives; 1,118 of 1,182 are ported. Test: `tests/t30_usermsg`.

- **addUserMsg** (`en_addUserMessage`). The page does not speak Windows
  messages, so a connection is served in three cases: `WM_COMMAND` (every
  command event of the page is matched against the message and its filters);
  `WM_SIZE` and `WM_MOVE` (as connectResize and connectMove); and any message
  the program itself sends to the dialog with `sendMessage` and its family,
  whose answer is the method's answer. Any other message of Windows itself is
  accepted and never arrives.
- **addUserSubclass**: the same for a control, for the messages the program
  sends to it. The method is a method of the dialog.
- **connectNotifyEvent**: CLICK, DBLCLK, ENTER, RCLICK, GOTFOCUS and
  LOSTFOCUS of any control; the method gets the ID and the control's handle.
  RDBLCLK and OUTOFMEMORY are accepted and not produced.
- **Menu~connectMenuEvent**: CONTEXTMENU is produced; INITMENU and
  INITMENUPOPUP are accepted and not produced.
- **.UpDown~deltaPosReply**: the answer of a DELTAPOS method now cancels the
  change or replaces the delta.
- **createPushButtonStem**. A width and height given are used; upstream's DLL
  replaces them by 50 and 14.
- **createToolBarWindow, createStatusBarWindow, createReBarWindow**: the bar
  is made in a dialog that is already shown.
- **.Window~new(handle)**: an object for any live dialog or control.
- **Routines**: `findWindow(caption)` finds a live dialog of this program by
  its title; `simpleFolderBrowse`; `locate` (it was ported before under a
  name the count did not see).
- **.Image**: `toID` (upstream's table of 83 symbols); `userIcon` answers the
  file given to `addIconResource`; `fromIDs` (since v0.26.0 it answers the KDE
  icons, see "System images").
- A method connected to an event may now answer nothing where an answer is
  optional. Before, that was reported as an error of the method.

## Natives added in v0.24.0

65 natives; 1,098 of 1,182 are ported. Tests: `tests/t26_scrollbar`,
`tests/t27_sheetpages`, `tests/t28_scattered`, `tests/t29_sheetpopup`.

- **ScrollBar control** (`createScrollBar`, `newScrollBar`): drawn as a range
  input. `setRange`, `getRange`, `setPos`, `getPos`; `connectScrollBarEvent`,
  `connectAllSBEvents`, `connectEachSBEvent` produce LINEUP, LINEDOWN, PAGEUP,
  PAGEDOWN, THUMBTRACK, THUMBPOSITION, TOP, BOTTOM and ENDSCROLL from the
  keys and the pointer. As on Windows the thumb moves only when the program
  sets the position. Presses faster than the program answers them can be
  lost: the page and the program run in turn.
- **Property sheet pages**: `addPage`, `insertPage`, `removePage`,
  `idToIndex`, `indexToID`, `hwndToIndex`, `indexToHwnd`, `indexToPage`,
  `setCurSelByID`, `pressButton`, `apply`, `setButtonText`,
  `enableWizButtons`, `showWizButtons`, `popup`, `popupAsChild` (the sheet is
  modeless: the dialog that opened it goes on working).
- **DateTimePicker**: `setRange` and `getRange` are real (the picker keeps
  the date inside them), `getIdealSize`, `getInfo`,
  `getMonthCalStyle`/`setMonthCalStyle` and the month calendar colours are
  kept and answered. `getMonthCal` answers .nil: the drop-down calendar is the
  page's own (the browser's until v0.33.0) and is not a control of the dialog.
- **ToolTip**: `setMargin`, `setTipBkColor` and `setTipTextColor` now change
  the tip the page draws (until v0.23.0 they did nothing); `getMargin`,
  `getTipBkColor`, `getTipTextColor`, `adjustRect`, `getBubbleSize` (measured
  by the page), `newToolRect`.
- **ListView**: `getItemPos`, `modifyColumnPx` (label, width, alignment).
  `setItemPos` answers false and `findNearestXY` -1: Windows does both in the
  icon views only, where the user places items; the page lays every view out
  in rows.
- **Others**: `Tab~getItemRect`, `ListBox~hitTestInfo` (the nearest item, as
  Windows answers), `TrackBar~getSelRange` (and the selection messages behind
  `initSelRange`, `clearSelRange`; the selection is kept, not drawn),
  `.VK~key2name`, `.Keyboard~getAsyncKeyState` (the keys held down in the
  page), `childWindowFromPoint`, `GroupBox~style=` (title left, centre,
  right), `ComboBox~getComboBoxInfo` (the page's combo box is one element, so
  the edit and list parts are answered as the combo box itself),
  `Button~getImage`/`setImage`, `Static~getImage`/`getIcon`,
  `ImageList~getIcon`, `TreeView~getStateImage`/`setStateImage` (the number is
  kept; state images are not drawn), `SystemMenu~revert`,
  `setForegroundWindow`, `setWindowRect`, `ProgressDialog~setInterruptible`.
- A directory answered by a native is read by index where the name is also a
  method of every object: `range["START"]`, not `range~start` (the same on
  Windows).

## Natives added in v0.21.0

192 natives, in these families. Tests: `t20_lvrows`, `t21_natives`,
`t22_statusbar` (programs of this project: no upstream example runs these
without something else that is missing).

- LvItem, LvSubItem, LvFullRow (54) and the list-view methods that use them:
  addFullRow, prependFullRow, insertFullRow, addRowFromArray, getFullRow,
  getItem, getSubitem, modifyItem, modifySubitem, modifyFullRow,
  setFullRowText, setItemState, sortItems (InternalListViewSort by a column's
  texts, or a method of the dialog that compares two rows' item data).
  Image indexes, indent, group and columns of an item are kept and answered;
  the page draws no item images.
- StatusBar (15): a real control, a bar along the bottom of the dialog. Parts
  by their right edges, texts, tips, simple mode, a part's rectangle, minimum
  height, background colour. Icons are kept and answered, not drawn.
- Windows by handle: getWindowText, setWindowText, showWindow / hideWindow and
  their Fast forms, sendMessageToControl, sendMessageToWindow.
- A control's connectKeyPress, connectFKeyPress, disconnectKeyPress,
  hasKeyPressConnection: the method runs only while that control has the
  focus and gets the control as its sixth argument.
- The dialog's backgroundColor, backgroundSysColor, tiledBackgroundBitmap,
  setTabStop. The list-view's bkColor, textColor, textBkColor, stringWidthPx,
  getColumnOrder.
- Item data of a combo box (it follows its item when others are inserted) and
  removeItemData of a tree-view; the edit's lineFromIndex, lineIndex,
  lineLength, getCue, getRect / setRect, setTabStops; a control's textSize;
  the button's getTextMargin / setTextMargin.
- The old names of the create methods: addButton, addCheckBox,
  addRadioButton, addGroupBox, addEntryLine, addPasswordLine, addListBox,
  addComboBox, addTreeControl, addListControl, addSliderControl,
  addTabControl, with the arguments in the old order.
- DlgUtil's arithmetic (shiftLeft, sShiftRight, signed32, sloWord ...),
  screenArea, windowFromPoint.

What is an answer and not a function:
- SM (20): the screen size is the page's; the other 18 are the fixed values of
  a Windows desktop at 96 DPI.
- SPI (19): a page cannot change the system. A value that is set is kept for
  the run and answered back; setWorkArea and setNonClientMetrics do nothing.
- OS (5): every "is at least" answers true, is64bit true.
- 26 natives accept their call and do nothing, because there is nothing for
  them to do here: the init and unInit of the three row classes,
  fixFullRowColumns, putControl, putInBag, dumpMessageTable, setWindowTheme,
  redrawRect, clearRect, halt, terminate, setGroup, the edit's balloon tip
  (answers false), settingChanged, shellChangeNotify, and the list-view's
  setColumnOrder, which answers true only for the order the columns have.

## Printing (the standby printer)

ooDialog has no printing classes, and none of the upstream examples prints:
their Print buttons show a message. A page has no printer device either. So
printing here is an addition, `src/oodPrint.cls`, built on the estate's ooRexx
PDF writer (package `oorexx_pdf` of animatedads/alchemy, written for Alchemy
reports). The program makes a PDF; the page shows it in a panel with Print,
Open, Save and Close, each started by the user's click.

    ::requires "oodPrint.cls"
    .OodPrint~listView(listView, title, fileName)   -- columns and rows, as a table
    .OodPrint~text(text, title, fileName)           -- paragraphs
    .OodPrint~report(aPdfFlowReport, fileName)      -- a report the program built
    .OodPrint~file(path, title)                     -- any file, as it is

Each answers the number of bytes handed over. `.oodn~deliver(path, title,
mime)` is the call underneath, for any file of the program's file system.

A program that prints needs six files of the estate beside it. They are not
in this repository. Collect them from a clone of animatedads/alchemy:

    rexx tools/oodpdfkit.rex PATH_TO_ALCHEMY_CLONE OUT_DIR

The tool logs each step and applies two repairs to `PdfCore.cls` of oorexx_pdf
v0.1-dev6 when they are needed. Without the first the file does not parse (a
string without its closing quote). Without the second, "(" and ")" print with
a backslash before them and a backslash in a text is lost (the escapes are
written as in C; Rexx has none). Both are faults of the estate's package and
are reported to it; the tool changes nothing once they are repaired there.

Test: `tests/print/t19_print`, run with the kit as the tree:

    python3 tools/oodtest.py --tree OUT_DIR tests/print/t19_print.rex

It reads each PDF back with `pdfinfo` and `pdftotext` (the harness step
`pdf`), programs that have nothing to do with the writer.

Not done, not checked:
- Headless Chromium has no PDF viewer: the panel's frame is empty there. That
  a real browser shows the PDF in it, and that Print prints it, is not checked.
  Open and Save are plain links.
- The PDF writer's Helvetica path writes text as WinAnsi. Text outside it
  (Greek, Cyrillic, CJK) needs the writer's managed fonts, which call
  Fontconfig: not available in the browser.
- No sample on the demo page: the kit is not in this repository.
- Printing a dialog's fields, and printing what a program drew (the GDI
  calls), are not done.

## Tool tips

A ToolTip is drawn by the page as one floating box. It is not the browser's
`title` text, so the program decides the text, the delay, the width and the
place. Ported from oodToolTip.cpp: createToolTip; addTool, addToolRect,
addToolEx, delTool; a tool that is a whole window or a rectangle of one; text
that is fixed, or asked each time (omitted, empty or TEXTCALLBACK) with the
NEEDTEXT event; the SHOW and POP events with connectToolTipEvent; setTitle,
setMaxTipWidth, setDelayTime / getDelayTime, activate, pop; enumTools,
getToolCount, getToolInfo, getCurrentToolInfo, hitTestInfo, updateTipText;
the ToolInfo class; manageAtypicalTool with RELAY, NORELAY, NEEDTEXT, SHOW and
POP; a tip placed by the program with setWindowPos from its SHOW method;
getToolTips of a tree-view, with the tree-view's GETINFOTIP event. For these
the tree-view got hitTestInfo and getItemRect.

Three upstream examples run unchanged as tests (`tests/up8`): `toolTip.rex`,
`customPositionToolTip.rex`, `manageControlTool.rex`. The tests move the
pointer and check the tip's text and place.

Differences from Windows:
- Only the INITIAL delay is used. A tip stays until the pointer leaves its
  tool; AUTOPOP and RESHOW are kept and answered but do not act.
- The balloon style, the title's icon, margins, colours and the window theme
  are accepted and not drawn. Tracking tool tips (trackActivate,
  trackPosition), popUp and update are accepted and do nothing. LINKCLICK is
  never sent.
- RELAY is sent for pointer moves only, with the message name `mouseMove`.
- getToolTips of a list-view answers a ToolTip that never shows.
- The dropped list of a combo box belongs to the browser and is not a window.
  getComboBoxInfo is not ported, so `comboBoxToolTip.rex` stops there.
- A touch screen has no resting pointer: tips do not appear on a phone.

## Month calendar

A month grid with previous and next, today's date and one selected day: the
`date` attribute, getMinRect, setRange and getRange, getMonthRange,
setDayState and the DayState / DayStates classes (bold days), the SELECT,
SELCHANGE and GETDAYSTATE events, setToday, setFirstDayOfWeek, hitTestInfo.
One month is shown and one day is selected: no multi-selection, no year or
decade views, no colours.

## Documentation for other tasks

The sphere `oodialog-wasm` (in `sphere/`) holds what another task needs: the
renderer contract, the seams, the differences from Windows, the harness, how to
port a native, and the lessons. Its articles are data in
`sphere-src/articles.py`; `tools/oodsphere.py` builds, checks and packages the
sphere with the estate's Sphere Editor after each release. It is not yet in the
estate's sphere list: that needs a push to `animatedads/alchemy`.

## In-place editing in a list-view

`control~setParent(listView)` shows an edit or combo box on the list-view and
places it in the list-view's client area; `isGrandChild` sends RETURN, ESCAPE,
(TAB) and the loss of focus to the dialog (onEditGrandChildEvent,
onComboBoxGrandChildEvent); getItemRect and getSubitemRect give the cell;
BEGINSCROLL and ENDSCROLL are produced. A `.Rect` given to setWindowPos is a
point / size rectangle, as in ooDialog (this layer read it as left, top,
right, bottom before v0.15.0).

List boxes: setTabulators / setListTabulators. An option of the page cannot
show a tab, so the entry is shown with each tab filled out to its stop; its
text stays as the program gave it.

## The Mouse class

`.Mouse~new(dialog | control)`; connectEvent for the button, move, wheel, hover
and leave events with ooDialog's arguments (key state, point, mouse, delta);
capture and releaseCapture (moves and releases anywhere on the page then go to
the capturing window); dragDetect; getCursorPos; isButtonDown; loadCursor,
loadCursorFromFile and setCursor (CSS cursors and .cur files). A connected
MOUSEWHEEL takes the wheel from the browser, so the program scrolls. The page
cannot move or confine the pointer: setCursorPos and clipCursor do nothing.
Also new with it: mapWindowPoints, the list-view's hitTestInfo and getItemInfo,
the edit control's scrollCommand.

## Event methods and msSleep

ooDialog runs an event method on a thread of its own. Here the event methods
run on the thread that takes the page's events. So that a method which draws in
a loop does not freeze its dialog, `msSleep` handles the other events while it
waits: the Interrupt button of `oodraw.rex` works. Only the thread that takes
the events does this; a thread the program started itself (the animation of
`oowalker.rex`) just sleeps, or an event method waiting for that thread to stop
could be run inside the thread's own sleep and wait for ever (v0.13.0 did
that, one run in five). A loop that never calls
msSleep (or returns) still holds the dialog. Once a method's dialog has been
closed, its msSleep returns at once, so the program can end.

## .application~srcDir

It is the directory of the program that was started (the bottom of the call
stack), not of `oodWeb.cls`. Reported by the Qt6 renderer task, where the two
differ; in the browser they are the same directory. Checked with the Node
runtime on Linux, and by `tests/t17_srcdir`.

## System classes (winsystm.cls)

`winsystm.cls` and OLE are Windows system libraries, not ooDialog. Since
v0.43.0 the layer carries the ooDialog Qt6 chat's `winsystm.cls`: its
WindowsClipboard works on the renderer's clipboard (`__ood.clipboard`).
WindowsRegistry, WindowsProgramManager and WindowsEventLog are Windows itself:
they exist and raise 98.900 when made. Since v0.43.1 (the Qt6 chat's v0.32.1
file) WindowsManager, WindowObject and MenuObject work over AT-SPI on D-Bus on
a Linux desktop that has the estate's D-Bus connector; on the page, making a
WindowsManager raises 98.900 naming what it needs. The sweep marks a program that stops there `outside`.
OLE is not provided. For a WindowsManager of this machine's own, the seam is
still there: `.oodn~windows` (the dialogs on the page as their ooDialog
objects, oldest first; asserted by `tests/t14_owned`) and ooDialog's own API on
those objects.

## Binary Windows resources (ResDialog, BinaryMenuBar)

This layer does not read `.dll` or `.res` files; a reader is plugged in:

    .oodn~resourceProvider = aReader

`aReader` answers `dialogTemplate(library, id)` and `menuTemplate(library, id)`.
The contract (fields, control kinds, style keywords) is the comment above
`resourceProvider` in `src/oodWeb.cls`; `tests/t06_resdialog.rex` runs a
ResDialog and a BinaryMenuBar over a stand-in reader and is the acceptance
test a real reader must also pass.

A real reader exists: `oorexx_win_resources` v0.1 (animatedads/alchemy, draft
PR #146, by Claude (Opus 5.5)), pure ooRexx, reading `.res` files and the
`.rsrc` section of `.dll`/`.exe` files. Its hand-off test,
`tests/res/t07_resdialog_binary.rex`, is copied here unmodified with its
`WinResources.cls` and `app.dll` (PR head 4480bf0a) and passes in headless
Chromium: a ResDialog and a BinaryMenuBar read from a real PE file inside
ooRexx/WASM. `tools/oodtest.py` sends `.dll`, `.exe` and `.res` files to the
WASM file system as bytes.

## Not yet (the sweep's order of need)

connectActivate,
connectHelp, connectPosChanged and connectResizing (accepted, not produced);
wizard header and
watermark images; the tool bar's and re-bar's events, the button's DROPDOWN,
the month calendar's VIEWCHANGE (see "Events the classes connect (v0.41.0)").

## Known

A property sheet's tab control can be narrower than its row of tabs.
Setting an edit control's text from the program sends its CHANGE and UPDATE
events, as Windows does.

An event keyword this layer cannot produce yet (for example a list-view's
BEGINSCROLL) is accepted by connectXxxEvent, and a line saying so is written
to the program's output; the event never arrives.

`.DlgUtil~version` reports 4.2.5. Windows file names in samples (`rc\CALC.RC`)
are resolved with `/` and without regard to case. `.OS` answers as a Windows
newer than any it is asked about. Not yet run in the Playground or on a real
phone (the demo page is checked at a phone's width in headless Chromium).
