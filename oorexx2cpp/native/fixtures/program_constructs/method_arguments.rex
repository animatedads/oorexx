/* Wrong and odd arguments to string methods and functions: the answer or the error. Claude (Opus 5.6), 2026-12-29 */
s = 'one two  three'
names = 'substr left right center centre subword word wordindex wordlength space copies delstr delword compare reverse words length abbrev strip pos translate verify insert overlay changestr countstr c2x x2c d2c datatype'
args = .array~of(.array~new, .array~of(0), .array~of(1), .array~of(-1), .array~of('x'), .array~of(''), .array~of('2.0'), .array~of(' 2 '), .array~of('1e1'), .array~of(2.5), .array~of('007'), .array~of(12345678901), -
  .array~of(2, 0), .array~of(2, 3), .array~of(2, -1), .array~of(2, 3, '.'), .array~of(2, 20, '..'), .array~of(2, 20, ''), .array~of(2, '.'), .array~of(20, '*'), .array~of(2, , '*'), .array~of(, 3), .array~of(1, 2, 3, 4, 5), .array~of(.nil), .array~of(1, .nil), .array~of(.object), .array~of('one'), .array~of('one', 2), .array~of('t', 'T'), .array~of('0000000000000002'))
do n over names~makearray(' ')
  do a over args
    call message n, a
    call function n, a
  end
end
exit
message: procedure expose s
  use arg n, a
  signal on any
  interpret 'r = meth_'n'(a, s)'
  say n shown(a) '['r']'
  return
any: say n shown(a) condition('C') condition('O')~code condition('O')~message; return
function: procedure expose s
  use arg n, a
  signal on any name any2
  b = a~copy; if b~size = 0 then b = .array~of(s); else b~insert(s, .nil)
  interpret 'r = direct_'n'(b)'
  say 'f' n shown(a) '['r']'
  return
any2: say 'f' n shown(a) condition('C') condition('O')~code; return
shown: procedure
  use arg a
  r = '('; do i = 1 to a~size; if a~hasIndex(i) then r = r || a[i]; r = r','; end
  return r')'
direct_substr: use arg b; select case b~size
 when 1 then return substr(b[1]); when 2 then if b~hasIndex(2) then return substr(b[1], b[2]); else return substr(b[1], )
 when 3 then if b~hasIndex(2) then return substr(b[1], b[2], b[3]); else return substr(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return substr(b[1], b[2], b[3], b[4]); else return substr(b[1], b[2], , b[4])
 otherwise return substr(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_left: use arg b; select case b~size
 when 1 then return left(b[1]); when 2 then if b~hasIndex(2) then return left(b[1], b[2]); else return left(b[1], )
 when 3 then if b~hasIndex(2) then return left(b[1], b[2], b[3]); else return left(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return left(b[1], b[2], b[3], b[4]); else return left(b[1], b[2], , b[4])
 otherwise return left(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_right: use arg b; select case b~size
 when 1 then return right(b[1]); when 2 then if b~hasIndex(2) then return right(b[1], b[2]); else return right(b[1], )
 when 3 then if b~hasIndex(2) then return right(b[1], b[2], b[3]); else return right(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return right(b[1], b[2], b[3], b[4]); else return right(b[1], b[2], , b[4])
 otherwise return right(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_center: use arg b; select case b~size
 when 1 then return center(b[1]); when 2 then if b~hasIndex(2) then return center(b[1], b[2]); else return center(b[1], )
 when 3 then if b~hasIndex(2) then return center(b[1], b[2], b[3]); else return center(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return center(b[1], b[2], b[3], b[4]); else return center(b[1], b[2], , b[4])
 otherwise return center(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_centre: use arg b; select case b~size
 when 1 then return centre(b[1]); when 2 then if b~hasIndex(2) then return centre(b[1], b[2]); else return centre(b[1], )
 when 3 then if b~hasIndex(2) then return centre(b[1], b[2], b[3]); else return centre(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return centre(b[1], b[2], b[3], b[4]); else return centre(b[1], b[2], , b[4])
 otherwise return centre(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_subword: use arg b; select case b~size
 when 1 then return subword(b[1]); when 2 then if b~hasIndex(2) then return subword(b[1], b[2]); else return subword(b[1], )
 when 3 then if b~hasIndex(2) then return subword(b[1], b[2], b[3]); else return subword(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return subword(b[1], b[2], b[3], b[4]); else return subword(b[1], b[2], , b[4])
 otherwise return subword(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_word: use arg b; select case b~size
 when 1 then return word(b[1]); when 2 then if b~hasIndex(2) then return word(b[1], b[2]); else return word(b[1], )
 when 3 then if b~hasIndex(2) then return word(b[1], b[2], b[3]); else return word(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return word(b[1], b[2], b[3], b[4]); else return word(b[1], b[2], , b[4])
 otherwise return word(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_wordindex: use arg b; select case b~size
 when 1 then return wordindex(b[1]); when 2 then if b~hasIndex(2) then return wordindex(b[1], b[2]); else return wordindex(b[1], )
 when 3 then if b~hasIndex(2) then return wordindex(b[1], b[2], b[3]); else return wordindex(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return wordindex(b[1], b[2], b[3], b[4]); else return wordindex(b[1], b[2], , b[4])
 otherwise return wordindex(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_wordlength: use arg b; select case b~size
 when 1 then return wordlength(b[1]); when 2 then if b~hasIndex(2) then return wordlength(b[1], b[2]); else return wordlength(b[1], )
 when 3 then if b~hasIndex(2) then return wordlength(b[1], b[2], b[3]); else return wordlength(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return wordlength(b[1], b[2], b[3], b[4]); else return wordlength(b[1], b[2], , b[4])
 otherwise return wordlength(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_space: use arg b; select case b~size
 when 1 then return space(b[1]); when 2 then if b~hasIndex(2) then return space(b[1], b[2]); else return space(b[1], )
 when 3 then if b~hasIndex(2) then return space(b[1], b[2], b[3]); else return space(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return space(b[1], b[2], b[3], b[4]); else return space(b[1], b[2], , b[4])
 otherwise return space(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_copies: use arg b; select case b~size
 when 1 then return copies(b[1]); when 2 then if b~hasIndex(2) then return copies(b[1], b[2]); else return copies(b[1], )
 when 3 then if b~hasIndex(2) then return copies(b[1], b[2], b[3]); else return copies(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return copies(b[1], b[2], b[3], b[4]); else return copies(b[1], b[2], , b[4])
 otherwise return copies(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_delstr: use arg b; select case b~size
 when 1 then return delstr(b[1]); when 2 then if b~hasIndex(2) then return delstr(b[1], b[2]); else return delstr(b[1], )
 when 3 then if b~hasIndex(2) then return delstr(b[1], b[2], b[3]); else return delstr(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return delstr(b[1], b[2], b[3], b[4]); else return delstr(b[1], b[2], , b[4])
 otherwise return delstr(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_delword: use arg b; select case b~size
 when 1 then return delword(b[1]); when 2 then if b~hasIndex(2) then return delword(b[1], b[2]); else return delword(b[1], )
 when 3 then if b~hasIndex(2) then return delword(b[1], b[2], b[3]); else return delword(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return delword(b[1], b[2], b[3], b[4]); else return delword(b[1], b[2], , b[4])
 otherwise return delword(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_compare: use arg b; select case b~size
 when 1 then return compare(b[1]); when 2 then if b~hasIndex(2) then return compare(b[1], b[2]); else return compare(b[1], )
 when 3 then if b~hasIndex(2) then return compare(b[1], b[2], b[3]); else return compare(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return compare(b[1], b[2], b[3], b[4]); else return compare(b[1], b[2], , b[4])
 otherwise return compare(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_reverse: use arg b; select case b~size
 when 1 then return reverse(b[1]); when 2 then if b~hasIndex(2) then return reverse(b[1], b[2]); else return reverse(b[1], )
 when 3 then if b~hasIndex(2) then return reverse(b[1], b[2], b[3]); else return reverse(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return reverse(b[1], b[2], b[3], b[4]); else return reverse(b[1], b[2], , b[4])
 otherwise return reverse(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_words: use arg b; select case b~size
 when 1 then return words(b[1]); when 2 then if b~hasIndex(2) then return words(b[1], b[2]); else return words(b[1], )
 when 3 then if b~hasIndex(2) then return words(b[1], b[2], b[3]); else return words(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return words(b[1], b[2], b[3], b[4]); else return words(b[1], b[2], , b[4])
 otherwise return words(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_length: use arg b; select case b~size
 when 1 then return length(b[1]); when 2 then if b~hasIndex(2) then return length(b[1], b[2]); else return length(b[1], )
 when 3 then if b~hasIndex(2) then return length(b[1], b[2], b[3]); else return length(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return length(b[1], b[2], b[3], b[4]); else return length(b[1], b[2], , b[4])
 otherwise return length(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_abbrev: use arg b; select case b~size
 when 1 then return abbrev(b[1]); when 2 then if b~hasIndex(2) then return abbrev(b[1], b[2]); else return abbrev(b[1], )
 when 3 then if b~hasIndex(2) then return abbrev(b[1], b[2], b[3]); else return abbrev(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return abbrev(b[1], b[2], b[3], b[4]); else return abbrev(b[1], b[2], , b[4])
 otherwise return abbrev(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_strip: use arg b; select case b~size
 when 1 then return strip(b[1]); when 2 then if b~hasIndex(2) then return strip(b[1], b[2]); else return strip(b[1], )
 when 3 then if b~hasIndex(2) then return strip(b[1], b[2], b[3]); else return strip(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return strip(b[1], b[2], b[3], b[4]); else return strip(b[1], b[2], , b[4])
 otherwise return strip(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_pos: use arg b; select case b~size
 when 1 then return pos(b[1]); when 2 then if b~hasIndex(2) then return pos(b[1], b[2]); else return pos(b[1], )
 when 3 then if b~hasIndex(2) then return pos(b[1], b[2], b[3]); else return pos(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return pos(b[1], b[2], b[3], b[4]); else return pos(b[1], b[2], , b[4])
 otherwise return pos(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_translate: use arg b; select case b~size
 when 1 then return translate(b[1]); when 2 then if b~hasIndex(2) then return translate(b[1], b[2]); else return translate(b[1], )
 when 3 then if b~hasIndex(2) then return translate(b[1], b[2], b[3]); else return translate(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return translate(b[1], b[2], b[3], b[4]); else return translate(b[1], b[2], , b[4])
 otherwise return translate(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_verify: use arg b; select case b~size
 when 1 then return verify(b[1]); when 2 then if b~hasIndex(2) then return verify(b[1], b[2]); else return verify(b[1], )
 when 3 then if b~hasIndex(2) then return verify(b[1], b[2], b[3]); else return verify(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return verify(b[1], b[2], b[3], b[4]); else return verify(b[1], b[2], , b[4])
 otherwise return verify(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_insert: use arg b; select case b~size
 when 1 then return insert(b[1]); when 2 then if b~hasIndex(2) then return insert(b[1], b[2]); else return insert(b[1], )
 when 3 then if b~hasIndex(2) then return insert(b[1], b[2], b[3]); else return insert(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return insert(b[1], b[2], b[3], b[4]); else return insert(b[1], b[2], , b[4])
 otherwise return insert(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_overlay: use arg b; select case b~size
 when 1 then return overlay(b[1]); when 2 then if b~hasIndex(2) then return overlay(b[1], b[2]); else return overlay(b[1], )
 when 3 then if b~hasIndex(2) then return overlay(b[1], b[2], b[3]); else return overlay(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return overlay(b[1], b[2], b[3], b[4]); else return overlay(b[1], b[2], , b[4])
 otherwise return overlay(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_changestr: use arg b; select case b~size
 when 1 then return changestr(b[1]); when 2 then if b~hasIndex(2) then return changestr(b[1], b[2]); else return changestr(b[1], )
 when 3 then if b~hasIndex(2) then return changestr(b[1], b[2], b[3]); else return changestr(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return changestr(b[1], b[2], b[3], b[4]); else return changestr(b[1], b[2], , b[4])
 otherwise return changestr(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_countstr: use arg b; select case b~size
 when 1 then return countstr(b[1]); when 2 then if b~hasIndex(2) then return countstr(b[1], b[2]); else return countstr(b[1], )
 when 3 then if b~hasIndex(2) then return countstr(b[1], b[2], b[3]); else return countstr(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return countstr(b[1], b[2], b[3], b[4]); else return countstr(b[1], b[2], , b[4])
 otherwise return countstr(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_c2x: use arg b; select case b~size
 when 1 then return c2x(b[1]); when 2 then if b~hasIndex(2) then return c2x(b[1], b[2]); else return c2x(b[1], )
 when 3 then if b~hasIndex(2) then return c2x(b[1], b[2], b[3]); else return c2x(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return c2x(b[1], b[2], b[3], b[4]); else return c2x(b[1], b[2], , b[4])
 otherwise return c2x(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_x2c: use arg b; select case b~size
 when 1 then return x2c(b[1]); when 2 then if b~hasIndex(2) then return x2c(b[1], b[2]); else return x2c(b[1], )
 when 3 then if b~hasIndex(2) then return x2c(b[1], b[2], b[3]); else return x2c(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return x2c(b[1], b[2], b[3], b[4]); else return x2c(b[1], b[2], , b[4])
 otherwise return x2c(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_d2c: use arg b; select case b~size
 when 1 then return d2c(b[1]); when 2 then if b~hasIndex(2) then return d2c(b[1], b[2]); else return d2c(b[1], )
 when 3 then if b~hasIndex(2) then return d2c(b[1], b[2], b[3]); else return d2c(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return d2c(b[1], b[2], b[3], b[4]); else return d2c(b[1], b[2], , b[4])
 otherwise return d2c(b[1], b[2], b[3], b[4], b[5], b[6])
 end
direct_datatype: use arg b; select case b~size
 when 1 then return datatype(b[1]); when 2 then if b~hasIndex(2) then return datatype(b[1], b[2]); else return datatype(b[1], )
 when 3 then if b~hasIndex(2) then return datatype(b[1], b[2], b[3]); else return datatype(b[1], , b[3])
 when 4 then if b~hasIndex(3) then return datatype(b[1], b[2], b[3], b[4]); else return datatype(b[1], b[2], , b[4])
 otherwise return datatype(b[1], b[2], b[3], b[4], b[5], b[6])
 end
meth_substr: use arg b, s; select case b~size
 when 0 then return s~substr; when 1 then return s~substr(b[1]); when 2 then if b~hasIndex(1) then return s~substr(b[1], b[2]); else return s~substr(, b[2])
 when 3 then if b~hasIndex(2) then return s~substr(b[1], b[2], b[3]); else return s~substr(b[1], , b[3])
 otherwise return s~substr(b[1], b[2], b[3], b[4], b[5])
 end
meth_left: use arg b, s; select case b~size
 when 0 then return s~left; when 1 then return s~left(b[1]); when 2 then if b~hasIndex(1) then return s~left(b[1], b[2]); else return s~left(, b[2])
 when 3 then if b~hasIndex(2) then return s~left(b[1], b[2], b[3]); else return s~left(b[1], , b[3])
 otherwise return s~left(b[1], b[2], b[3], b[4], b[5])
 end
meth_right: use arg b, s; select case b~size
 when 0 then return s~right; when 1 then return s~right(b[1]); when 2 then if b~hasIndex(1) then return s~right(b[1], b[2]); else return s~right(, b[2])
 when 3 then if b~hasIndex(2) then return s~right(b[1], b[2], b[3]); else return s~right(b[1], , b[3])
 otherwise return s~right(b[1], b[2], b[3], b[4], b[5])
 end
meth_center: use arg b, s; select case b~size
 when 0 then return s~center; when 1 then return s~center(b[1]); when 2 then if b~hasIndex(1) then return s~center(b[1], b[2]); else return s~center(, b[2])
 when 3 then if b~hasIndex(2) then return s~center(b[1], b[2], b[3]); else return s~center(b[1], , b[3])
 otherwise return s~center(b[1], b[2], b[3], b[4], b[5])
 end
meth_centre: use arg b, s; select case b~size
 when 0 then return s~centre; when 1 then return s~centre(b[1]); when 2 then if b~hasIndex(1) then return s~centre(b[1], b[2]); else return s~centre(, b[2])
 when 3 then if b~hasIndex(2) then return s~centre(b[1], b[2], b[3]); else return s~centre(b[1], , b[3])
 otherwise return s~centre(b[1], b[2], b[3], b[4], b[5])
 end
meth_subword: use arg b, s; select case b~size
 when 0 then return s~subword; when 1 then return s~subword(b[1]); when 2 then if b~hasIndex(1) then return s~subword(b[1], b[2]); else return s~subword(, b[2])
 when 3 then if b~hasIndex(2) then return s~subword(b[1], b[2], b[3]); else return s~subword(b[1], , b[3])
 otherwise return s~subword(b[1], b[2], b[3], b[4], b[5])
 end
meth_word: use arg b, s; select case b~size
 when 0 then return s~word; when 1 then return s~word(b[1]); when 2 then if b~hasIndex(1) then return s~word(b[1], b[2]); else return s~word(, b[2])
 when 3 then if b~hasIndex(2) then return s~word(b[1], b[2], b[3]); else return s~word(b[1], , b[3])
 otherwise return s~word(b[1], b[2], b[3], b[4], b[5])
 end
meth_wordindex: use arg b, s; select case b~size
 when 0 then return s~wordindex; when 1 then return s~wordindex(b[1]); when 2 then if b~hasIndex(1) then return s~wordindex(b[1], b[2]); else return s~wordindex(, b[2])
 when 3 then if b~hasIndex(2) then return s~wordindex(b[1], b[2], b[3]); else return s~wordindex(b[1], , b[3])
 otherwise return s~wordindex(b[1], b[2], b[3], b[4], b[5])
 end
meth_wordlength: use arg b, s; select case b~size
 when 0 then return s~wordlength; when 1 then return s~wordlength(b[1]); when 2 then if b~hasIndex(1) then return s~wordlength(b[1], b[2]); else return s~wordlength(, b[2])
 when 3 then if b~hasIndex(2) then return s~wordlength(b[1], b[2], b[3]); else return s~wordlength(b[1], , b[3])
 otherwise return s~wordlength(b[1], b[2], b[3], b[4], b[5])
 end
meth_space: use arg b, s; select case b~size
 when 0 then return s~space; when 1 then return s~space(b[1]); when 2 then if b~hasIndex(1) then return s~space(b[1], b[2]); else return s~space(, b[2])
 when 3 then if b~hasIndex(2) then return s~space(b[1], b[2], b[3]); else return s~space(b[1], , b[3])
 otherwise return s~space(b[1], b[2], b[3], b[4], b[5])
 end
meth_copies: use arg b, s; select case b~size
 when 0 then return s~copies; when 1 then return s~copies(b[1]); when 2 then if b~hasIndex(1) then return s~copies(b[1], b[2]); else return s~copies(, b[2])
 when 3 then if b~hasIndex(2) then return s~copies(b[1], b[2], b[3]); else return s~copies(b[1], , b[3])
 otherwise return s~copies(b[1], b[2], b[3], b[4], b[5])
 end
meth_delstr: use arg b, s; select case b~size
 when 0 then return s~delstr; when 1 then return s~delstr(b[1]); when 2 then if b~hasIndex(1) then return s~delstr(b[1], b[2]); else return s~delstr(, b[2])
 when 3 then if b~hasIndex(2) then return s~delstr(b[1], b[2], b[3]); else return s~delstr(b[1], , b[3])
 otherwise return s~delstr(b[1], b[2], b[3], b[4], b[5])
 end
meth_delword: use arg b, s; select case b~size
 when 0 then return s~delword; when 1 then return s~delword(b[1]); when 2 then if b~hasIndex(1) then return s~delword(b[1], b[2]); else return s~delword(, b[2])
 when 3 then if b~hasIndex(2) then return s~delword(b[1], b[2], b[3]); else return s~delword(b[1], , b[3])
 otherwise return s~delword(b[1], b[2], b[3], b[4], b[5])
 end
meth_compare: use arg b, s; select case b~size
 when 0 then return s~compare; when 1 then return s~compare(b[1]); when 2 then if b~hasIndex(1) then return s~compare(b[1], b[2]); else return s~compare(, b[2])
 when 3 then if b~hasIndex(2) then return s~compare(b[1], b[2], b[3]); else return s~compare(b[1], , b[3])
 otherwise return s~compare(b[1], b[2], b[3], b[4], b[5])
 end
meth_reverse: use arg b, s; select case b~size
 when 0 then return s~reverse; when 1 then return s~reverse(b[1]); when 2 then if b~hasIndex(1) then return s~reverse(b[1], b[2]); else return s~reverse(, b[2])
 when 3 then if b~hasIndex(2) then return s~reverse(b[1], b[2], b[3]); else return s~reverse(b[1], , b[3])
 otherwise return s~reverse(b[1], b[2], b[3], b[4], b[5])
 end
meth_words: use arg b, s; select case b~size
 when 0 then return s~words; when 1 then return s~words(b[1]); when 2 then if b~hasIndex(1) then return s~words(b[1], b[2]); else return s~words(, b[2])
 when 3 then if b~hasIndex(2) then return s~words(b[1], b[2], b[3]); else return s~words(b[1], , b[3])
 otherwise return s~words(b[1], b[2], b[3], b[4], b[5])
 end
meth_length: use arg b, s; select case b~size
 when 0 then return s~length; when 1 then return s~length(b[1]); when 2 then if b~hasIndex(1) then return s~length(b[1], b[2]); else return s~length(, b[2])
 when 3 then if b~hasIndex(2) then return s~length(b[1], b[2], b[3]); else return s~length(b[1], , b[3])
 otherwise return s~length(b[1], b[2], b[3], b[4], b[5])
 end
meth_abbrev: use arg b, s; select case b~size
 when 0 then return s~abbrev; when 1 then return s~abbrev(b[1]); when 2 then if b~hasIndex(1) then return s~abbrev(b[1], b[2]); else return s~abbrev(, b[2])
 when 3 then if b~hasIndex(2) then return s~abbrev(b[1], b[2], b[3]); else return s~abbrev(b[1], , b[3])
 otherwise return s~abbrev(b[1], b[2], b[3], b[4], b[5])
 end
meth_strip: use arg b, s; select case b~size
 when 0 then return s~strip; when 1 then return s~strip(b[1]); when 2 then if b~hasIndex(1) then return s~strip(b[1], b[2]); else return s~strip(, b[2])
 when 3 then if b~hasIndex(2) then return s~strip(b[1], b[2], b[3]); else return s~strip(b[1], , b[3])
 otherwise return s~strip(b[1], b[2], b[3], b[4], b[5])
 end
meth_pos: use arg b, s; select case b~size
 when 0 then return s~pos; when 1 then return s~pos(b[1]); when 2 then if b~hasIndex(1) then return s~pos(b[1], b[2]); else return s~pos(, b[2])
 when 3 then if b~hasIndex(2) then return s~pos(b[1], b[2], b[3]); else return s~pos(b[1], , b[3])
 otherwise return s~pos(b[1], b[2], b[3], b[4], b[5])
 end
meth_translate: use arg b, s; select case b~size
 when 0 then return s~translate; when 1 then return s~translate(b[1]); when 2 then if b~hasIndex(1) then return s~translate(b[1], b[2]); else return s~translate(, b[2])
 when 3 then if b~hasIndex(2) then return s~translate(b[1], b[2], b[3]); else return s~translate(b[1], , b[3])
 otherwise return s~translate(b[1], b[2], b[3], b[4], b[5])
 end
meth_verify: use arg b, s; select case b~size
 when 0 then return s~verify; when 1 then return s~verify(b[1]); when 2 then if b~hasIndex(1) then return s~verify(b[1], b[2]); else return s~verify(, b[2])
 when 3 then if b~hasIndex(2) then return s~verify(b[1], b[2], b[3]); else return s~verify(b[1], , b[3])
 otherwise return s~verify(b[1], b[2], b[3], b[4], b[5])
 end
meth_insert: use arg b, s; select case b~size
 when 0 then return s~insert; when 1 then return s~insert(b[1]); when 2 then if b~hasIndex(1) then return s~insert(b[1], b[2]); else return s~insert(, b[2])
 when 3 then if b~hasIndex(2) then return s~insert(b[1], b[2], b[3]); else return s~insert(b[1], , b[3])
 otherwise return s~insert(b[1], b[2], b[3], b[4], b[5])
 end
meth_overlay: use arg b, s; select case b~size
 when 0 then return s~overlay; when 1 then return s~overlay(b[1]); when 2 then if b~hasIndex(1) then return s~overlay(b[1], b[2]); else return s~overlay(, b[2])
 when 3 then if b~hasIndex(2) then return s~overlay(b[1], b[2], b[3]); else return s~overlay(b[1], , b[3])
 otherwise return s~overlay(b[1], b[2], b[3], b[4], b[5])
 end
meth_changestr: use arg b, s; select case b~size
 when 0 then return s~changestr; when 1 then return s~changestr(b[1]); when 2 then if b~hasIndex(1) then return s~changestr(b[1], b[2]); else return s~changestr(, b[2])
 when 3 then if b~hasIndex(2) then return s~changestr(b[1], b[2], b[3]); else return s~changestr(b[1], , b[3])
 otherwise return s~changestr(b[1], b[2], b[3], b[4], b[5])
 end
meth_countstr: use arg b, s; select case b~size
 when 0 then return s~countstr; when 1 then return s~countstr(b[1]); when 2 then if b~hasIndex(1) then return s~countstr(b[1], b[2]); else return s~countstr(, b[2])
 when 3 then if b~hasIndex(2) then return s~countstr(b[1], b[2], b[3]); else return s~countstr(b[1], , b[3])
 otherwise return s~countstr(b[1], b[2], b[3], b[4], b[5])
 end
meth_c2x: use arg b, s; select case b~size
 when 0 then return s~c2x; when 1 then return s~c2x(b[1]); when 2 then if b~hasIndex(1) then return s~c2x(b[1], b[2]); else return s~c2x(, b[2])
 when 3 then if b~hasIndex(2) then return s~c2x(b[1], b[2], b[3]); else return s~c2x(b[1], , b[3])
 otherwise return s~c2x(b[1], b[2], b[3], b[4], b[5])
 end
meth_x2c: use arg b, s; select case b~size
 when 0 then return s~x2c; when 1 then return s~x2c(b[1]); when 2 then if b~hasIndex(1) then return s~x2c(b[1], b[2]); else return s~x2c(, b[2])
 when 3 then if b~hasIndex(2) then return s~x2c(b[1], b[2], b[3]); else return s~x2c(b[1], , b[3])
 otherwise return s~x2c(b[1], b[2], b[3], b[4], b[5])
 end
meth_d2c: use arg b, s; select case b~size
 when 0 then return s~d2c; when 1 then return s~d2c(b[1]); when 2 then if b~hasIndex(1) then return s~d2c(b[1], b[2]); else return s~d2c(, b[2])
 when 3 then if b~hasIndex(2) then return s~d2c(b[1], b[2], b[3]); else return s~d2c(b[1], , b[3])
 otherwise return s~d2c(b[1], b[2], b[3], b[4], b[5])
 end
meth_datatype: use arg b, s; select case b~size
 when 0 then return s~datatype; when 1 then return s~datatype(b[1]); when 2 then if b~hasIndex(1) then return s~datatype(b[1], b[2]); else return s~datatype(, b[2])
 when 3 then if b~hasIndex(2) then return s~datatype(b[1], b[2], b[3]); else return s~datatype(b[1], , b[3])
 otherwise return s~datatype(b[1], b[2], b[3], b[4], b[5])
 end
