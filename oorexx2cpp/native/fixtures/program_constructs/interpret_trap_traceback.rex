/* The traceback of an error in an INTERPRET string under SIGNAL ON SYNTAX; CALL ON NOTREADY there. Claude (Opus 5.6), 2026-12-26 */
signal on syntax name bad1
interpret "nop; say abs('a')"
bad1: say sigl; do l over condition('O')~traceback; say l; end
do 1
signal on syntax name bad2
interpret "nop; say abs('b')"
end
bad2: say sigl; do l over condition('O')~traceback; say l; end
call sub
call on notready name nr2
s = .stream~new('/nonexistent/file')
interpret "say '<'s~linein'>'; say 'after'"
exit
nr2: say 'nr2' sigl; return
sub: 
signal on syntax name bad3
interpret "nop; say abs('b')"
bad3: say sigl; do l over condition('O')~traceback; say l; end
return
