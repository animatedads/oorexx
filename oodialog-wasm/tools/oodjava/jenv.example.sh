# native ooRexx 5.3 + BSF4ooRexx + the Java renderer + the player, on Xvfb :97
export O=/home/claude/native/oorexx B=/home/claude/ref_bsf J=/home/claude/oorexx/oodialog-java P=/home/claude/scratch_wk/jcls
. /home/claude/oorexx/oodialog-wasm/tools/oodjava/bsfenv.sh
export DISPLAY=:97; pgrep -x Xvfb >/dev/null || { (Xvfb :97 -screen 0 1280x900x24 >/dev/null 2>&1 &); sleep 2; }
