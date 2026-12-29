/* .CONTEXT and SOURCELINE of an INTERPRET string, and the traps it sets: the routines it calls have them. Claude (Opus 5.6), 2026-12-28 */
parse arg k .
s = '"say" 1'
call show 'program'
o = .t~new
o~m(1, , 3)
.t~cm(5)
call r 'x', 'y'
call lab 'p', , 'q'
interpret 'say sourceline() sourceline(1); call lines'
interpret 'signal on syntax name bad1; say sourceline(2); say sourceline(99999)'
exit
bad1: say 'bad1' sigl condition('C') condition('D'); c = condition('O'); say c~message; do l over c~traceback; say l; end
interpret 'signal on novalue name bad2; call usesNovalue; say "not here"'
exit
bad2: say 'bad2' sigl condition('C') condition('D')
interpret 'call on user u name onU; call raisesU; say "on"'
interpret 'signal on nostring name bad3; call usesString'
say 'end'; exit
bad3: say 'bad3' sigl condition('C')
do a over .array~of('.Context~name', '.context~package~name', '.CONTEXT~args~items', '.context~line', '.context~digits() .context~fuzz .context~form', '.context~executable~class', '.context~stackframes[1]~name .context~stackframes[1]~type .context~stackframes[1]~line', '.context~variables~items', '.context~condition', '.context~rs', '.context~invocation \== .nil', '.context~thread \== .nil', '.context~parentContext == .nil', '.context~class', '.context~string', '.context~copy')
  call one a
end
exit
one: procedure
  signal on syntax
  parse arg a
  interpret 'say arg(1)":"' a
  return
syntax: say arg(1) 'error' condition('O')~code condition('O')~message; return
usesNovalue: say 'in usesNovalue'; x = nosuch; say 'after novalue'; return
usesString: say 'in usesString'; x = 'a' .nil; say 'after nostring'; return
raisesU: raise user u return
onU: say 'onU' sigl condition('C'); return
lines: say 'lines' sourceline(1); return
lab: procedure; call show 'internal'; interpret "say .context~name .context~args~items .context~args[1]"; return
show: interpret 'say arg(1) .context~name .context~args~items'; return
::routine r
  interpret 'say "routine" .context~name .context~args~items .context~executable~class .context~package~name; say sourceline(3)'
::class t
::method m
  interpret 'say "method" .context~name .context~args~items .context~executable~class .context~package~name; say sourceline(4)'
::method cm class
  interpret 'say "class method" .context~name .context~args~items .context~executable~scope'
