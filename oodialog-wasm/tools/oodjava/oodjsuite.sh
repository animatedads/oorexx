#!/bin/sh
# oodjsuite.sh -- run the port's own tests on the Java/Swing renderer under real ooRexx with BSF4ooRexx.
#   usage: sh oodjsuite.sh OUT.tsv [test.rex ...]        (default: every tests/t*.rex)
#   OODJ_REXX names the interpreter (default rexx; ooRexxjava: its dist/rexxj).  OODJ_TIMEOUT: seconds a test (75).
#   needs: rexx with BSF.CLS and the staged kit on REXX_PATH, the renderer's and the player's classes on
#          CLASSPATH, and a display (DISPLAY; Xvfb will do).
# A test whose steps name only verbs the player knows is PLAYED and its output compared with .expect.
# Any other is PROBED: does it show a window, and does it end when its windows are closed.
# Architecture: Tom Dyer.  Coding: Claude (Fable 5.2).  30 Dec 2026.  CPL 1.0.
# The expected outputs are in the American form (7/4/2026, weeks from Sunday), so the tests run as en_US whatever the
# machine's country is; the renderer itself follows the machine (RegionalDateTest).  Claude (Opus 5.6), 1 Jan 2027.
export JAVA_TOOL_OPTIONS="$JAVA_TOOL_OPTIONS -Duser.language=en -Duser.country=US"
HERE=$(cd "$(dirname "$0")" && pwd); T=$(cd "$HERE/../../tests" && pwd)
OUT=$1; shift; [ $# -eq 0 ] && set -- $T/t*.rex
W0=$(mktemp -d); : > "$OUT"
for prog in "$@"; do
  name=$(basename $prog .rex)
  # a fresh folder for each test, as the page's /home/rexx: the program, its NAME.files, ooPaint for its tests,
  # then the Windows file names its programs use (dev23)
  W=$W0/$name; mkdir -p $W; cp $T/$name.* $W/ 2>/dev/null
  [ -d $T/$name.files ] && cp -r $T/$name.files/. $W/
  case $name in *oopaint*) cp -r $HERE/../../demos/oopaint/. $W/;; esac
  # a test that names upstream's sample bitmaps (bmp\\cake2.bmp) runs over them, as on the page
  grep -qi 'bmp[\\/]' $W/$name.rex && cp -r $HERE/../../upstream/examples/bmp $W/
  ${OODJ_REXX:-rexx} $HERE/winnames.rex $W > $W/$name.names 2>&1
  cp $HERE/oodjrun.rex $W/                                 # the program started is in the test's folder: .application~srcDir
  steps=$W/$name.steps; mode=PROBE
  if [ ! -f $steps ]; then mode=NOSTEPS
  else
    # the Qt6 runner's dialect of the steps where there is one: the page's JavaScript steps said by control kind
    q=$HERE/../../../oodialog-qt6/tests/steps/$name.qt.steps; [ -f $q ] && cp $q $steps
    # dev36: a dialect of its own where a check can only be made on what Swing shows
    q=$HERE/steps/$name.java.steps; [ -f $q ] && cp $q $steps
    # PLAY unless a step is outside what the player knows (it then stops with UNSUPPORTED, never a silent pass)
    if ! grep -v "^#" $steps | grep -qE "^(eval|mouse [^c]|select|viewport|drag|upload|resize|marklayout|dropfiles|dblclick|screenarea|output)"; then mode=PLAY; fi
  fi
  arg=PROBE; [ $mode = PLAY ] && arg=$steps
  ( cd $W && timeout -k 10 ${OODJ_TIMEOUT:-75} ${OODJ_REXX:-rexx} $W/oodjrun.rex $arg $W/$name.plog $W/$name.rex > $W/$name.out 2> $W/$name.err ); rc=$?
  res=$(grep "^RESULT" $W/$name.plog 2>/dev/null | head -1 | cut -c8-160); shown=$(grep "^SHOWN" $W/$name.plog 2>/dev/null | cut -c7-120)
  same=-; if [ -f $W/$name.expect ]; then if tr -d '\007' < $W/$name.out | sed "s#$W#/home/rexx#g" | cmp -s - $W/$name.expect; then same=same; else same=differs; fi; fi
  err=$(grep -m1 -E "Error [0-9]+|rror [0-9]+ running|Exception|native function" $W/$name.out $W/$name.err 2>/dev/null | cut -c1-150 | tr '\t' ' ')
  [ $rc = 124 ] && res="TIMEOUT ${res}"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$mode" "$rc" "$same" "$res" "$shown" "$err" | tee -a "$OUT"
done
echo "work folders $W0"
