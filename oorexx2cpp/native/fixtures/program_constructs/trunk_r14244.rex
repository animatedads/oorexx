/* The interpreter changes of trunk r14151 to r14244 that reach compiled code, one case each:
   A  PARSE <n: the match position stays where it was, the match is zero length (bug #2271, RexxTarget::backwardLength)
   B  TRANSLATE: only an omitted input table means all characters; a null string is an empty table (bug #2266)
   C  D2X / D2C of a number whose digits are all decimals behind many zeros: an error, not a crash (bug #2263)
   D  caseless compares and sorts: characters above '7F'x after the ASCII ones (bug #2267)
   E  RAISE in deep internal calls (bug #2264)
   F  EXIT with a value after REPLY, in deep internal calls (bug #2270)
   G  many conditions trapped with SIGNAL ON (bug #2273)
   H  a recursion deeper than the C stack: error 11.1 (Activity::checkStackSpace), not a crash. The depth at which it
      comes differs (a compiled call level takes more C stack), so the case only says that it came
   F ends with the error's traceback, 1503 lines: it is identical once compiled tracebacks have source lines
   Claude (Opus 5.5), 2026-12-22. */
parse arg case
select case case
  when 'A' then do
    parse value '1234567890' with 5 a <2 b
    say 'A1' a'|'||b
    parse value '1234567890' with 5 a <2 b +3 c
    say 'A2' a'|'||b'|'||c
    parse value 'abc def ghi' with 8 x <4 w1 w2
    say 'A3' x'|'||w1'|'||w2
    n = 3
    parse value 'abcdefghij' with 6 p <(n) q 2 r
    say 'A4' p'|'||q'|'||r
    parse value 'abcdefghij' with 'e' s <1 t
    say 'A5' s'|'||t
    parse value 'abcdefghij' with 3 u <9 v
    say 'A6' u'|'||v
  end
  when 'B' then do
    nul = substr('a', 2)
    say 'B1' translate('abc', 'xyz', '')
    say 'B2' translate('abc', 'xyz', nul)
    say 'B3' c2x(translate('abc', , ''))
    say 'B4' c2x(translate('abc', 'xyz'))
    say 'B5' translate('abc')
    say 'B6' 'abc'~translate('xyz', '')
    say 'B7' 'abc'~translate('xyz', nul)
    say 'B8' .mutablebuffer~new('abc')~translate('xyz', '')~string
    say 'B9' .mutablebuffer~new('abc')~translate('xyz', nul, '-', 2, 1)~string
    say 'B10' translate('abcabc', 'xyz', '', '-', 2, 3)
  end
  when 'C' then do
    call tryD2 '1E-99999'
    call tryD2 '0.000000000000000000001'
    call tryD2 '0E-99999'
    call tryD2 '5E-3'
    call tryD2 '15E-1'
    call tryD2 '100E-2'
  end
  when 'D' then do
    say 'D1' 'E9'x~caselessCompareTo('a') 'a'~caselessCompareTo('E9'x) 'E9'x~compareTo('a')
    say 'D2' ('a' || 'E9'x)~caselessCompare('AB') 'AB'~caselessCompare('a' || 'E9'x)
    a = .array~of('b', 'E9'x, 'A', 'FF'x, 'z', '80'x)
    say 'D3' c2x(a~sortWith(.caselessComparator~new)~makeString('L', ','))
    b = .array~of('b', 'E9'x, 'A', 'FF'x, 'z', '80'x)
    say 'D4' c2x(b~stableSortWith(.caselessComparator~new)~makeString('L', ','))
    s. = ''; s.0 = 4; s.1 = 'E9'x; s.2 = 'c'; s.3 = 'B'; s.4 = 'a'
    call sysStemSort 's.', 'A', 'I'
    say 'D5' c2x(s.1) c2x(s.2) c2x(s.3) c2x(s.4)
    say 'D6' ('x' || 'E9'x)~caselessEquals('XA') ('E9'x == 'a') 'E9'x~caselessPos('a')
  end
  when 'E' then do
    do
      call deepRaise 1500
    catch c = syntax
      say 'E caught' c~code c~message
    end
    signal on syntax name eTrap
    call deepRaise 1500
    say 'E not trapped'
  end
  when 'F' then do     /* the replied method waits until the main program has ended its output */
    o = .r~new
    say 'F' o~deep
    say 'end F'
    o~go
    exit
  end
  when 'G' then do
    count = 0
    do i = 1 to 20000
      count = count + gOne()
    end
    say 'G' count
  end
  when 'H' then do
    do
      call deepCall 100000
      say 'H returned'
    catch c = syntax
      say 'H caught' c~code
    end
  end
  otherwise say 'case?' case
end
say 'end' case
exit

eTrap:
  say 'E trapped' condition('C') rc
  say 'end' case
  exit

gOne:
  signal on syntax name gTrap
  x = 1 + 'a'
  return 0
gTrap:
  return 1

tryD2: procedure
  use arg n
  do
    say 'C' n d2x(n)
  catch c = syntax
    say 'C' n 'd2x' c~code
  end
  do
    say 'C' n c2x(d2c(n))
  catch c = syntax
    say 'C' n 'd2c' c~code
  end
  return

deepCall: procedure
  use arg n
  if n > 0 then call deepCall n - 1
  return

deepRaise: procedure
  use arg n
  if n > 0 then call deepRaise n - 1
  raise syntax 40.1 array('DEEP')

::class r
::method go
  expose go
  go = 1
::method deep
  expose go
  go = 0
  reply 'replied'
  guard on when go = 1
  call down 1500
  say 'F not reached'
down: procedure
  use arg n
  if n = 0 then do
    say 'F exit' n
    exit 'gone'
  end
  call down n - 1
  return
