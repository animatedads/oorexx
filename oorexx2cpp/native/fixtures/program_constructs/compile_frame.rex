/* The frame of an INTERPRET string's own translation error, in a rolled loop too, one a run. Claude (Opus 5.6), 2026-12-30 */
parse arg n .
s = .array~of('x = 1; lbl: say 1', 'x = 5 +', 'if 1 then; else; end', 'say "a')
signal on syntax
if n <= 4 then interpret s[n]
if n > 4 then do i = 1 to 3; interpret s[n - 4]; end
exit
syntax: c = condition('o'); say c~code c~position
do f over c~stackframes; say f~type '['f~name']' f~line '['f~traceline']' f~target~class f~arguments~class f~executable~class; end
