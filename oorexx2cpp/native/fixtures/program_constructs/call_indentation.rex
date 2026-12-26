/* The indentation of a traceback after a call out of nested blocks (44.1 of a function that returns nothing). Claude (Opus 5.6), 2026-12-26 */
signal on novalue name caught
call z
say w('x')
exit
z:
do i = 1 to 3
  if i = 2 then
    x = unknown
end
return
caught: do l over condition('O')~traceback; say l; end
signal on syntax name c2
x = w('x')
c2: do l over condition('O')~traceback; say l; end
do 1; select; when 1 then do; if 1 then
  signal on syntax name c3
x = v()
end; end; end
c3: do l over condition('O')~traceback; say l; end
exit
w: do 2; do 1; return; end; end
v: signal on syntax name v2; do 1; if 1 then
 x = abs('q'); end
v2: do l over condition('O')~traceback; say l; end; return
