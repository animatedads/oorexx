#!/usr/bin/env bash
# Whole programs, one file each (seventh part of test_program_constructs.sh): INTERPRET strings - loops of them, which run
# in the interpreter as a whole, what they share with the code round them, and their tracebacks.
# Output identical to the interpreter. Claude (Opus 5.6), 2026-12-26.
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
OO_ROOT=${OO_ROOT:-${OO_REXX_ROOT:-/usr/local}}
REXX_BIN=${REXX_BIN:-$OO_ROOT/bin/rexx}
OUT=$(mktemp -d)
trap 'rm -rf -- "$OUT"' EXIT
cp -r "$ROOT/native/fixtures/program_constructs" "$OUT/src"
check() {   # name program-path
  local name=$1 prog=$2
  (cd "$OUT" && LD_LIBRARY_PATH="$OO_ROOT/lib" "$REXX_BIN" "$prog") > "$OUT/$name.expected" 2>&1
  "$ROOT/native/compile_program.sh" "$prog" "$OUT/$name" > "$OUT/$name.build" 2>&1 || { echo "FAIL build $name"; tail -20 "$OUT/$name.build"; exit 1; }
  (cd "$OUT" && LD_LIBRARY_PATH="$OUT/$name:$OO_ROOT/lib" "$REXX_BIN" "$OUT/$name/$(basename "$prog")") > "$OUT/$name.actual" 2>&1
  diff -u "$OUT/$name.expected" "$OUT/$name.actual" || { echo "FAIL $name differs from the interpreter"; exit 1; }
}
checkCases() {   # name program-path argument... : one build, a run per argument, each identical to the interpreter's
  local name=$1 prog=$2; shift 2
  "$ROOT/native/compile_program.sh" "$prog" "$OUT/$name" > "$OUT/$name.build" 2>&1 || { echo "FAIL build $name"; tail -20 "$OUT/$name.build"; exit 1; }
  for c in "$@"; do
    (cd "$OUT" && LD_LIBRARY_PATH="$OO_ROOT/lib" "$REXX_BIN" "$prog" "$c") > "$OUT/$name.$c.expected" 2>&1 || :   # (a case may end with a return code)
    (cd "$OUT" && LD_LIBRARY_PATH="$OUT/$name:$OO_ROOT/lib" "$REXX_BIN" "$OUT/$name/$(basename "$prog")" "$c") > "$OUT/$name.$c.actual" 2>&1 || :
    diff -u "$OUT/$name.$c.expected" "$OUT/$name.$c.actual" || { echo "FAIL $name $c differs from the interpreter"; exit 1; }
  done
}
check interpret_loop "$OUT/src/interpret_loop.rex"   # loops of INTERPRETs, run in the interpreter as a whole (rules/LoopRoll.cls)
checkCases interpret_loop_ways "$OUT/src/interpret_loop_ways.rex" 1 2 4 5 6 7 8 9 10 11 12 13 14 15 18 19 20 21 22 23 24 25 28 29 30 31 32 33 34 35   # the ways a string leaves one
RX2CPP_NO_ROLL=1 check interpret_loop_unrolled "$OUT/src/interpret_loop.rex"   # the same loops, not rolled
check interpret_state "$OUT/src/interpret_state.rex"   # streams, clock and seed in an INTERPRET string
check interpret_trap_traceback "$OUT/src/interpret_trap_traceback.rex"   # tracebacks of errors in a string that the level traps
check call_indentation "$OUT/src/call_indentation.rex"   # the indentation after a call out of nested blocks
check interpret_plain "$OUT/src/interpret_plain.rex"   # plain strings, by the short way (rx::interpretPlainly)
RX2CPP_NO_PLAIN=1 check interpret_plain_long "$OUT/src/interpret_plain.rex"   # the same strings, by the trampoline
check interpret_shared "$OUT/src/interpret_shared.rex"   # exposed variables, one with those of the methods a string calls
check interpret_self "$OUT/src/interpret_self.rex"   # SELF and private messages
check interpret_trap_clauses "$OUT/src/interpret_trap_clauses.rex"   # only the trap clauses that ran
check interpret_label_traceback "$OUT/src/interpret_label_traceback.rex"
echo "PASS program constructs (7): $(ls "$OUT"/*.expected | wc -l) programs, $(cat "$OUT"/*.expected | wc -l) lines identical to the interpreter"
