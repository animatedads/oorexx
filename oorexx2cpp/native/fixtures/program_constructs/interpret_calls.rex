/* CALL label / label(...) / SIGNAL label in an INTERPRET string, to the labels of the method or routine the INTERPRET
   is in (RexxActivation::interpret: the string's labels are the activation's). One case per argument.
   Claude (Opus 5.5), 2026-12-05. */
parse arg case
select case case
  when 'A' then do                         /* CALL with arguments, RESULT, the routine changes a variable */
    x = 1
    interpret 'call add 5, 2; say "A" result x'
    say 'A after' x result
  end
  when 'B' then do                         /* as a function; an omitted argument; SIGL */
    interpret 'say "B" twice(4) twice() sigl'
  end
  when 'C' then do                         /* PROCEDURE EXPOSE: own variables, the exposed one shared */
    y = 10; z = 'outer'
    interpret 'call proc 3; say "C" result y z'
  end
  when 'D' then do                         /* SIGNAL to a label: the method goes on there */
    n = 0
    interpret 'n = 7; signal there; n = 99'
    say 'D not reached'
  end
  when 'E' then do                         /* EXIT in a routine the string called ends the program */
    interpret 'call leaves; say "E not reached"'
    say 'E not reached either'
  end
  when 'F' then say 'F' .c~new~m(4)        /* in a method, with its own labels */
  when 'G' then do                         /* no result: CALL drops RESULT, a function call is 44.1 */
    result = 'set'
    interpret 'call none'
    say 'G' symbol('RESULT')
    signal on syntax name g44
    interpret 'v = none()'
    say 'G not reached'
  end
  when 'H' then do                         /* NUMERIC DIGITS of the string is the routine's; given back after */
    interpret 'numeric digits 5; call digitsNow; say "H" result digits()'
    say 'H after' digits()
  end
  when 'I' then do                         /* the string interprets again, which calls */
    interpret 'interpret "call add 1, 1"; say "I" result'
  end
  when 'J' then say 'J' .c~new~caught('x = 1 + "a"')        /* an error the method's CATCH takes, raised by a string
                                                                the routine interprets: back as itself (was 98.900) */
  otherwise say 'case?' case
end
exit
there: say 'D there' n sigl
  exit
g44: say 'G' condition('O')~code condition('O')~message
  exit
add: x = arg(1) + arg(2); return 'sum' x
twice: if arg(1, 'O') then return 'none'; return arg(1) * 2 sigl
proc: procedure expose y
  y = y + arg(1); z = 'inner'; return 'proc' z
leaves: exit
none: return
digitsNow: return digits()
::class c
::method m
  use arg k
  interpret 'call sq k; r = result'
  return r sq(k + 1)
  sq: return arg(1) ** 2
::method caught
  use arg code
  do
    interpret 'call inner code'
  catch syntax
    return 'caught' condition('O')~condition condition('O')~code condition('O')~message
  end
  return 'not caught'
  inner: interpret arg(1); return
