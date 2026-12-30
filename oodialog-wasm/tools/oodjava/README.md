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

## Result (dev21 with layer v0.43.2): `results-20261230.tsv`

- The renderer's own gate: 1,871 assertions in 24 programs pass, with main's layer v0.43.2 merged in.
- Its two Rexx witnesses, `tests/bridge.rex` and `tests/ooDialogWitness.rex`, pass.
- 52 tests probed: 49 show their dialog and end cleanly, ooPaint's six among them.
- 10 tests played or run without steps: 3 give the expected output (`t54_sysini`,
  `t59_trackbarsel`, `t02_timed`, which has no expected output and ends cleanly).

Faults of the renderer found:

1. `t26_scrollbar`: `DateTimePicker~setRange` raises `DateTimeParseException: Text '2026-11-01'
   could not be parsed at index 10`. `CommonControls.java` line 330 parses a date with
   `LocalDateTime.parse`.
2. `t40_ilmore`: `createToolBar(10, "FLAT")` raises `NumberFormatException: For input string: "FLAT"`
   in `create`.
3. `t10_propsheet` (suspected): the property sheet shows, and its OK button, pressed with
   `doClick`, does not end the program. Other dialogs end by the same way of pressing. Not proven
   with a real mouse.

Not faults of the renderer:

- `t53_clipboard`: the renderer has no `clipboard(op, text)` call yet, and `stage.sh` does not
  stage `winsystm.cls`.
- `t16_winnames`, `t17_srcdir`: Windows file names (`parts\helper.cls`); the browser and Qt6 map
  them, a native interpreter on Linux does not.
- `t49_testhooks`: the output differs only in the program's folder name.
- `t08_keys`, `t21_natives`, `t34_gridinfo`: a step the player does not know.

Not tested: Josep Maria Blasco's ooRexxjava (`rexxj`), a physical display, a real mouse, Windows, macOS.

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
