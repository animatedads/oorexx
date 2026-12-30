#!/bin/sh
# oodjsuite.sh -- run the port's own tests on the Java/Swing renderer under real ooRexx with BSF4ooRexx.
#   usage: sh oodjsuite.sh OUT.tsv [test.rex ...]        (default: every tests/t*.rex)
#   OODJ_REXX names the interpreter (default rexx; ooRexxjava: its dist/rexxj).  OODJ_TIMEOUT: seconds a test (75).
#   needs: rexx with BSF.CLS and the staged kit on REXX_PATH, the renderer's and the player's classes on
#          CLASSPATH, and a display (DISPLAY; Xvfb will do).
# A test whose steps name only verbs the player knows is PLAYED and its output compared with .expect.
# Any other is PROBED: does it show a window, and does it end when its windows are closed.
# Architecture: Tom Dyer.  Coding: Claude (Fable 5.2).  30 Dec 2026.  CPL 1.0.
HERE=$(cd "$(dirname "$0")" && pwd); T=$(cd "$HERE/../../tests" && pwd)
OUT=$1; shift; [ $# -eq 0 ] && set -- $T/t*.rex
W=$(mktemp -d); cp -r $T/. $W/; : > "$OUT"
cp -r $HERE/../../demos/oopaint/. $W/                      # ooPaint's tests call ooPaint.rex beside them
cp $HERE/../../dist/winsystm.cls $W/winsystm.cls; cp $HERE/../../dist/winsystm.cls $W/winSystm.cls   # the kit does not stage it yet
for prog in "$@"; do
  name=$(basename $prog .rex); steps=$W/$name.steps; mode=PROBE
  if [ ! -f $steps ]; then mode=NOSTEPS
  elif ! grep -v "^#" $steps | grep -qE "^(eval|expect|mouse|fill|select|type|viewport|drag|upload)"; then mode=PLAY; fi
  arg=PROBE; [ $mode = PLAY ] && arg=$steps
  ( cd $W && timeout ${OODJ_TIMEOUT:-75} ${OODJ_REXX:-rexx} $HERE/oodjrun.rex $arg $W/$name.plog $W/$name.rex > $W/$name.out 2> $W/$name.err ); rc=$?
  res=$(grep "^RESULT" $W/$name.plog 2>/dev/null | head -1 | cut -c8-160); shown=$(grep "^SHOWN" $W/$name.plog 2>/dev/null | cut -c7-120)
  same=-; if [ -f $W/$name.expect ]; then if tr -d '\007' < $W/$name.out | cmp -s - $W/$name.expect; then same=same; else same=differs; fi; fi
  err=$(grep -m1 -E "Error [0-9]+|rror [0-9]+ running|Exception|native function" $W/$name.out $W/$name.err 2>/dev/null | cut -c1-150 | tr '\t' ' ')
  [ $rc = 124 ] && res="TIMEOUT ${res}"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$mode" "$rc" "$same" "$res" "$shown" "$err" | tee -a "$OUT"
done
echo "work folder $W"
