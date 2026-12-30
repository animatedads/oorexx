#!/bin/sh
# Stage the existing WASM Rexx classes byte-for-byte with the JVM bridge.
set -eu
cd "$(dirname "$0")"
stage=${1:-build/kit}
mkdir -p "$stage"
stage=$(cd "$stage" && pwd)
for f in ooDialog.cls oodWeb.cls ooShapes.cls oodKdeIcons.txt oodPrint.cls winsystm.cls; do   # winsystm.cls: dev23
    cp "../oodialog-wasm/dist/$f" "$stage/$f"
    cmp "../oodialog-wasm/dist/$f" "$stage/$f"
done
cp rexx/js.cls "$stage/js.cls"
printf '%s\n' "Staged ooDialog/WASM Rexx layer and Java js.cls in $stage"
# The designer's own Rexx editor stays in Rexx, including model, guards,
# language and assist logic. Copy the exact source, not a Java rewrite.
for source in ../oodialog-designer/src/OodEdit*.cls ../oodialog-designer/src/OodRichEdit*.cls; do
    f=$(basename "$source")
    cp "$source" "$stage/$f"
    cmp "$source" "$stage/$f"
done
cp ../oodialog-designer/tests/ood/re01_editor.rex "$stage/re01_editor.rex"
printf '%s\n' "Staged OodRichEdit and its Rexx dependencies (rxregexp.cls supplied by runtime)."
