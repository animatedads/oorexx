#!/usr/bin/env bash
# Whole programs, one file each (sixth part of test_program_constructs.sh: each run stays well under the regression's
# 60-minute limit): objects where a string is wanted (built-in functions, compound tails, RC), DO WITH and DO OVER, and
# the interpreter changes of trunk r14328 to r14383 (needs an interpreter of r14383 or later).
# Output identical to the interpreter. Claude (Opus 5.6), 2026-12-25.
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
    (cd "$OUT" && LD_LIBRARY_PATH="$OO_ROOT/lib" "$REXX_BIN" "$prog" "$c") > "$OUT/$name.$c.expected" 2>&1
    (cd "$OUT" && LD_LIBRARY_PATH="$OUT/$name:$OO_ROOT/lib" "$REXX_BIN" "$OUT/$name/$(basename "$prog")" "$c") > "$OUT/$name.$c.actual" 2>&1
    diff -u "$OUT/$name.$c.expected" "$OUT/$name.$c.actual" || { echo "FAIL $name $c differs from the interpreter"; exit 1; }
  done
}
check nostring_bif "$OUT/src/nostring_bif.rex"   # NOSTRING of an object given to a built-in function, and of a stem's concatenation
check nostring_bif_order "$OUT/src/nostring_bif_order.rex"   # the same in CATCH clauses, in the order the built-in asks its arguments; a stem's string value
check do_with "$OUT/src/do_with.rex"   # DO WITH INDEX i ITEM x OVER: suppliers and what gives one, subclasses, FOR / WHILE / UNTIL / COUNTER / LABEL, 98.994, 91.999, 34.906 (needs r14335)
check do_over "$OUT/src/do_over.rex"   # DO x OVER a string, a number, a buffer, holes, an array that grows, REQUEST, 98.913
check object_tails "$OUT/src/object_tails.rex"   # objects as tails of compound variables
check command_rc_object "$OUT/src/command_rc_object.rex"   # RC as a command handler written in Rexx answers it; POSITION of a command's condition; #2332 (needs r14383)
check trunk_r14383 "$OUT/src/trunk_r14383.rex"   # NAME= without a value (#2323), == and AVAILABLE without a result (#2316)
check attribute_getter "$OUT/src/attribute_getter.rex"   # ::ATTRIBUTE getters, super sends, operators of a subclass
echo "PASS program constructs (6): $(ls "$OUT"/*.expected | wc -l) programs, $(cat "$OUT"/*.expected | wc -l) lines identical to the interpreter"
