/* An INTERPRET string works on the streams, the clock and the RANDOM seed of the code round it. Claude (Opus 5.6), 2026-12-26 */
f = '/tmp/rx_state_test.txt'
call sysfiledelete f
do i = 1 to 5; call lineout f, 'line' i; end; call lineout f
say linein(f)
interpret "say linein(f)"
interpret "say linein(f)"
say linein(f)
do i = 1 to 2; interpret "say i linein(f)"; end
say lines(f)
call lineout f
call sysfiledelete f
call time 'R'; call syssleep 0.3
interpret "e = time('E')"; say (e > 0.25)
interpret "call time 'R'"; e = time('E'); say (e < 0.2)
call syssleep 0.3; do i = 1 to 1; interpret "e = time('E')"; end; say (e > 0.25)
a = random(1, 1000, 42); b = random(1, 1000); c = random(1, 1000); d = random(1, 1000)
x = random(1, 1000, 42); interpret "y = random(1, 1000)"; z = random(1, 1000)
say (x == a) (y == b) (z == c)
interpret "x = random(1, 1000, 42)"; y = random(1, 1000); do i = 1 to 2; interpret "z.i = random(1, 1000)"; end
say (x == a) (y == b) (z.1 == c) (z.2 == d)
call time 'R'; call syssleep 0.1
interpret "a = time('R'); b = time('E'); c = time('E') = time('E')"; say (a > 0.05) (b < 0.05) c
interpret "if 1 then d = date('S'); else d = time()"; say (d == date('S'))
interpret "say .directory~new~~put(5, 'TIME')~time"
signal on syntax name bad1
interpret "nop; say linein(1, 2, 3, 4, 5)"
bad1: say sigl condition('C') condition('O')~code; do l over condition('O')~traceback; say l; end
signal on syntax name bad2
interpret "x = 'RANDOM'(5, 1)"
bad2: say sigl condition('O')~code condition('O')~message; do l over condition('O')~traceback; say l; end
signal on syntax name bad3
interpret "call time 'Q'"
bad3: say sigl condition('O')~code condition('O')~message; do l over condition('O')~traceback; say l; end
signal on notready name nr
interpret "say linein('/nonexistent/file')"
say 'not here'
nr: say sigl condition('C') condition('D')
call on notready name nr2
interpret "say '<'linein('/nonexistent/file')'>'; say 'after'"
say 'end'
exit
nr2: say 'nr2' sigl condition('C') condition('D'); return
