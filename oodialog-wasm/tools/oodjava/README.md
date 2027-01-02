# The port's own tests on the Java/Swing renderer, under real ooRexx

Architecture: Tom Dyer. The Java renderer (`oodialog-java`, branch `oodialog-java-dev1`) is by ChatGPT.
These tools and this run are by Claude (Fable 5.2), 30 December 2026. Nothing of the renderer was changed.

## What this is

Until this run the Java renderer had been qualified by its own Java-only gate, and under a real
interpreter only on Tom's desktop at dev11 (one of the port's programs, `t01_simple`). Here the
port's 62 own tests are run on it by native ooRexx 5.3 with BSF4ooRexx, on a virtual display (Xvfb).

- `OodJavaPlayer.java`: a thread in the JVM that BSF4ooRexx makes. It reads and acts on Swing's own
  component tree; it uses no class of the renderer.
- `oodjrun.rex`: starts the player, then calls the program unchanged.
- `oodjsuite.sh`: runs the tests and writes a table.
- `bsfenv.sh`: the environment. `svnget.py`: copies a folder of an SVN repository over HTTPS.

A test is PLAYED when its steps use only `wait`, `click`, `press`, `sleep` and `shot` on text; its
output is compared with `.expect`. Any other test is PROBED: does it show a window, and does the
program end without an error when its windows are closed. A probe is not a pass of the test.
Most steps files are written for the browser page (`eval`, `expect`); playing them needs Java
dialects, as the Qt6 renderer has.

## Results on main at dev25 (31 December 2026)

62 tests on native ooRexx 5.3 with BSF4ooRexx, renderer dev25 as merged (896afd8), table
`results-dev25-native-20261231.tsv`:

| | count |
| --- | --- |
| Played to the end, output as expected | 21 |
| Probed: shows a window and ends when it is closed | 26 of 26 |
| Stopped at a step the player does not know | 14 |
| Played, no expected output to compare | 1 (t02_timed) |

The 21: t01_simple, t04_menu, t06_resdialog, t08_keys, t10_propsheet, t11_controldialog, t14_owned,
t16_winnames, t17_srcdir, t20_lvrows, t21_natives, t27_sheetpages, t28_scattered, t29_sheetpopup, t30_usermsg,
t34_gridinfo, t49_testhooks, t53_clipboard, t54_sysini, t57_sbarend, t59_trackbarsel.
The same 62 tests on rexxj at dev25 (31 December, `results-dev25-rexxj-20261231.tsv`): 21 pass, 26 probed,
14 stopped, 1 with no expected output. Every test falls in the same class as on native ooRexx.

New in the player: `input` is a one-line edit control and `textarea` a multi-line one (before, either took the
first edit control, which sent t21's keys to the wrong control); F1 to F12; `button:text-is("T")`;
`expect dlgHas TEXT`. The runner lays upstream's sample bitmaps under a test that names them.

## Results at dev36 (2 January 2027, Claude (Opus 5.6), layer v0.45.0)

All 65 natively (`results-dev36-native-20270102.tsv`): 37 pass, 26 probed, none
stopped, 2 with no expected output (t02, t44). dev36 is the renderer of dev35.

All 65 on rexxj at dev35 (`results-dev35-rexxj-20270102.tsv`): 35 pass, 26
probed, 2 stopped, 2 with no expected output; each test in the same class as
natively. t31 and t35, the two that stopped, pass on rexxj with the steps below.
t61 needs a sound device or a null sink.

New: t31 and t35 have steps of their own for Java (`steps/`). The page's read
the name of a picture and its place in the strip, which Swing has not. These
read the pixels drawn: `pictures`, `msgIcon`, `lvPics`, `tvPics`, `lvPlaces`
(described in the player). Each was seen to fail with one number changed.
Also new, since dev35: `mouse click` at a place, and the colour at a place.

## Results at dev32 (1 January 2027, Claude (Opus 5.6), layer v0.44.0)

All 64 natively: 32 pass, 26 probed, 4 stopped (t31, t35, t60, t61), 2 with no
expected output (t02, t44). t61 is new and asks the page how many sounds there
are, which the player cannot; without those steps its output was as expected
with ALSA's null device. Not run on rexxj.

## Results at dev31 (1 January 2027, Claude (Opus 5.6), layer v0.43.3)

All 63 natively: 32 pass, 26 probed, 3 stopped (t31, t35, t60), 2 with no
expected output (t02, t44). t60 is new: what its program prints is right, but
the player does not know its two steps on the page's style, so it is no pass.
The picture is tested by BackdropTest. Not run on rexxj.

## Results at dev29 (1 January 2027, Claude (Opus 5.6))

All 62 natively: the same classes as dev28 (32 pass, 26 probed, 2 stopped, 2
with no expected output). Not run on rexxj.

## Results at dev28 (31 December 2026, Claude (Sonnet 5.6))

All 62 natively: 32 pass, 26 probed, 2 stopped (t31, t35), 2 with no expected
output (t02, t44). New: t05, t38. t05, t07, t38, t47 also pass on rexxj and
t44 meets its steps there. The player reads the picker's Swing components;
the calendar head's two arrows are buttons here, so dtpPopHead puts them
round the title.

## Results at dev27 (31 December 2026, Claude (Sonnet 5.6))

All 62 natively: 30 pass, 26 show and end when closed (probed), 4 stopped at a
step the player does not know (t05, t31, t35, t38), 2 with no expected output
(t02, and t44, whose pixel steps are now met). New: t07, t47. rexxj not yet run
on the changed tests.

## Results at dev26 (31 December 2026, Claude (Sonnet 5.6))

62 tests on native ooRexx 5.3 with BSF4ooRexx: 28 play to the end with the expected output, 26 of 26 probed tests
show a window and end, 7 stop at a step the player does not know (t05, t07, t31, t35, t38, t44, t47), and 1 has
no expected output (`results-dev26-native-20261231.tsv`). A probe is not a pass. The seven new passes (t03, t15,
t22, t23, t32, t46, t50) also pass on rexxj (`results-dev26-rexxj-newpasses-20261231.tsv`); the other 55 were
last run on rexxj at dev25.

New in the player: the status bar and tool bar probes, `childInTab`, `fontFamily`, `size`, list box items, a list
view's header and row check box, tree rows, and the edit control of a named child dialog. In a compared value the
test's folder reads `/home/rexx`, as in the output.

## Results at dev25 (30 December 2026, fourth pass)

62 tests on native ooRexx 5.3 with BSF4ooRexx: 19 play to the end with the expected output, 26 of 26 probed
tests show a window and end, 17 stop at a step the player does not know. That run was made before the message
box fix below; in it t02_timed failed (the fault the fix is for). After the fix t02_timed played 30 times of 30
on native ooRexx and 3 of 3 on rexxj; it has no expected output, so it is not counted as a pass.
The three new passes (t10_propsheet, t28_scattered, t30_usermsg) also pass on rexxj. The whole set was not
rerun on rexxj, and not rerun on native ooRexx after the message box fix.

Playing the tests found four faults of the renderer, fixed in dev25 (see `oodialog-java/README.md`).

New in the player: `expect tabCur|gbTitle|lvHead N|stbAll`, the up-down control and its two buttons, an edit
control in a child dialog, and a click in an edit control moves the focus there.

## Results at dev24 (30 December 2026, third pass)

62 tests on native ooRexx 5.3 with BSF4ooRexx: 16 play to the end with the expected output, 26 of 26 probed
tests show a window and end, 19 stop at a step the player does not know, 1 plays and has no expected output.
The five new passes (t11_controldialog, t14_owned, t20_lvrows, t27_sheetpages, t29_sheetpopup) also pass on
rexxj; the whole set was not rerun on rexxj at dev24.

New in the player: `expect tabsCur|statics|lvRows|lvFirsts|childShown`, the page's two counting steps (dialogs,
child dialogs shown), `focus .ood-dlg >> text=T` (keys then go to that window), `.ood-child|lv|tb|tv >> text=T`,
a check box in a child dialog, and the dialog's own button. The renderer names a child dialog `ood-child`
(dev24), which is how the player finds one.

## Results at dev23 (30 December 2026, second pass)

62 tests, renderer branch `oodialog-java-dev23`, on native ooRexx 5.3 with BSF4ooRexx and on ooRexxjava (`rexxj`).

| | native ooRexx | rexxj |
| --- | --- | --- |
| Played to the end, output as expected | 11 | 11 |
| Probed: shows a window and ends when it is closed | 26 of 26 | 26 of 26 |
| Stopped at a step the player does not know | 24 | 25 |
| Played, no expected output to compare | 1 (t02_timed) | 0 |

The 11: t01_simple, t04_menu, t06_resdialog, t08_keys, t16_winnames, t17_srcdir, t49_testhooks, t53_clipboard,
t54_sysini, t57_sbarend, t59_trackbarsel. At dev22 the count was 2.

A probe is not a pass of the test. A test that stops at an unknown step is neither: the step is named in the
result table (`results-dev23-*.tsv`), and nothing is counted for it.

What changed in the runner:

- Each test runs in its own folder with its `NAME.files`, and the launcher is started from that folder, so
  `.application~srcDir` is the test's folder (t17_srcdir). `/home/rexx` in an expected output means that folder.
- `winnames.rex` adds the Windows file names a program uses (`parts\Report.rex`). The rule is
  `oodialog-qt6/tools/WindowsNames.cls`, called, not copied.
- Where `oodialog-qt6/tests/steps/NAME.qt.steps` exists it is played in place of the page's steps: it says the
  page's JavaScript steps by control kind.
- The player knows `fill`, `focus`, `type`, `expect text|value|title SELECTOR ==> VALUE`, and `wait`/`click` on
  an edit, check box, static text or scroll bar, with `>> nth=N` and `:not(:empty)`. Escape with a menu open
  closes the menu.

Open on rexxj: t02_timed stopped at its first step (the timed message box was not found; an "Information" window
was showing). It has no expected output, so it was never a pass; the cause is not yet known.

Not yet played: list views, tree views, tool bars, status bars, up-down controls, tabs' state, date pickers,
mouse steps, resizing, dropped files, and every `expect` beyond text, value and title.

## Results at dev22 (30 December 2026, first pass)


| Run (30 Dec 2026, layer v0.43.2, Xvfb) | Probed: shows and ends | Played: expected output |
| --- | --- | --- |
| dev21, native ooRexx 5.3 + BSF4ooRexx (`results-20261230.tsv`) | 49 of 52 | 2 of 10 |
| dev22, native ooRexx 5.3 + BSF4ooRexx (`results-dev22-native-20261230.tsv`) | 52 of 52 | 2 of 10 |
| dev22, ooRexxjava `rexxj`, ooRexx 5.3.0 r14284 on the JVM (`results-dev22-rexxj-20261230.tsv`) | 51 of 52 | 2 of 10 |

- The renderer's own gate at dev22: 25 programs, 1,885 assertions. Its two Rexx witnesses pass on both interpreters.
- The one probe that differs on `rexxj` is `t44_gdibatch`, and it is the probe's fault: the program draws 4,000
  calls in its initDialog (1,236 ms on `rexxj`, 522 ms natively) and the probe closed the window after 1.2 s,
  while it was still drawing. Played with a wait for its text, it gives its output and ends.
- The two that give the expected output are `t54_sysini` and `t59_trackbarsel`. `t02_timed` has no expected
  output; its dialog closes itself before the player's first wait.

Faults of the renderer found at dev21, fixed in dev22 by Claude (Fable 5.2), with `tests/Dev22Test.java`
(14 assertions; it fails on dev21):

1. `t26_scrollbar`: `DateTimePicker~setRange` raised `DateTimeParseException: Text '2026-11-01' could not
   be parsed at index 10`. The layer sends a range's limits as dates without a time. They are now taken
   as the low day's start and the high day's end.
2. `t40_ilmore`: `createToolBar(10, "FLAT")` raised `NumberFormatException: For input string: "FLAT"`.
   A bar created with its style where the rectangle would be now takes the words as its style.

Withdrawn: `t10_propsheet` was reported as a suspected fault. It is not one. The test's page refuses OK
while its name is empty, as the test means it to, and the probe kept pressing OK. The probe now cancels
a dialog that refuses its first way out.

Not faults of the renderer:

- `t53_clipboard`: the renderer has no `clipboard(op, text)` call yet, and `stage.sh` does not
  stage `winsystm.cls`.
- `t16_winnames`, `t17_srcdir`: Windows file names (`parts\helper.cls`); the browser and Qt6 map
  them, a native interpreter on Linux does not.
- `t49_testhooks`: the output differs only in the program's folder name.
- `t08_keys`, `t21_natives`, `t34_gridinfo`: a step the player does not know.

Not tested: a physical display, a real mouse, Windows, macOS.

## ooRexxjava (`rexxj`)

Built here from JosepMariaBlasco/ooRexxjava at 4486d8d with its own `build.sh` (wasi-sdk 34, ooRexx trunk
r14284, BSF4ooRexx r1131, Endive). Two things were needed that are not in the repository: an `svn`
on the PATH (a stand-in that exports over HTTPS with `svnget.py` served here), and an empty
`patches/SHA256SUMS`, which `build.sh` reads and the repository no longer has.

    export CLASSPATH=$P:$J/build/classes REXX_PATH=$J/build/kit
    OODJ_REXX=/path/to/dist/rexxj OODJ_TIMEOUT=120 sh oodjsuite.sh out.tsv

## To run it again

BSF4ooRexx's download was refused by the workspace's proxy, so it came from its SVN (branch 850,
r1146): the Linux library `bsf4oorexx.dev/source_cc/lib/libBSF4ooRexx850.so-64-amd64`, the classes
under `org/` and `com/`, `META-INF`, the Rexx packages in `bsf4oorexx.dev/bin`, and
`bsf4oorexx.dev/source_java/*.java` compiled over them (the classes at the root are older, as
ooRexxjava's `build.sh` says).

    Xvfb :97 -screen 0 1280x900x24 &
    export DISPLAY=:97
    javac -d $P OodJavaPlayer.java
    . ./bsfenv.sh
    sh oodjsuite.sh out.tsv

A note for anyone writing Rexx against BSF: `player~start` does not reach Java. START is a method
of Object. Use `player~bsf.invoke("start")`.
