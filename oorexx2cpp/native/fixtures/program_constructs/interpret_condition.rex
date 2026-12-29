/* CONDITION and .CONTEXT~CONDITION in an INTERPRET string: the level's condition, and the string's own. Claude (Opus 5.6), 2026-12-28 */
signal on novalue
x = nosuch
novalue: say condition('C') condition('D')
interpret 'say condition("C") condition("D") condition("I") condition("S") .context~condition~condition; call show; c = condition("O"); say c~class c~condition'
interpret 'signal on syntax name s1; x = 1 / 0'
s1: say condition('C') condition('S')
interpret 'say condition("C") condition("S"); do; x = 1 / 0; catch syntax; say condition("C") condition("I"); end; say condition("C")'
say condition('C') condition('I')
interpret 'call on user u name onU; raise user u; say condition("C")'
interpret 'say condition("X")'
exit
show: say 'show' condition('C') condition('D'); return
onU: say 'onU' condition('C') condition('S'); interpret 'say "in" condition("C") condition("S")'; return
