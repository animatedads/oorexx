/* X = X || a || b and X ||= a, appended in place (rx::Append): the results, order and errors of the || messages.
   Claude (Opus 5.6), 2026-12-24. */
long = copies('abc', 20)
x = long; y = x; x = x || 'd' || 1 + 1 || 'e'; say x; say y                    /* another holder keeps its value */
x = long; x = x || x; say x~length; x = x || x || x; say x~length            /* X among the pieces */
x = long; x = x || change('new') || x; say x                                   /* a piece that changes X */
x = long; x = x || .t~new || '!'; say x                                         /* an object: its string */
x = .t~new; x = x || 'a' || 'b'; say x                                         /* an object on the left: its || */
drop x; x = x || 'q'; say x                                                    /* unset: its name */
x = 5; x = x || 3; say x + 1; x = x || 0; say x * 2                            /* the number read again */
x = long; keep = .array~of(x); x = x || 'z'; say keep[1] == long x~length
x = ''; do i = 1 to 30000; x = x || i || ','; end; say x~length x~right(12)
x = 'a'; x ||= 'b'; x ||= long; z = x; x ||= 'c'; say x; say z
x = long; do 3; x = x || left(x, 2)~upper || x~pos('c') || .array~of(7, 8)[2] || "'"~c2x~length; end; say x
x = long; x = x || 'a' 'b'; say x; x = x || 'a' = x; say x; x = 'v'; x = x || (1 + 2) || 'c'; say x
x = long; x = x || long~~length || 'k'~copies(3) || 'l'; say x
signal on syntax; x = long; x = x || 'a' || nofunction(1) || 'b'
say no
syntax: say condition('o')~code x == long sigl
s. = 1; a.1 = long; a.1 = a.1 || 'x'; say a.1
do
  x = long; x = x || .nil || 'b'; say x
  x = x || 1 / 0
catch c = syntax
  say c~code x~length
end
do
  x = long; x = x || .object~new
catch c = nostring
  say c~condition x == long
end
call shared
call traced
exit
change: x = arg(1); return '(' || x || ')'
shared: procedure
  o = .holder~new; do 3; o~add('some text to add '); end; say o~text; t = o~text; o~add('more'); say t; say o~text~length
  return
::routine traced
  trace r; x = 'a'; x = x || 'b' || 'c'; x ||= 'd'
::class t
::method string
  return 'T'
::method '||'
  use arg o
  return 'T||' || o
::class holder
::method init
  expose text
  text = ''
::attribute text get
::method add
  expose text
  use arg p
  text = text || p || '.'
