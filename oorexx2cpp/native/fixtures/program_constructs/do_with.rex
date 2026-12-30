/* DO WITH INDEX i ITEM x OVER: every collection, one name or both, FOR, WHILE, UNTIL, COUNTER, LABEL, subclasses, errors.   Claude (Opus 5.6), 2026-12-25. */
a = .array~of('a','b',,'d')
do with index i item x over a; say i x; end
do with item x index i over a; say x i; end
loop with item x over a for 2; say x; end
do with index i over a while i < 3; say i; end
do with index i over a until i = 2; say i; end
do label outer counter c with index i over a; do with item y over a; if y = 'b' then iterate outer; say c i y; if c = 3 then leave outer; end; end
d = .directory~new; d['K'] = .object~new; do with index i item x over d; say i x; end
s.a = 1; s.b = 2; n = 0; do with index i item t.i over s.; n += t.i; end; say n
do with index i item x over a~supplier; if i == 1 then a~append('late'); say i x; end
do with index i item x over .array~new; say 'never'; end
say 'nested' f(a)
rel = .relation~new; rel[1] = 2; rel[1] = 3; k = 0; do with index i item x over rel; k += x; end; say k
su = .mine~new(.array~of('p','q'), .array~of(1, 2)); do with index i item x over su; say i x; end; say su~log
do with index i item x over .holder~new; say i x; end
do n = 1 to 5
  do
    select case n
      when 1 then do with item x over .object~new; say x; end
      when 2 then do with item x over .notsupplier~new; say x; end
      when 3 then do with item x over .noend~new(.array~of(1), .array~of(1)); say x; end
      when 4 then do with item x over .bad~new(.array~of(1), .array~of(1)); say x; end
      when 5 then do with item x over a for -1; say x; end
    end
  catch c = any
    say n c~condition c~code c~message 'line' c~position
  end
end
exit
f: procedure
  use arg q
  r = ''
  do with index i item x over q
    if i = 1 then iterate
    r ||= i || x
    if i = 4 then return r
  end
  return 'end' r
::class mine subclass supplier
::attribute log
::method init; expose log; log = ''; forward class (super)
::method next; expose log; log ||= 'n'; forward class (super)
::method available; expose log; log ||= 'a'; forward class (super)
::method item; expose log; log ||= 'i'; return self~item:super || '!'
::class holder
::method supplier; return .supplier~new(.array~of('one','two'), .array~of('I','II'))
::class notsupplier
::method supplier; return 'x'
::class noend subclass supplier
::method available; x = 1
::class bad subclass supplier
::method available; return 'maybe'
