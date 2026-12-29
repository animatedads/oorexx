/* RAISE and THROW: is every form that the interpreter accepts accepted by the translator, and every form that it rejects
   rejected with the same error number? Each form is given to the interpreter (.routine~new) and to the translator
   (rx2cpp_native_library.rex: the accepted ones together, each rejected one alone).
     rexx raise_operands.rex ROOT WORKDIR          Claude (Opus 5.6), 2026-12-28 */
parse arg root work
operands = .array~of('93.900', '"93.900"', '(93.900)', 'n', 'n.1', '.nil~string', '93.900||""', '-93', '')
tails = .array~of('array("a")', 'array ("a")', 'array(1, , 3)', 'array()', 'array "a"', 'array', 'description "d"', 'description ("d" 1)', -
  'description d', 'description d~length', 'description f(1)', 'description "a" "b"', 'description "f"(1)', 'description', 'description .nil', -
  'additional "d"', 'additional (.array~of("d"))', 'additional .array~new', 'additional .environment', 'additional(1)', 'additional', -
  'additional a', 'description "a" description "b"', 'description "a" array("b") additional "c"', 'additional "c" array("b")', -
  'description (return) additional (array)', 'bogus 1', '"description" "x"', 'description ("a", "b")')
ends = .array~of('return', 'exit', 'return 5', 'exit 5', 'return (5)', 'exit (1+4)', 'exit 1+4', 'return x', 'exit "a" return', -
  'return 5 description "a"', 'exit 5 return 6', 'return .nil additional 3')
forms = .array~new
do word over .array~of('raise', 'throw')
  do o over operands; forms~append(word 'syntax' o); end
  do o over .array~of('5', '-5', '+5', '- 5', '-x', '5+1', '(5+1)', 'x', ''); forms~append(word 'error' o); forms~append(word 'failure' o); end
  do t over tails; forms~append(word 'syntax 93.900' t); forms~append(word 'user x' t); end
  do e over ends; forms~append(word 'syntax 93.900' e); forms~append(word 'user x' e); end
  do t over tails; forms~append(word 'propagate' t); end
  do e over ends; forms~append(word 'propagate' e); end
  do o over .array~of('user', 'user "x"', 'user 5x', 'user .x', 'user 1e5', 'syntax 93.900(1)', 'syntax .nil (1)', 'halt', 'halt description "x"', 'novalue description "x"', 'nomethod', 'foo', '"syntax" 5', '', 'any'); forms~append(word o); end
end
good = .array~new; bad = .array~new; errors = .array~new
do f over forms
  code = tried(f)
  if code == '' then good~append(f)
  else do; bad~append(f); errors~append(code); end
end
wrong = 0
src = .array~of('::class t public')
do i = 1 to good~items
  src~append('::method m'i); src~append('  signal on syntax; if arg() > 9 then do;' good[i]'; end; return'); src~append('syntax: return')
end
out = translate(src)
if out \== '' then do; say 'FAIL a form the interpreter accepts:' out; parse var out . ':' line ':'; if line~datatype('W') then say '  ' src[line]; wrong += 1; end
do i = 1 to bad~items
  out = translate(.array~of('::class t public', '::method m', bad[i]))
  if out == '' then do; say 'FAIL accepted:' bad[i] ' (interpreter:' errors[i]')'; wrong += 1; end
  else if pos('Error' errors[i]':', out) = 0 then do; say 'FAIL other error:' bad[i] ' (interpreter:' errors[i]')' out; wrong += 1; end
end
if wrong > 0 then exit 1
say 'PASS RAISE and THROW operands:' good~items 'forms accepted,' bad~items 'rejected with the error of the interpreter'
exit 0
tried: procedure
  parse arg f
  signal on syntax
  r = .routine~new('t', .array~of('nop', f))
  return ''
syntax: return condition('O')~code
translate: procedure expose root work
  use arg lines
  file = work'/form.cls'
  s = .stream~new(file); s~open('write replace'); s~arrayOut(lines); s~close
  log = .array~new
  address system 'cd "'root'" && "${REXX_BIN:-rexx}" rx2cpp_native_library.rex "'file'" "'work'/form" form' with output using (log) error using (log)
  if rc = 0 then return ''
  do l over log; if pos('rx2cpp:', l) > 0 then return l~substr(pos('rx2cpp:', l)); end
  return log~toString(, ' / ')
