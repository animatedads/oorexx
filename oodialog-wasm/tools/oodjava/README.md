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

## Results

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
