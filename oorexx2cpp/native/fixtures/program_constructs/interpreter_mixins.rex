/* A class of the program that INHERITs a MIXINCLASS of the interpreter: compiled code took only a fixed list of seven
   (COMPARABLE, ORDERABLE, the collections) and refused the rest at translation ("unknown or forward mixin
   MESSAGENOTIFICATION", from FINALLY.testGroup's FinallyNotified). The interpreter's .ENVIRONMENT says which classes
   are mixins. One case per argument. Claude (Opus 5.5), 2026-12-19. */
parse arg case
select case case
  when 'A' then do          /* MessageNotification: messageComplete runs when the message completes */
    log = .array~new
    m = .message~new(.target~new, 'answer')
    m~notify(.notified~new(log))
    m~send
    say 'A' m~result log~makeString('L', ' ')
  end
  when 'B' then do          /* Comparator: sortWith calls compare */
    say 'B' .array~of(3, 1, 2)~sortWith(.descending~new)~makeString('L', ' ')
  end
  when 'C' then do          /* Orderable (one of the seven) still: the operators from compareTo */
    a = .size~new(2); b = .size~new(5)
    say 'C' (a < b) (a > b) (a = .size~new(2))
  end
  when 'D' then do          /* two interpreter mixins on one class */
    log = .array~new
    m = .message~new(.target~new, 'answer')
    n = .both~new(log)
    m~notify(n)
    m~send
    say 'D' log~makeString('L', ' ') .array~of('b', 'a')~sortWith(n)~makeString('L', ' ')
  end
  otherwise say 'case?' case
end
say 'end' case
exit

::class target
::method answer
  return 42

::class notified inherit MessageNotification
::method init
  expose log
  use arg log
::method messageComplete
  expose log
  use arg m
  log~append(m~messageName m~hasError)

::class descending inherit Comparator
::method compare
  use arg a, b
  return b~compareTo(a)

::class size inherit Orderable
::method init
  expose n
  use arg n
::method n
  expose n
  return n
::method compareTo
  expose n
  use arg other
  return (n - other~n)~sign

::class both inherit MessageNotification Comparator
::method init
  expose log
  use arg log
::method messageComplete
  expose log
  use arg m
  log~append('done' m~messageName)
::method compare
  use arg a, b
  return a~compareTo(b)
