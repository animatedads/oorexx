/* TRACE [VALUE expr | setting]. Evaluates the operand and records the setting; see rx::traceSet for what a compiled
   program accepts. TRACE() / TRACE(setting) as a function is answered by the same state (rx_bif_integration.hpp). */
::class RxStmtTrace public
::method accepts
  use arg ctx
  return ctx~stream~is('TRACE')
::method emit
  use arg ctx, depth
  s = ctx~stream
  s~expect('TRACE')
  if s~peek~kind == 'SEP' | s~peek~kind == 'EOF' then arg = 'rx::Value::string("N")'
  else if s~accept('VALUE') then do
    arg = ctx~logicalExpr~parse(ctx)
    /* (TRACE R, RexxInstructionTrace: the setting as a keyword result, traced as the old setting says) */
    if ctx~hasMethod('TRACED') then if ctx~traced then arg = 'rx::tracedKeyword("VALUE", ' || arg || ', ' || ctx~traceDepth || ')'
  end
  else do
    t = s~next
    text = t~text
    if (text == '-' | text == '+') & (s~peek~kind == 'NUMBER' | s~peek~kind == 'INT') then text = text || s~next~text   /* TRACE -3 */
    arg = 'rx::Value::string(' || .RxQuote~cpp(text) || ')'
  end
  ctx~line(depth, '(void)rx::traceSet(' || arg || ');')
  s~separator
::requires 'core/RxQuote.cls'
