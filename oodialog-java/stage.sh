#!/bin/sh
# Stage the existing WASM Rexx classes byte-for-byte with the JVM bridge.
set -eu
cd "$(dirname "$0")"
stage=${1:-build/kit}
mkdir -p "$stage"
stage=$(cd "$stage" && pwd)
for f in ooDialog.cls oodWeb.cls ooShapes.cls oodKdeIcons.txt; do
    cp "../oodialog-wasm/dist/$f" "$stage/$f"
    cmp "../oodialog-wasm/dist/$f" "$stage/$f"
done
cp rexx/js.cls "$stage/js.cls"
printf '%s\n' "Staged ooDialog/WASM Rexx layer and Java js.cls in $stage"
