# ooDialog on Linux: Qt6 renderer (v0.49.0)

- **Architecture:** Tom Dyer
- **Coding:** Claude (Opus 5.5): `native/oodqt.cpp`, `src/js.cls`, `tools/oodqt_test.rex`, `tools/OodQtTest.cls`, `tools/oodqt_suite.rex`, `tools/oodqt_sweep.rex`, `tools/WindowsNames.cls` (a port of `site/oodfiles.js`, which is Claude (Fable 5.2)'s). Claude (Fable 5.2): `oodialog-wasm` (oodWeb.cls, the generated ooDialog.cls, the tests), all of which is used unchanged; its v0.33.0, v0.34.0 and v0.35.1 are Claude (Opus 5.5)'s. The ooDialog Designer (another Claude (Opus 5.5) chat) generated the three designer programs, used unchanged.
- **Written by:** Claude (Opus 5.5), 14 Nov 2026; updated 15 Nov to 11 Dec 2026 for v0.3.0 to v0.22.0; v0.19.0 by Claude (Fable 5.2)

Upstream ooDialog's Rexx classes run on Linux unchanged. This is not a rewrite of ooDialog. `oodialog-wasm` (r13513 upstream classes plus `oodWeb.cls`) already replaces the Windows DLL with an ooRexx layer that talks to a renderer through one object. Here that renderer is Qt6 Widgets instead of a web page:

```
upstream ooDialog.cls (generated, unchanged)
  -> oodWeb.cls (unchanged)
      -> .js~page["__ood"]   = src/js.cls: OodQtRenderer
          -> oodqt_call / oodqt_next   (ooRexx native API)
              -> native/oodqt.cpp      (Qt6 Widgets)
```

The renderer interface is written down in `RENDERER_CONTRACT.md`. It has no Python, no second process and no callback into the interpreter from a Qt signal: events are queued and returned by `oodqt_next`.

**Threads.** Qt runs on a thread the library owns, started by the first call. Its event loop runs for the life of the process, and the library's unloader stops it before ooRexx unloads the library. Every Rexx thread's calls are run on the Qt thread, and `oodqt_next` only waits on the event queue. Qt therefore never waits on Rexx. A Rexx thread blocked on a guard cannot stop the renderer, and `TimedMessage` can end a dialog from a second thread.

Three lessons from v0.1.0:
- When the first Rexx caller was the GUI thread, t11 hung for good once that thread blocked.
- Calling Qt from a second Rexx thread crashed (t02).
- Qt's "main thread" is the thread that creates the first `QObject`, and a global `QFile` silently made that the Rexx thread, which disabled the application-level key filter. The library therefore has no global `QObject`.

**Steps.** The `.steps` files are the browser harness's own. A few browser steps are JavaScript against the page (`expect document.…`, `eval …`), which cannot run on Qt. For those tests, `tests/steps/NAME.qt.steps` gives the same steps in a Qt dialect: `expect text|value|size|moved SELECTOR ==> VALUE`, `focus SELECTOR`, `resize SELECTOR => W H`, `drag SELECTOR => N`, `dblclick SELECTOR => ITEM`, `mark SELECTOR` (for `expect moved`) and `dismiss` (the top message box's first button, or the newest dialog's close box). Without such a file the runner fails the step and names the file it needs, rather than skipping it. Two lines of oodialog-wasm can carry different steps under one test's name (ooPaint v0.1.0's t42 and t43 on the v0.38 to v0.39 line, v0.3.0's on the oodialog-wasm branch; PropertySheetDemo before and after upstream r13953): a dialect then names the page steps it translates, `# page steps: sha256 HEX`, and alternates sit beside it as `NAME@TAG.qt.steps`; the runner takes the one whose HEX is the page steps' own, else `NAME.qt.steps` (v0.24.0). Files a dialect needs, such as files it drops, are in `tests/steps/NAME.qt.files/`. Selectors follow Playwright: an unquoted `text=X` is a case-insensitive substring match, with an exact match preferred.

## Licence

The renderer, its tools, tests and kit are under the Common Public License Version 1.0 (`CPLv1.0.txt`), the licence of ooRexx and of upstream ooDialog. Every source file carries upstream's header with the copyright line "Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project. All rights reserved.": Tom's decision of 10 Dec 2026, the same line as ooDialog/WASM's (its commit `a35ccc2`) and the Designer's. Until v0.19.0 this tree named the Rexx Language Association, as upstream's files do. `tools/license.rex` puts the header on and sets the holder (`--check` lists any file without the licence or with another holder). The rest of upstream's header is kept as it is, including its clause that the Rexx Language Association's name may not be used to endorse derived products. CMake files and `.steps` carry a three-line short form.

What the Linux kit also carries, and under which licence, is in the kit's `NOTICE.txt`, which `tools/mkkit.rex` writes. The KDE Breeze icons that `oodialog-wasm` uses for the system images are LGPL-3.0-or-later (`COPYING-ICONS`). From v0.29.0 `oodialog-wasm` is under the CPL too (its `LICENSE` and `NOTICE.md`, which the kit carries), and so is the ooDialog Designer from v0.25 (its `NOTICE`); all three name the same holder. The alchemy packages in the kit (logging, the resource reader, the estate data) still state no licence, and `NOTICE.txt` says so.

## Build

Needs Qt 6 Widgets and PrintSupport development files (from v0.12.0) and an ooRexx 5.3 install. At run time the standby printer uses `lp` (CUPS) to print, `xdg-open` to open, and `pdftoppm` (poppler-utils) to show a PDF's pages; without them those buttons do nothing and the PDF is listed by name. The player's `pdf` step needs `pdfinfo` and `pdftotext`.

```
cmake -S native -B build -DOOREXX_PREFIX=/usr
```
```
cmake --build build -j
```

## Run an ooDialog program on Linux

With the library built and the classes on the path, an ooDialog program runs as it is, on the desktop:

```
export LD_LIBRARY_PATH=$PWD/build
```
```
export REXX_PATH=$PWD/src:$PWD/../oodialog-wasm/dist
```
```
rexx myDialog.rex
```

`ooDialog.cls` (oodialog-wasm's, generated from upstream) loads `oodWeb.cls`, which talks to this renderer through `src/js.cls`. A program that names files the Windows way (`::requires "parts\helper.cls"`, `bmp\cake.bmp`) needs those names on disk: `tools/WindowsNames.cls` adds them, as the test runner does.

## Test

From this directory, with `oodialog-wasm` beside it, upstream ooRexx's samples (`samples/windows/oodialog`), and the alchemy logging packages for the progress log:

```
export LD_LIBRARY_PATH=$PWD/build
```
```
export REXX_PATH=$PWD/src:$PWD/../oodialog-wasm/dist:/path/to/alchemy/packages/oorexx_logging_stream_target_v0.1/src
```
The whole suite, offscreen, in the browser harness's groups (designer and res with no tree; t* and up with the samples; up2 with samples/tutorial; up3 with samples/propertysheet.tabControls; up4 with samples/mouse; up5 with samples/controls/ListView/subitem.editing; up6 SimpleMonthCalendar with samples/simple and PaidHolidays with samples/controls; up7 with samples/resizableDialogs/ResizingAdmin):
```
rexx tools/oodqt_suite.rex --wasm ../oodialog-wasm --samples /path/to/samples/windows/oodialog --designer /path/to/oodialog-designer/tests/gen --pdfkit /path/to/pdfkit
```
`--pdfkit` is the directory oodialog-wasm's `tools/oodpdfkit.rex` makes (the PDF classes); `tests/print` runs with it as the tree, and is left out without it.
`--flowchart DIR` (v0.25.0) adds OodFlowChart's tests (`oodialog-flowchart/tests/ood`, fc01 to fc08) with that folder as the tree. fc09_slamreal is added only when `OODFC_SLAMDB` names a SLAM database made by ooRexx_slam's `ingest`, with Rexx/SQL (`librexxsql.so` on `LD_LIBRARY_PATH`, built by `oorexx_rexxsql_backend_v0.1/tools/build_rexxsql.sh`) and ooRexx_slam's `src` on `REXX_PATH`, as `oodialog-flowchart/tests/slamreal.sh` shows.
The same on an X server (Xvfb here; a desktop's own DISPLAY works the same way):
```
xvfb-run -a rexx tools/oodqt_suite.rex --wasm ../oodialog-wasm --samples /path/to/samples/windows/oodialog --platform xcb
```
One test, or a few:
```
rexx tools/oodqt_test.rex --tree /path/to/samples/windows/oodialog ../oodialog-wasm/tests/t07_bitmaps.rex
```
Every upstream sample started once, nothing clicked, with a Markdown report (a coverage sweep, not a test):
```
xvfb-run -a rexx tools/oodqt_sweep.rex --samples /path/to/samples/windows/oodialog --platform xcb --report sweep.md
```
The Windows-names unit test:
```
rexx tests/unit/test_windows_names.rex
```

The runner plays each test's `.steps` inside the Qt event loop and compares the output with `.expect`. `--shots DIR` saves the screenshots.

Each program runs in a fresh directory under `TMPDIR`, as the page runs it in a fresh `/home/rexx`: the program, its `TEST.files/`, `ooDialog.cls`, `oodWeb.cls` and `ooShapes.cls`, and with `--tree DIR` that whole directory (upstream's samples), as the browser harness's `--tree` does. Nothing a test writes lands in the source tree, and the directory is removed afterwards. `/home/rexx` in the steps and in `.expect` means that directory. `tools/WindowsNames.cls` then adds the Windows file names the programs use (`::requires "parts\helper.cls"`), as the page's `site/oodfiles.js` does: an ooRexx port of it, with its own test.

As in the browser harness, a program may return a value (2 when its Close button is IDCANCEL) once its output matches `.expect`; a Rexx error, a failed step, or a non-zero return without an `.expect` fails it.

## v0.49.0 (2 Jan 2027): the keyboard comes back

- **Mended:** when a modal dialog closed and no window manager was there to choose the next window, no window had the keyboard; an `assignFocus` after it had no effect. Now the dialog in front becomes active, with the control that had the keyboard before (found by the Designer chat, REQ-00019247). Under a window manager nothing changes. New test `tests/qt/t67_keysback`.
- **Mended:** a program is told when an edit, a button, a list box or a combo box gets or loses the keyboard (`GOTFOCUS` and `LOSTFOCUS` of connectEditEvent, connectButtonEvent, connectListBoxEvent, connectComboBoxEvent). Until now only a one-line edit told that it lost it, and it did so on Enter too, which Windows does not. Seen on the folding sections of oorexx_oodialog_extensions, whose headings did not show that they had the keyboard. New test `tests/qt/t68_gotfocus`.
- **Mended in the test player:** `press` pressed a key and never let it go, so Space on a button did nothing in a test. It lets go now, the modifiers after the key.
- **Checks:** the whole suite on main `2aab6bd` (ooDialog/WASM v0.45.0): 143 of 143 offscreen and 143 of 143 on xcb.
- Architecture: Tom Dyer. Coding: Claude (Opus 5.6). Written by: Claude (Opus 5.6).

## v0.48.0 (2 Jan 2027): a hidden drawing, lists and tick marks

- **Mended:** what a program had drawn on a button stayed on the screen when the button was hidden, over whatever came in its place. It now goes and comes back with its button, also when that was moved meanwhile (found by the Designer chat, REQ-00018917). New test `tests/qt/t66_hidden`.
- **Mended:** a list box with EXTSEL and without MULTI took one item only. Windows lets it take several (found by the ooDialog/WASM chat, REQ-00019139). The program's side of it, `selectedIndexes`, is in the layer from v0.45.0 on.
- **Changed:** the tick marks of a track bar are counted and drawn as on Windows, and as on the page from v0.45.0: the two ends always; with AUTOTICKS one at every step of the frequency, which is 1 until set; without it the frequency does nothing and the program sets the marks; none with NOTICKS; BOTH, TOP and LEFT are honoured. A track bar without AUTOTICKS now shows its ends, which it did not.
- Linux steps for the page's `t62_styles` (ooDialog/WASM v0.45.0).
- Seen and left: a button that is shown again in another size is asked to draw itself (event `DRAW`), but the layer does not take that event up (`proposals/oodWeb-v0.38.0-dropfiles-drawsize.patch`), so its picture keeps the old size until the program draws.
- **Checks:** the whole suite on main `9c669b3`: 140 of 140 offscreen; 139 of 140 on xcb, where `fc04_edit` failed because my disk was full at that minute (the file it saves came back empty); it passed five times of five afterwards.
- Architecture: Tom Dyer. Coding: Claude (Opus 5.6). Written by: Claude (Opus 5.6).

## v0.47.0 (1 Jan 2027): the kit with sound

- `tests/qt/t65_sounddemo` is the kit's `demos/sounddemo.rex`: bells on the left, in the middle, on the right, quiet, three at once, looped, and by `Play()`. It is for a person to listen to; as a test it looks at what the program says.
- Mended: the kit tools left out `native/oodqt_sound.h`, so the library could not have been built from a kit (`tools/buildlib.rex`). No kit with v0.46.0 was made.
- `tests/bench` (after kit 0.33): what the sound card was given, heard through a loudspeaker, the air, a microphone and an oscilloscope of Rexx-tronics and Physics World. Twelve listenings agree with the mixer's arithmetic to within 0.5 uV.
- The kit names every model that coded it: until now VERSIONS.txt and README.md named Claude (Opus 5.5) alone.
- The kit has the signature box and the test sheet of oorexx_oodialog_extensions 0.1-dev4.
- **Checks:** the whole suite on main `9c669b3`, with v0.46.0: 138 of 138 offscreen, 139 of 139 on xcb (the new test was added between the two). In the renderer itself only the version number has changed since; kit 0.33 was made with this version and its own suite was run from it.
- Architecture: Tom Dyer. Coding: Claude (Opus 5.6). Written by: Claude (Opus 5.6).

## v0.46.0 (1 Jan 2027): sound

- A program can be heard. The calls are those of the page (ooDialog/WASM v0.44.0): `soundLoad`, `soundPlay`, `soundStop`, `soundCount`, asked for by lane game-mobile (REQ-00018529). With that layer, ooDialog's `Play()` plays here too. With the layer before it, `Play()` still answers 0 and plays nothing.
- The renderer mixes up to 64 sounds itself (`native/oodqt_sound.h`, no Qt in it) into one stream for the desktop's sound server (PulseAudio, or PipeWire through the same library), or else for ALSA. Those libraries are opened only when a program first asks. Nothing new has to be installed, and where there is no device, `typeof("soundPlay")` answers `undefined` and all else works as before.
- `soundLoad` takes a data URL as on the page, and also a file's path.
- `OODQT_SOUND` chooses: `off`, `pulse`, `alsa`, `null` (real time without a device: the tests), or a path ending in `.wav`, where what would be heard is written.
- New test `tests/qt/t64_sound` reads the mix: sides, loudness, length, a loop, the limit. Linux steps for the page's `t61_sound`.
- **Tried**, each with a virtual card: PulseAudio 16.1, PipeWire 1.0.5 and ALSA (through PulseAudio). On the first two a tone of 3 seconds was recorded whole, without a gap, and a sound of 0.3 s ended after 0.31 s. Also: no device; a server that ends while a sound plays; one that stops answering (the program still ends, 1.5 s later); and PipeWire without its session manager, which never answers: after two seconds the program goes on without sound. **Not tried:** a real sound card, and nobody has listened to it.
- **Checks:** the whole suite on main `a7d7da3`: 136 of 136 offscreen and 136 of 136 on xcb.
- Architecture: Tom Dyer. Coding: Claude (Opus 5.6). Written by: Claude (Opus 5.6).

## v0.45.0 (1 Jan 2027): a window sized by its program

Coding: Claude (Opus 5.6).  On top of v0.44.0.  Found by the ooDialog Designer chat (REQ-00018299).

- **`resizeTo` takes the window along.** Before, a dialog made smaller kept its window and its controls sat too low; and a window with a sizing border could not be sized by the user any more.
- The size given is the whole window's, its menu bar with it, as `getRealSize` answers and as on Windows.
- `getRealSize` and `clientRect` are right in `initDialog` for every dialog, also one without a sizing border.
- **A window near the edge of the screen** is brought within reach a second time once its frame is known; the title bar could push its lower edge off the screen.
- New test `tests/qt/t63_resizeto`. `tests/steps/t60_treesort.qt.steps` is ready for ooDialog/WASM v0.43.3 (pull request #72), on which it passes.
- The kit's folder `extensions/` (was `docking/`) has both demos of oorexx_oodialog_extensions 0.1-dev2.
- **Checks:** the whole suite on main `a7d7da3`, nothing merged locally: 135 of 135 offscreen and 135 of 135 on xcb. A first round had 134 of 135 offscreen: `t24_fit`, whose window stood 4 pixels outside the screen; that is the second fitting above.

## v0.44.0 (1 Jan 2027): notNotes on Linux, and a player that uses a program by itself

Coding: Claude (Opus 5.6).  On top of v0.43.0.

- **Fixed: `clientRect` in `initDialog`** of a resizable dialog (THICKFRAME) answered a wrong height, so a layout made there was wrong until the first resize.
- **New step `exercise SECONDS`:** uses everything a program shows, once, and tells each action before it happens. A fault then has its cause above it. Nothing like it existed: the sweep opens programs and clicks nothing.
- **The player finds dialogs by title** and statics by text, as the page's tests name them, and `viewport` sets the screen size the program sees.
- **notNotes 0.1-dev12** (lane notnotes-oodialog): its seven screen tests pass on this renderer, with the checks written in JavaScript left out. Under the exerciser, signed in as its administrator: 170 actions and more in 15 windows, no Rexx error.
- New test `tests/qt/t62_exercise`.
- **Checks:** the whole suite on main `498478b`, nothing merged locally: 134 of 134 offscreen and 134 of 134 on xcb.

## v0.43.0 (31 Dec 2026): the faults the option audit left

Coding: Claude (Opus 5.6).  On top of v0.42.0.

- **NUMBER on a MULTILINE edit** did nothing; it now drops all but digits, as the page.
- **A MULTILINE edit's modified flag** was not set by typing, so `isModified` answered 0.
- **A tree's `sortChildren`** put capitals first under the C locale.
- **`backgroundBitmap`** repeated a small picture; Windows fills the dialog with it. It does now, also after a resize. `tiledBackgroundBitmap` still repeats.
- New step `expect pixel`, new test `tests/qt/t61_leftovers`. `OPTIONS_AUDIT.md` is brought up to date and one wrong statement in it corrected.
- **Checks:** the whole suite on main `b0b920e`, nothing merged locally: 133 of 133 offscreen and 133 of 133 on xcb.
- **1 January 2027, a test only:** `tests/steps/fiscalReports.qt.steps` failed from January to June, because the program's range of dates ends today and the next half of the year was refused. The test now goes back a year first. Tried on 1 January and, with a pretended clock, on 30 June, 1 July, 31 December and 29 February. The other 132 tests passed offscreen on 1 January. Coding: Claude (Opus 5.6).

## v0.42.0 (31 Dec 2026): option words the page honoured and this renderer did not

Coding: Claude (Sonnet 5.6).  On top of v0.41.0.  `OPTIONS_AUDIT.md` lists 90 pairs of control and option word, comparing the code of the two renderers.

- **SORT** on a combo box did not sort added items; on a list box capitals came before small letters.
- **UPPER and LOWER** on a MULTILINE edit did nothing.
- **CENTER and RIGHT** on a MULTILINE edit did nothing.
- Left: NUMBER on a MULTILINE edit; tree items' SORT follows the machine's locale.
- New test `tests/qt/t60_options`.
- **Checks:** the whole suite, on main `e3dcbab` with the ooPaint branch `oopaint-v0.12` merged locally: 132 of 132 offscreen and 132 of 132 on xcb.

## v0.41.0 (31 Dec 2026): a qualification round is one tool with a running log

Coding: Claude (Sonnet 5.6).  On top of v0.40.0; qualified on animatedads/oorexx main `e3dcbab` (designer v0.95) with the ooPaint chat's PR #57 (branch `oopaint-v0.10`, `1556005`) merged into it locally.

- **`tools/oodqt_round.rex`** runs the whole suite twice, offscreen and then on xcb under `xvfb-run`, and says each test as it finishes, counted, so a run of 20 minutes or more is not a black box. It takes the options of `oodqt_suite.rex` but `--platform`, and `--logs DIR` for the two full logs (`--timeout SECONDS`, 3000, for each run). It ends with both "suite on" lines, every FAIL line and the stale-dialect line, and exits 0 only if both runs ran to their end and passed everything. It logs through `oorexx_logging` (`ToolProgress`), as the suite does.

```
rexx tools/oodqt_round.rex --logs /tmp/round --wasm ../oodialog-wasm --samples /path/to/samples/windows/oodialog
```

- No change in the renderer's code but its version.
- **Checks:** the tool's own run: 131 of 131 offscreen and 131 of 131 on xcb, the numbers `suite.sh` gave the same day before the tool. Tried also with a failing test (named in both runs, exit 1), a 3 s timeout ("NO RESULT", exit 1) and a missing `--logs` (usage, exit 2). Licence check: 0 of 141 files without the header.

## v0.40.0 (30 Dec 2026): ooPaint v0.10.0 opens JPEG and PNG on Linux

Coding: Claude (Fable 5.2).  Qualified on animatedads/oorexx main `60782f5` with the ooPaint chat's PR #57 (branch `oopaint-v0.10`, `1556005`) merged into it locally.  **Merge this after #57:** on ooPaint v0.9.0 the t55 dialect below fails, because v0.9.0 still says it has no decoder.

- **ooPaint v0.10.0 calls this renderer's `imagePPM`** (v0.38.0), so a dropped or opened JPEG, PNG or GIF is decoded on Linux and traced, as in the browser. The `t55_oopaint_drop` dialect now expects what the page expects: the PNG and the JPEG each traced onto its own sketch layer, 5 to 9 lines and no hatching. The page's steps did not change, so the dialect names the same steps file; it is the program that changed.
- `tests/qt/t58_imageppm` has a phone's photo: 4000 x 3000 stored on its side (EXIF orientation 6) comes back upright and fitted, 600 x 800 in 1200 x 800. Dropped on ooPaint v0.10.0 by hand, such a photo is traced upright.
- No change in the renderer's code but its version.
- **Checks:** suite 131 of 131, offscreen and on xcb, on main `60782f5` with #57 merged in; ooPaint v0.10.0's six tests, `undotest` and `phototest` pass.

## v0.39.0 (29 Dec 2026): oodialog-wasm v0.43.2 (main 377283a)

Coding: Claude (Fable 5.2).  Layer: animatedads/oorexx main at `377283a`: layer v0.43.2 (#52, the WASM chat's), OodFlowChart v0.6.1 (#44), designer v0.88 (#53).  Main has renderer v0.38.0 since 29 Dec (#50 merged at Tom Dyer's instruction).

- **The layer's v0.43.2 patches the two TrackBar faults found here in v0.37.0** (`selRange` raised 88.901; `setSelEnd` did not set the end). Its test `t59_trackbarsel` passes on Qt with the page's own steps, no dialect. `tests/qt/t57_tracksel` now uses `selRange` and `setSelEnd` in place of its ways round them, so it needs layer v0.43.2 or later.
- The t42 dialect now puts ooPaint's "Undone: ..." status line in the log, so a run says how long the undo took. On Qt offscreen, three runs each: ooPaint v0.8.0 (main) 2.52 to 2.94 s; ooPaint v0.9.0 (PR #49, undo in place) 0.70 to 0.78 s, and its six tests and `undotest.rex` pass.
- No change in the renderer's code but its version.
- **Checks:** suite 131 of 131, offscreen and on xcb, on main `377283a`. The designer v0.88's 50 dialog tests pass through its `tools/dialogtests.rex` (COBOL and the cage with them).

## v0.38.0 (29 Dec 2026): pictures decoded for ooPaint; a multi-line edit with HSCROLL does not wrap

Coding: Claude (Fable 5.2).  Two requests from other chats, both answered in the renderer.  On main `a2f8cfd`, which has renderer v0.37.0 since 29 Dec (#39, #42, #45, #48 merged at Tom Dyer's instruction).

- **`imagePPM(bytes, maxWidth, maxHeight)`** (the ooPaint chat, REQ-00016923): a picture file's bytes come back as a binary PPM (`P6 w h 255`, a newline, w*h*3 bytes of R G B from the top). Qt reads the picture (here JPEG, PNG, GIF, BMP, ICO and SVG; WebP where Qt's image formats plugin is installed). It is drawn on white, turned as its EXIF orientation says, converted to sRGB when it names a colour space, and made smaller, never larger, to fit the size (0: no limit). A failure answers a line `error: ...`, so only a picture starts with `P6`.
  - A program reaches it as `winsystm.cls` reaches the clipboard: `r = .js~page["__ood"]`, and `r~typeof("imagePPM") == "function"` says the renderer has it. It is not a method of `.oodn`, which is the layer's object and the same class on every renderer.
  - `js.cls` carries the bytes through two temporary files (in `$TMPDIR` or `/tmp`), because a renderer call's strings are text. Test `tests/qt/t58_imageppm`.
- **A multi-line edit with HSCROLL or AUTOSCROLLH does not wrap** (the designer chat, REQ-00016905), as Windows (WS_HSCROLL, ES_AUTOHSCROLL) and the page; before, every multi-line edit wrapped at its width, and the studio's 80-column AS/400 and MVS screens broke their lines in a narrow window. A horizontal scroll bar shows only with HSCROLL. Test `tests/qt/t59_editwrap`; player word `editWraps`.
- **Checks:** suite 130 of 130, offscreen and on xcb. The designer v0.85's 45 dialog tests pass through its `tools/dialogtests.rex` with the new wrapping.

## v0.37.0 (29 Dec 2026): a track bar's selection range; qualified on main cd3b490

Coding: Claude (Fable 5.2).  Layer: animatedads/oorexx main at `cd3b490` (layer v0.43.1, unchanged since `66b5ce6`; the designer is v0.85).

- **A track bar with ENABLESELRANGE draws its selection range** (`initSelRange`, `setSelStart`, TBM_SETSEL and friends): the part of the channel from the start to the end, in the highlight colour, as Windows. Without the style the range is kept and nothing is drawn, as before. It was the one item RENDERER_CONTRACT.md listed as kept and not drawn. Test `tests/qt/t57_tracksel`; player word `trackSel`. Suite 128 of 128, offscreen and on xcb.
- **Two faults in upstream's TrackBar class, found by that test** (DialogControls.cls; they fail on Windows too, and are reported, not worked round): `selRange` answers `sr~start sr~end`, and `start` is Object's method, so it raises Error 88.901; `setSelEnd(max)` sends the unset variable `min`, so the end is not set.
- **Checked, nothing to change:** OodFlowChart v0.6.1 (PR #44, the WASM chat's): fc01 to fc09 pass, offscreen and on xcb. The sweep: 113 of 122 shown, as v0.32.0. The designer v0.85's 45 dialog tests through its own `tools/dialogtests.rex`: 45 of 45 (st05 needs the built site's examples; an unbuilt checkout has none).

## v0.36.0 (24 Dec 2026): main 66b5ce6 (oodialog-wasm v0.43.1 with ooPaint v0.8.0)

Coding: Claude (Opus 5.5).  Layer and demo: animatedads/oorexx main at `66b5ce6`, where the WASM chat merged v0.43.1 (PR #41) over ooPaint v0.8.0 and its tests (PR #40, the ooPaint chat's).

- **ooPaint's six tests run here.** The suite's ooPaint group now takes every `t*_oopaint*` test (it took `t4?` only), so `t53_oopaint_view`, `t54_oopaint_sketch`, `t55_oopaint_drop` and `t56_oopaint_new` run beside t42 and t43.
  - `t53` and `t54` are the former t45 and t46 under new numbers: their dialects are renamed and name the new page steps. `t54`'s File > New... now asks the picture's size, as on the page.
  - `t55_oopaint_drop` (new dialect): files dropped on the canvas through the player's `dropfiles`, from `t55_oopaint_drop.qt.files` (the page's house drawn the same way as BMP, PNG and JPEG, and a text file). A BMP is traced, a saved `.oop` is opened with its sketch, a text file is named. ooPaint decodes JPEG and PNG only through the browser (its HostImageReader through JsKernels); with the ooRexx kernels, as on Windows, it says it has no decoder and changes nothing, and that is what the dialect checks.
  - `t56_oopaint_new` (new dialect): the New... dialog's sizes, a typed size, a size refused, Cancel, a stroke off a small picture, and the saved record's `SIZE` line.
  - `t43_oopaint_tools`: the page's mixing strokes now glide; the dialect does the same and counts green as the page now does. The v0.3.0 dialect is kept as `@oopaint-0.3`.
- **Player:** `mouse glide SELECTOR @ dx dy` moves to the point at the harness's pace, 4 pixels every 40 ms (its own timer; the step ends after the last move). New words: `canvasCount darkgreen|blue40` (t43's and t56's colour tests), `dialogs` (the page's count of `.ood-dlg`), `deliveredLine K PREFIX` (a line of a delivered file). A measure that passes (`==> >N`, `/RE/`) is logged with its value, as the page logs its evals.
- **Stale dialects, a fault of mine fixed:** since v0.32.0 the dialects of `t50_messages` and `t51_events` named the page steps of v0.42.0. The page's v0.43.0 changed both (the font read without quotes; the list box item chosen by name, as the dialect already did), the runner warned at each run, and the tests passed, so nobody looked. Both dialects are reviewed and name the new steps. The suite now ends with a line listing every page-steps file newer than its dialect, or saying there is none.

## v0.35.0 (24 Dec 2026): oodialog-wasm v0.43.1; one source for winsystm.cls and SysIni

Coding: Claude (Opus 5.5).  Layer: oodialog-wasm v0.43.1 (`2695b0e`, PR #41), which carries this renderer's winsystm.cls and winrexxutil.cls of v0.32.1 byte for byte (REQ-00015183).

- **One source** (agreed with the WASM chat, REQ-00014915 and REQ-00015183): `src/winsystm.cls` and `src/winrexxutil.cls` are gone from this tree. The layer's `dist/winsystm.cls` is the only copy, and SysIni comes inside its `dist/oodWeb.cls`. The test runner no longer puts a copy of its own beside each program; `rekit.rex` copies the layer's `dist/winsystm.cls` into the kit's `rexx/` (it stops if the layer has none: v0.43.1 or later) and removes the kit's old `rexx/winrexxutil.cls`. `tests/steps/t53_clipboard.qt.expect` is gone: the layer's expected output now has the new message. Changes to either file go to the WASM chat as diffs. **Needs layer v0.43.1 (PR #41) merged before this renderer.**
- **Qt dialects for v0.43.1's new tests**: `t56_lastmove` (one-pixel player moves, as t55: two drags, two more, the last at the release's point), `t57_sbarend` (scroll bar keys at the ends of the range: the page now sends them, as Wine does and this renderer always did; the player's focus word in place of the page's JavaScript), `t58_sizingmin` (the player sizes the dialog in, the program answers RESIZING with its minimum; the whole window then has exactly the size the program gave, 455 x 210: RESIZING's rectangle is the whole window, frame included, as on Windows, so on Qt the client area is smaller by the frame).

## v0.34.0 (24 Dec 2026): upstream's winsystem samples drive windows on Linux

Coding: Claude (Opus 5.5).  Layer v0.43.0, on main since 24 Dec (merged with renderer v0.30.0 to v0.33.0).

- **Two more of upstream's winsystem samples run unchanged** over AT-SPI with winsystm.cls (v0.31.0) and the estate's D-Bus connector, against t54_target's window, each in its own X display, session bus and accessibility bus:
  - `displayWindowTree.rex` (an ooDialog program) lists the desktop's top-level windows and shows the picked one as a tree: its text, handle, class (#32770), id, coordinates, state, and its controls. Test `tests/qtatspi/winsystem/displayWindowTree_run`.
  - `quickShowAllMenus.rex` (a console program) prints every window's menus: popups, items, separators. Test `tests/qtatspi/winsystem/quickShowAllMenus_run` (it runs the sample as its own process and prints ids and handles, which change from run to run, as N and H).
  - The suite runs them as a group on `$SAMPLES/winsystem`, beside tests/qtatspi, where the AT-SPI kit is present.
- **Player**: `expect ... ==> /RE/` matches the answer as a regular expression (as `text=/RE/`), for answers that hold handles or coordinates.
- displayWindowTree lists only t54_target: it makes its list in initDialog, before its own window is shown, and it leaves out invisible windows, as on Windows.

## v0.33.0 (24 Dec 2026): a multi-line edit's NOBORDER and NOWANTRETURN

Coding: Claude (Opus 5.5).  From the cornerman-teach chat's defect report (REQ-00014341), whose desktop app runs on this renderer and on the page.

- **`MULTILINE NOBORDER`**: the frame is gone, as it was for a one-line edit.
- **`MULTILINE NOWANTRETURN`**: upstream's createEdit gives a multi-line edit ES_WANTRETURN unless NOWANTRETURN (oodUser.cpp). Without it, Enter is the dialog's (its default button) and Ctrl+Enter puts in a new line, as on Windows; the page does the same. Before, Enter always put in a new line.
- **Overlapping controls** (the same report, point 3): on Windows the control made first is on top (a new child window goes to the bottom of its siblings: Wine's win32u/window.c, "insert_after = ... WS_CHILD ? HWND_BOTTOM"); in Qt and on the page the one made last is. Not changed: putting first-made controls on top would put group boxes and labels, usually made first, over the controls inside them, and Qt has no equivalent of Windows' transparent hit-testing for them. Written into RENDERER_CONTRACT.md.
- Player: `expect editFrames` (each edit of the top dialog, frame or none). Test `tests/qt/t56_editstyles`.

## v0.32.1 (24 Dec 2026): winsystm.cls says "off Windows"

Coding: Claude (Opus 5.5).  The WASM chat asked (REQ-00013979) that the messages of winsystm.cls and winrexxutil.cls fit every renderer that carries them (a browser, a JVM, a terminal), not Linux alone. They now say "off Windows"; WindowsManager's say it works over AT-SPI on D-Bus (Linux desktops). The message of the Windows-only classes also said "winsystm.cls has WindowsClipboard only", wrong since v0.31.0 (it has WindowsManager, WindowObject and MenuObject too), and t53_clipboard's and t54_atspi's expected output had kept it; both are corrected. The layer's copy of t53_clipboard (v0.43.0) expects the old text, so `tests/steps/t53_clipboard.qt.expect` carries the new until the layer takes the file. Scroll bar keys: unchanged here; see the reply to the WASM chat (Wine's scroll bar sends its code at either end of the range).

## State on 24 Dec 2026 (v0.32.0): oodialog-wasm v0.43.0

Coding: Claude (Opus 5.5).  Layer: oodialog-wasm v0.43.0 (`adeaa56`, PR #31).  v0.43.0 takes this renderer's winsystm.cls and SysIni into the layer (`dist/winsystm.cls`, and SysIni inside `dist/oodWeb.cls`), byte for byte from v0.30.0, adds tests t53_multifile (FileNameDialog with MULTI) and t55_fastdrag, and paces the strokes of t43_oopaint_tools.  On v0.31.0 the suite passed 114 of 117 offscreen and 115 of 117 on xcb.

- **One copy of each file.** js.cls no longer requires winrexxutil.cls: the layer's oodWeb.cls now carries SysIni, and two copies loaded would hide which one runs. `src/winrexxutil.cls` stays the master the layer copies, and the kit's `rexx/` keeps it for programs that do not load ooDialog. `src/winsystm.cls` stays the master of winsystm.cls; the layer's v0.43.0 copy is v0.30.0's (no WindowsManager), so the test runner now puts the renderer's own beside each program, as the kit's `rexx/` does. The WASM chat is asked to take v0.31.0's.
- **The player's `select` on a list box** takes `A | B`: several items, in a list box that takes several, as control clicks (the page's t53_multifile selects them with JavaScript).
- **Qt dialects**: `t53_multifile.qt.steps`, `t55_fastdrag.qt.steps` (the page's single-task pointer burst, as four player mouse steps with no pause: the renderer has no throttle), `t43_oopaint_tools@wasm-0.43.qt.steps` (the v0.1 dialect with the page's new pauses).
- **Checks**: suite 117 of 117 offscreen and 117 of 117 on xcb (with the flow chart's tests, fc09 on a SLAM store, and t54_atspi). One earlier full offscreen run lost fc02_flowdemo's wait ("Paused at Stock for all|Ended after") and it passed 3 of 3 alone and in the next full run: a timing margin under load, noted to the WASM chat. t55_fastdrag on xcb first saw "down drag drag up": the player's move is six moves, and how many reach the program as one MOUSEMOVE depends on speed; the dialect moves one pixel, one move. Sweep (`sweep/sweep-v0.32.0.md`, layer 0.43.0): 113 of 122, the same verdict for every program as v0.30.0.

## State on 22 Dec 2026 (v0.31.0): WindowsManager over AT-SPI, with the estate's D-Bus connector

Coding: Claude (Opus 5.5).  Layer: oodialog-wasm v0.42.1.  Tom's question: can D-Bus give Linux some of what winsystm.cls does on Windows?  For other programs' windows, yes: AT-SPI2, the desktop's accessibility service, is a D-Bus service that Qt, GTK, Firefox and LibreOffice programs answer, on X11 and Wayland, and the estate has a D-Bus connector: dbusoorexx (Rony G. Flatscher's native ooRexx connector, Apache 2.0; packages/oorexx_dbus_native_connector_v0.1-dev1 in alchemy, qualified by ChatGPT), used unchanged.

- **`src/winsystm.cls`**: WindowsManager, WindowObject and MenuObject on AT-SPI (the full list, and what raises, is at the top of the file). Find a window by title, the foreground window, the window at a point, the desktop and its windows; a window's controls (unnamed, unfocusable fillers seen through, the menu bar not a child, as on Windows), their class (Windows' class names for the common controls), state, style bits, coordinates, an edit's text read and set; buttons pressed; menus read (items, text, sub-menus, checked, separators, numeric ids) and run. What Windows does through window messages raises Error 98.900 naming the method. dbus.cls is loaded only when a WindowsManager is made, so WindowsClipboard needs nothing more; without the connector or the buses WindowsManager~new says which is missing.
- **Two findings in dbusoorexx** (sent to its lane, REQ-00013907; the connector is not changed): a private connection to a bus address is never registered with the bus (winsystm.cls sends Hello itself), and a program does not end while a connection is open (winsystm.cls opens its connections for each call and closes them).
- **Test `tests/qtatspi/t54_atspi`** (a `.bus` file marks it): a plain Rexx program starts an ooDialog program (`t54_target.rex`) and drives it from outside: finds it, walks the desktop and its children, sets the edit, presses a check box and a button, reads the menu, runs two menu items, presses Close; the target's own output confirms each. The suite runs it in its own X display, D-Bus session and accessibility bus (`tools/atspi_session.sh`, on xcb whatever the suite's platform: Qt's offscreen platform has no AT-SPI bridge), and only where dbus.cls, at-spi2-core, dbus-run-session and xvfb-run are all present; else it says what is missing.
- **Upstream's `winsystem/quickShowAllMenus.rex`** lists the menus of every program on the desktop, unchanged. `displayWindowTree` and `getTheWindow` use the same calls. The samples that drive Notepad and Calculator still need them.
- **The kit**: `rekit.rex --dbus PACKAGE` puts the connector in the kit (rexx/dbus.cls, lib/libdbusoorexx.so, the package with its LICENSE, a NOTICE entry); kitcheck checks it and at-spi2-core.
- **A kit fault fixed**: rekit never copied the suite (`tools/oodqt_suite.rex`) into a new kit, so kits 0.11 to 0.16 ran their base kit's suite in `kittest --suite`, without the groups added since (up16, up17, the flow chart's, ooRexxTry). It now copies the suite, the sweep and `atspi_session.sh`.

## State on 22 Dec 2026 (v0.30.0): winsystm.cls and SysIni on Linux; ooRexxTry runs

Coding: Claude (Opus 5.5).  Layer: oodialog-wasm v0.42.1 (`1712a5b`, on main since PR #24).

Eighteen of upstream's ooDialog programs stopped on Linux at `Could not find file "winsystm.cls"`. winsystm.cls is ooRexx for Windows' own class file (rxwinsys), not ooDialog's. Most of those programs use one class of it, WindowsClipboard, and one of them, ooRexxTry, also uses RexxUtil's SysIni, which only ooRexx for Windows has.

- **`src/winsystm.cls`** (in the kit's `rexx/`): WindowsClipboard on the system clipboard, with upstream's methods and return values (copy, paste, empty, isDataAvailable, makeArray, locale, initCode, deinstall). Text is UTF-8; a code page other than UTF-8 raises Error 98.900. The classes that drive Windows itself (WindowsRegistry, WindowsManager, WindowObject, WindowsProgramManager, WindowsEventLog, MenuObject) are named, so a program loads; making one raises Error 98.900 naming the class. VirtualKeyCodes is not provided. ooRexx on Linux finds the file whatever case a program writes (`winSystm.cls`, `WINSYSTM.CLS`).
- **`src/winrexxutil.cls`** (required by js.cls, so every ooDialog program here sees it): `SysIni(file, app, key [, value])` on .ini files: read ("ERROR:" when missing), write, `DELETE:` for a key or a section; names match whatever the case. The `ALL:` queries raise Error 98.900, because a routine cannot fill its caller's stem.
- **The renderer**: a call `clipboard` (get, set TEXT, empty, has) on QClipboard; js.cls's `typeof("clipboard")` answers "function". On X11 and Wayland the text stays on the clipboard only while the program runs (Windows keeps it).
- **Now shown in the sweep**: ooRexxTry, stopWatch, oleinfo, usewmgr and the six userGuide exercises (through `NumberOnlyEditEx.cls`). editrex, ftyperex and deskicon stop with "WindowsRegistry (WindowsProgramManager) is part of Windows", in place of "file not found"; quickCalc and sysinfo still stop at `.OLEObject`.
- **The sweep's three "no dialog" programs** (importList, fileNameDialog_demo, employee11tab) all open with a message box, which the sweep's `wait .ood-dlg` did not count. Its first step is now `wait .ood-top`, a new player selector: the newest shown message box or dialog. All three show.
- **Checks**: suite 112 of 112 offscreen and 112 of 112 on xcb (with `--flowchart` and fc09 on a SLAM store; the two new tests are in). Sweep (`sweep/sweep-v0.30.0.md`): **113 of 122 shown** (was 99), 9 with a Rexx error, 0 with no dialog. The 9 are Windows itself: the registry (editrex, ftyperex), the Program Manager (deskicon), the window manager (displayWindowTree) and OLE automation of Notepad, Calculator and the system (menuCalc, menuNotepad, quickCalc, writeWithNotepad, sysinfo).
- **The sweep now names its layer** (the first oodWeb.cls on REXX_PATH) in its log and report. It takes the layer from REXX_PATH, not from `--wasm` as the suite does, so a shell whose REXX_PATH names an older layer sweeps that one. The v0.30.0 sweep loaded v0.42.1, and its verdicts differ from v0.29.0's only in the fourteen programs above.
- **Tests**: `tests/qt/t53_clipboard` (WindowsClipboard both ways with an edit's WM_COPY and WM_PASTE, the code page error, WindowsRegistry's error, the file required as `winSystm.cls`); `tests/qtsamples/ooRexxTry_run` runs upstream's ooRexxTry unchanged: types `say 1+2` and `return 'done'` into Code, runs it, checks Returns and Errors, copies Says to the clipboard from Tools, Copy, Says, and reads oorexxtry.ini through SysIni after it exits.

## State on 21 Dec 2026 (v0.29.0): oodialog-wasm v0.40.1 to v0.42.0, the messages and events

Coding: Claude (Opus 5.5).  Qualified on oodialog-wasm v0.42.1 (`1712a5b`, PR #24: v0.42.0 and its folder dialog fix v0.42.1, on #23 (v0.41.1, upstream r14160), #20 (v0.41.0) and #18 (v0.40.1)). The port's two coverage tools (`tools/oodmsgcover.rex`, `tools/oodeventcover.rex`) brought 123 of 123 messages and 150 of 185 event keywords to the page; the renderer now answers and sends the same.

- **Messages (t50_messages)**: Edit copy, cut and paste (the system clipboard), first visible line, line scroll, margins; combo box top index and horizontal extent; list box ranges (LB_SELITEMRANGE, LB_SELITEMRANGEEX), column width; track bar tics (set, get, count, clear; a fifth of the range as the page size until set, as Windows); list-view hover time, scroll, items per page, spacing; tree-view indent, visible count, sortChildren; CCM_SETVERSION, CCM_GETVERSION and the Unicode format on any control; the date-time picker's calendar font; MCM_SETMAXSELCOUNT; `reposition` (DM_REPOSITION: back onto the screen).
- **Events (t51_events)**: list-view CHANGING, INSERTED, DELETE, DELETEALL, KEYDOWNEX; tree-view SELCHANGING (the ooDialog layer vetoes it, with willReply), DELETE for the item and each below it, KEYDOWNEX; a tab control's KEYDOWN (a click now gives it the focus, as Windows; not with FOCUSNEVER); a button's HOTITEM as the pointer comes and goes; a KEYINPUT list box's VKEYTOITEM; a track bar's keys moved as Windows' (left and up go down, Page Up by the page down), with their TRACK codes and ENDTRACK; a status bar's CLICK, DBLCLK, RCLICK, RDBLCLK and SIMPLEMODECHANGE; a month calendar's RELEASED.
- **Bars and views (t52_barevents, up17/customizeToolBarRc)**: a tool bar's NM_CLICK, NM_RCLICK, NM_RDBLCLK and NM_RELEASEDCAPTURE, in Wine's order around the command; a double click off the buttons of a CCS_ADJUSTABLE tool bar opens the port's Customize Toolbar dialog; TB_DELETEBUTTON; a re-bar's NM_NCHITTEST and NM_RELEASEDCAPTURE; the month calendar's year, decade and century views (MCM_SETCURRENTVIEW, MCM_GETCURRENTVIEW, MCN_VIEWCHANGE; the month view's title is QCalendarWidget's month and year buttons, which now go up to the year view); CCS_BOTTOM, CCS_NOPARENTALIGN and CCS_NORESIZE place tool bars and re-bars.
- **The player**: `press Shift+X` sends Shift's own key first, as Playwright and a keyboard (a program's KEYDOWN and KEYDOWNEX see both); Playwright's codes `KeyQ`, `Digit5`; selectors `.ood-stb`, `.ood-rbband`, `.ood-mc-title`, `.ood-mc-cell >> nth=N`; the word `fontFamily`; a click on a tab gives the tab control the focus.
- **imageButton's dialect** now expects the example's "DEATH if you touch me" on the button under the pointer: the example answers the button's HOTITEM, which Windows sends and the renderer now does (the page's steps check only the picture).
- **A crash found and fixed before release**: the new event filters looked up their dialog after it had gone (an Enter event to a widget not yet deleted). They now check the dialog is alive, and look only at the events they handle.
- Checks: suite 110 of 110 offscreen and 110 of 110 on xcb (with `--flowchart`; `up17` is a new group); the sweep (`sweep/sweep-v0.29.0.md`) 99 of 122, every program with the same verdict as v0.26.0.

## State on 19 Dec 2026 (v0.28.0): the messages behind bug #2258

Coding: Claude (Opus 5.5).  ooRexx bug #2258 (filed by Tom Dyer from the ooDialog/WASM port's message tool, fixed by Josep Maria Blasco in trunk r14160, test in r14161): upstream's `Edit~canUndo` and `~undo` and `PropertySheetDialog~recalcPageSizes` tested `!= 0`, always false in ooRexx, and `MonthCalendar~setMonthDelta` sent `MCM_SETMAXTODAYWIDTH`, which no class defines. With the fix they ask the control, so the control has to answer. The renderer did not know these messages and answered 0.

- **EM_CANUNDO, EM_UNDO, WM_UNDO, EM_EMPTYUNDOBUFFER** on single-line and multi-line edits, as a Windows edit keeps them: one level, undone by itself (EM_UNDO after EM_UNDO puts the text back, and EM_CANUNDO stays TRUE); WM_SETTEXT empties it; EM_UNDO is TRUE for a single-line edit, and for a multi-line one TRUE if something was undone. Qt's undo is a stack with a redo; the last undo is taken back by a redo.
- **MCM_SETMONTHDELTA** (the old delta back; 0 is the default) and **MCM_GETMONTHDELTA** (the delta, or the one month shown); the calendar's arrows move by the delta.
- **PSM_RECALCPAGESIZES** still answers 0, as Windows does in upstream's CI (10.0.26100) whatever its documentation says.
- New test `tests/qt/t51_undo` sends the messages by number, so it does not depend on which classes are used. With `dist/ooDialog.cls` changed as r14160 describes (not yet on the GitHub mirror on 19 Dec), `canUndo`, `undo` and `setMonthDelta` give the same answers.
- Checks: suite 106 of 106 offscreen and 106 of 106 on xcb (t51 is the new one).

## State on 19 Dec 2026 (v0.27.0): the native designer's canvas clicks again (ns01_shell)

Coding: Claude (Opus 5.5).  Reported by the designer chat (Claude (Opus 5.5)): its `tests/ood/ns01_shell` failed on v0.24.0 and v0.25.0 with designer v0.72 and v0.74 alike; a click on the form canvas did not select the OK button.

- **A move that does not move is no longer sent to the program.** Qt sends a synthetic MouseMove, with no buttons, to the widget under a still pointer when widgets under it are shown or hidden. The click on the canvas selects the button, the property grid fills its rows, and Qt's synthetic move reached the canvas between the press and the release: the canvas, in its move mode, took it as a drag of no distance, snapped the button to its grid (90 78 to 92 80) and said "move btnOk" over "selected btnOk". The mouse filter now drops a MOUSEMOVE at the point of the last mouse event it passed on. Neither the page nor X sends one.
- **ns01's Qt dialect pauses 600 ms before the drag that follows the click.** Its steps press again at the same point within the double-click time; since v0.25.0 that is a double click here, as on Windows (WM_LBUTTONDBLCLK), while the browser gives a second press.
- Tried and taken back: the player sending no move to the point it is already at. It broke t37's right-button drag (the order of the list-view's own events changed), and the filter alone fixes ns01.
- Checks: suite 105 of 105 offscreen and 105 of 105 on xcb, with `--flowchart`; the designer's 40 dialog tests run with this runner (tree `src`, without the estate's plugin packages): 20 of 40 pass: ns01 now, and the 19 that passed on v0.26.0; the other 20 need the plugins, Wire or the agent box, which this machine does not have, and fail the same way on v0.26.0. The sweep was not run again: the change acts only on a pointer that stays still, and the sweep gives no input.

## State on 19 Dec 2026 (v0.26.0): oodialog-wasm v0.40.0, every native

Coding: Claude (Opus 5.5).  Qualified on oodialog-wasm v0.40.0 (`034f080`, PR #17, on #16): its layer now has all 1,182 natives upstream's classes call, the last 16 being CategoryDialog's 4 (deprecated upstream; the deprecated PropertySheet runs on it) and the 12 debugging hooks.

- **t48_catdlg (CategoryDialog)**: a fault here, fixed. An embedded dialog (ControlDialog, property sheet page, CategoryDialog page) is now hidden when it is made, until a `show` op or `show` call shows it, as the page makes it (`visibility: hidden`). A Qt child widget not hidden by name is shown with its parent: CategoryDialog's pages are made before the dialog is shown and shown one at a time by showWindow, so all three came up at once, one over the other. The Qt dialect (`t48_catdlg.qt.steps`) counts the pages shown with `childVisible`, and chooses the DROPDOWN style's page by `select` on its combo box (the page's is an input with a list).
- **t49_testhooks** passes as it is.
- Checks: the suite with `--flowchart` is 105 of 105 offscreen and 105 of 105 on xcb (Xvfb); the sweep (`sweep/sweep-v0.26.0.md`) shows 99 of 122, each program with the same verdict as v0.24.0 (embedded dialogs now start hidden, so it was run again).
- The port's fix for Qt (its embedded dialogs destroyed by name before the dialog, v0.40.0) is in: the next dialog of a program no longer crashes.

## State on 19 Dec 2026 (v0.25.0): OodFlowChart v0.6.0 on Linux, ooPaint v0.4.0 and v0.5.0

Coding: Claude (Opus 5.5).  Qualified on oodialog-wasm v0.39.0 with OodFlowChart v0.6.0 (`1d8f673`, PR #16, which is `526ff0b` plus `oodialog-flowchart/`, its sphere and UPSTREAM.md; `src/`, `dist/` and `tests/` as `526ff0b`), and ooPaint v0.4.0 and v0.5.0 (`99933d4`, the `oodialog-wasm` branch).

OodFlowChart (the Designer chat's flow chart control in plain ooDialog, Claude (Opus 5.5)) is the first control written by another chat for every ooDialog to be run here as a whole. Its nine tests now pass on Qt; before, four of them could not run (their checks are JavaScript), and fc09, which only native ooRexx can run (it reads a real ooRexx_slam store through Rexx/SQL), had not been run by anyone. Its README says fc01's Qt dialect is this lane's; so are fc04, fc05 and fc06's.

Two renderer faults, found by them and fixed:
- **A double click was DOWN UP DOWN DBLCLK UP.** Qt sends the second press and then its double-click event. Windows sends DOWN UP DBLCLK UP: the second press *is* the double click. fc06 opens a trigger's body on DBLCLK, and the second press and release that followed it clicked the node that had taken its place. The mouse filter now judges the second press by Qt's own interval and distance, sends xBUTTONDBLCLK in its place, and drops Qt's double-click event after it. (The page sends DOWN UP DOWN UP DBLCLK, the browser's order; fc06's Qt expect has one CLICK where the page's has two, see "Qt expect files".)
- **An arrow key on an owner-drawn push button moved the focus.** A QPushButton in a dialog takes the arrows as a move to the next button; the page's button keeps the focus. A control the program draws takes its keys by connectKeyPress: fc05's Down, meant to select the node below, also sent the focus to Close, and OodFlowChart, asking getFocus, found the chart without it. An owner-drawn push button now keeps its arrow keys (the dialog's KEY event has already gone out).

The player:
- `{probe ID K}` in a step is the Kth number of row ID of the top dialog's `probes:` text, and `{layerw SELECTOR}`, `{layerh SELECTOR}` the size of the drawing layer over a control, each with an optional whole number added (`{probe P 1 -110}`). OodFlowChart's tests write where they drew into a static (`probes: S 280 24 19 ...;`); the page's steps read it, and the canvas, with JavaScript.
- `expect layerPixels SELECTOR @ X,Y ... ==> r,g,b ...`: the colours the drawing layer laid over that control shows (the page reads the canvas at the control's top left).
- `mouse click` and `mouse dblclick` (Playwright's mouse.click and dblclick). An unknown mouse verb now fails its step; before, it was taken as a move, so a `mouse click` clicked nothing and the step passed.
- `.ood-mi >> text=X` (the page's item of a pop-up menu) is an item of the open QMenu; `.ood-dlg button >> text=X` a push button by its text.
- An unquoted `text=X` also matches with white space collapsed, as Playwright's (`EDGE  S R`, two spaces in the steps, is the text `EDGE S R`).

ooPaint v0.4.0 (accelerated raster work) and v0.5.0 (photos of a sketch on paper): t42, t43 and t45 pass with their dialects; t46's steps changed, so its dialect is new (the tracer and About name the kernels: ooRexx here, as the page's say JavaScript) and v0.3.0's is kept as `t46_oopaint_sketch@oopaint-0.3`. `JsKernels` loads `js.cls`, which here is the renderer's: it has no `Function`, so ooPaint's own test says "JavaScript does not load here" and every kernel is ooRexx's, giving the same bytes (`demos/oopaint/tests/kerneltest.rex`, `phototest.rex`, `tracetest.rex` pass natively).

Checks: the suite with `--flowchart` (fc09 with a SLAM database of OodFlowChart's own source, made by ooRexx_slam v0.1r2's ingest: 25 files, 464 units) is 103 of 103 offscreen and 103 of 103 on xcb (Xvfb); ooPaint v0.5.0's t42, t43, t45 and t46 pass on `99933d4`, and t46's v0.3.0 dialect still passes on kit 0.11's `a34ec04` tree. The sweep was not run again: the two changes act on a double click and on an arrow key over an owner-drawn button, and the sweep starts each sample without input.

The runner now says when a test's page steps are none of those its Qt dialects were written for (a WARN naming the dialects), where before it took the plain dialect without a word. On 18 Dec I told the ooDialog/WASM chat that a changed steps file would show in my log; until this release that held only for tests with alternates.

## State on 18 Dec 2026 (v0.24.0), against oodialog-wasm v0.39.0 (`526ff0b`, PR #14)

Coding: Claude (Opus 5.5).  oodialog-wasm's releases now come as stacked pull requests on main: v0.38.0 (connectDropFiles, PR #7), v0.38.1 (upstream is ooDialog trunk r13953, PR #9), v0.38.2 (clientRect and screen conversions on a dialog scaled to fit) and v0.39.0 (one paint, one step, PR #14). That line carries ooPaint v0.1.0; ooPaint v0.2.0 to v0.5.0 are on the `oodialog-wasm` branch (`99933d4`), whose `src/` and `dist/` are a34ec04's. Renderer v0.24.0 is qualified on v0.39.0 and keeps working on the other line (its dialects are kept, chosen by the page steps).

- **Drops on the page's contract** (v0.38.0): the op `dropFiles` on the dialog (on and off), the event `DROP key id n "x y count"`, and `dropPath`, `dropName`, `dropSize`, `dropFile` and `dropFree`. A file here is on a disk, so `dropPath` answers its own name and oodWeb makes no copy. A dialog that did not ask for files now refuses them over its controls too, as Windows without DragAcceptFiles (before, an edit took a file as its name in text). The 11 and 12 Dec proposal (WM 0 DROPFILES) is withdrawn. Test t45_dropfiles (Qt dialect with real files in `tests/steps/t45_dropfiles.qt.files/`, and a Qt expect: the names are those on disk); the player's `dropfiles ... => refused` checks the refusal after disconnectDropFiles.
- **One paint, one step** (v0.39.0): each drawing layer draws on a back buffer and shows its front; `gdiShow`, which oodWeb calls when a paint is done (at freeDC, after each event, at a sleep), shows every layer drawn on in one step, and a paint longer than 250 ms is shown then. Until oodWeb calls gdiShow once (an oodWeb before v0.39.0 never does), each call is shown as it comes, as before. Test t47_onepaint: the player's `watchpixel` records the colours a layer shows at a point each time it is painted (word `seenColors`). With gdiShow withheld, the quick paint's red is seen, so the check is real.
- t46_scaledrect: the page scales a dialog wider than its window; this renderer never scales one, so the dialect checks that clientRect is the control's own size and that client2screen and screen2client come back to 30 40. `origin` keeps answering `left top` (the page adds the scale, 1 here).
- up16/oovideo (upstream's sample, which parses from r13953): its dialect; the suite has the up16 group.
- **Dialects per page steps** (above, "Steps"): ooPaint v0.1.0's t42 and t43 dialects back as `@oopaint-0.1`, PropertySheetDemo's for r13953 as `@r13953`.
- Proposals: the owner-drawn control drawn again when sized is still open, as `proposals/oodWeb-v0.39.0-drawsize.patch`.
- Checks: suite 94 of 94 offscreen and 94 of 94 on xcb (Xvfb); the sweep of upstream's samples (`sweep/sweep-v0.24.0.md`) shows 99 of 122, each program with the same verdict as v0.23.0. The sweep needs the resource reader on REXX_PATH (`packages/oorexx_win_resources/src` in the kit): without it, nine samples stop with Error 98.900.

## State on 15 Dec 2026 (v0.23.1): three faults found by the first outside test program

Coding: Claude (Opus 5.5).  oodialog-wasm is unchanged in `src/` and `dist/` since `a34ec04` (its tip, `99933d4`, adds ooPaint v0.4.0 and v0.5.0 only), so the classes are those v0.23.0 was qualified with.

Shmuel Metz (oorexx-users, 15 Dec 2026) asked for his manuals tool (github.com/shmuelmetz/Tools, `src/manualsgui.rex`, MIT) to be tried on this port: a real tool written for Windows 11, not a test of ooDialog. Run here on kit 0.10 with ooRexx 5.3 built from the GitHub mirror, its steps (`tests/external/manualsgui.qt.steps`) passed, and three renderer faults showed in the pictures and by hand:
- **List-view columns 1.75 times too wide.** `ListView~insertColumn` takes dialog units and converts them with the dialog's factorX; oodWeb sends pixels (`lv.insCol`), and the page takes them as CSS pixels. The renderer multiplied them by its dialog unit again, so the six columns Shmuel sized for 454 DU took 1,010 pixels of a 795-pixel list, and two were out of sight. Now pixels; -1 and -2 (LVSCW_AUTOSIZE, _USEHEADER) size a column to its cells after the rows are in.
- **GRIDLINES** was ignored; the page draws them (`ood-grid`). Now a delegate draws each cell's bottom and right edges.
- **A modal dialog did not block its owner.** Every dialog took input while a modal one was up: with Settings open, a real X click (xdotool) on Settings... behind it opened a second Settings. The page lays a backdrop under a modal dialog, and Windows disables the owner. Now a dialog made by `execute` (the spec has no `modeless`, and it is not inside another) is window-modal to the dialog in front when it opens, through QWindow's transient parent (which owns nothing). The same click now reaches nothing.

## State on 12 Dec 2026 (v0.23.0), against oodialog-wasm `a34ec04` (ooPaint v0.2.0 and v0.3.0)

Coding: Claude (Opus 5.5), except the Qt 6.11 build fix: ChatGPT (Codex, CODEX-PC, REQ-00010287 / REQ-00010433), applied unchanged.

- Qt 6.11 builds: `findChild<T>` of a helper that is not a Q_OBJECT no longer compiles there; `findDirectHelper<T>` walks the children with `dynamic_cast` (status bar docks, button pictures) (ChatGPT).
- A multiline edit takes EM_SETSEL (REQ-00010393 point 1, the Designer chat): Windows' positions count each line break as two characters (CR LF), so they are mapped to Qt's.
- An owner-drawn control is drawn again when its size changes (REQ-00010393 point 2): the renderer sends `DRAW key id SIZE`; oodWeb answers it with the draw method. The oodWeb side, and the page's, are in `proposals/oodWeb-v0.38.0-dropfiles-drawsize.patch` with test t48_drawsize (`proposals/drawsize/`): it fails without the patch and passes with it, on Qt and on the page.
- A menu bar is outside the client area, as on Windows: the window grows by the bar's height. Before, the layout took it from the client, and ooPaint v0.3.0, which sizes its canvas from the client, found 21 pixels fewer than it made (its scroll bars' range was off by that much).
- Text is drawn one glyph per character, as GDI draws it (REQ-00010387): `-->`, `->` and `!=` are not joined into ligatures by fonts that have them (Fira Code, Cascadia Code, JetBrains Mono). Test tests/qt/t49_noligatures draws `->` whole and in two parts in Fira Code and compares the pixels; with the change undone it fails (47 pixels differ). It needs Fira Code installed; oodqt_suite runs tests/qt only then and says when it does not.
- The player: a quoted `text="X"` reaches list-view rows, tree nodes and tabs and matches them exactly (REQ-00010441); `mouse rclick SELECTOR @ dx dy` is a right click: press, context-menu event, release (REQ-00010375). Test tests/qt/t50_player. New words for ooPaint's dialects: checks, comboSel, listSel, title, canvasCount, oopaintView, oopaintStatus, and gdiSame for t49.
- ooPaint v0.3.0 (menus, a scrolled view of a 1200 x 800 picture, sketch layers traced from pictures): the Qt dialects of t42 and t43 follow the page's changed steps; t45_oopaint_view and t46_oopaint_sketch have dialects of their own. The palette's swatches are clicked at their Qt centres, measured on the shots (32 pixels apart; 50 after the window is made 300 pixels wider). t46 sleeps 10 s before waiting for the traced sketch: the tracing is ooRexx work, and the player's wait gives up after 10 s, the page's after 15.
- `oodrun` adds Windows file names, as the test runner and the page do (`support\View.rex` for Support/View.rex): in the copy it runs in, or with `--here` beside the program for the run only, removed afterwards. Ctrl+C stops the program with one line, "stopped by Ctrl+C", instead of two interpreters' HALT tracebacks.
- The drop-files proposal's test is t47_dropfiles now: a34ec04 took t45 and t46.

## State on 11 Dec 2026 (v0.22.0): files dropped from the desktop

Coding: Claude (Opus 5.5). Asked by the Designer chat (REQ-00010293, Tom's approval 12:35): ooDialog's `connectDropFiles`, the API of the Windows patch sent to the RexxLA developers, so OodRichEdit's drop handlers get files dragged from the desktop on Linux too.

- The renderer: while a dialog is subscribed to DROPFILES, it takes a drag of local files anywhere on it, its edits included (they would otherwise insert the names as text), and sends `WM 0 DROPFILES` with the point in client pixels, the id of the shown control under it and the full paths (RENDERER_CONTRACT.md).
- oodWeb.cls has no `connectDropFiles` yet. `proposals/oodWeb-v0.37.0-dropfiles.patch` gives it (52 lines, for the ooDialog/WASM chat, which REQ-00010291 asks for the page side); it applies to 16f76f0 with `git apply`. oodWeb `define`s the method on EventNotification at the first dialog, since upstream's ooDialog.cls has no forwarder for it.
- Test t45_dropfiles (in `proposals/dropfiles/`, Qt steps in tests/steps): drops on an edit, a list box (two files), empty space and a hidden control; the edit stays empty. With the patch: 89 of 89 offscreen and on xcb, against 16f76f0 plus the patch.
- The player: `dropfiles SELECTOR @ dx dy PATH ...`, the verb the Designer chat asked for.
- The kit: `oodrun` copies, beside a program, the files its `::requires` name from its folder (ooPaint runs without `--here`); `kittest --suite --only WORD` runs only the suite's tests whose name holds WORD.

The first drop from a real file manager (11 Dec 2026, 13:58, Tom Dyer): kit 0.9's t45_dropfiles under `oodrun` on Tom's KDE Plasma desktop (Wayland, the program on XWayland: DISPLAY :1), files dragged from Dolphin. A folder dropped on the list box (id 101, ListBox) and one, then three, zip files on the edit (id 100, Edit), each with its full path; the edit stayed empty. A dropped folder comes as its path, as Windows' WM_DROPFILES gives it. At 14:00 the same on native Wayland (`QT_QPA_PLATFORM=wayland`): two folders and two files at once on the list box (id 101), four full paths.

## State on 11 Dec 2026 (v0.21.0), against oodialog-wasm `16f76f0` (v0.36.0, ooPaint v0.1.0, v0.37.0)

Coding of v0.21.0: Claude (Opus 5.5). ooPaint and oodialog-wasm v0.37.0 are by Claude (Opus 5.5) in the oodialog-wasm tree; oodialog-wasm v0.36.0 by Claude (Fable 5.2).

**88 of 88 pass offscreen and on an X server** (Xvfb, `xcb`), with `--designer` and `--pdfkit`. New and passing:
- **ooPaint runs on Linux** (t42_oopaint, t43_oopaint_tools): the demo picture, strokes from the mouse, undo, pigment (Kubelka-Munk) against light (RGB) mixing counted on the canvas (the green where blue crosses wet yellow), watercolour on a tilted canvas, layers shown and hidden, opacity, the eraser, the palette knife, save and open (.oop), SVG through the standby printer. Its pictures here match the page's (`shots/t42_*`, `shots/t43_*`). The two run with `demos/oopaint` as their tree, a group of their own.
- Batched drawing (t44_gdibatch, v0.37.0): `gdiBatch` does a frame's drawing calls in one call on Qt's thread, so a frame drawn between getDC and freeDC appears whole. 4,000 calls: 278 ms, against 349 ms one by one; the gain here is the whole frame more than the time, since a call into the library costs little.
- The sweep: 99 of 122 shown, as v0.20.0 (`sweep/sweep-2026-12-11-v0.37-offscreen.md`); the 20 errors are still all `winsystm.cls` (18) and OLE (2).
- Up-down acceleration (t41_udaccel): `ud.accel`, and a held button repeats.
- A push button's image list drawn by state, at its side, with its margins (upstream imageButton: the default button shows picture 4, the hot one picture 1).

One fault of the renderer found by ooPaint: a list box sent LBN_SELCHANGE when the program changed its selection. ooPaint's `refreshLayers` selects the active layer, its `onLayerPick` then wrote "is hidden: show it to paint on it" over "Layer 3 hidden: repainted". Windows and the page send none; now neither does this renderer.

**Lessons from v0.21.0:**
- The first count of green pixels read the palette's drawing layer, not the canvas: both are 500 pixels wide. A check that picks "the" layer by a size has to say which, here the tallest.
- t43's pigment check counts dark-green pixels, and ooPaint keeps each stroke's timing, so the count follows the player's speed under load. My first bar (over 15) came from seven runs and failed in the kit's eighth (14); a mean colour over the crossing was no steadier. Over nine runs on both platforms, pigment gave 14 to 91 and light mixing gave 0 every time. The Qt dialect therefore checks the property itself, some green from pigment and none from light, with the measurements in the steps file, not a bar of 40 inside the spread.
- A sweep run while the library was being rebuilt, on a tree the release would not be based on, was stopped and run again: a result has to describe the build that ships.
- The light-mixing stroke made green on Linux because the test clicked the palette at the page's pixels, and Qt's dialog units are narrower (1.75 against 2.0), so x=220 was Phthalo Blue, not Ultramarine. The fault was in the test's coordinates, not in the mixing: the picture showed it at once, the number did not.

## State on 10 Dec 2026 (v0.20.0), against oodialog-wasm `616cd54` (v0.35.0 and v0.35.1)

Coding of v0.20.0 and of oodialog-wasm v0.35.1: Claude (Opus 5.5). Tom asked that the sample failures v0.19.0 listed be dealt with here rather than passed on; the five faults were four in oodialog-wasm and one in alchemy's resource reader, so they were fixed there, and this release takes them.

**84 of 84 pass offscreen and on an X server** (Xvfb, `xcb`), with `--designer` and `--pdfkit`. New and passing:
- The dialog's ACTIVATE, HELP (F1), RESIZING, MOVE and POSCHANGED, as oodialog-wasm v0.35.0 produces them (see RENDERER_CONTRACT.md). t39_dlgevents passes with the page's own expected output; upstream's dlgAreaUDemoThree (up14) holds its minimum size through its onResizing handler. tabOwnerDemoRc no longer prints "ACTIVATE (HELP) is connected but is not produced yet".
- A tool bar draws its HOT, DISABLED and PRESSED image lists (t40_ilmore); an image list that changes is drawn again (it was already).
- From oodialog-wasm v0.35.1 and `oorexx_win_resources` v0.3: upstream's BinaryMenuBar, employe9menuDyn, imageButton, toolBar and customizeToolBar come up. The faults were: `BinaryMenuBar~new(.nil, id)` asked for a resource reader it does not need; a menu item "Exit" with id IDOK was connected to a method the dialog does not have, so it did nothing; `il_handle` overflowed `numeric digits 9` on a 64-bit `identityHash`; `LB_GETITEMHEIGHT` was unanswered and customizeToolBar divided by it; the reader had no kind for a ToolbarWindow32. The renderer answers `LB_SETITEMHEIGHT` and `LB_GETITEMHEIGHT` too. New tests: up15/BinaryMenuBar, up15/imageButton, up2/employe9menuDyn (on the page and here).
- The sweep: **99 of 122 shown** (was 94), 20 with a Rexx error, 3 with no dialog (`sweep/sweep-2026-12-10-v0.35.1-offscreen.md`). The five new ones are toolBar, customizeToolBar, BinaryMenuBar, employe9menuDyn and imageButton. All 20 errors left are outside ooDialog: 18 need `winsystm.cls`, which oodWeb does not provide (the userGuide exercises reach it through `NumberOnlyEditEx.cls`), and 2 OLE.

The player: a `mouse down` makes its dialog the active window and gives the focus to what a click would focus before the press, as Qt does for a real press (before, a press moved no focus, which t39's activations need). New: `.ood-dlg >> nth=N`, and the words `tbLists`, `frameSize`, `menuBar`.

**Lessons from v0.20.0:**
- A difference of 4 pixels between the RESIZING rectangle and the window was the offscreen platform's frame: the rectangle is the whole window, as on Windows, and the check is of the whole window (`frameSize`) or of the client area, never of the widget without its frame.
- The first ACTIVATE named no control: the window takes the focus before the control does. Activation by the window, by the focus and by a press are three events in an order that differs between a click on a desktop and the player; the rule is written once (wait 30 ms for a press after the window system activates) and tested both ways.
- The page's own test of BinaryMenuBar found a fourth fault the Qt screenshot did not show: "Exit" did not close the dialog. A screenshot shows that a sample comes up; a test that uses it is what shows it works.

## State on 10 Dec 2026 (v0.19.0), against oodialog-wasm `87afc79` (v0.34.0)

Coding of v0.19.0: Claude (Fable 5.2) (the picker, the host oodWeb.cls, button image lists, the suite groups); Claude (Opus 5.5) (the kit's suite, the release).

**77 of 77 pass, offscreen and on an X server** (Xvfb, `xcb`), with `--designer`; the print test with `--pdfkit` too (78). New and passing:
- The date and time picker is drawn by the renderer, as the page draws its own from v0.34.0 (before: Qt's QDateTimeEdit): a Windows format string with callback fields, field-by-field keys (arrows, digits, A and P), SHOWNONE's box, UPDOWN's arrows, CANPARSE's typed text, and a drop-down calendar. Notices DATETIMECHANGE, DROPDOWN, CLOSEUP, FORMATQUERY, FORMAT, WMKEYDOWN, USERSTRING; ops `dtp.format`, `dtp.cb`, `dtp.cbSize`, `dtp.setUser`, `dtp.valid`, `dtp.none`, `dtp.close`. Tests: t38_dtpevents, upstream's fiscalReports and userStringDTP unchanged (up13), and t05 and t26 typing into it. The picture beside the page's is the same but for the fonts.
- **A program's `.dll` and `.res` resources work with oodWeb.cls unchanged.** `src/host/oodWeb.cls` is a host-side file of 2 lines of code: it stands where ooDialog.cls looks for `oodWeb.cls`, requires ooDialog/WASM's own in `ood/`, and then gives `.oodn` this renderer's resource reader, before the program starts. It is the one place a host's code runs between oodWeb.cls making `.oodn` and a program's first ResDialog, which asks for the reader before it reaches the renderer. The runner and the kit stage it. The proposals patch's first change is no longer needed on Linux (it stays the simpler way, if oodWeb takes it).
- A push button's image list (BCM_SETIMAGELIST) is drawn: picture 0 normal, 1 hot, 2 pressed, 3 disabled, as Windows; the page keeps the list and does not draw it yet. With the reader (alchemy's `oorexx_win_resources` v0.2), upstream's AnimalGame shows its animals (`shots/animalgame_v0.19.png`).
- The sweep: **94 of 122 shown** (was 87), 25 with a Rexx error, 3 with no dialog (`sweep/sweep-2026-12-10-v0.34-offscreen.md`). The seven new ones are the samples that read a `.dll` or `.res`: AnimalGame, columnIcons, oowalk2, both TabDemos, TabOwnerDemo, ASimpleDialog2. Of the resource samples still stopping, three are the proposals patch's changes 2 and 3 (imageButton: `il_handle` needs `numeric digits 20`; BinaryMenuBar and employe9menuDyn: `BinaryMenuBar~new(.nil, id)`), and toolBar's `.rc` has a ToolbarWindow32, for which the resource contract has no kind. The other 21 errors are `winsystm.cls`, which oodWeb does not provide, and OLE.
- The Linux kit carries the whole suite: `rexx tools/kittest.rex --suite [--desktop]`, so it can be run on a physical desktop (mkkit `--samples`, `--pdfkit`).
- The kit carries `oodPrint.cls`, which kits 0.1 to 0.5 left out: a program of the user's that printed failed from the kit with "Could not find file oodPrint.cls". The kit's first run of the whole suite found it (the print test), where the tree had it on REXX_PATH from `dist/`.
- The suite's groups now include tests/up12 and tests/up13 (up12 was run by hand for v0.18.0: its count of 74 did not include it).

The player gained the picker's selectors (`.ood-dtp >> nth=N`, `[data-cb="XX"]`, `.ood-dtp-f >> nth=N`, `.ood-dtp-spin span >> nth=N`, `.ood-dtp-check`, `.ood-dtp-parse`, `.ood-dtp-pop`, `.ood-dtp-grid >> text="31"`) and the words `dtpTexts`, `dtpText N`, `dtpCbWidth F`, `dtpPopHead`, `dtpPops`, `dtpOff N`, `dtpCbs`, `dtpCb F`, `dtpCbKeep F`, `dtpCbFlip F A B`, `editValues [FROM TO]`, `dlgHas TEXT`.

**Lessons from v0.19.0:**
- I first put the reader in when oodWeb asks the renderer for its event handler. A ResDialog asks for the reader before oodWeb reaches the renderer at all, so AnimalGame failed as before; the trace showed it in one run. Where a hook runs is found by running the case it is for, not by reading for a plausible place.
- `findChildren<OodDtp *>()` compiles for a class with no Q_OBJECT and would return every QWidget cast to it. The pickers are found by object name and `dynamic_cast`.
- v0.18.0's "74 of 74" left out up12, which no suite group ran. A new test directory is added to the suite's groups when its tests are written, and the count is the suite's own.

## 10 Dec 2026: v0.18.1, and the first run on a desktop

**Tom ran Linux kit 0.4 on his own Linux machine's display** (not Xvfb; the log does not say which desktop): `rexx tools/kittest.rex --desktop`, on xcb, **13 of 13 passed**: the kit's test, the Designer's Qt tests (Catcher, NewKinds, Resizer), its generated programs (Calculator, Contacts, Gadgets) and its six examples, People with a fresh copy of its database. It is the first run of this renderer on a physical desktop; every X run before was on Xvfb here.

v0.18.1 removes the difference v0.18.0 recorded: a press that began a drag selected its item.
- A tree-view's selection moves when a left click is released, not when it is pressed, and not at all if a drag began (as the page). Before, Qt's press made the item current and the renderer sent SELCHANGING and SELCHANGED for an item the user was only dragging.
- A list-view's rows are drawn again from the program's selection when a drag begins and after a right click. Before, the list-view's "the keyboard moved the current row" handler took the current-row change of a press for a key, because `QApplication::mouseButtons()` is not set by the events the player sends: a right press on row 7 selected row 7 in the program's model too. The list-view now knows a button is down from its own press, as the tree-view does.

The suite: 74 of 74, offscreen and on xcb (Xvfb), with `--designer` and `--pdfkit`.

## State on 10 Dec 2026 (v0.18.0), against oodialog-wasm `02c3f90` (v0.33.0)

**74 of 74 pass, offscreen and on an X server** (Xvfb, `xcb`), with `--designer` and `--pdfkit`. Sweep: 87 of 122 shown, 32 with a Rexx error, 3 with no dialog, the same programs as against v0.32.0 (`sweep/sweep-2026-12-10-v0.33-offscreen.md`; it runs without the proposals patch). New in v0.33.0 and passing:
- t37_lvtvevents: a list-view's and tree-view's events as upstream's DLL sends them. Label editing (the EDIT style): F2, a click on the label of the item that was already selected (after 500 ms, unless a double click follows), or LVM_EDITLABEL / TVM_EDITLABEL starts it: BEGINEDIT, and an edit over the label; the program's BEGINEDIT handler may refuse (op `editCancel`); Enter or losing the focus sends ENDEDIT with the text, Escape without it; TVM_ENDEDITLABELNOW. A drag: once the pointer has moved 4 pixels with a button down, BEGINDRAG or BEGINRDRAG with the item and the point. A list-view's own info tips (GETINFOTIP), as a tree-view's. A tree-view's KEYDOWN for each key. The tree's drop target (`tv.drop`, drawn, INDROP), `tv.top` (makeFirstVisible), and FIRSTVISIBLE and DROPHIGHLIGHTED that answer what is shown.
- up9/oodListViews, extended: label editing with willReply, and the info tip of a row on a property sheet page.
- up12/PropertySheetDemo: upstream's defTreeDragHandler, unchanged, drags Hardware onto Office Articles and moves it there, polling the mouse buttons, the cursor, hit tests and the drop highlight. Its one error, 98.936 (upstream's handler does REPLY 0 and then RETURN 0), is the page's too.

The player gained `labelEditing`, `tvDrop` and `tvRows`; `mouse rdown|rup` (the right button); `vscroll SELECTOR => N` (the page's scrollTop); the selectors `.ood-labeledit` and `.ood-lv >> nth=N >> text="X"`. The runner's `output` checks now read the program's standard error too, as the page's `window.oodOut` holds errors (without the player's own log lines). `tabOwnerDemoRc.qt.expect` follows the page's file, which lost its "BEGINDRAG is not produced" line.

The resource reader is alchemy's `oorexx_win_resources` v0.2 (PR #146), which answers `resourceData`: with it and the proposals patch, upstream's AnimalGame comes up on Linux.

**Lessons from v0.18.0:**
- A page's tool tips (a child dialog's) never worked: the tip watcher took the dialog of the widget's window, the outer one. oodListViews' new tip check on a property sheet page found it. The watcher now takes the innermost dialog that holds the widget.
- v0.33.0 connects BEGINSCROLL for list-views, and upstream's editControl hides its edit on it. Qt's tree view scrolled sideways to show the cell a click made current, which Windows' list-view never does; until v0.33.0 nothing heard it. The list-view now keeps its horizontal place when Qt scrolls to an index. A newly connected event can expose an old difference in a renderer's behaviour.
- The item tips armed while a drag's button was held, and sent GETINFOTIP between the drags; Windows shows none with a button down.
- The runner's `output count` read only standard output, while the page's checks read errors too; and the player's log lines in standard error quote the steps, so a count must leave them out.

## State on 7 Dec 2026 (v0.17.0), against oodialog-wasm `9617f30` (v0.29.0 to v0.32.0)

**73 of 73 pass, offscreen and on an X server** (Xvfb, `xcb`), with `--designer` and `--pdfkit`. Sweep: 87 of 122 shown, 32 with a Rexx error, 3 with no dialog, the same programs as against v0.28.2 (`sweep/sweep-2026-12-07-v0.32-offscreen.md`). New in v0.29.0 to v0.32.0 and passing:
- up11/icons (v0.30.0): pictures from image lists, drawn at last. The new op `icons` gives a control one of its lists (NORMAL, SMALL, STATE) as rows of image, x, y, width and height: the part of an image that is one picture, as an image list is often one bitmap of many. A list-view row shows its SMALL picture (`lv.icon`), a tree item its NORMAL one, or its selected picture while selected (`tv.icon`), a tab its picture (`tab.icon`), a tool bar button its picture above its text or alone (`tb.setImage` now redraws), and a status bar part a 16 by 16 icon by image name (`sb.icon`).
- up11/tabOwnerDemoRc (v0.29.0): upstream's TabOwnerDemo with its pages read from its `.rc`; its list-view and tree-view pictures come from bitmaps.
- t34_gridinfo (v0.29.0): MonthCalendar `getGridInfo` (`mc.grid`): the rectangle, dates, name and selection of a part of the calendar. The renderer answers for the cells Qt shows (see "Qt expect files").
- res/t36_resimage (v0.31.0): ResourceImage. Pictures from a real `.dll`: bitmaps, icons of two sizes and a cursor. The renderer needed nothing new; the Qt steps check each picture's type, size and two pixels of each bitmap, as the page's checks do.
- t35_imagelists (v0.32.0): a picture's mask colour (`addMasked`): the cell carries "r,g,b" and those pixels are drawn transparent, made once for an image and a colour. The ICON, SMALLICON and LIST views of a list-view are laid out at last (until now, here and on the page, every view but REPORT was one column): a `QListView` over the list-view's own tree widget, on the same model and selection, so every op, notice and selection stays the tree's; ICON draws from NORMAL, pictures above their text, 80 pixels a cell, rows that wrap; SMALLICON side by side; LIST down a column, then the next. STATE lists are drawn: a list-view with CHECKBOXES and a STATE list shows picture 0 or 1 as its check box, which a click on it toggles; else an item's state image index n (`lv.simg`) shows picture n - 1; a tree item's (`tv.state`) shows picture n. A STATE picture comes only from the STATE list.
- The KDE icons (LGPL) are now a file of their own, `dist/oodKdeIcons.txt`, read from beside `oodWeb.cls`. The runner stages it with the classes, and the kit carries it.

The player gained `lvIcons`, `tvIcons`, `tabIcons`, `tbIcons`, `stbIcon`, `lvIconImage`, `dlgImages`, `bmpPixels`, `childVisible`, `childKinds`, `childLvRows`, `childLvIcons`, `childTvIcons`, `childGeom`, `lvMask`, `lvLayout`, `lvChecks` and `tvStates`; the page's selector `.ood-lv >> nth=N >> .ood-lvchk >> nth=R`; and Playwright's quoted `text="X"`, X exactly. The suite runs tests/up11 with tests/up9 (samples/propertysheet.tabControls).

**Qt expect files.** `tests/steps/NAME.qt.expect` replaces a test's `.expect` where a run here differs from the page's for a reason written here, and nowhere else:
- `t34_gridinfo`: QCalendarWidget starts a month that begins on the first day of the week one row down (see "Known differences"), so its grid of November 2026 runs from 25 October to 5 December, where the page's runs from 1 November to 12 December. The lines with dates of the grid (7 of 17) carry Qt's dates; the rest is the page's file.
- `tabOwnerDemoRc`: the page runs the samples of ooRexx trunk r13513 (SourceForge), in which TabOwnerDemo.rex prints its initDialog traces; the samples here (ooRexx trunk from the GitHub mirror, `0155644` of 22 Nov 2026) have those eight `say` lines commented out. The Qt expect is the page's less those eight lines, which `diff` showed to be the only difference. With r13513's samples the page's own file would do.
- `fc06_db` (OodFlowChart, v0.25.0): a double click here is DOWN UP DBLCLK UP, as on Windows; the page's is the browser's DOWN UP DOWN UP DBLCLK. The chart reports a click on each release that follows a press, so the page's output has two `CLICK line_added` lines before `OPENED`, and this one. The Qt expect is the page's less the second line.

`proposals/oodWeb-v0.19.0-linux.patch` still applies to `9617f30`, offsets only; none of its three changes is in v0.29.0 to v0.32.0. From v0.31.0 AnimalGame stops at "an image from a resource file needs a reader". With the patch it gets the reader (alchemy's `oorexx_win_resources` v0.1), and stops one step later: v0.1 does not answer `resourceData(library, type, id)`, which ResourceImage asks of a reader from v0.31.0. That reader is mine to extend (a v0.2 in alchemy), and then the patch's first change would bring AnimalGame up on Linux.

The Linux kit 0.3 carries this renderer, oodialog-wasm `9617f30` and the ooDialog Designer v0.28 (its page built on the same classes: its browser scenarios 24 of 24).

**Lessons from v0.17.0:**
- t34's `dimBitmap` answered -1 in a single run and 0 in the suite: the single run had no `--tree`, so the bitmap file was missing, and I read oodWeb's code before noticing. A failure is reproduced the way the suite runs it, tree included, before its cause is looked for.
- An `.expect` records the samples tree's revision as well as the renderer's behaviour. tabOwnerDemoRc's differs only in lines that the sample's own source prints or not.
- I first counted ten differing lines in tabOwnerDemoRc's output; `diff` showed eight. Counts in a report come from a tool, not from reading.
- The first ICON and LIST views elided "green two" to "gre...": the list view had uniform item sizes, so every item was measured as the first, "red". The checks passed; the screenshot beside the page's showed it. Layout is checked by eye against the page's picture as well as by the words.
- oodialog-wasm v0.32.0 came out while v0.17.0 was being finished against v0.31.0. Origin is fetched again before a branch is made, not only at the start.

## State on 3 Dec 2026 (v0.16.0), against oodialog-wasm `aa4cd70` (v0.26.0 to v0.28.2)

**68 of 68 pass, offscreen and on an X server** (Xvfb, `xcb`), with `--designer` and `--pdfkit`. The sweep is unchanged at 87 of 122 (`sweep/sweep-2026-12-03-v0.28-offscreen.md`). New in v0.26.0 to v0.28.2 and passing:
- t31_kdeimages: the system images are KDE Breeze icons. `.Image~getImage` and `fromIDs` of IDI_ and OBM_ numbers and symbols, in a static control and a button, and the icon of a message box. The renderer draws an SVG at the size of its control, and gives a message box the KDE icon of its kind (`dialog-question.svg` and so on) in place of Qt's own. It needs Qt's svg image plugin at run time (Debian/Ubuntu: `libqt6svg6`), not to build; without it the images are empty and message boxes keep Qt's icons.
- t32_tabowner: a tab owner dialog. Two managed tabs whose pages are control dialogs made when first chosen, the owner's notices, `getTabPage`, Ok ending every page. TCM_SETCURFOCUS now sends SELCHANGING and SELCHANGE, as Windows does.
- t33_customize: CommonDialogCustomizations, the program's own controls in an Open dialog, with their notices and values while the dialog is shown and after it. A read-only edit is now drawn greyed, as on Windows.

The player gained `svgImages`, `childInTab`, `dlgTexts`, `comboItems`, `hiddenCount` and `msgIcon`, and the selectors `combo:has(X)`, `.ood-child:has-text("X") input` and `input:not([readonly]) >> nth=N`.

`proposals/oodWeb-v0.19.0-linux.patch` still applies to `aa4cd70`, offsets only; none of its three changes is in v0.26.0 to v0.28.2.

The Linux kit 0.2 (`tools/mkkit.rex`) carries this renderer, oodialog-wasm `aa4cd70` and the ooDialog Designer v0.24.

**Lessons from v0.16.0:**
- The debug log turned the reply's field separators into `|` with `QByteArray::replace`, which changes the array it is called on: with the log on, the program got the edited reply. The log now edits a copy. A side effect in a debugging aid changes what it is there to observe.
- `msgIcon` failed with "no dialog": the player looked up the newest ooDialog dialog before any word, and a message box is not one. Words about the top message box are now handled before that lookup.
- `tabsCur` listed tab bars in Qt's child order (`findChildren`), which is creation order: a tab owner's page made later put its tab bar ahead of controls declared before it. It now walks the dialog's control order, as the page reads document order.
- t33 typed a file name into the Open dialog's read-only "Look in" edit: the Nth-edit selector counted read-only edits, which the page's selector does not, and the edit looked editable. The selector now skips read-only edits, and they are drawn greyed.

## State on 21 Nov 2026 (v0.15.0), against oodialog-wasm `e2e7899` (v0.24.0 and v0.25.0)

**65 of 65 pass, offscreen and on an X server** (Xvfb, `xcb`), with `--designer` and `--pdfkit`. New in v0.24.0 and v0.25.0 and passing:
- t26_scrollbar: scroll bars. Line, page, top and bottom from the keyboard, a drag of the thumb (six places, then the release), the program keeping the thumb where it says; the date-time picker's range.
- t27_sheetpages: property sheet pages inserted and removed while the sheet is shown.
- t28_scattered: natives across the classes: list box hit testing, list-view column changes and alignment, a tab's rectangle, the track bar's selection, key names and key state, a group box's title alignment, the child at a point, tool tip colours, margin and size.
- t29_sheetpopup: a property sheet opened with popupAsChild; the dialog that opened it goes on working.
- t30_usermsg: user messages, the notifications every control has (click, focus), the up-down's DELTAPOS reply, buttons from a stem, a status bar made after the dialog is shown, `.Window`, the public routines.

The player gained `gbTitle`, `lvHead N`, `sbars [N|text]`, `dtpRange`, `tabsCur`, `stbAll`, `childShown`, `statics PREFIX`, the selector `.ood-dlg input >> nth=N` (the Nth edit), and `>> thumb` for a scroll bar's thumb in `mouse` steps. The test runner now names the first line where a program's output leaves its `.expect`, in place of 300 characters of output.

**Lessons from v0.15.0:**
- The scroll bar's position was kept in a dynamic Qt property named `pos`, which is QWidget's own position: every `sb.pos` silently moved the widget, and `sb.getPos` read 0. Dynamic properties of the renderer now all start with `ood`.
- Qt's horizontal scroll bar inverts its controls, so Right was a line back. The scroll bar maps its keys itself, as Windows does.
- A player step that started a drag from the thumb's centre took the centre again on release, after the thumb had moved, and so dragged twice as far. A drag now keeps the point it began from.
- The `expect` parser handed a word with no argument the `==> …` text as its argument; no earlier word had needed to tell the two apart.
- List-view column formats had never been drawn: every column was left-aligned. Found by t28's header check.

## State on 20 Nov 2026 (v0.14.0), against oodialog-wasm `191da5a` (v0.23.0)

**60 of 60 pass, offscreen and on an X server** (Xvfb, `xcb`), with `--designer` and `--pdfkit`. New in v0.23.0 and passing:
- t25_rebar: the re-bar. Three bands on two rows holding a tool bar, a combo box and an edit; a band's width, gripper and text; colours; hit testing; a tool bar button in a band is still a command; bands moved, renamed, hidden, shown and deleted, and a deleted band's control goes back to the dialog, hidden.
- t24_fit: a dialog placed far off the screen is moved in. The page also scales a dialog larger than its window; a desktop window is not scaled, so on Linux one larger than the screen's free area is put at its top left instead. The Qt steps change the free area with a new step, `screenarea W H`, and check `dlgReach` (`in`, `top-left`, `out`).

The player gained the `.ood-rb` scope (`>> text=`, `select`, `input`), `rbDocked`, `rbBands`, `rbLayout`, `rbColors`, `rbFirst`, `rbCount`, `dlgReach` and `screenarea`.

**Lessons from v0.14.0:**
- The re-bar's first screenshot had no grippers, and the tool bar in its band kept its own grey background; the checks had passed. The gripper is now drawn by the renderer, and a tool bar in a band is transparent, as the page's `.ood-rb .ood-tb`. Looking at each new control's screenshot beside the page's is now a step of every release here, not an extra.
- `rb.get`'s answer looks like JSON, but oodWeb reads it by position, so the keys must come in the page's order. Qt's `QJsonDocument` sorts keys; the renderer writes that answer by hand.

## State on 19 Nov 2026 (v0.13.0), against oodialog-wasm `d15b927` (v0.22.0)

**58 of 58 pass, offscreen and on an X server** (Xvfb, `xcb`), with `--designer` and `--pdfkit`. New in v0.22.0 and passing:
- t23_toolbar: the tool bar (buttons, separators, CHECK and CHECKGROUP buttons, enable and disable, commands), after upstream `toolBar.rex`.
- up10/customDrawListview: upstream's own custom-draw list-view, 1,000 rows, unchanged: each row's colours and font, after a check box is ticked, and after the list is scrolled to its end. The fill and the test take 4 seconds; the page had to stop drawing the list once per row (24 s to 0.6 s), and the Qt list, which updates its rows in place once per pass of the event loop, did not need that change.
- up10/treeViewCustomDraw: upstream's custom-draw tree-view, unchanged: colours by level and selection, after Expand All, and a reverse sort (sortChildrenCB, `tv.kids`, `tv.order`).
- `tools/WindowsNames.cls` follows oodfiles.js 0.2.0: data files named in strings (`"treeViewCustomDrawi.inp"` for `treeViewCustomDrawI.inp`). `tests/unit/test_windows_names.rex` 11 of 11.

The player's `expect` gained `tbDocked`, `tbButtons`, `tbPushed`, `tbDisabled N`, `lvCount`, `lvCd R [font]`, `tvCd TEXT`, `tvKids TEXT`, a `.ood-tb >> text=` scope and a `scrollend SELECTOR` step.

**Lessons from v0.13.0:**
- The tool bar's buttons were first in a box layout, which squeezed them to fit and cut their texts; the page's bar wraps (`flex-wrap`). The bar now flows its buttons onto more lines, and the screenshot shows whole texts.

## State on 19 Nov 2026 (v0.12.0), against oodialog-wasm `be78d99` (v0.21.0) and the designer's `tests/gen` (v0.10 package)

**55 of 55 pass, offscreen and on an X server** (Xvfb, `xcb`), with `--designer` and `--pdfkit`. New in v0.20.0 and v0.21.0 and passing:
- print/t19_print: the standby printer. The program makes a PDF with the pdfkit classes and hands it over (`deliver`); the renderer writes it to a folder and shows it in a window with Print, Open, Save and Close. The steps check the file's name, type and magic bytes, the panel's buttons, and the PDF's page count and text, in order (`pdf K ==> PAGES ; text ; …`, with poppler's `pdfinfo` and `pdftotext`).
- t20_lvrows: list-view rows reordered by uid, read back by uid and by row.
- t21_natives: v0.21.0's new natives (192 in all): cue banners, edit lines, tab sizes, padding, tab stops, item uids, row heights, `windowAt`.
- t22_statusbar: the status bar (parts, texts, tips, part rectangles, colour, simple mode), the dialog's background colour, list-view colours.

The player's `expect` gained `delivered`, `deliveredItem K`, `deliverActions`, `deliverPanels`, `lvRows`, `lvFirsts`, `stbDocked`, `stbText`, `stbPartWidths N`, `stbPartText K`, `stbPartTip K`, `clientBg`, `buttonTexts`, `counts` and `lvColors`, and a `pdf` step. The window `.ood-deliver` is a selector scope, so `>> text=Print` finds its buttons.

## State on 17 Nov 2026 (v0.11.0), against oodialog-wasm `aad1631` (v0.19.1) and the designer's `tests/gen` (v0.10 package)

**51 of 51 pass, offscreen and on an X server** (Xvfb, Qt's `xcb` platform, as a desktop runs it). New in v0.19.1 and passing: demo/calckeys, upstream's calculator with connectKeyPress: digits, Shift with = and 8, the number pad's +, /, ., Backspace and Delete. v0.19.1 made its other two demo samples (toolTip, augmentedResize) for a real pointer; on Linux they were also run with real X input, below. v0.10.0 passed 50 of 50 against `ee4b515` (v0.19.0). New in v0.19.0 and passing: t18_pagedtab (ResizingAdmin's pagedTab: ControlDialog pages follow the tab control as it grows) and up9/oodListViews (upstream, unchanged: the tab's minimum width, report view, the pushed button state). t11_controldialog now places its pages the Windows way (windowRect, calcDisplayRect, screen2client) and passes. v0.9.0 passed 48 of 48 against `71f3590` (v0.18.0). New in v0.18.0 and passing: up8/toolTip, up8/customPositionToolTip and up8/manageControlTool (tool tips drawn by the renderer, with NEEDTEXT, SHOW, POP and RELAY; upstream samples, unchanged), and t12_tips, which now checks the tip box instead of Qt's own tool tip. v0.8.0 passed 45 of 45 against `2423db8` (v0.17.0). Every run now also fails a test whose program ends before its steps are done (see the lessons from v0.8.0). New in v0.17.0 and passing: up7/basicResize, up7/augmentedResize and up7/gbStationary (ResizingAdmin: the dialog is resized and each pinned control is checked) and up5/dropDownComboBox (in-place editing with an editable combo box). New in v0.16.0 and passing: up6/SimpleMonthCalendar and up6/PaidHolidays (the month calendar, with bold days from MCN_GETDAYSTATE). All are upstream samples, unchanged. v0.7.0 passed 39 of 39 against `fc16dfb` (v0.15.0). New in v0.15.0 and passing: up5/editControl and up5/dropDownListComboBox (upstream's in-place editing of a list-view cell, with an edit and with a drop-down combo) and up2/employe9 (list box tab stops), all upstream samples, unchanged. New in v0.14.0 and passing: up4/dragNdrop (a row dragged between list-views with the Mouse class, capture and cursors) and up4/mouseWheel (a connected wheel scrolling an edit), both upstream samples, unchanged. Earlier: v0.6.0 36 of 36; v0.5.0 34 of 34; v0.4.0 34 of 34 offscreen, with up/oowalker passing 5 of 6 runs; v0.3.0 21 of 31; v0.2.0 8 of 19. up/oowalker passed 10 of 10 separate runs against v0.13.1, which took the msSleep change proposed in v0.4.0. The suite is the browser harness's own tests, `.steps` and `.expect`, plus the three programs the ooDialog Designer generates (Calculator, Contacts, Gadgets), used unchanged as a contract test.

**Real X input (17 Nov 2026, v0.11.0).** Every step the player takes is an event it sends into Qt. To check the paths a person uses, three demo samples were also driven from outside the process, by `xdotool`, on Xvfb with `--platform xcb`. The player only waited and read the result:
- demo/calckeys, with real key presses (4 4 Shift+= 6 Return / 4 = Shift+8 2 Return BackSpace BackSpace - 5 KP_Add 1 . 5 Return), shows 21.5. A wrong expectation (99) failed with "got 21.5".
- toolTip: the real pointer moved onto the client area's top left quadrant, and the tip showed with its text.
- augmentedResize: a real window resize of +200 +100 moved and sized controls 0, 1 and 10 as pinned.
These were one-off runs; the drivers are not yet a tool in this folder. A real desktop with a window manager is still not run.

| Test | Result |
|---|---|
| t01–t17, res/t07_resdialog_binary | **PASS** |
| up/: calculator, oodpbar, oodraw, oograph, oodStandardRoutines, oowalker | **PASS** |
| up2/: drawing3, drawing5, employee11tab; up3/ticketWizard | **PASS** |
| up4/: dragNdrop, mouseWheel | **PASS** |
| up5/: editControl, dropDownListComboBox, dropDownComboBox; up2/employe9 | **PASS** |
| up6/: SimpleMonthCalendar (with samples/simple), PaidHolidays (with samples/controls) | **PASS** |
| up7/: basicResize, augmentedResize, gbStationary (with samples/resizableDialogs/ResizingAdmin) | **PASS** |
| up8/: toolTip, customPositionToolTip, manageControlTool (with samples/controls/ToolTip) | **PASS** |
| up9/: oodListViews (with samples/propertysheet.tabControls); t18_pagedtab | **PASS** |
| up10/: customDrawListview (with samples/controls/ListView), treeViewCustomDraw (with samples/controls/TreeView); t19 to t30 | **PASS** |
| designer: Calculator, Contacts, Gadgets (`tests/gen` and `tests/designer`) | **PASS** |

Thirty-eight tests have browser steps that are JavaScript against the page, and a Qt-dialect steps file in `tests/steps/` (t04, t09, t13, t14, t15, oodraw, oodStandardRoutines, oowalker, drawing5, mouseWheel, dropDownListComboBox, employe9, SimpleMonthCalendar, PaidHolidays, basicResize, augmentedResize, gbStationary, t12_tips, toolTip, customPositionToolTip, manageControlTool, t18_pagedtab, oodListViews, calckeys, t19_print, t20_lvrows, t21_natives, t22_statusbar, t23_toolbar, customDrawListview, treeViewCustomDraw, t24_fit, t25_rebar, t26_scrollbar, t27_sheetpages, t28_scattered, t29_sheetpopup, t30_usermsg). v0.8.0 to v0.10.0 add to the dialect:
- `marklayout SELECTOR` remembers the dialog's client size and every control's rectangle, numbered in creation order as the page's `.ood-c` children are. `resize SELECTOR => +W +H` and `=> xF xF` then size from that mark.
- `expect delta N ==> dx dy dw dh`, `expect right N ==> d`, `expect scaled F ==> True`, `expect unchanged ==> True` and `expect limits ==> minW minH maxW maxH` check against the mark. A field is a number, `*`, `>N`, `<N`, `=W`/`=H` (the marked size) or `dxK`… (that change of control K).
- `mcpick SELECTOR => D` clicks day D of the month shown, with the mouse; `expect mcTitle|mcBold|mcBoldIn|mcSel|mcSelShown|mcFits SELECTOR ==> VALUE` read the calendar (`@picked` and `@next` name the day picked and the month after it). `.ood-mc-next`, `.ood-mc-prev` and `.ood-mc-foot` are its arrows and Today line. The player also takes the harness's `mouse move|glide|down|up|wheel SELECTOR @ dx dy [delta]`, `>> nth=N`, `.ood-lv tbody tr >> nth=R >> td >> nth=C` and `type TEXT`, and fails a step it does not know. The other JavaScript checks are translated by the player as they stand.
- `expect tipShown|tipText|tipTitle|tipLines|tipWidthSet ==> VALUE` read the tool tip box (`tipText` joins its lines with `/`); `expect tipAtClient ==> True` and `expect tipBesideItem TEXT ==> True` check where the program placed it. `.ood-client` is the client area; `mouse move .ood-dlg .ood-title @ x y` moves above the window, where the window manager draws the title.
- `output lines TEXT ==> A|B` and `output count TEXT ==> N` check what the program wrote (the page's `window.oodOut`). The player passes over them; the runner checks them after the program ends.
- v0.10.0: `expect pages|pagesSame ==> …`, `expect pageDelta K`, `expect pageCtlDelta K N` and `expect pageInTab K T` check the dialogs embedded in the marked one (ControlDialogs, numbered as created) against `marklayout`. `expect inTab SELECTOR`, `expect width SELECTOR`, `expect lvColumn N`, `expect lvHeaders`, `expect tabsWide N`, `expect tabCurrent` and `expect disabled TEXT` read the dialog and its embedded dialogs.

### All of upstream's samples (`tools/oodqt_sweep.rex`)

Every ooDialog program in upstream's `samples/windows/oodialog` was started with nothing clicked. Against oodialog-wasm v0.25.0 (21 Nov 2026, offscreen): **87 of 122**; comboBoxToolTip now comes up (CB_GETCOMBOBOXINFO). 32 errors, all in oodWeb.cls's scope: winsystm.cls 19, resource reader not set 9, unported natives 2 (RI_INIT, CDI_INIT), other 2 (imageButton's d2x, fixed by the proposals patch; sysinfo's OLEObject). The report is `sweep/sweep-2026-11-21-v0.25-offscreen.md`. Against oodialog-wasm v0.23.0 (20 Nov 2026, offscreen) the result is the same as against v0.22.0, which follows; upstream has no re-bar sample (`sweep/sweep-2026-11-20-v0.23-offscreen.md`). Against v0.22.0 (19 Nov 2026, offscreen): **86 of 122** show their dialog; customDrawListview and treeViewCustomDraw now come up. 33 stop with a Rexx error, all in oodWeb.cls's scope: winsystm.cls 19, resource reader not set 9 (now including both ToolBar samples, which load toolBar.dll), ooDialog native functions oodWeb does not have yet 3 (RI_INIT, CDI_INIT, CB_GETCOMBOBOXINFO), other 2 (imageButton's d2x, fixed by change (4) of the proposals patch; sysinfo's OLEObject). The report is `sweep/sweep-2026-11-19-v0.22-offscreen.md`. Against v0.21.0 it was unchanged from v0.19.0: 84 of 122 (`sweep/sweep-2026-11-19-v0.21-offscreen.md`). Against v0.19.0 it was run on Xvfb; that report is `sweep/sweep-2026-11-16-v0.19-xcb.md` (v0.18.0's is `sweep/sweep-2026-11-15-v0.18-xcb.md`, v0.17.0's `sweep/sweep-2026-11-15-v0.17-xcb.md`, v0.15.0's is `sweep/sweep-2026-11-15-xcb.md`), and `shots/sweep_contact.jpg` shows each dialog that came up (v0.13.1's run).

**84 of 122 programs show their dialog with no Rexx error** (83 against v0.18.0, 81 against v0.17.0, 77 against v0.15.0, 75 against v0.14.0, 73 against v0.13.1; v0.19.0 adds oodListViews, v0.18.0 customPositionToolTip and manageControlTool, v0.16.0 and v0.17.0 SimpleMonthCalendar, PaidHolidays, gbStationary and dropDownComboBox, v0.15.0 the two subitem.editing samples, v0.14.0 the two mouse samples); 34 stop with a Rexx error; 4 show something else first (a message box, a file dialog). A further 68 files are modules that other files require; they are not started. None of the 34 errors is in the renderer:

| Cause | Programs |
|---|---|
| `winsystm.cls` (upstream's WindowsSystem classes: desktop, windows, processes) is not provided | 19 |
| an ooDialog native function oodWeb does not have yet (toolbar, rebar, custom draw, combo box info, …) | 5 |
| a dialog or menu from a `.dll`/`.res` needs a resource reader, and none was set | 8 |
| other: `identityHash` too big for `d2x` on 64 bits; `.OLEObject~getObject` (Windows OLE) | 2 |

`proposals/oodWeb-v0.13.1-linux.patch` (four changes, `proposals/README.md`; it applied unchanged up to v0.18.0; v0.19.0 took its calcDisplayRect change, and the other three are in `oodWeb-v0.19.0-linux.patch`, which applies to `ee4b515` and, with offsets only, to `be78d99` (v0.21.0) `d15b927` (v0.22.0), `191da5a` (v0.23.0) and `e2e7899` (v0.25.0)) brought 6 of these kinds up against v0.13.1: the resource reader comes from the renderer (alchemy's `oorexx_win_resources`), `calcDisplayRect` keeps its co-ordinates, `BinaryMenuBar~new(.nil, …)` makes an empty bar, and `il_handle` uses 20 digits. That was measured on those samples with a staged copy of `oodWeb.cls`; the patch is for the ooDialog/WASM chat to take or not.

The controls in place: button (and bitmap button), check, radio, group box, static, static image, frame, edit (single and multi-line), list box, combo box, progress bar, list-view (`QTreeWidget`), tree-view (`QTreeWidget`), tab (`QTabBar` over its pages), track bar (`QSlider`), date-time picker (`QDateTimeEdit`), month calendar (`QCalendarWidget` with a Today line), up-down (two `QToolButton`s, inside its buddy's edge when `RIGHT`/`LEFT`). Also in place:
- GDI: a device context is a transparent layer (`QImage`) over the client area or a control, as the page's canvas; lines, rectangles, arcs and pies, angle arcs, pixels, text, flood fill, BitBlt of loaded bitmaps, ScrollWindow;
- images: Rexx sends each bitmap once as a data URL; bitmap buttons (with setBitmapPosition), static images, backdrops;
- dialogs with a sizing border (THICKFRAME) report RESIZE and SIZEMOVEENDED;
- ResizingAdmin dialogs: each control's edges follow the edges they are pinned to, with the minimum and maximum sizes, and RASIZEENDED for wantSizeEnded;
- tool tips (v0.9.0): one tip box, drawn by the renderer as a window that takes no input. Tools are a control, the client area, or a rectangle of either; their text is fixed, or asked with NEEDTEXT. SHOW, POP and RELAY are sent, the program can place the tip, and a tree-view asks GETINFOTIP for the text of each item;
- ResizingAdmin's pagedTab (v0.10.0): the ControlDialogs named as a tab control's pages take its display area after every layout; a tab's minimum tab width; a button drawn pushed (BM_SETSTATE);
- child dialogs (ControlDialog, property sheet pages) drawn inside their owner;
- menu bars and popup menus, message boxes, tool tips, fonts and colours;
- dialog keys (Escape, Enter, F1, close box) and key-press connections, with Windows virtual-key codes;
- the Win32 messages and ops those controls use (BM_, EM_, LB_, CB_, PBM_, LVM_, TVM_, TCM_, TBM_, UDM_ as the page answers them).

Other kinds show as labelled placeholders, as the page does. The runner kills a test after 90 seconds (`timeout -k 5`), so a hang shows as a failure.

**Lessons from v0.12.0:**
- t22 set the dialog's colour and got black. oodWeb gives a COLORREF as CSS `rgb(r,g,b)`, which the page's CSS reads and Qt's `QColor(QString)` does not: it gave an invalid colour, painted black, with no error. The renderer now parses `rgb()` and `rgba()` for every colour it is given (controls, dialogs, drawing). The contract now says colours arrive in CSS form.
- `pad` takes CSS's order (top right bottom left) and answers left-first; reading both in one order put the bottom margin on the right.
- A status bar part's rectangle was read from the labels' layout, which adds a pixel of spacing; Windows answers SB_GETRECT from the edges. It is now computed from the edges.

**Lessons from v0.11.0:**
- Since v0.2, the player's `type` sent key events with no key code, only text. The KEY event filter turns a Qt key into a Windows virtual-key code, so it saw nothing, and connectKeyPress never fired for typed text. No test had depended on it before calckeys. `type` now sends the key a keyboard reports.
- Qt names the character a key makes (Shift and = is Key_Plus); Windows names the key (VK_OEM_PLUS, 187), and the number pad has codes of its own. The virtual-key map knew only letters, digits and the named keys. It now has the US layout's other keys and the number pad. A real X keyboard, through xdotool, gives the same result as the player.

**Lessons from v0.10.0:**
- The proposals patch stopped applying when v0.19.0 took one of its four changes in its own form. Checking that it still applies is now part of every release; the three changes left are in `proposals/oodWeb-v0.19.0-linux.patch`.
- No renderer change in v0.19.0's code made an older test fail. t11 changed the way it places its pages, and the Qt tab's `rect` already answered the area that idiom expects.

**Lessons from v0.9.0:**
- Qt passes a mouse event that no widget takes on to the parents. The tip watcher saw each move twice: once on the control under the pointer, then on the dialog window, which is outside the client area, so it ended the wait it had just started. Only the first delivery now counts (the same timestamp, kind and place).
- On an X server, showing the tip window sent the dialog a Leave while the pointer was still inside it, and the tip ended as soon as it came. This did not happen offscreen. The tip window now takes no input, as a Windows tip does, and a Leave counts only when the pointer is really outside the window. The xcb runs found this; the offscreen runs had passed.

**Lessons from v0.8.0:**
- The runner counted a test as passed when its program ended before its steps were done. dropDownComboBox "passed" its first v0.8.0 run that way: Enter reached the dialog's default button, the dialog closed, and the steps after Enter never ran. A program that ends with steps left now fails with `STEPS NOT FINISHED`. With the check in place, every other test of the suite still passes against v0.17.0. Earlier releases were not re-run with it.
- Qt makes the first item added to a combo box its current one. Windows leaves an editable combo's edit as it was (the page's datalist input stays empty), and selects the whole of the edit's text when the combo takes the focus; Qt also adds an item when Enter is pressed in the edit. An editable combo now keeps its edit text, selects it on focus, and adds nothing on Enter.
- QCalendarWidget starts a month that begins on the first day of the week one row down, so its first cell is the week before; the page starts on the 1st. The days shown, `months P` and the month GETDAYSTATE asks for all follow what Qt shows, so the program's bold days land on the cells on screen.

**Lessons from v0.7.0:**
- editControl's first click on a cell was lost: the list-view was rebuilt between the press and the release (Qt's rows were deleted and made anew on every render), and Qt makes a click only of a press and release on the same row. Rows are now updated in place, which also keeps the view's scroll position.
- Qt reports the second click of a double click only as a double click; the page, like Chromium, reports it as a click and then a double click. The renderer now sends CLICK before DBLCLK.

**Lessons from v0.6.0:**
- dragNdrop dragged the wrong player: Qt's rows and header were taller than the page's, and the program hit-tests by pixel. List-view rows now have the page's heights (a line and 2 px; the header a line and 5 px).
- Qt's list-view selected rows as the mouse dragged over them; Windows starts a drag for the program instead. Moves with the button down no longer select.
- Six quick moves arrived inside one 30 ms window and the rule kept only the first, so the program never saw the pointer reach the drop target. The last move held back is now delivered when the window ends.

**Lessons from v0.5.0:**
- On an X server the suite passed as it passed offscreen, but its screenshots showed a list-view row highlighted that the program had not selected: the steps player made a row current before clicking its check box. A check box click now selects nothing, as on Windows.
- A sweep over every sample counted modules (files other files require) and programs whose header says to run them from the parent folder as failures. The sweep now lists the first as modules and runs the second as their header says.

**Lessons from v0.4.0:**
- The runner ran each test in its own source directory, so tests that write files (t09, t15) wrote into the checkout. Two of those files were then picked up as a "test" and counted: v0.3.0's "22 of 30" against `c29bee1` included `work/a.rex`, which t15 had written; the right figure was 21 of 29. Its "21 of 32" against `23d57b2` counted the missing `work/*.rex` as a failed test: 21 of 31. The runner now stages every test in a fresh directory, as the page does.
- At exit, Qt's pixmap cache (a global with a flush timer) was destroyed on the main thread: "Timers cannot be stopped from another thread" on every run since v0.1. It is now emptied on the Qt thread when the loop ends.
- A combo box's `cy` is its dropped height; the box itself is one line high, as the page draws it.
- Dragging a track bar gave ENDTRACK twice (the slider's action and its release). A drag's ENDTRACK now comes from the release only.

**Lessons from v0.3.0:**
- An argument can hold the page's own separator (`text SEP opts` for a tree node, a row's cells, a NOTIFY's parts). In the browser each argument is a separate JavaScript value; on a flat wire it is not. `js.cls` sends an argument's own `1F` as `1D` and the library puts it back, and an event's `extra` keeps everything after the fourth separator. Before this, a tree node lost its `EXPANDED` and a row lost all but its first cell, with no error.
- A tab control as short as its strip (the designer makes them so) lost the strip to its page frame under a layout. The strip and frame are now placed by hand, the strip at its own height.
- Qt makes a row current when a list-view takes the focus. Windows does not report that, so the renderer reports a current-row change only when there was a previous row.
- `.application~srcDir` was the directory of `oodWeb.cls` itself; fixed in oodialog-wasm v0.13.0 as proposed.

## Not yet

- A run of the whole suite on a physical desktop: Tom's run of kit 0.4 (13 of 13, 10 Dec 2026) is the first on one; the suite's own X runs are on Xvfb, with no window manager.
- The sweep (`sweep/sweep-v0.37.0.md`, 113 of 122 shown): 8 of the 9 that do not come up need Windows itself, the registry (2), the Program Manager (1) and OLE (5). The ninth, displayWindowTree, needs an accessibility bus, which the sweep does not start; it runs in the suite (`tests/qtatspi/winsystem`).
- ooPaint on Linux reads BMP only: it decodes JPEG and PNG through the browser. A renderer call that decodes them with Qt is offered to the ooPaint chat (REQ-00015363).
