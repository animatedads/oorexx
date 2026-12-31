#!/bin/bash
# check.sh : is every piece of the kit there and working? Prints OK or MISSING lines, then KIT OK or KIT NOT OK.
# Claude (Opus 5.6), 2026-12-31
H=/home/claude/cc; . $H/kit/kit.env; bad=0
say() { if [ "$1" = 0 ]; then echo "OK      $2"; else echo "MISSING $2"; bad=1; fi; }
[ -d /home/claude/oorexx/.git ]; say $? "repository /home/claude/oorexx"
[ "$(git -C /home/claude/oorexx branch --show-current)" = wip-2026-10-29 ]; say $? "branch wip-2026-10-29 is checked out"
for e in "$REF" "${REF}r"; do
  (. $H/jm/env$e.sh; rexx -v 2>&1 | grep -q "REXX\|Rexx"); say $? "interpreter $e starts"
done
[ -d $H/rfe31/trunk-gh ]; say $? "ooRexx trunk mirror"
[ -d $H/ootest/ooTest-4.2.0-snapshot06 ]; say $? "ooTest"
[ "$(ls $H/rfe31/groups/{CATCH,FINALLY,THROW}.testGroup 2>/dev/null | wc -l)" = 3 ]; say $? "ooTest groups CATCH FINALLY THROW"
[ -f $H/rexx-parser/bin/pbench2.rex ]; say $? "pbench2"
[ -f $H/pbmy/librxpbench2.so ]; say $? "pbench2 of main b150cf41 (pbmy)"
command -v g++ >/dev/null; say $? "g++"
g=$(df --output=avail -BG /home | tail -1 | tr -dc 0-9); [ "$g" -ge 10 ]; say $? "10 GB free on /home (now $g GB)"
[ $bad = 0 ] && echo "KIT OK" || echo "KIT NOT OK"
exit $bad
