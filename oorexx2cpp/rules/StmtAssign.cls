/* Language rule: simple variable assignment. Final fallback for identifiers. */
::class RxStmtAssign public
::method accepts
  use arg ctx
  return ctx~stream~peek~kind == 'IDENT'
::method emit
  use arg ctx, depth
  s = ctx~stream
  name = s~next~text
  s~expect('=')
  if self~appends(ctx, name) then do
    self~emitAppend(ctx, depth, name)
    return
  end
  expr = .RxExprList~parse(ctx)
  /* X = S. assigns the stem object itself (ooRexx: both names then refer to one stem). */
  if expr~left(21) == 'rx::getSymbol(vars, "' & expr~right(3) == '.")' & expr~countStr('.') = 1 then
    expr = 'rx::stemArg(vars, ' || expr~substr(21)
  /* TRACE R (RexxInstructionAssignment): the value, before it is assigned */
  if ctx~hasMethod('TRACED') then if ctx~traced then do
    ctx~line(depth, '{ rx::Value _rxAv = ' || expr || '; ' || ctx~traceResultCode('_rxAv') .RxCompoundSymbols~store(name, '_rxAv') || '; }')
    s~separator
    return
  end
  generic = .RxCompoundSymbols~store(name, expr)
  /* whole-number arithmetic on simple variables: as machine integers (RxNative); a generic write clears the register */
  native = .RxNative~assignment(name, expr, generic)
  if native \== '' then ctx~line(depth, native)
  else ctx~line(depth, generic .RxNative~afterAssign(name, expr))
  s~separator
/* X = X || a || b ..., each piece a symbol, a literal or a chain of calls and messages from one, in a body that is not
   traced: the pieces are appended (rx::Append). Anything else is parsed as before. */
::method appends private
  use arg ctx, name
  s = ctx~stream
  if pos('.', name) > 0 | wordpos(name, 'SELF SUPER') > 0 then return .false
  if \.RxCompoundSymbols~slots then return .false
  if ctx~hasMethod('TRACED') then if ctx~traced then return .false
  first = s~lookAheadToken(0)
  if first~kind \== 'IDENT' | first~text \== name then return .false
  k = 1
  do forever
    t = s~lookAheadToken(k)
    if t~kind == 'SEP' | t~kind == 'EOF' then return k > 1
    if t~kind \== 'OP' | t~text \== '||' then return .false
    head = s~lookAheadToken(k + 1)
    if wordpos(head~kind, 'IDENT DOTIDENT STRING NUMBER') = 0 then return .false
    last = head
    callable = head~kind \== 'NUMBER'
    k += 2
    do forever
      t = s~lookAheadToken(k)
      if t~kind \== 'OP' then leave
      abuts = t~line == last~endLine & t~col == last~endCol
      select
        when t~text == '~' | t~text == '~~' then do
          last = s~lookAheadToken(k + 1)
          if last~kind \== 'IDENT' & last~kind \== 'STRING' then return .false
          callable = .true
          k += 2
        end
        when (t~text == '(' & callable & abuts) | (t~text == '[' & abuts) then do
          level = 0
          do forever
            t = s~lookAheadToken(k)
            if t~kind == 'EOF' | t~kind == 'SEP' then return .false
            if t~kind == 'OP' then do
              if t~text == '(' | t~text == '[' then level += 1
              if t~text == ')' | t~text == ']' then level -= 1
            end
            last = t
            k += 1
            if level == 0 then leave
          end
          callable = .false
        end
        otherwise leave
      end
    end
  end
::method emitAppend private
  use arg ctx, depth, name
  s = ctx~stream
  s~next
  variable = .RxQuote~cpp(name)
  code = '{ rx::Append _rxAp(RX_VREF(' || variable || '), vars.numeric); '
  term = .RxExprAdd~new
  do while s~accept('||')
    code = code || '_rxAp.add(' || term~parse(ctx) || '); '
  end
  ctx~line(depth, code || .RxCompoundSymbols~store(name, '_rxAp.take(RX_VSTEM(' || variable || '))') || ' }' .RxNative~invalidate(name))
  s~separator
::requires 'core/RxQuote.cls'
::requires 'rules/ExprAdd.cls'

::requires 'rules/CompoundSymbols.cls'
::requires 'rules/ExprList.cls'
::requires 'rules/RxNative.cls'
