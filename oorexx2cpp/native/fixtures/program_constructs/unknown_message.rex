/* An unknown message sent by SENDWITH, SEND, a message object, FORWARD, START: the condition and its traceback, one a run; from 101
   on with NOMETHOD trapped. Claude (Opus 5.6), 2026-12-28 */
parse arg k .
nomethod = k > 100; k = k // 100
o = .t~new
signal on syntax
if nomethod then signal on nomethod name syntax
select case k
  when 1 then x = 'a'~sendWith('NOSUCH', .array~of(1))
  when 2 then x = o~sendWith('NOSUCH', .array~of(1))
  when 3 then x = 'a'~send('NOSUCH', 1)
  when 4 then x = o~send('NOSUCH', 1)
  when 5 then x = 'a'~nosuch
  when 6 then x = o~nosuch
  when 7 then x = .array~new~sendWith('NOSUCH', .array~new)
  when 8 then x = 'a'~start('NOSUCH', 1)~result
  when 9 then x = o~viaForward
  when 10 then x = .message~new('a', 'NOSUCH')~send
  when 11 then x = .message~new(o, 'NOSUCH')~send
  when 12 then x = o~sendWith('M', .array~of(1))
  when 13 then x = o~send('M', 1)
  when 14 then x = 'a'~sendWith('CENTER', .array~of('x'))
  when 15 then x = .t~sendWith('NOSUCH', .array~new)
  when 16 then x = .nil~sendWith('NOSUCH', .array~new)
  when 17 then x = o~sendWith(.array~of('NOSUCH', .object), .array~new)
  when 18 then x = o~viaForwardTo
  when 19 then x = .directory~new~~put('a', 'b')~sendWith('NOSUCH2', .array~of(1, 2))
  when 20 then x = .list~new~send('NOSUCH2', 1)
  when 21 then x = o~sendWith('PRIV', .array~new)
  when 22 then x = 5~send('+', 'x')
  otherwise nop
end
say 'x' x
exit
syntax: c = condition('O'); say c~code c~message c~position c~program~right(6) c~propagated; do l over c~traceback; say l; end
exit
::class t
::method m
  x = 1 / 0
::method viaForward
  forward message 'nosuch'
::method viaForwardTo
  forward to ('b') message ('nosuch')
::method priv private
  return 1
