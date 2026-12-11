/* IF condition THEN (DO block END | one instruction)
   [ELSE (DO block END | one instruction)]. ELSE binds to nearest IF.
   Uses the already registered statement rules; no special SAY translation. */
::class RxStmtIf public
::method accepts
  use arg ctx
  return ctx~stream~is('IF')
::method emit
  use arg ctx, depth
  s = ctx~stream
  traced = .false
  if ctx~hasMethod('TRACED') then traced = ctx~traced
  ifToken = s~peek
  s~expect('IF')
  cond = .RxConditionList~parse(ctx, 'IF')
  /* TRACE A, R: the IF clause (to the THEN on its line, or to its end), then THEN and its instruction: THEN indents,
     is traced, indents again (RexxInstructionThen), its END unindents twice (RexxInstructionEndIf); ELSE as THEN */
  if traced then do
    if s~is('THEN') then ctx~line(depth, ctx~traceCall('traceClause', ctx~traceText(ifToken, s~peek~line, s~peek~col - 1)))
    else ctx~line(depth, ctx~traceClauseCode('traceClause', ifToken, s~previous, s~peek))
  end
  s~skipSeparators   /* THEN may start the next line (IF x <newline> THEN ...) */
  thenToken = s~peek
  s~expect('THEN')
  s~skipSeparators   /* THEN may be followed by a line break before its instruction */
  ctx~line(depth, 'if (' || cond || ') {')
  if traced then ctx~line(depth + 1, 'rx::traceIndent();' ctx~traceKeywordCode(thenToken) 'rx::traceIndent();')
  if ctx~hasMethod('TRACEBY') then ctx~traceBy(2)
  self~branch(ctx, depth + 1, 'THEN')
  if ctx~hasMethod('TRACEBY') then ctx~traceBy(-2)
  if traced then ctx~line(depth + 1, 'rx::traceUnindentTwice();')
  ctx~line(depth, '}')
  elseToken = s~peek
  if s~accept('ELSE') then do
    s~skipSeparators
    ctx~line(depth, 'else {')
    if traced then ctx~line(depth + 1, 'rx::traceIndent();' ctx~traceKeywordCode(elseToken) 'rx::traceIndent();')
    if ctx~hasMethod('TRACEBY') then ctx~traceBy(2)
    self~branch(ctx, depth + 1, 'ELSE')
    if ctx~hasMethod('TRACEBY') then ctx~traceBy(-2)
    if traced then ctx~line(depth + 1, 'rx::traceUnindentTwice();')
    ctx~line(depth, '}')
  end
::method branch private
  use arg ctx, depth, after
  s = ctx~stream
  /* a CATCH clause of the enclosing block cannot be the instruction of THEN / ELSE (trunk: 10.9 / 10.11) */
  if s~atCatch then do
    if after == 'THEN' then s~fail('Error 10.9: CATCH must not immediately follow THEN')
    s~fail('Error 10.11: CATCH must not immediately follow ELSE')
  end
  if s~atFinally then do
    if after == 'THEN' then s~fail('Error 10.13: FINALLY must not immediately follow THEN')
    s~fail('Error 10.14: FINALLY must not immediately follow ELSE')
  end
  /* Only a bare DO followed by a clause boundary is an IF block.
     DO UNTIL and DO var=... are complete registered statement rules. */
  if s~is('DO') & s~lookAheadText(1) == '<sep>' & \s~blockClausesAhead then do
    doToken = s~peek
    s~expect('DO')
    /* (TRACE A, R: the DO clause; its END is traced by the block) */
    /* (a simple DO: it indents, its END unindents: addBlockInstruction / removeBlockInstruction) */
    if ctx~hasMethod('TRACED') then if ctx~traced then
      ctx~line(depth, ctx~traceClauseCode('traceClause', doToken, doToken, s~peek) 'rx::traceIndent();')
    s~separator
    ctx~block(depth, .true, '', .false, 'rx::traceUnindent();')
  end
  else ctx~statement(depth)
::requires 'rules/ConditionList.cls'
