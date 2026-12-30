/* Operators sent as messages ('5'~'+'(1): was 98.900), String methods under the NUMERIC settings of a PROCEDURE routine
   (was: its caller's), POSITION of an error in a String method.   Claude (Opus 5.6), 2026-12-24. */
parse arg k
numeric digits 3
if k = 1 then say '123456'~'='(123457)
if k = 2 then call sub1
if k = 3 then say 'abc'~'=='('abc')
if k = 4 then say '123456'~'+'(1)
if k = 5 then call sub2
if k = 6 then say ('123456' = 123457)
if k = 7 then do; say '12345'~max(3) '12345'~abs; call sub3; end
if k = 8 then do; signal on syntax; say 'abc'~'+'(1); end
if k = 9 then do; signal on syntax; say 'abc'~abs; end
if k = 10 then do; signal on syntax; say '5'~format(1, 2, 3, 4, 'x'); end
if k = 11 then do; signal on syntax; say '5'~'/'(0); end
if k = 12 then do; say '5'~'<>'(5) '5'~'\='(5) '5'~'//'(3) '5'~'%'(3) '5'~'**'(3) '5'~'||'(3) '5'~''(3) '5'~' '(3) '1'~'&'(0) '1'~'|'(0) '1'~'&&'(1) '5'~'\=='(5) '5'~'-'  '0'~'\' ; end
exit
syntax: say condition('o')~code condition('o')~message condition('o')~position sigl; do l over condition('o')~traceback; say l; end; exit
sub1: procedure
 numeric digits 4
 say 's1' '12345'~max(3) '12345'~abs max(12345, 3) ('123456' + 0) '12345'~sign  ('123456' = '123457')
 return
sub2: procedure
 numeric digits 5
 say '123456'~'+'(1) '123456'~'>'(123457)
 return
sub3: procedure
 say 's3' '12345'~max(3) '12345'~abs max(12345, 3) ('123456' + 0)
 numeric digits 7
 say 's3' '123456789'~max(3) '123456789'~abs max(123456789, 3) ('123456789' + 0)
 return

