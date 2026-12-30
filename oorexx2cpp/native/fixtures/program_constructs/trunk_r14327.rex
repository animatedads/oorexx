/* Trunk r14267-r14327: ** with an exponent between -1 and 0 that rounds to -1 (bug #2314).   Claude (Opus 5.6), 2026-12-24. */
numeric digits 5
say 2 ** '-0.99999999' 2 ** '-0.999999' 2 ** '0.99999999' 2 ** '-1' 2 ** '-0.00000' 4 ** '-9.9999999E-1'
numeric digits 9
say 2 ** '-0.9999999999' 2 ** '0.9999999999' '3'~'**'('-0.9999999999')
say datatype('-0.9999999999', 'W') datatype('-0.99999999999999999999', 'I')
do
  say 2 ** '-0.99999'
catch c = syntax
  say c~code c~message
end
do i = 1 to 3
  say trunc(-1.55, 1) format(-0.99999999999, , 2) i ** '-0.99999999999'
end
