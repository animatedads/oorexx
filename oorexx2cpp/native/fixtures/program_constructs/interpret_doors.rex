/* The doors of an INTERPRET string: it ends, RETURN, EXIT, RAISE with and without RETURN, in the main code and in an
   internal routine, called and as a function; RESULT and SIGL as the string left them. Compiled code took an EXIT for a
   RETURN, ignored a plain RAISE, and left RESULT set after any INTERPRET. Claude (Fable 5.2), 2026-12-07. */
parse arg case
select case case
  when 'A' then do; interpret 'nop'; say 'A' symbol('RESULT') symbol('SIGL'); end      /* RESULT stays unset */
  when 'B' then do; call lvl 'x = 1'; say 'B back' result; end                          /* the string ends */
  when 'C' then do; call lvl 'return 5'; say 'C back' result; end                       /* RETURN: the routine returns */
  when 'D' then do; call lvl 'return'; say 'D back' symbol('RESULT'); end
  when 'E' then do; call lvl 'say "E exits"; exit 0'; say 'E not here'; end             /* EXIT: the program ends (0: the test script stops at any other exit code) */
  when 'F' then do; x = fn('call h; return 9'); say 'F' x result sigl; end              /* RESULT, SIGL of the string */
  when 'G' then say 'G' .t~new~m('exit 3')                                              /* EXIT in a method's routine */
  when 'H' then say 'H' .t~new~m('return 4')
  when 'I' then do; r = .t~new~caught('raise user oops'); say 'I' r; end                /* plain RAISE ends the method */
  when 'J' then do; r = .t~new~caught('raise user oops return 6'); say 'J' r; end       /* ... RETURN: only the level */
  when 'K' then do; r = .t~new~caught('raise user oops exit 8'); say 'K' r; end
  when 'L' then say 'L' .t~new~trapped('raise user oops return 6')                      /* the level's own trap takes it */
  when 'M' then say 'M' .t~new~m('if arg(1) == "if arg(1)" then return 1; return arg()')/* its arguments */
  when 'N' then say 'N' .t~new~clause('exit')                                           /* a clause runs in the caller */
  when 'O' then say 'O' .t~new~clause('raise user oops exit')
  when 'P' then do; do; say 'P' .t~new~clause('raise user oops'); catch syntax; say 'P' condition('O')~code; end; end
  when 'Q' then say 'Q' .t~new~clause('return 2')
  when 'R' then do; do; interpret 'end; say "pasted"; do'; catch syntax; say 'R' condition('O')~code; end; end   /* not source */
  otherwise say 'case?' case
end
say 'end' case
exit
lvl: interpret arg(1); return 'level went on'
fn: interpret arg(1); return 'fn went on'
h: return 'H'

::class t
::method m
  use arg code
  r = inner(code, 'two')
  return 'method went on:' r
  inner: interpret arg(1); return 'inner went on'
::method caught
  use arg code
  signal on any name atCaller
  r = .t~new~raises(code)
  return 'raises returned' r
  atCaller: return 'caller trapped' condition('C') condition('O')~result~string
::method raises
  use arg code
  r = inner(code)
  return 'raises went on:' r
  inner: interpret arg(1); return 'inner went on'
::method trapped
  use arg code
  r = inner(code)
  return 'trapped went on:' r
  inner:
    signal on user oops name took
    interpret arg(1)
    return 'inner went on'
  took: return 'trap in the level took' condition('C')
::method clause
  use arg code
  signal on syntax name bad
  do
    nop
  finally
    r = inner(code)
    say 'clause went on:' r
  end
  return 'after the block'
  bad: return 'SYNTAX' condition('O')~code condition('O')~message
  inner: interpret arg(1); return 'inner went on'
