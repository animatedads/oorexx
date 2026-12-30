/* LEAVE / ITERATE [name]: resolved lexically to the enclosing loop or labeled block (see the compiler's loopTarget,
   a port of RexxActivation::leaveLoop / iterate). With no match the instruction raises the interpreter's run-time
   error when it executes (28.1 - 28.5), as interpreted; it is not a compile-time error. */
::class RxStmtLeaveIterate public
::method accepts
  use arg ctx
  s = ctx~stream
  return s~is('LEAVE') | s~is('ITERATE')
::method emit
  use arg ctx, depth
  s = ctx~stream
  kindToken = s~next
  kind = kindToken~text
  name = ''
  if s~peek~kind == 'IDENT' | s~peek~kind == 'NUMBER' then name = s~next~text
  target = ctx~loopTarget(kind, name)
  if word(target, 1) == 'FINALLY' then s~fail('Error 99.951:' kind 'must not leave the FINALLY clause on line' word(target, 2) || '.')
  if word(target, 1) \== 'ERROR' then do
    /* (the loop's next test runs from the ITERATE, at the indentation of the loop's body: RexxActivation::iterate) */
    entry = ''
    if kind == 'ITERATE' & ctx~hasMethod('ITERATEENTRY') then entry = ctx~iterateEntry(kindToken, target)
    ctx~line(depth, entry || 'goto ' || target || ';')
  end
  else do
    code = word(target, 2)
    select
      when code == '28.1' then text = 'LEAVE is valid only within a repetitive loop or labeled block instruction'
      when code == '28.2' then text = 'ITERATE is valid only within a repetitive loop'
      when code == '28.3' then text = 'Symbol following LEAVE ("' || name || '") must either match the label of a current loop or block instruction'
      when code == '28.4' then text = 'Symbol following ITERATE ("' || name || '") must either match the label of a current loop or be omitted'
      when code == '28.6' then text = 'LEAVE in a CATCH clause must not refer to the block instruction on line' word(target, 3) || ', which owns the clause'
      when code == '28.7' then text = 'ITERATE in a CATCH clause must not refer to the block instruction on line' word(target, 3) || ', which owns the clause'
      otherwise text = 'Symbol following ITERATE ("' || name || '") does not match a repetitive block instruction'
    end
    subs = ''
    if name \== '' then subs = ' _rxLeave.substitutions.push_back(rx::Value::string(' || .RxQuote~cpp(name) || '));'
    if code == '28.6' | code == '28.7' then subs = ' _rxLeave.substitutions.push_back(rx::Value::string(' || .RxQuote~cpp(word(target, 3)) || '));'
    ctx~line(depth, '{ rx::SyntaxCondition _rxLeave(' || .RxQuote~cpp(code) || ', ' || .RxQuote~cpp(text) || ', false);' || subs || ' throw _rxLeave; }')
  end
  s~separator
::requires 'core/RxQuote.cls'
