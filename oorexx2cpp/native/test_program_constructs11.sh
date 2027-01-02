#!/usr/bin/env bash
# Whole programs, one file each (eleventh part of test_program_constructs.sh): EXPOSE of compound variables and lists, an
# object as a string, NOVALUE of compound variables, RAISE PROPAGATE out of a program. Output (and exit code) identical to the interpreter. Claude (Opus 5.6), 2027-01-02.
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
    (set +e; cd "$OUT"; LD_LIBRARY_PATH="$OO_ROOT/lib" "$REXX_BIN" "$prog" "$c"; echo "exit $?") > "$OUT/$name.$c.expected" 2>&1
    (set +e; cd "$OUT"; LD_LIBRARY_PATH="$OUT/$name:$OO_ROOT/lib" "$REXX_BIN" "$OUT/$name/$(basename "$prog")" "$c"; echo "exit $?") > "$OUT/$name.$c.actual" 2>&1
    sed -i "s#$OUT/$name/#$OUT/src/#" "$OUT/$name.$c.actual"   # (the program is its launcher)
    diff -u "$OUT/$name.$c.expected" "$OUT/$name.$c.actual" || { echo "FAIL $name $c differs from the interpreter"; exit 1; }
  done
}
checkCases expose_run_time "$OUT/src/expose_run_time.rex" 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16
checkCases expose_method_run_time "$OUT/src/expose_method_run_time.rex" 1 2 3 4 5 6
checkCases expose_ways "$OUT/src/expose_ways.rex" 1 2 3 4 5 6 7 8
checkCases object_strings "$OUT/src/object_strings.rex" 1 2 3 4 5 6 7 8 9 10
checkCases propagate_header "$OUT/src/propagate_header.rex" 1 2 3 4 5
checkCases compound_novalue "$OUT/src/compound_novalue.rex" 1 2 3 4 5 6 7 8 9 10 11
checkCases select_end "$OUT/src/select_end.rex" 1 2 3 4 5
# (new lines above this one)
echo "PASS program constructs (11): $(ls "$OUT"/*.expected | wc -l) programs, $(cat "$OUT"/*.expected | wc -l) lines identical to the interpreter"
