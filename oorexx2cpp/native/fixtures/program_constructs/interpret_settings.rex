/* ADDRESS and TRACE set by an INTERPRET string: the string starts with its level's and hands them back at its normal
   end, at a CATCH clause or SIGNAL ON trap of the level, and when a RAISE ends it (trunk r13909, bug #2215). Compiled
   code neither gave the string its settings nor took them back. Claude (Opus 5.5), 2026-12-10. */
parse arg case
address sh
select case case
  when 'A' then do; do; interpret 'address command; raise syntax 40.1 additional("Y")'; catch syntax; say 'A' address(); end; end
  when 'B' then do; do; interpret 'address command; x = 1 + "a"'; catch syntax; say 'B' address(); end; end
  when 'C' then do; do; interpret 'trace f; x = 1 + "a"'; catch syntax; say 'C' trace(); end; end
  when 'D' then do; signal on syntax name sD; interpret 'address command; x = 1 + "a"'; end
  when 'E' then do; interpret 'address command'; say 'E' address(); interpret 'trace f'; say 'E' trace(); end
  when 'F' then do; address system; interpret 'say "F sees" address()'; end
  when 'G' then do; call sub; say 'G after the call' address() trace(); end
  when 'H' then do; address command; address system; interpret 'address'; say 'H' address(); end
  otherwise say 'case?' case
end
exit 0
sD: say 'D' address(); exit 0
sub: interpret 'address system; trace n'; say 'G in sub' address() trace(); return
