/* A method returns its scalar value, NOT a process EXIT code. */
::class RxHybridReturn public
::method accepts
  use arg ctx
  return ctx~stream~is('RETURN')
::method emit
  use arg ctx
  s = ctx~stream
  s~expect('RETURN')
  if ctx~hasMethod('CHECKFINALLYEXIT') then ctx~checkFinallyExit('RETURN')
  bare = s~peek~kind == 'SEP' | s~peek~kind == 'EOF'
  if bare then value = 'rx::noResult()'   /* no result for the caller, as interpreted (RESULT dropped) */
  else value = .RxExprList~parse(ctx)
  /* (TRACE R: the value, RexxInstructionReturn: evaluateExpression) */
  if \bare & ctx~traced then value = 'rx::tracedResult(' || value || ', ' || ctx~traceDepth || ')'
  /* INIT's RETURN value is evaluated and ignored, as by the interpreter (NEW answers the new object); the RETURN of an
     internal routine of INIT answers its value to its caller (end = FindEnd(): Rexx Parser, Message.Term). */
  if ctx~current~selector == 'INIT' & \bare then do
    if ctx~current~hasInternalCalls then
      value = '([&]() -> rx::Value { rx::Value _rxV = ' || value || '; if (_rxInternal) return _rxV; return rx::Value::string(std::string()); }())'
    else value = '([&]() -> rx::Value { (void)' || value || '; return rx::Value::string(std::string()); }())'
  end
  /* After a REPLY a method's RETURN has no caller for a value (98.936; an internal routine's RETURN does). */
  if ctx~current~replies & \bare & ctx~current~selector \== 'INIT' then do
    internal = 'false'
    if ctx~current~hasInternalCalls then internal = '_rxInternal'
    value = 'rx::afterReply(' || value || ', false, ' || internal || ')'
  end
  /* INIT never has a terminal-return requirement: its RETURN is always a plain early exit. */
  if ctx~controlDepth > 0 | ctx~current~selector == 'INIT' then ctx~current~branchReturnValue(value)
  else ctx~current~returnValue(value)
  s~separator
::requires 'rules/ExprList.cls'
