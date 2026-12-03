/* Interpreter changes of trunk r13554 to r13762 that compiled code meets. Claude (Opus 5.5), 2026-12-03.
   (#2202, r13762: raise_halt_error.rex.) #2199 (r13750): a number as DESCRIPTION is stored as a string. #2180 (r13564):
   THROW SYNTAX with a code that is not valid. #1743 (r13624): a STRING method that answers no string value.
   #2200 (r13752): a message object's RESULT raises a copy of its condition. #2198 (r13748): a failed message send is
   settled when its condition leaves through FINALLY. #2179 (r13562): 98.941 names the code. */
do
  throw user num description 12
catch c = user num
  say '#2199 description:' c~description c~description~datatype('N')
end
do
  throw syntax 77.1
catch c = syntax
  say '#2180 bad code:' c~code
end
do
  throw syntax 'x'
catch c = syntax
  say '#2180 not a number:' c~code
end
o = .noString~new
say '#1743 length:' length(o)
say '#1743 concat:' o || '!'
say '#1743 nil:' .nilString~new || '!'
say '#1743 array:' .arrayString~new || '!'
say '#1743 user makestring:' .userString~new || '!'
say '#1743 objectname:' .namedString~new || '!'
say '#1743 words:' words(o)
m = .message~new(.object, 'NOSUCH')
do
  m~send
catch c = syntax
  say '#2200 send:' c~code
end
do
  r = m~result
catch c = syntax
  say '#2200 first:' c~code
end
do
  r = m~result
catch c = syntax
  say '#2200 again:' c~code (m~errorCondition~instruction == .nil)
end
m2 = .message~new(.finallyWorker~new, 'WORK')
do
  m2~send
catch c = syntax
  say '#2198 caught:' c~code m2~completed m2~hasError
end
do
  raise syntax 93.9
catch c = syntax
  say '#2179:' c~code c~message
end
exit
::class noString
::method string
  return .directory~new
::class nilString
::method string
  return .nil
::class arrayString
::method string
  return .array~of('x', 'y')
::class userString
::method string
  return .madeString~new
::class madeString
::method makestring
  return 'made'
::class namedString
::method string
  return self
::method objectname
  return 'my name'
::class finallyWorker
::method work
  do
    x = .nil~noSuchMethod
  finally
    nop
  end
