#!/bin/bash
# gate.sh start NAME COMMIT : the whole gate of one pushed commit, in the background (about 4 to 5 hours).
# gate.sh wait NAME         : wait up to 9 minutes, then print the status. Call it again until it says GATE ENDED.
# gate.sh status NAME       : the status now.
# gate.sh resume NAME       : after a stop (a restarted machine): what has passed is kept.
# gate.sh stop NAME         : stop it.
# NAME: a new word for each gate, letters and digits only (s1, s2, ...). Everything is in /home/claude/cc/gates/NAME.
# Architecture: Tom Dyer (the gate). Code: Claude (Opus 5.6), 2026-12-31
H=/home/claude/cc; . $H/kit/kit.env
what=${1:?usage: gate.sh start|wait|status|resume|stop NAME [COMMIT]}; N=${2:?NAME is missing}
[[ $N =~ ^[A-Za-z0-9]+$ ]] || { echo "NAME: letters and digits only"; exit 2; }
G=$H/gates/$N; S=$G/snap/oorexx2cpp
running() { [ -f $G/pid ] && kill -0 -- -"$(cat $G/pid)" 2>/dev/null; }
launch() { (cd $G; setsid nohup bash $H/kit/gate.sh run $N > $G/run.out 2>&1 < /dev/null & echo $! > $G/pid); sleep 1; }
status() {
  echo "gate $N of $(cat $G/commit) against r$(cat $G/ref)"
  echo "1 regression : $(grep -c '^PASS' $G/reg/results 2>/dev/null) passed of $(ls $S/native/test_*.sh $S/tests/test_*.sh | wc -l), $(grep -c '^FAIL' $G/reg/results 2>/dev/null) failed"
  grep '^FAIL' $G/reg/results 2>/dev/null | sed 's/^/     /'
  echo "2 ooTest     : $( [ -f $G/oo.done ] && tr '\n' ' ' < $G/oo.sum || echo 'not finished')"
  echo "3 self-build : $( [ -f $G/self.done ] && echo PASS || { [ -f $G/self.fail ] && echo FAIL || echo 'not finished'; })"
  echo "4 pbench2    : $( [ -f $G/pb.done ] && tr '\n' ' ' < $G/pb.sum || { [ -f $G/pb.fail ] && echo FAIL || echo 'not finished'; })"
  if running; then echo "RUNNING"; elif [ -f $G/verdict ]; then echo "GATE ENDED: $(cat $G/verdict)"; else echo "STOPPED BEFORE THE END (use: gate.sh resume $N)"; fi
}
case $what in
start)
  C=$(git -C /home/claude/oorexx rev-parse --short "${3:?COMMIT is missing}^{commit}") || exit 2
  [ -e $G ] && { echo "the name $N is used already: take a new one"; exit 2; }
  git -C /home/claude/oorexx fetch -q origin wip-2026-10-29:refs/remotes/origin/wip-2026-10-29
  git -C /home/claude/oorexx merge-base --is-ancestor $C origin/wip-2026-10-29 || { echo "$C is not pushed: push it first"; exit 2; }
  pgrep -f "kit/gate.sh run " > /dev/null && { echo "another gate is running: one at a time"; exit 2; }
  mkdir -p $G/snap; echo $C > $G/commit; echo $REF > $G/ref
  git -C /home/claude/oorexx archive $C oorexx2cpp | tar x -C $G/snap
  launch; status;;
resume) running && { echo "it is running"; exit 0; }; [ -d $S ] || { echo "no gate $N"; exit 2; }; rm -f $G/verdict $G/self.fail $G/pb.fail; launch; status;;
stop) running && kill -- -"$(cat $G/pid)"; sleep 1; for p in $(pgrep -f "$G/"); do kill $p 2>/dev/null; done; for i in $(seq 20); do running || break; sleep 1; done; rm -f $G/pid; status;;
status) status;;
wait) for i in $(seq 36); do running || break; sleep 15; done; status;;
run)
  REF=$(cat $G/ref); D=$H/jm/env$REF.sh; R=$H/jm/env${REF}r.sh
  ( [ -f $G/oo.done ] || ( . $D; export OOTEST_ROOT=$H/ootest/ooTest-4.2.0-snapshot06; cd $S; : > $G/oo.sum
      for g in CATCH FINALLY THROW; do bash ootest/rfe31/run_group.sh $H/rfe31/groups/$g.testGroup $G/oo_$g > $G/oo_$g.out 2>&1
        awk -v g=$g '/== compiled/{c=1} c&&/Tests ran:/{r=$NF} c&&/^Failures:/{f=$NF} c&&/^Errors:/{e=$NF} END{print g, "ran", r, "failures", f, "errors", e ";"}' $G/oo_$g.out >> $G/oo.sum; done
      touch $G/oo.done ) ) &
  ( . $D; cd $S; bash tools/run_all_recording.sh $S $G/reg 2 ) > $G/reg.out 2>&1
  wait
  if [ ! -f $G/self.done ]; then ( . $R; cd $S && bash native/build_self.sh $G/self ) > $G/self.out 2>&1 && grep -q "^PASS fixed point" $G/self.out && touch $G/self.done || touch $G/self.fail; fi
  if [ -f $G/self.done ] && [ ! -f $G/pb.done ]; then
    B=$H/rexx-parser/bin; C=$H/pbgate_$N
    [ -f $C/librxpbench2.so ] || ( . $R; cd $S && RX2CPP_COMPILER_LIB=$G/self bash native/compile_program.sh $B/pbench2.rex $C ) > $G/pb.build 2>&1
    ( . $D; cd $B; rexx pbench2.rex 1 $G/pb.di; LD_LIBRARY_PATH=$C:$LD_LIBRARY_PATH rexx $C/pbench2.rex 1 $G/pb.dc ) > /dev/null 2>&1
    if [ -s $G/pb.di ] && cmp $G/pb.di $G/pb.dc > $G/pb.cmp 2>&1; then
      ABENV=env$REF.sh bash $H/ab.sh 2 interp pbgate_$N > $G/pb.debug; ABENV=env${REF}r.sh bash $H/ab.sh 3 interp pbmy pbgate_$N > $G/pb.release
      { echo "dumps identical $(wc -l < $G/pb.di) lines;"
        for k in debug release; do awk -v k=$k '{s[$1]+=$3; n[$1]++} END{for(d in s) if(d!="interp") printf "%s %s: %.1f s interpreted / %.1f s compiled = %.2fx;\n", k, d, s["interp"], s[d], s["interp"]/s[d]}' <(awk '{print $1, "x", $(NF-1)}' $G/pb.$k); done; } > $G/pb.sum
      touch $G/pb.done
    else touch $G/pb.fail; fi
  fi
  f=$(grep -c '^FAIL' $G/reg/results); p=$(grep -c '^PASS' $G/reg/results); t=$(ls $S/native/test_*.sh $S/tests/test_*.sh | wc -l)
  oo=$(tr -d '\n' < $G/oo.sum)
  if [ $p = $t ] && [ $f = 0 ] && [ -f $G/self.done ] && [ -f $G/pb.done ] && [ "$oo" = "CATCH ran 172 failures 0 errors 1;FINALLY ran 222 failures 0 errors 0;THROW ran 37 failures 1 errors 0;" ]; then echo PASS; else echo "NOT PASSED"; fi > $G/verdict;;
*) echo "unknown: $what"; exit 2;;
esac
