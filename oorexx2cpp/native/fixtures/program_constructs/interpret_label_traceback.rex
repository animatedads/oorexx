/* The traceback of a label or FORWARD in an INTERPRET string. Claude (Opus 5.6), 2026-12-27 */
parse version .
call t 'nop; lbl: say 1; say 2'; call t 'say 5; forward message "x" ; nop'; call t ' lbl:'; call t 'if 1 then forward message "y"'; call t 'x = 1; b : nop;'
do 1; call t 'forward'; end
exit
t: parse arg s
  signal on syntax name e
  do 1
  interpret s
  end
  return
e: say condition('O')~code condition('O')~position; do l over condition('O')~traceback; say l; end; return
