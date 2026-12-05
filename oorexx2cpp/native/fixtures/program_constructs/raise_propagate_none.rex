/* RAISE PROPAGATE with no active condition is 98.918 "No active condition available for PROPAGATE."
   (RaiseInstruction: Error_Execution_propagate). One case per argument; untrapped is not here (compiled code
   shows its own traceback, a known difference). Claude (Opus 5.5), 2026-12-05. */
parse arg case
select
  when case == 'A' then do                 /* SIGNAL ON SYNTAX in the caller */
    signal on syntax name s1
    call r1
    say 'A: no error'
  end
  when case == 'B' then do                 /* a CATCH around the call */
    do
      call r1
    catch syntax
      say 'B catch:' condition('O')~code condition('O')~message
    end
  end
  when case == 'C' then say .c~new~m       /* in a method, its own trap */
  when case == 'E' then do                 /* the main program itself */
    signal on syntax name s1
    raise propagate
  end
  otherwise say 'case?' case
end
exit
s1: say case 'signal:' condition('O')~code condition('O')~message condition('O')~position
  exit
r1: raise propagate
::class c
::method m
  signal on syntax name x
  raise propagate
x: return 'C method:' condition('O')~code condition('O')~message
