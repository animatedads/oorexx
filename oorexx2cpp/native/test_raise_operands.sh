#!/usr/bin/env bash
# RAISE and THROW: the translator accepts the operands that the interpreter accepts, and rejects the others with the
# interpreter's error number (native/fixtures/raise_operands.rex). Claude (Opus 5.6), 2026-12-28.
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
OO_ROOT=${OO_ROOT:-${OO_REXX_ROOT:-/usr/local}}
export REXX_BIN=${REXX_BIN:-$OO_ROOT/bin/rexx} RX2CPP_HOST_API=1 LD_LIBRARY_PATH="$OO_ROOT/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
OUT=$(mktemp -d)
trap 'rm -rf -- "$OUT"' EXIT
"$REXX_BIN" "$ROOT/native/fixtures/raise_operands.rex" "$ROOT" "$OUT"
