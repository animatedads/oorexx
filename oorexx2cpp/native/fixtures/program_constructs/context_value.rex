/* .CONTEXT as a value, in the program and in an INTERPRET string, one a run (11 and 12, EXECUTABLE~SOURCE, are a known difference). Claude (Opus 5.6), 2026-12-30 */
parse arg n .
signal on syntax
e = ''; digit = 5
numeric digits 12
select case n
  when 1 then do; x = .context; say x; say x~class; say x~name x~line x~digits; end
  when 2 then do; x = .context; a = .array~of(x); say a[1]~digits a~items; call show x; end
  when 3 then interpret e'x = .context; say x; say x~class; say x~digits x~line; call show x'
  when 4 then interpret e'call show .context'
  when 5 then interpret e'x = .context; say x~name'; 
  when 6 then do; interpret e'x = .context'; say x~name x~digits x~line; end
  when 7 then do; f = .context~stackFrames; say f~items; do i over f; say i~type i~line i~name i~string; end; end
  when 8 then do; interpret e'f = .context~stackFrames'; say f~items; do i over f; say i~type i~line i~name i~string; end; end
  when 9 then do; o = .t~new; o~m(1, , 3); end
  when 10 then do; o = .t~new; o~m2(1, , 3); end
  when 11 then do; say .context~executable~source~items; say .context~executable~class .context~executable~source[2]; end
  when 12 then do; o = .t~new; o~m3; end
  when 13 then call sr
  when 14 then interpret e'say (.context)~digits .context~variables~digit .context~args~items .context~rs'
  when 15 then do; x = .context; say x~identityHash \== '' (x == x) x~hasMethod('NAME') x~isA(.RexxContext); end
  when 16 then do; interpret e'x = .context; numeric digits 7; say x~digits'; say .context~digits x~digits; end
  otherwise nop
end
exit
sr: say .context~stackFrames~items .context~stackframes[1]~type .context~stackframes[1]~line; return
syntax: say 'syntax' condition('o')~message; exit
show: use arg c; say c~name c~line c~digits c~class c~variables~digit; return
::routine rr
  return .context~executable~source~items
::class t
::method m
  use arg a, b, c
  f = .context~stackFrames; say f~items
  do i over f; say i~type i~line i~name i~string i~target~class i~arguments~items (i~target == self); end
::method m2
  use arg a, b, c
  e = ''
  interpret e'f = .context~stackFrames; say f~items'
  do i over f; say i~type i~line i~name i~string; end
::method m3
  say .context~executable~source~items .context~executable~source[1]
  say rr()
