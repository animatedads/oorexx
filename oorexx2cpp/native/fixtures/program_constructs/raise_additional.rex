/* RAISE SYNTAX with odd ADDITIONAL and ARRAY operands, one a run. Claude (Opus 5.6), 2026-12-29 */
parse arg k .
signal on syntax
select case k
  when 1 then raise syntax 93.900 additional .nil
  when 2 then raise syntax 93.900 additional (.object~new)
  when 3 then raise syntax 93.900 additional (.array~new(2,2))
  when 4 then raise syntax 88.900 array (, 'x')
  when 5 then raise syntax 93.914 array ('a', , 'c')
  when 6 then raise syntax 93.914 additional (.list~of('a','b','c'))
  when 7 then raise syntax 93.914 additional (.array~of('a', , 'c'))
  when 8 then raise syntax 93.914 additional 5
  when 9 then raise syntax 93.914 additional (.set~of('q'))
  when 10 then raise syntax 93.914 additional (.array~of(.nil, .nil))
  otherwise nop
end
exit
syntax: c = condition('O'); say c~code c~message; a = c~additional; say a~items a~size; do i = 1 to a~size; say i a~hasindex(i) a[i]; end
