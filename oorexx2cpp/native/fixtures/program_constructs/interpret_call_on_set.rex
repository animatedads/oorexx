/* CALL ON set by an INTERPRET string: the trap belongs to the activation the string runs in
   (RexxActivation::trapOn: INTERPRET runs in the activation itself), so a condition raised after the string, in the
   compiled code, calls the handler at the clause boundary. Compiled code dropped it (its handler slots were made at
   translation). No routine here has a CALL ON of its own. One case per argument. Claude (Opus 5.5), 2026-12-11. */
parse arg case
select case case
  when 'A' then call a      /* CALL ON ERROR NAME label, then a failing command */
  when 'B' then call b      /* CALL ON ERROR without NAME: the label ERROR */
  when 'C' then call c      /* CALL ON USER, then a USER condition raised in compiled code */
  when 'D' then call d      /* CALL ON in the string, CALL OFF in compiled code */
  when 'E' then call e      /* CALL ON replaces a SIGNAL ON of the routine */
  when 'F' then call f      /* the handler is a ::ROUTINE of the package (no label of that name) */
  when 'G' then call g      /* set in an internal routine: its own trap, not its caller's */
  when 'H' then say 'H' .t~new~m   /* in a method */
  when 'I' then call i      /* the handler runs again for each clause's condition; CONDITION('S') in it */
  when 'J' then call j      /* set, then a condition inside the same string and one after it */
  when 'K' then call k      /* CALL ON FAILURE, after THEN */
  when 'L' then call l      /* the handler EXITs */
  when 'M' then call noLabels   /* a ::ROUTINE without labels: the handler is a routine */
  otherwise say 'case?' case
end
say 'end' case
exit

a:
  flag = 'unset'
  interpret 'call on error name onError'
  'false'
  say 'A after the command' flag
  return
b:
  flag = 'unset'
  interpret 'call on error'
  'false'
  say 'B after the command' flag
  return
c:
  flag = 'unset'
  interpret 'call on user boom name onUser'
  call cRaiser   /* (RAISE ... RETURN: raised here, in the routine that called it) */
  say 'C after the raise' flag
  return
cRaiser:
  raise user boom description 'bang' return
d:
  flag = 'unset'
  interpret 'call on error name onError'
  call off error
  'false'
  say 'D after the command' flag 'rc' rc
  return
e:
  flag = 'unset'
  signal on error name eSignalled
  interpret 'call on error name onError'
  'false'
  say 'E after the command' flag
  return
eSignalled:
  say 'E signalled, not expected'
  return
f:
  interpret 'call on error name packageHandler'
  'false'
  say 'F after the command'
  return
g:
  flag = 'unset'
  call gInner
  say 'G after the routine' flag
  flag = 'reset'
  'false'
  say 'G after the command, caller' flag
  return
gInner:
  interpret 'call on error name onError'
  'false'
  say 'G inner after the command' flag
  return
i:
  flag = 'unset'
  count = 0
  interpret 'call on error name counted'
  'false'
  'false'
  say 'I after two commands' count
  return
j:
  flag = 'unset'
  interpret 'call on error name onError; "false"; say "J in the string" flag; flag = "reset"'
  say 'J after the string' flag
  'false'
  say 'J after the command' flag
  return
k:
  flag = 'unset'
  interpret 'if 1 then call on failure name onFailure'
  'no_such_command_rx2cpp'
  say 'K after the command' flag
  return
l:
  interpret 'call on error name onExit'
  'false'
  say 'L not reached'
  return

onError:
  flag = 'handled' condition('C') condition('I') 'rc' rc 'sigl' (sigl > 0)
  return
error:
  flag = 'default label' condition('C')
  return
onUser:
  flag = 'user' condition('C') condition('D')
  return
counted:
  count = count + 1
  say 'counted' count condition('S')
  return
onFailure:
  flag = 'failure' condition('C') condition('I')
  return
onExit:
  say 'L the handler exits'
  exit 0

::routine packageHandler
  say 'F package routine' arg(1)~condition 'rc' rc
  return

::routine noLabels
  interpret 'call on error name packageHandler'
  'false'
  say 'M after the command'
  return

::class t
::method m
  flag = 'unset'
  interpret 'call on error name onError'
  'false'
  return 'method' flag
  onError:
    flag = 'handled' condition('C') condition('I')
    return
