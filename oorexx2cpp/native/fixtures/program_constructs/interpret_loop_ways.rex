/* The ways a string of a rolled loop leaves its level, one a run (rules/LoopRoll.cls). Claude (Opus 5.6), 2026-12-26 */
parse arg case .
ways = .array~of('exit 7', 'raise user mine', 'call on error name away; "exit 3"', 'signal on syntax name away; x = "a" + 1', -
  'raise syntax 93.900 array("own")', 'signal on novalue; x = nosuch', 'x = nosuch; signal on novalue name away', 'x = 1 / 0', -
  'nop; signal nolabel', 'throw syntax 93.900 array("thrown")', 'x = 1; y = x~foo', 'numeric digits 3; x = 1 / 3', 'say arg(1) arg()', -
  'raise propagate', 'trace n; say "traced"', 'x = sourceline(1)~left(20); say x', 'say condition("C")"."; say .context~name', 'options "x"; say 2', -
  'say abc /* a comment */', 'say "a"; -- and another', 'x = 5; do while x > 3; x = x - 1; end; say x', 'select; when 1 then say "w"; otherwise nop; end',-
  'do i = 1 to 2; nop; end', 'say .rs .true .nil', 'x = 1,', 'lbl: say 1', 'forward message "x"', 'return', 'use arg q; say q', 'parse arg q; say q', -
  'push "pushed"; parse pull q; say q', 'x = value("i"); say x', 'say symbol("i") var("i")', 'say away("f")', 'call away "c"; say result')
signal on any name main
x = work(ways[case], 'second')
say 'came back' x
main:
c = condition('O'); if c == .nil then exit
say 'main' c~condition sigl c~code c~description
do l over c~traceback; say l; end
exit
work: procedure
  parse arg way, more
  s. = 0
  do i = 1 to 3
    if i = 2 then s1 = way
    else s1 = 'nop'
    s.i = i
    interpret s1
    y = i; say 'round' i digits()
  end
  return 'through' i y s.3 more
away: say 'away' sigl i condition('C') arg(1); return 'back'
nolabelhere: return
