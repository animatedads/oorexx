/* Errors in the INTERPRET string of a method: tracebacks, POSITION, PROGRAM, one a run. Claude (Opus 5.6), 2026-12-28 */
parse arg k .
o = .t~new
select case k
  when 1 then o~m('x = 1 / 0')
  when 2 then o~m('x = self~nosuch')
  when 3 then o~m('signal on syntax name lab; x = 1 / 0')
  when 4 then .t~c('x = .nil~foo')
  when 5 then o~m('call sub')
  when 6 then o~p('x = 1 / 0')
  when 7 then o~p('call sub; say "back"')
  when 8 then do; signal on syntax; o~m('x = sourceline(0)'); end
  when 9 then do; signal on syntax; o~m('x = .Context ~ Name; y = .context~name~foo'); end
  when 10 then do; signal on syntax; o~m('signal on novalue name lab; x = nosuch'); end
  when 11 then do; signal on syntax; o~m('do i = 1 to 2; signal on any name lab; call sub; end'); end
  otherwise nop
end
say 'end'
exit
syntax: c = condition('O'); say c~message c~position c~program~right(6); do l over c~traceback; say l; end
exit
::class t
::method m
  parse arg s
  interpret s
  say 'after' 
  return
lab: say 'lab' sigl condition('C') condition('I'); c = condition('O'); say c~position c~program~right(6) c~propagated; do l over c~traceback; say l; end
  return
sub: x = 1 / 0; return
::method p
  parse arg s
  signal on syntax
  interpret s
  say 'after'
  return
syntax: c = condition('O'); say 'p' c~message c~position c~program~right(6); do l over c~traceback; say l; end
  return
sub: x = 1 / 0; return
::method c class
  parse arg s
  interpret s
