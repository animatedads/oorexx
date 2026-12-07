/* TRACE: a command that ends in FAILURE is traced under N, F and E (an ERROR under E): the clause with its line, its
   text as written and its indentation (blocks, THEN / ELSE, SELECT, internal routines), the command, RC
   (RexxActivation::command). Compiled code showed the command helper's own clause, "5 *-* rx2cppCommand". In an
   INTERPRET string too: the INTERPRET's line and indentation. Claude (Fable 5.2), 2026-12-07. */
c = 'nosuchcommand_xyz 2>/dev/null'
c                                            /* a comment after the clause */
c ; say 'same line'
if 1 then c
if 0 then nop; else c
if 1 then do
  c
end
do i = 1 to 2
  c i
end
select
  when 1 then c
  otherwise nop
end
select
  when 0 then nop
  otherwise
    c
end
call sub
x = f()
'nosuchcommand_' || ,
   'abc 2>/dev/null'
interpret 'c'
do 1; interpret 'c; c'; end
if 1 then interpret 'c'
call isub
address sh 'nosuchcommand_sh 2>/dev/null'
address sh c with output stem o.
do
  nop
finally
  c
end
do
  raise syntax 93.900
catch syntax
  c
end
trace off
c
say 'traced nothing'
trace failure
c
trace e
'exit 3'
exit
sub:
  c
  do 1
    call sub2
  end
  return
sub2: c; return
f: procedure expose c
  c
  return 1
isub:
  interpret 'c'
  signal after
after:
  c
  return
