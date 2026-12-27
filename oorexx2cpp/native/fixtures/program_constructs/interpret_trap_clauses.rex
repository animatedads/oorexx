/* The trap clauses of an INTERPRET string that ran, and only those, are the level's afterwards. Claude (Opus 5.6), 2026-12-27 */
do i = 1 to 12; call w i; end
exit
w: parse arg n
  signal on any name x4
  x = 'none'
  select case n
    when 1 then interpret 'x = nosuch; signal on novalue name away'
    when 2 then do; interpret 'if 0 then signal on novalue name away'; x = nosuch2; end
    when 3 then do; interpret 'if 1 then signal on novalue name away; else signal on novalue name other'; x = nosuch2; end
    when 4 then do; interpret 'if 0 then signal on novalue name away; else signal on novalue name other'; x = nosuch2; end
    when 5 then do; interpret 'do k = 1 to 2; if k = 2 then signal off novalue; if k = 2 then signal off any; end'; x = nosuch2; end
    when 6 then do; interpret 'signal on novalue name away; signal on novalue name other'; x = nosuch2; end
    when 7 then do; interpret 'call on error name h; "exit 3"; call off error; "exit 4"; say rc'; end
    when 8 then do; interpret 'if n = 9 then call on error name h'; signal off any; 'exit 6'; end
    when 9 then do; interpret 'if n = 9 then call on error name h'; 'exit 6'; end
    when 10 then do; interpret 'signal on syntax name away; x = 1 / 0'; end
    when 11 then do; interpret 'select; when 0 then signal on syntax name away; otherwise signal on syntax name other; end; x = 1 +'; end
    otherwise do; interpret 'signal on novalue; x = novar'; end
  end
  say n 'end' x
  return
novalue: say n 'novalue' sigl; return
away: say n 'away' condition('C') sigl; return
other: say n 'other' condition('C') sigl; return
x4: say n 'x4' condition('C') sigl; return
h: say n 'h' condition('C') rc sigl; return
