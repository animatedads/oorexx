#!/usr/bin/env bash
# Gate step 2: one RFE #31 ooTest group (CATCH, FINALLY or THROW .testGroup) run by the interpreter and compiled by
# rx2cpp, side by side. Prints both totals, the failures of each by name, and the names that differ.
#
#   ootest/rfe31/run_group.sh GROUP.testGroup OUTDIR
#
# Environment: OO_ROOT (the reference interpreter's prefix, as for every test script), OOTEST_ROOT (the ooTest
# 4.2.0 framework folder: ooTest.frm, framework/OOREXXUNIT.CLS). The group must ::require 'ooTestShim.cls' after
# FileUtils.cls (the copies in ootest/rfe31/README.md do); the shim is copied beside it.
# Exit 0 when both runs finished, whatever their failures: reading the names is the check (see README.md).
# Architecture: Tom Dyer. Coding: Claude (Opus 5.5), 2026-12-05 (from the /tmp runners of 2026-11-15).
set -euo pipefail
GROUP=${1:?usage: run_group.sh GROUP.testGroup OUTDIR}
OUT=${2:?usage: run_group.sh GROUP.testGroup OUTDIR}
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
OO_ROOT=${OO_ROOT:?set OO_ROOT to the reference interpreter}
F=${OOTEST_ROOT:?set OOTEST_ROOT to the ooTest 4.2.0 framework folder}
REXX_BIN=${REXX_BIN:-$OO_ROOT/bin/rexx}
grep -q "ooTestShim.cls" "$GROUP" || { echo "FAIL $GROUP does not ::require 'ooTestShim.cls'"; exit 1; }
NAME=$(basename "$GROUP" .testGroup | tr 'A-Z' 'a-z')_tg
mkdir -p "$OUT"
cp "$GROUP" "$OUT/$NAME.rex"
cp "$ROOT/ootest/rfe31/ooTestShim.cls" "$OUT/"
export REXX_PATH=$F:$F/framework:$OUT LD_LIBRARY_PATH=$OO_ROOT/lib
log() { echo "[$(date -u +%T)] $*"; }

summary() {   # output-file label
  echo "== $2"
  grep -A4 "Tests ran" "$1" | head -5 || echo "   (no totals: see $1)"
  grep -E "^\[(failure|error)\]|^  *Test:" "$1" | paste - - | awk '{print $1, $NF}' | sort -u > "$1.names" || true
  sed 's/^/   /' "$1.names"
}

log "interpreted: $NAME"
(cd "$OUT" && timeout 900 "$REXX_BIN" "$NAME.rex") > "$OUT/interp_$NAME.out" 2>&1 || true
log "compiling: $NAME"
rm -rf "$OUT/c_$NAME"
RX2CPP_KEEP_INTERPRETED="ooTest.frm ooTestShim.cls FileUtils.cls" \
  "$ROOT/native/compile_program.sh" "$OUT/$NAME.rex" "$OUT/c_$NAME" > "$OUT/build_$NAME.log" 2>&1 \
  || { echo "FAIL build $NAME"; grep -m3 "failed\|error:" "$OUT/build_$NAME.log"; exit 1; }
log "compiled: $NAME"
(cd "$OUT" && LD_LIBRARY_PATH="$OUT/c_$NAME:$OO_ROOT/lib" timeout 900 "$REXX_BIN" "c_$NAME/$NAME.rex") \
  > "$OUT/comp_$NAME.out" 2>&1 || true
summary "$OUT/interp_$NAME.out" "interpreted"
summary "$OUT/comp_$NAME.out" "compiled"
echo "== failing compiled only"
comm -13 "$OUT/interp_$NAME.out.names" "$OUT/comp_$NAME.out.names" | sed 's/^/   /'
echo "== failing interpreted only"
comm -23 "$OUT/interp_$NAME.out.names" "$OUT/comp_$NAME.out.names" | sed 's/^/   /'
