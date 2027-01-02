# ooDialog Linux kit @VERSION@: test the ooDialog Designer natively on Linux

Architecture: Tom Dyer. Kit and Qt6 renderer: Claude (Opus 5.5, Fable 5.2, Sonnet 5.6, Opus 5.6). ooDialog/WASM classes: Claude (Fable 5.2). ooDialog Designer: Claude (Opus 5.5); its Database Lab: ChatGPT (GPT-6). ooRexx/WASM runtime (in the Designer page): Josep Maria Blasco. README written by Claude (Opus 5.5).

You design a dialog in the ooDialog Designer page, save the program it writes, and run that program natively on your Linux desktop. The program runs on real ooRexx, with Qt 6 windows, through the Qt6 renderer: no browser and no WebAssembly. The kit also has tests that qualify all of this on your computer.

What is inside, and from which commits: `VERSIONS.txt`.

## What you need

- ooRexx 5 (`rexx` on your PATH). The Designer's Catcher test also needs CATCH and FINALLY: ooRexx trunk from r13591, or a build from GitHub of 15 Nov 2026 or later.
- The Qt 6 runtime, version 6.4 or later: Widgets and PrintSupport. Most desktops have it already.
- Node.js 18 or later, and Chrome, Edge or Firefox, for the Designer page.
- Optional: `lp`, `xdg-open` and `pdftoppm`, used by the standby printer's Print, Open and PDF view.
- Optional, for `winsystm.cls`'s WindowsManager (other programs' windows) and its test: the accessibility bus, `at-spi2-core` (a desktop runs it already), and the D-Bus library `libdbus-1` (every desktop has it). The test also uses `dbus-run-session` and `xvfb-run`.

The library in `lib/` was built on Ubuntu 24.04 (Qt 6.4.2). It needs glibc 2.34 or later and the C++ library of GCC 12 or later, so it runs on Debian 12, Ubuntu 22.10 or later, Fedora 36 or later and similar. On other systems, step 2 tells you to build it, which takes one command.

## Steps

Run every command from a terminal on your desktop. Type each command exactly as shown, one at a time.

### 1. Unpack

```
cd ~/Downloads
```
```
tar xzf oodialog-linux-kit-@VERSION@.tar.gz
```
```
cd oodialog-linux-kit-@VERSION@
```

Run all the later commands from this folder.

### 2. Check the kit

```
rexx tools/kitcheck.rex
```

Every line says PASS, WARN or FAIL. The last line counts them.

- A FAIL is followed by a line starting `do:`. Do what that line says, then run `rexx tools/kitcheck.rex` again.
- If the FAIL is "the renderer library cannot load", either install Qt 6 as the `do:` line says, or build the library for your computer:
  ```
  rexx tools/buildlib.rex
  ```
  This needs cmake, a C++ compiler, the Qt 6 development files, and ooRexx's header `oorexxapi.h`. `tools/buildlib.rex` names the packages to install at its top. Then run `rexx tools/kitcheck.rex` again.
- Go on only when the last line says `0 failed`. A WARN is fine: it only says what will not work.

### 3. Run the tests

First without windows:
```
rexx tools/kittest.rex
```
It ends with `all: 15 of 15 passed`.

Then on your desktop, where you can watch:
```
rexx tools/kittest.rex --desktop
```
Dialogs open, are worked by their test steps, and close by themselves; it takes about a minute. Do not use the mouse or keyboard while it runs: a click of yours goes into the dialog under test. It ends with `all: 15 of 15 passed`.

The 15:
- kit: a dialog opened, clicked and closed;
- designer-qt: the Designer's own Qt tests, NewKinds, Resizer and Catcher;
- designer-gen: Calculator, Contacts and Gadgets;
- examples: the six examples in the Designer page, each started natively, which must show its dialog with no Rexx error;
- oodrun: a program that requires a file by its Windows name (`support\view.rex`), run by oodrun in a copy and with `--here` (kit 0.10).

To keep pictures of every dialog, add `--shots` and a folder, for example:
```
rexx tools/kittest.rex --desktop --shots ~/kit-shots
```

### 3b. The renderer's whole suite (optional)

The kit carries the suite the renderer is qualified with before each release: ooDialog/WASM's own tests and upstream ooDialog's samples, about 77 programs. It takes about ten minutes. Without windows:
```
rexx tools/kittest.rex --suite
```
On your desktop (again, hands off the mouse and keyboard while it runs):
```
rexx tools/kittest.rex --suite --desktop
```
It ends with `suite on xcb: N of N passed`, or a line `failed:` naming the programs. A run on a real desktop is worth sending back: the suite is otherwise run only on a virtual display.

### 4. Design in the Designer page

```
node designer/serve.mjs
```
Leave this terminal open. Open this address in Chrome, Edge or Firefox:
```
http://localhost:8000/designer.html
```

- Pick an example under *Start from*, or drag controls from the palette onto the form.
- To write a control's event code, open the control in the tree beside the code pane, click one of its events, and type the Rexx.
- **▶ Run** runs the dialog inside the page.
- **Save .rex** downloads the program to your Downloads folder. The file is named after the form.

### 5. Run what you designed, natively

Open a second terminal, go to the kit folder, and give `tools/oodrun.rex` the file you saved. For example, for a form saved as `MyDialog.rex`:
```
cd ~/Downloads/oodialog-linux-kit-@VERSION@
```
```
rexx tools/oodrun.rex ~/Downloads/MyDialog.rex
```
The dialog opens as a Linux window. What the program says (`say`) appears in the terminal. When the dialog closes, oodrun prints `ended with` and the program's exit code: 1 for OK, 2 for Cancel.

The examples run the same way:
```
rexx tools/oodrun.rex designer/examples/People.rex
```

- oodrun runs a program in a fresh folder, as the page does, and deletes that folder afterwards. To run a program in its own folder instead, so that files it reads or writes stay beside it, add `--here`.
- A program bound to the Designer's example database (People) gets a fresh copy of that database on each run, as in the page.
- A program written for Windows may name its files the Windows way: `::requires "support\View.rex"` for Support/View.rex, or `"data\Items.txt"` in a string. oodrun adds those names, as the page does (kit 0.10): in the fresh folder, or with `--here` beside the program for the run only; it says how many it added.
- Ctrl+C in the terminal stops the program; oodrun says `stopped by Ctrl+C` (kit 0.10).

A program can also be run the way its author runs it on Windows, with plain `rexx` from its own folder, once ooRexx is told where the kit's classes and the renderer are (kit 0.11). For example, for Shmuel Metz's manuals tool in `~/Tools/src` and the kit in `~/oodialog-linux-kit-@VERSION@`:
```
export REXX_PATH=~/oodialog-linux-kit-@VERSION@/rexx
```
```
export LD_LIBRARY_PATH=~/oodialog-linux-kit-@VERSION@/lib
```
```
cd ~/Tools/src
```
```
rexx manualsgui.rex
```
oodrun does the same and more: the fresh folder, the Windows file names, the Designer's database, the log.

### 6. The additions to ooDialog

What the additions are: `extensions/README.md`. What may follow: `extensions/PLAN.md`.

Dockable panels:

```
rexx tools/oodrun.rex extensions/dockdemo.rex
```

Drag a tab, such as Views, to another side of the window: the sides show where it can go. Drag the bars between the parts. The small arrow folds a side, the cross closes a panel, and the buttons below open it again. After a click on a tab, the keys work too: Left and Right, Control with an arrow, Space, Delete.

Number boxes, and dates that can be empty:

```
rexx tools/oodrun.rex extensions/entrydemo.rex
```

Type a price such as 1,234.5 and press Tab. Try 1,5. Type a date such as 31/1, tomorrow, +7 or 31/2/2027, or press the button beside it. Up, Down, Page Up and Page Down change what is there. Save with the price left empty.

A job sheet in sections that fold:

```
rexx tools/oodrun.rex extensions/sectionsdemo.rex
```

Click a heading: what is under it goes, and the window gets lower. The keys do it too, after a click: Left, Right, Space.

Tabs that close, change their order and say what is not saved:

```
rexx tools/oodrun.rex extensions/tabsdemo.rex
```

Drag a tab to another place. Type in a note: its tab gets a dot. Press its cross: it asks first. Press the + for a new note.

A box to sign in, with the mouse or a pen:

```
rexx tools/oodrun.rex extensions/signdemo.rex
```

Save without signing, then sign, and save again: the small box shows what was kept. With `--here` after `oodrun.rex`, the signature stays beside the program as signature.txt and signature.svg.

An engineer's test sheet: readings judged against their limits, and a signature. The limits are made up:

```
rexx tools/oodrun.rex extensions/testsheet.rex
```

Type 5, >200, <0.01 or n/a and press Tab. Where a reading does not decide, it says so: <0.5 may or may not be 0.1 or less.

### 7. Sound

```
rexx tools/oodrun.rex demos/sounddemo.rex
```

Each button plays a bell, and the line at the top says what should be heard: on the left, in the middle, on the right, quieter, three at once, again and again, and by ooDialog's own `Play()`. Turn the volume down first. If it says that no sound device was found although other programs are heard, please report what this prints:

```
pactl info
```

## Differences from the page and from Windows

- A dialog larger than your screen is moved to the top left of the screen, not scaled down as the page scales it.
- A re-bar's bands cannot be dragged.
- A file a program hands to the user (the standby printer) opens in a window with Print, Open, Save and Close.
- The system's images (message box icons, `.Image~getImage` of IDI_ and OBM_ numbers) are KDE Breeze icons, as in the page. They are SVG, which Qt draws only with its svg image plugin (Debian/Ubuntu: `libqt6svg6`). Without the plugin a message box shows Qt's own icon, and a system image is empty; `tools/kitcheck.rex` says which you have.
- `rexx/winsystm.cls` stands in for ooRexx for Windows' own class file of that name. WindowsClipboard works on the system clipboard. WindowsManager, WindowObject and MenuObject drive other programs' windows through AT-SPI, the desktop's accessibility service, with the D-Bus connector the kit carries (`rexx/dbus.cls`, `lib/libdbusoorexx.so`): find a window by its title, walk its controls, read and set an edit's text, press buttons, read and run its menus. Qt, GTK, Firefox and LibreOffice programs answer, on X11 and Wayland. What Windows does with window messages (sending keys and mouse clicks, moving, hiding, minimising another program's window) raises an error that names the method, as do the registry, the event log and the Program Manager. The list is at the top of `rexx/winsystm.cls`.
- `SysIni` (RexxUtil's, which only ooRexx for Windows has) reads and writes `.ini` files; it comes with `ooDialog.cls`.
- Everything the Qt6 renderer does, message by message, is in `renderer-src/RENDERER_CONTRACT.md`.

## If something fails

Send the whole output of the command that failed to Claude, with `VERSIONS.txt`. For a dialog that looks wrong, send its picture from `--shots`.

## Licence

The kit's own files are under the Common Public License v1.0, the licence of ooDialog and ooRexx: `CPLv1.0.txt`, and https://www.oorexx.org/license.html. `NOTICE.txt` lists everything else the kit carries, and the licence of each.

## What is where

| Folder | What it holds |
|---|---|
| `designer/` | The Designer page, built, with `serve.mjs`, the examples (`designer/examples`) and their database (`designer/data`) |
| `lib/` | `liboodqt.so`: the Qt6 renderer; `libdbusoorexx.so`: the D-Bus connector |
| `rexx/` | `ooDialog.cls`, `ooShapes.cls`, `oodPrint.cls` and `ood/oodWeb.cls` with its icons (ooDialog/WASM's, unchanged); `js.cls` and `oodWeb.cls` (the renderer's side: the second requires `ood/oodWeb.cls` and plugs in the resource reader); `winsystm.cls` (Windows' own classes off Windows; ooDialog/WASM's, which carries the only copy; SysIni comes inside `ood/oodWeb.cls`); `dbus.cls` (the D-Bus connector's classes) |
| `tools/` | `kitcheck.rex`, `kittest.rex`, `oodrun.rex` and `buildlib.rex`, and the test runner they use |
| `tests/` | `kit/`, `designer-qt/` and `designer-gen/`: programs, their `.steps` and their `.expect`; `steps/`: the suite's steps for Qt |
| `suite/` | The whole suite's programs: `oodialog-wasm/tests`, upstream's `samples`, and `pdfkit` for the print test |
| `packages/` | The Alchemy logging that the tools log through, the resource reader for `.res`/`.dll`, and the D-Bus connector's source (`build.sh` rebuilds `libdbusoorexx.so` on another system; it needs `libdbus-1-dev`) |
| `renderer-src/` | The renderer's source (`oodqt.cpp`, `oodqt_sound.h`, `CMakeLists.txt`), its contract and its README |
| `MANIFEST.sha256` | A checksum of every file: `sha256sum -c MANIFEST.sha256` |
| `CPLv1.0.txt`, `NOTICE.txt` | The licence of the kit, and the licences of what it carries |
