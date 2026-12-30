#!/bin/sh
# relay.sh [seed]: every file in src written anew in a random layout, in a
# copy, and all tests run there.  Run it from the designer's folder.
# Architecture: Tom Dyer.  Code: Claude (Opus 5.6).
seed=${1:-1000}; here=$(pwd); new=$(mktemp -d)
cp -r "$here/." "$new/"
bad=0; n=0
for f in src/*.cls; do
  n=$((n + 1))
  REXX_PATH="$here/src:$here/tests" rexx tests/relay.rex $((seed + n)) "$here/$f" "$new/$f" || bad=$((bad + 1))
done
echo "$n files laid out anew in $new, $bad not the same code"
[ $bad = 0 ] || exit 1
cd "$new" && REXX_PATH="$new/src:$new/tests" rexx tests/run_all.rex .
