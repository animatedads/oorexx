/* Tracebacks with native methods above the compiled code, CATCH ANY (the message goes through a helper), interpreted
   callers, and an INTERPRET string that calls a label (14, 15).   Claude (Opus 5.6), 2026-12-24. */
parse arg k
do
  select case k
    when 1 then x = 'abc'~substr('x')
    when 2 then x = .array~new(2)~at('x')
    when 3 then .array~of(1)~sort(3)
    when 4 then .r~new~send('zz')
    when 5 then .message~new(.r~new, 'zz')~send
    when 6 then .r~new~go
    when 7 then .routine~new('q', 'use arg o; o~zz')~call(.r~new)
    when 8 then .routine~new('q', 'use arg o; x = "abc"~substr("x")')~call(.r~new)
    when 9 then x = .directory~new~~put(1, 'a')~zork(1,2)
    when 10 then x = 'abc'~x2d
    when 11 then call lab
    when 12 then x = '1' + .nil
    when 13 then x = .array~of(3, 1)~sortWith(.nil)
    when 14 then interpret 'call lab'
    when 15 then interpret 'x = 1; call lab2 x'
    when 16 then .r~new~fw
    when 17 then .r~new~fc
  end
catch c = any
  say k c~condition c~position c~description
  do l over c~traceback; say l; end
end
exit
lab: procedure
  numeric digits 5
  x = '12x'~'*'(2)
  return
lab2: x = arg(1) + 'a'; return
::class r
::method fw
  forward to ('abc') message 'NOTTHERE'
::method fc
  forward to (self) message 'zz' continue
::method zz
  x = 'abc'~right('x')
::method go
  self~zz
