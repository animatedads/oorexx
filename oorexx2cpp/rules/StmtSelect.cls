/* SELECT / WHEN condition THEN instruction / OTHERWISE / END.
   Each WHEN owns one instruction (or a DO...END group); OTHERWISE owns all
   instructions through SELECT's END. A no-match SELECT without OTHERWISE
   raises a native runtime error rather than silently falling through.
   Control flow and branch parsing belong to this independent language rule. */
::class RxStmtSelect public
::method accepts
  use arg ctx
  return ctx~stream~is('SELECT')
::method emit
  use arg ctx, depth
  s = ctx~stream
  catchState = .RxCatchClauses~open(ctx, depth)   /* CATCH clauses (RFE #31): .nil when the block has none */
  /* TRACE A, R: the SELECT clause (its CASE value a keyword result), each WHEN clause tried (its value; a CASE WHEN each
     value and the comparison's result) one deeper (the block), THEN as IF's, OTHERWISE one deeper, and the END after
     OTHERWISE or when no WHEN was true (a WHEN's instruction leaves without it: RexxInstructionEndIf); the block's
     indentation (in _rxTI) is set back when it ends */
  traced = .false
  if ctx~hasMethod('TRACED') then traced = ctx~traced
  selectToken = s~peek
  s~expect('SELECT')
  /* SELECT [LABEL name]: LEAVE name leaves the SELECT (a labeled block, not a loop) */
  label = ''
  if s~is('LABEL') & s~lookAheadKind(1) == 'IDENT' then do; s~next; label = s~next~text; end
  exitLabel = '_rx_exit_' || ctx~label
  indentVar = ''
  if traced then do
    if catchState \== .nil then indentVar = catchState~indentVar
    else do
      indentVar = '_rxTI' || ctx~label
      ctx~line(depth, 'const int ' || indentVar || ' = rx::traceIndentNow();')
    end
  end
  biasVar = ''
  if \traced & ctx~hasMethod('KEEPSFRAME') then if ctx~keepsFrame then do
    biasVar = '_rxTB' || ctx~label   /* (as in RxDoStatement: rx::CodeFrame::bias) */
    ctx~line(depth, 'const int ' || biasVar || ' = _rxCF.bias; (void)' || biasVar || ';')
    biasFrom = ctx~current~instructions~items
  end
  ctx~line(depth, '{')
  ctx~line(depth, 'if (false) { goto ' || exitLabel || '; }')
  ctx~pushLoop(label, '', exitLabel, .false)
  /* SELECT CASE expr: WHEN v1, v2 THEN matches when the case value == (strictly equals) any listed value. */
  caseVar = ''
  if s~accept('CASE') then do
    caseExpr = ctx~logicalExpr~parse(ctx)
    if traced then caseExpr = 'rx::tracedKeyword("CASE", ' || caseExpr || ', 0)'
    caseVar = '_rxCase' || ctx~label
    if traced then ctx~line(depth, ctx~traceClauseCode('traceClause', selectToken, s~previous, s~peek))
    ctx~line(depth, '{')
    ctx~line(depth, 'const rx::Value ' || caseVar || ' = ' || caseExpr || ';')
  end
  else if traced then ctx~line(depth, ctx~traceClauseCode('traceClause', selectToken, s~previous, s~peek))
  if traced then ctx~line(depth, 'rx::traceIndent();')
  s~separator
  s~skipSeparators
  if ctx~hasMethod('TRACEBY') then ctx~traceBy(1)   /* the SELECT block; WHEN ... THEN 2 more, OTHERWISE 1 */
  if \s~is('WHEN') then s~fail('SELECT requires at least one WHEN')
  count = 0
  do while s~is('WHEN')
    whenToken = s~next
    if caseVar \== '' then do
      condition = ''
      do forever
        .local['RX2CPP.CLAUSEWORDS'] = 'THEN'
        value = ctx~logicalExpr~parse(ctx)
        if traced then
          test = 'rx::tracedTruth(rx::cmpTest(' || caseVar || ', rx::CmpOp::StrictEq, "==", rx::tracedResult(' || value || -
            ', 0), vars.numeric, rx::Truth::Case), 0)'
        else test = 'rx::cmpTest(' || caseVar || ', rx::CmpOp::StrictEq, "==", ' || value || ', vars.numeric, rx::Truth::Case)'
        if condition == '' then condition = test
        else condition = condition || ' || ' || test
        if \s~accept(',') then leave
      end
      condition = '(' || condition || ')'
    end
    else condition = .RxConditionList~parse(ctx, 'WHEN')
    if traced then do
      if s~is('THEN') then whenTrace = ctx~traceCall('traceClause', ctx~traceText(whenToken, s~peek~line, s~peek~col - 1))
      else whenTrace = ctx~traceClauseCode('traceClause', whenToken, s~previous, s~peek)
      condition = '([&]() -> bool { ' || whenTrace || ' return ' || condition || '; }())'
    end
    /* (the WHEN is the clause running while it is tested: SIGL, POSITION) */
    if ctx~hasMethod('CLAUSELINECODE') then do
      lineCode = ctx~clauseLineCode(whenToken)
      if lineCode \== '' then condition = '(' || lineCode~strip('T', ';') || ', ' || condition || ')'
    end
    s~skipSeparators
    thenToken = s~peek
    s~expect('THEN')
    s~skipSeparators
    if s~atCatch then s~fail('Error 10.9: CATCH must not immediately follow THEN')
    if s~atFinally then s~fail('Error 10.13: FINALLY must not immediately follow THEN')
    if count == 0 then keyword = 'if'
    else keyword = 'else if'
    ctx~line(depth, keyword || ' (' || condition || ') {')
    if traced then ctx~line(depth + 1, 'rx::traceIndent();' ctx~traceKeywordCode(thenToken) 'rx::traceIndent();')
    if ctx~hasMethod('TRACEBY') then ctx~traceBy(2)
    self~whenBody(ctx, depth + 1)
    if ctx~hasMethod('TRACEBY') then ctx~traceBy(-2)
    if traced then ctx~line(depth + 1, 'rx::traceIndentSet(' || indentVar || ');')
    ctx~line(depth, '}')
    count = count + 1
    s~skipSeparators
  end
  otherwiseToken = s~peek
  if s~accept('OTHERWISE') then do
    ctx~line(depth, 'else {')
    if traced then ctx~line(depth + 1, ctx~traceKeywordCode(otherwiseToken) 'rx::traceIndent();')
    s~skipSeparators
    if ctx~hasMethod('TRACEBY') then ctx~traceBy(1)
    /* OTHERWISE permits a sequence of instructions and standalone DO
       blocks mixed together. A DO's END closes only its block. */
    do while s~peek~kind \= 'EOF' & \s~atEnd & \(catchState \== .nil & s~atBlockClause)
      if s~is('WHEN') | s~is('OTHERWISE') then s~fail('WHEN or OTHERWISE after OTHERWISE')
      if s~is('DO') & s~lookAheadText(1) == '<sep>' & \s~blockClausesAhead then do
        doToken = s~peek
        s~expect('DO')
        if traced then ctx~line(depth + 1, ctx~traceClauseCode('traceClause', doToken, doToken, s~peek) 'rx::traceIndent();')
        s~separator
        ctx~block(depth + 1, .true, '', .false, 'rx::traceUnindent();')
      end
      else ctx~statement(depth + 1)
      s~skipSeparators
    end
    if ctx~hasMethod('TRACEBY') then ctx~traceBy(-1)
    if traced & catchState == .nil then ctx~line(depth + 1, 'rx::traceIndentSet(' || indentVar || ');' self~endTrace(ctx))
    /* (with CATCH or FINALLY clauses: as the clauses decide, RxCatchClauses~close) */
    if traced & catchState \== .nil then ctx~line(depth + 1, '/*RX2CPP:ENDTRACE-BODY*/')
    ctx~line(depth, '}')
  end
  else do
    ctx~line(depth, 'else {')
    if traced & catchState == .nil then ctx~line(depth + 1, 'rx::traceUnindent();' self~endTrace(ctx))
    if traced & catchState \== .nil then ctx~line(depth + 1, '/*RX2CPP:ENDTRACE*/')
    /* (raised from the END, or the CATCH or FINALLY clause ahead) */
    lineCode = ''
    /* (that clause is not inside the SELECT any more: one level less) */
    if ctx~hasMethod('CLAUSELINECODE') then lineCode = ctx~clauseLineCode(s~peek, -1)
    ctx~line(depth + 1, lineCode 'throw rx::SyntaxCondition("7.3", "All WHEN expressions of SELECT are false; OTHERWISE expected", false);')
    ctx~line(depth, '}')
  end
  if ctx~hasMethod('TRACEBY') then ctx~traceBy(-1)
  if catchState \== .nil then do
    if caseVar \== '' then ctx~line(depth, '}')
    ctx~popLoop
    ctx~line(depth, exitLabel || ':;')
    if biasVar \== '' then if ctx~biasSince(biasFrom) then ctx~line(depth, '_rxCF.bias = ' || biasVar || ';')
    if traced then ctx~line(depth, 'rx::traceIndentSet(' || indentVar || ');')
    ctx~line(depth, '}')
    .RxCatchClauses~close(ctx, depth, catchState, label, .false)
    return
  end
  s~expect('END')
  if s~peek~kind == 'IDENT' then do
    suffix = s~next~text
    if label == '' | suffix \= label then s~fail('END name mismatch: ' || suffix)
  end
  if caseVar \== '' then ctx~line(depth, '}')
  ctx~popLoop
  ctx~line(depth, exitLabel || ':;')
  if biasVar \== '' then if ctx~biasSince(biasFrom) then ctx~line(depth, '_rxCF.bias = ' || biasVar || ';')
  if traced then ctx~line(depth, 'rx::traceIndentSet(' || indentVar || ');')
  ctx~line(depth, '}')
  s~separator
/* the END clause ahead (END [name]) */
::method endTrace private
  use arg ctx
  s = ctx~stream
  last = 0
  if s~lookAheadKind(1) == 'IDENT' then last = 1
  return ctx~traceClauseCode('traceClause', s~peek, s~lookAheadToken(last), s~lookAheadToken(last + 1))
::method whenBody private
  use arg ctx, depth
  s = ctx~stream
  if s~is('DO') & s~lookAheadText(1) == '<sep>' & \s~blockClausesAhead then do
    doToken = s~peek
    s~expect('DO')
    if ctx~hasMethod('TRACED') then if ctx~traced then ctx~line(depth, ctx~traceClauseCode('traceClause', doToken, doToken, s~peek) 'rx::traceIndent();')
    s~separator
    ctx~block(depth, .true, '', .false, 'rx::traceUnindent();')
  end
  else ctx~statement(depth)
::requires 'rules/ConditionList.cls'
::requires 'rules/CatchClauses.cls'
