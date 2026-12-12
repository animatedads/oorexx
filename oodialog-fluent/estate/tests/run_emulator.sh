#!/bin/sh
# Real Alchemy Grid emulator acceptance. No substitute simulator is accepted.
# Architecture: Tom Dyer. Code: ChatGPT GPT-6.
set -eu
PKG=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
REPO=${ALCHEMY_REPO_ROOT:-${REPO_ROOT:-}}
[ -n "$REPO" ] || { echo 'BLOCKED ALCHEMY_REPO_ROOT is required'; exit 2; }
GRID="$REPO/packages/rexxos_grid_emulator_v0.1-dev17"
[ -f "$GRID/bin/grid-emulator.rex" ] || { echo 'BLOCKED accepted Grid emulator dev17 missing'; exit 2; }
command -v rexx >/dev/null 2>&1 || { echo 'BLOCKED genuine ooRexx interpreter missing'; exit 2; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
cp "$PKG/src/FluentCatalogueAudit.cls" "$PKG/catalogue/controls.tsv" "$PKG/examples/fluent-estate.scn" "$work/"
export REPO_ROOT="$REPO"
export GRID_WORK="$work/grid"
export GRID_EVENTS="$work/events.log"
mkdir -p "$GRID_WORK"
set +e
bash "$GRID/bin/grid-emulator" "$work/fluent-estate.scn" --quiet > "$work/output.log" 2>&1
rc=$?
set -e
if [ "$rc" -ne 0 ] || ! grep -qx 'GRID SCENARIO PASS' "$work/output.log"; then
  echo 'FAIL estate Grid emulator' "exit=$rc"
  tail -90 "$work/output.log"
  exit 1
fi
for expected in 'EXPECT ok' 'AUDIT UK-RESIDENT items on non-UK MIs: 0'; do
  if ! grep -qF "$expected" "$work/output.log"; then
    echo 'FAIL missing estate evidence:' "$expected"
    tail -90 "$work/output.log"
    exit 1
  fi
done
tail -25 "$work/output.log"
printf 'FLUENT_ESTATE_EMULATOR_PASS Grid dev17, UK-resident failover\n'
