/* A second condition while the code of a trap runs, in a routine that an INTERPRET string calls, one a run. Claude (Opus 5.6), 2026-12-28 */
parse arg k .
signal on any name main
select case k
  when 1 then call direct
  when 2 then call string 'call on error name away; "exit 3"'
  when 3 then call plainCall
  when 4 then call string 'call away2'
  when 5 then call string 'x = away2()'
  when 6 then call novalue
  when 7 then call string 'call novalue2'
  when 8 then call string 'call on user u name away; raise user u; say "s"'
  when 9 then call string 'x = "a" .nil'
  when 10 then call string 'call syntax2'
  when 11 then call syntax2
  otherwise nop
end
say 'came back' result
exit
main:
c = condition('O')
say 'main' c~condition sigl
say 'again' c~code c~description
say 'novalue' nosuch
say 'end of main'
exit
direct: procedure
  call on error name away
  "exit 3"
  say 'after'
  return 1
string: procedure
  parse arg s
  interpret s
  say 'after'
  return 2
plainCall: procedure
  call away2
  say 'after'
  return 3
novalue: procedure
  x = nosuch
  return 6
novalue2: x = nosuch2; return 7
syntax2: x = 1 / 0; return 8
away: say 'away' sigl condition('C') arg(1); return 'back'
away2: say 'away2' sigl .nil; return 'back'
