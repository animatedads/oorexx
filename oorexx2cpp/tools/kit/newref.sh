#!/bin/bash
# newref.sh COMMIT : build ooRexx trunk COMMIT (Debug and Release, about 40 minutes) as a candidate reference, next to the old
# one. Runs in the foreground of the calling shell; start it with:  nohup setsid bash newref.sh COMMIT > newref.log 2>&1 &
# It does NOT change kit.env: that is a step of its own in the work plan. Claude (Opus 5.6), 2026-12-31
set -e
H=/home/claude/cc; T=$H/rfe31/trunk-gh; C=${1:?usage: newref.sh COMMIT}
L=$(git -C $T log -1 --format=%B $C | sed -n 's,.*trunk@\([0-9]*\) .*,\1,p'); [ -n "$L" ] || { echo "no revision number in $C"; exit 2; }
echo "revision r$L"; mkdir -p $H/jm/src$L; git -C $T archive $C | tar x -C $H/jm/src$L
for k in Debug:or$L:b$L Release:or${L}r:b${L}r; do IFS=: read BT I B <<< "$k"; mkdir -p $H/jm/$B; cd $H/jm/$B; echo "$BT $(date +%T)"
  cmake -DCMAKE_BUILD_TYPE=$BT -DORX_BLD_LVL=$L -DCMAKE_INSTALL_PREFIX=$H/jm/$I $H/jm/src$L > cmake.log 2>&1; make -j2 > make.log 2>&1; make install > install.log 2>&1; done
sed "s/14482/$L/g" $H/jm/env14482.sh > $H/jm/env$L.sh; sed "s/14482/$L/g" $H/jm/env14482r.sh > $H/jm/env${L}r.sh
for e in $L ${L}r; do (. $H/jm/env$e.sh; rexx -v | head -1); done; echo "NEWREF BUILT r$L"
