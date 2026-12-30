#!/bin/sh
# oodsuite.sh -- run every test of ooDialog for ooRexx/WASM and say how many pass.
# Architecture: Tom Dyer.  Code: Claude (Fable 5.2).
# Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
# This program and the accompanying materials are made available under the terms of the
# Common Public License v1.0, which accompanies this distribution (file LICENSE), the
# licence of ooDialog itself. A copy is also at https://www.oorexx.org/license.html
#
# usage, from the project directory:   sh tools/oodsuite.sh [PDF_KIT_DIR]
#   PDF_KIT_DIR: the directory made by tools/oodpdfkit.rex; without it the print test is left out.
# Each group of tests needs the files of one directory of upstream's examples (--tree).
# The browser: Chromium, or the one named in OODTEST_BROWSER (chromium, firefox, webkit):
#   OODTEST_BROWSER=firefox sh tools/oodsuite.sh [pdfkit]
# A shell script and not Rexx: the tests run in a browser through tools/oodtest.py, and the
# ooRexx/WASM interpreter cannot start another program.
# Output: one line a group as it ends, then the total.  Exit 0 only if every test passed.
E=upstream/examples
LOG=${TMPDIR:-/tmp}/oodsuite.$$.log
: > "$LOG"
group() {   # group NAME TREE TESTS...
  name=$1; tree=$2; shift 2
  echo "oodsuite: running $name"
  if [ -n "$tree" ]; then python3 tools/oodtest.py --tree "$tree" "$@" >> "$LOG" 2>&1
  else python3 tools/oodtest.py "$@" >> "$LOG" 2>&1; fi
  echo "oodsuite: $name: $(grep -a 'summary:' "$LOG" | tail -1 | sed 's/.*summary: //')"
}
group "own tests and upstream samples" $E $(ls tests/t*.rex | grep -v _oopaint) tests/up/*.rex tests/designer/*.rex
group "ooPaint demo" demos/oopaint tests/t42_oopaint.rex tests/t43_oopaint_tools.rex tests/t53_oopaint_view.rex tests/t54_oopaint_sketch.rex tests/t55_oopaint_drop.rex tests/t56_oopaint_new.rex
group "games: the game core in a dialog" ../oodialog-games ../oodialog-games/tests/ood/cc01_frame.rex ../oodialog-games/tests/ood/cc02_play.rex
group "flow chart control" ../oodialog-flowchart ../oodialog-flowchart/tests/ood/fc01_chart.rex ../oodialog-flowchart/tests/ood/fc02_flowdemo.rex ../oodialog-flowchart/tests/ood/fc03_slamwatch.rex ../oodialog-flowchart/tests/ood/fc04_edit.rex ../oodialog-flowchart/tests/ood/fc05_keys.rex ../oodialog-flowchart/tests/ood/fc06_db.rex ../oodialog-flowchart/tests/ood/fc07_dbdemo.rex ../oodialog-flowchart/tests/ood/fc08_watch.rex
group "tutorial" $E/tutorial tests/up2/*.rex
group "binary resources, demo" "" tests/res/t07_resdialog_binary.rex tests/res/t36_resimage.rex tests/demo/calckeys.rex
group "property sheets and tabs" $E/propertySheet.tabControls tests/up3/ticketWizard.rex tests/up9/oodListViews.rex tests/up11/*.rex tests/up12/*.rex
group "mouse" $E/mouse tests/up4/*.rex
group "list-view editing" $E/controls/ListView/subitem.editing tests/up5/*.rex
group "month calendar 1" $E/simple tests/up6/SimpleMonthCalendar.rex
group "month calendar 2" $E/controls tests/up6/PaidHolidays.rex
group "ResizingAdmin" $E/resizableDialogs/ResizingAdmin tests/up7/*.rex
group "tool tips" $E/controls/ToolTip tests/up8/*.rex
group "custom draw, list-view" $E/controls/ListView tests/up10/customDrawListview.rex
group "custom draw, tree-view" $E/controls/TreeView tests/up10/treeViewCustomDraw.rex
group "dialog resizing" $E/resizableDialogs/DialogAreaU tests/up14/*.rex
group "tool bar customizing" $E/controls/ToolBar tests/up17/*.rex
group "ooRexxTry (winsystm.cls, SysIni)" $E/ooRexxTry tests/up18/*.rex
group "date and time pickers" $E/controls tests/up13/*.rex
group "upstream samples fixed in r13953" $E tests/up16/*.rex
group "empty menu bars" $E/menus tests/up15/BinaryMenuBar.rex
group "image buttons" $E/examples tests/up15/imageButton.rex
if [ -n "$1" ]; then group "printing" "$1" tests/print/t19_print.rex
else echo "oodsuite: printing: left out (no PDF kit directory given)"; fi
passed=$(grep -a 'summary:' "$LOG" | awk '{p += $3} END {print p + 0}')
failed=$(grep -a 'summary:' "$LOG" | awk '{f += $5} END {print f + 0}')
grep -a '^oodtest: FAIL\|STEP FAILED' "$LOG" | cut -c1-200
echo "oodsuite: $passed passed, $failed failed, of $((passed + failed)); log $LOG"
[ "$failed" -eq 0 ] && [ "$passed" -gt 0 ]
