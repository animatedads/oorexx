#!/bin/bash
# cmp.sh PROGRAM.rex [ARGUMENT]... : compile the program with the compiler in the repository, run it interpreted and
# compiled, once for each ARGUMENT (or once without one), and compare the output and the exit code.
# Last line: SAME n of n, DIFFERENT n of n, or NOT COMPILED. Exit code 0 only for SAME. "<" lines are the interpreter's (right),
# ">" lines the compiled program's. The files stay in /home/claude/cc/kit/out/NAME. Claude (Opus 5.6), 2026-12-31
H=/home/claude/cc; . $H/kit/kit.env; . $H/jm/env${REF}r.sh
P=$(readlink -f "${1:?usage: cmp.sh PROGRAM.rex [ARGUMENT]...}"); [ -f "$P" ] || { echo "no such file: $1"; exit 2; }; shift
N=$(basename "$P" .rex); O=$H/kit/out/$N; mkdir -p "$O"
if ! (cd /home/claude/oorexx/oorexx2cpp && bash native/compile_program.sh "$P" "$O/lib") > "$O/build.log" 2>&1; then
  tail -5 "$O/build.log" | cut -c1-300; echo "--- the interpreter:"; (cd "$O"; timeout 60 rexx "$P" "$1" < /dev/null 2>&1 | head -5); echo "NOT COMPILED ($O/build.log)"; exit 3
fi
[ $# = 0 ] && set -- ""
all=0; same=0
for a in "$@"; do
  all=$((all+1))
  (cd "$O"; timeout 60 rexx "$P" "$a" < /dev/null; echo "exit code $?") > "$O/interpreted.$all" 2>&1
  (cd "$O"; LD_LIBRARY_PATH="$O/lib:$LD_LIBRARY_PATH" timeout 60 rexx "$O/lib/$N.rex" "$a" < /dev/null; echo "exit code $?") > "$O/compiled.$all" 2>&1
  sed -i "s#$O/lib/$N\.rex#$P#g" "$O/compiled.$all"   # (a compiled program's launcher has the program's name)
  if diff "$O/interpreted.$all" "$O/compiled.$all" > "$O/diff.$all"; then same=$((same+1)); else echo "== argument '$a'"; head -30 "$O/diff.$all"; fi
done
[ $same = $all ] && { echo "SAME $same of $all"; exit 0; }
echo "DIFFERENT $((all-same)) of $all"; exit 1
