#!/bin/bash
# hunt.sh DIRECTORY : cmp.sh for every .rex file in the directory; a table on the screen and in DIRECTORY/hunt.log.
# A program passes its cases in a first line  /* cases: a b c */ . Claude (Opus 5.6), 2026-12-31
D=$(readlink -f "${1:?usage: hunt.sh DIRECTORY}"); : > "$D/hunt.log"
for f in "$D"/*.rex; do
  c=$(sed -n '1s,^/\* cases: \(.*\) \*/.*,\1,p' "$f")
  r=$(bash /home/claude/cc/kit/cmp.sh "$f" $c 2>&1 | tail -1); echo "$(basename "$f"): $r" | tee -a "$D/hunt.log"
done
echo "$(grep -c ': SAME' "$D/hunt.log") same, $(grep -c ': DIFFERENT' "$D/hunt.log") different, $(grep -c ': NOT COMPILED' "$D/hunt.log") not compiled"
