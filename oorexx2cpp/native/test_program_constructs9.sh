#!/usr/bin/env bash
# Whole programs, one file each (ninth part of test_program_constructs.sh): RAISE in every place it can go
# to, and wrong arguments of built-in functions and methods. Output (and exit code) identical to the interpreter. Claude (Opus 5.6), 2026-12-29.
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
for n in syntax user; do cases=(); for k in $(seq 17) $(seq 101 116); do cases+=("$k $n"); done; checkCases "raise_propagate_$n" "$OUT/src/raise_propagate.rex" "${cases[@]}"; done
cases=(); for n in error nomethod novalue; do for k in 1 4 6 8 10 16 101 106 110; do cases+=("$k $n"); done; done
checkCases raise_propagate "$OUT/src/raise_propagate.rex" "${cases[@]}"
checkCases raise_in_handler "$OUT/src/raise_in_handler.rex" $(seq 10)
checkCases raise_additional "$OUT/src/raise_additional.rex" $(seq 10)
cases=(); for k in 1 2 3 4 5 6; do for n in r b p; do cases+=("$k $n"); done; done
checkCases raise_to_string "$OUT/src/raise_to_string.rex" "${cases[@]}"   # (rx2cpp::raiseThrough)
checkCases raise_through_string "$OUT/src/raise_through_string.rex" $(seq 10)
checkCases unknown_to_self "$OUT/src/unknown_to_self.rex" 1 2
checkCases routine_from_string "$OUT/src/routine_from_string.rex" $(seq 16)   # (rx2cpp_routine_entry: RX2CPP_FRAME)
checkCases context_value "$OUT/src/context_value.rex" $(seq 10) 13 14 15 16   # (rx::liveContext)
checkCases context_frames "$OUT/src/context_frames.rex" $(seq 14)   # (rx::compiledStackFrame)
checkCases compile_frame "$OUT/src/compile_frame.rex" $(seq 8)
check interpret_drop "$OUT/src/interpret_drop.rex"
check method_arguments "$OUT/src/method_arguments.rex"   # (plainArgSpec)
echo "PASS program constructs (9): $(ls "$OUT"/*.expected | wc -l) programs, $(cat "$OUT"/*.expected | wc -l) lines identical to the interpreter"
