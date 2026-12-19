#!/bin/sh
# slamreal.sh -- the flow chart's SLAM checks against a real SlamStore (v0.6).
# Makes a SLAM database of this control's own source with SLAM's ingest, then
# runs slamreal.rex on it.  Needs native ooRexx, Rexx/SQL (librexxsql.so on
# LD_LIBRARY_PATH) and REXX_PATH as ooRexx_slam's integration.json gives it.
# usage: sh slamreal.sh SLAM_PACKAGE_DIR
# Architecture: Tom Dyer.  Code: Claude (Opus 5.5).  CPL 1.0.
set -eu
SLAM=${1:?usage: sh slamreal.sh SLAM_PACKAGE_DIR}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
(cd "$SLAM" && rexx bin/slam.rex ingest "$W/flow.db" "$HERE/.." > "$W/ingest.log" 2>&1) || { tail -5 "$W/ingest.log"; exit 1; }
tail -1 "$W/ingest.log"
cd "$HERE" && rexx slamreal.rex "$W/flow.db"
