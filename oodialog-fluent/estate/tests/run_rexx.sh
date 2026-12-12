#!/bin/sh
# Architecture: Tom Dyer. Code: ChatGPT GPT-6.
set -eu
PKG=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
command -v rexx >/dev/null 2>&1 || { echo 'BLOCKED: genuine ooRexx rexx required'; exit 2; }
INPUT=${1:-$PKG/catalogue/controls.tsv}
EXPECTED=${2:-83}
REXX_PATH="$PKG/src${REXX_PATH:+:$REXX_PATH}" rexx "$PKG/tests/audit.rex" "$INPUT" "$EXPECTED"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
printf 'name\tgroup\tavailability\trenderer\tlegacy\tproperties\tevents\n' > "$work/invalid.tsv"
printf 'BadType\tinput\tunsupported\twinui3\t-\ttext\tclick\n' >> "$work/invalid.tsv"
if REXX_PATH="$PKG/src${REXX_PATH:+:$REXX_PATH}" rexx "$PKG/tests/audit.rex" "$work/invalid.tsv" 1 >"$work/error.log" 2>&1; then
  echo 'FAIL invalid entry accepted'; cat "$work/error.log"; exit 1
fi
printf 'FLUENT_REXX_NEGATIVE_PASS invalid entry refused\n'
