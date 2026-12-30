/* CATCH clauses of DO, LOOP and SELECT (RFE #31, ooRexx trunk r13514; LanguageParser and RexxActivation as
   committed there):

     DO ... | LOOP ... | SELECT ...
       instructions
     [CATCH [variable =] condition [code] [, condition [code]]...
       instructions]...
     END [name]

   open emits, before the block's own code, the block's rx::CatchBlock (registered on the activation's traps: the
   conditions its clauses name are taken by it, ahead of the activation's SIGNAL ON and CALL ON) and a C++ try that
   covers the whole block, loop control and SELECT CASE included. close, once the block's own code is emitted, takes a
   condition that reached the try (CatchBlock::take: the first clause that names it; the condition information set,
   CONDITION('I') = CATCH; the block ended), then parses the clauses, each run when it took the condition, then END.
   LEAVE / ITERATE of the block itself from a clause: 28.6 / 28.7 when it runs, as interpreted.
   Claude (Opus 5.5), 2026-11-19. */
::class RxCatchClauses public
/* Before a DO / SELECT block (the stream at its keyword): its clauses' frame and try, or .nil when it has none. */
::method open class
  use arg ctx, depth
  s = ctx~stream
  clauses = s~catchClausesAhead
  finallyLine = s~finallyAhead
  if clauses~items = 0 & finallyLine = 0 then return .nil
  if \ctx~hasMethod('ENTERFINALLY') & finallyLine > 0 then s~fail('FINALLY clauses are not supported by this compiler lane yet')
  id = ctx~label
  state = .directory~new
  state~id = id
  state~line = s~peek~line
  state~hasCatch = clauses~items > 0
  state~finallyLine = finallyLine
  state~blockAt = s~cursorIndex
  offset = 0
  if ctx~hasMethod('LINEOFFSET') then offset = ctx~lineOffset
  state~line = state~line + offset
  /* TRACE: the block's indentation (DoBlock::getIndent), for its clauses and its END */
  state~indentVar = '_rxTI' || id
  state~from = ctx~current~instructions~items   /* (the block's code is what comes after) */
  if self~traced(ctx) then ctx~line(depth, 'const int ' || state~indentVar || ' = rx::traceIndentNow();')
  /* untraced: what the ends of loops took off the indentation (rx::CodeFrame::bias) is given back in the clauses */
  state~biasVar = ''
  if \self~traced(ctx) & ctx~hasMethod('KEEPSFRAME') then if ctx~keepsFrame then do
    state~biasVar = '_rxTC' || id
    ctx~line(depth, 'const int ' || state~biasVar || ' = _rxCF.bias; (void)' || state~biasVar || ';')
  end
  if finallyLine > 0 then do
    state~finallyLine = finallyLine + offset
    /* the block and its CATCH clauses go here, once its FINALLY clause is compiled before them (close) */
    ctx~line(depth, '{')
    state~mark = ctx~current~instructionCount
  end
  if state~hasCatch then do
    ctx~line(depth, '{ rx::CatchBlock _rxCatch' || id || '(_rxTrap, vars, ' || self~spec(s, clauses) || ');')
    ctx~line(depth, 'std::shared_ptr<rx::ObjectDispatch> _rxCatchObj' || id || '; int _rxCaught' || id || ' = -1; (void)_rxCaught' || id || ';')
    ctx~line(depth, 'try {')
  end
  return state
/* The clause conditions as C++: {{rx::CatchCondition{name, code, codeVariable}, ...}, ...} */
::method spec class
  use arg s, clauses
  out = '{'
  do c = 1 to clauses~items
    if c > 1 then out = out || ', '
    out = out || '{'
    conds = clauses[c]
    do k = 1 to conds~items
      toks = conds[k]
      name = toks[1]~text~upper
      at = 2
      if name == 'USER' & toks~items >= 2 then do
        name = 'USER' toks[2]~text~upper
        at = 3
      end
      code = ''; codeVar = ''
      if at <= toks~items then do
        sign = ''
        if toks[at]~kind == 'OP' & wordpos(toks[at]~text, '+ -') > 0 & at < toks~items then do
          sign = toks[at]~text
          if sign == '+' then sign = ''
          at = at + 1
        end
        t = toks[at]
        if t~kind == 'IDENT' & sign == '' then codeVar = t~text~upper
        else code = sign || t~text
      end
      if k > 1 then out = out || ', '
      out = out || 'rx::CatchCondition{' || .RxQuote~cpp(name) || ', ' || .RxQuote~cpp(code) || ', ' || .RxQuote~cpp(codeVar) || '}'
    end
    out = out || '}'
  end
  return out || '}'
/* After the block's own code: the try closed, the clauses parsed and emitted, END [name]. */
::method close class
  use arg ctx, depth, state, label, isLoop
  s = ctx~stream
  id = state~id
  if state~hasCatch then self~catchClauses(ctx, depth, state, label, isLoop)
  if state~finallyLine > 0 then self~finallyClause(ctx, depth, state)
  endToken = s~peek
  s~expect('END')
  if s~peek~kind == 'IDENT' then do
    suffix = s~next~text
    if label == '' | suffix \= label then s~fail('END control name mismatch: ' || suffix)
  end
  /* TRACE A, R (RexxInstructionCatch, RexxInstructionFinally, RexxActivation::endFinally): the END, at the block's depth,
     when the body has run (a loop: after each pass; a DO or SELECT: unless the FINALLY clause runs then), when a CATCH
     clause's code has run (unless the FINALLY clause runs then), and when the FINALLY clause's code has run */
  if self~traced(ctx) then do
    endCode = 'rx::traceIndentSet(' || state~indentVar || ');' ctx~traceClauseCode('traceClause', endToken, s~previous, s~peek)
    code = ctx~current~instructions
    do i = state~from + 1 to code~items
      select
        when code[i] == '/*RX2CPP:ENDTRACE-BODY*/' then do
          if isLoop | state~finallyLine = 0 then code[i] = endCode
          else code[i] = ''
        end
        when code[i] == '/*RX2CPP:ENDTRACE-CLAUSE*/' then do
          if state~finallyLine = 0 then code[i] = endCode
          else code[i] = ''
        end
        when code[i] == '/*RX2CPP:ENDTRACE*/' then code[i] = endCode
        otherwise nop
      end
    end
  end
  s~separator
  if state~finallyLine > 0 then ctx~line(depth, '}')
/* The CATCH clauses: the try closed, the condition taken, each clause run when it took it. */
::method traced class private
  use arg ctx
  if \ctx~hasMethod('TRACED') then return .false
  return ctx~traced
::method catchClauses class private
  use arg ctx, depth, state, label, isLoop
  s = ctx~stream
  traced = self~traced(ctx)
  id = state~id
  ctx~line(depth, '} catch (const rx::SignalJump &) { throw; } catch (const rx::MethodExit &) { throw; } catch (...) {')
  ctx~line(depth + 1, '_rxCaught' || id || ' = _rxCatch' || id || '.take(std::current_exception(), _rxLine, _rxCatchObj' || id || ');')
  ctx~line(depth + 1, 'if (_rxCaught' || id || ' < 0) throw;')
  ctx~line(depth, '}')
  ctx~line(depth, '_rxCatch' || id || '.end();')
  /* LEAVE / ITERATE of this block from one of its clauses: 28.6 / 28.7 (the line of the block instruction) */
  ctx~pushLoop(label, 'ERROR 28.7' state~line, 'ERROR 28.6' state~line, isLoop)
  clause = 0
  do while s~atCatch
    catchToken = s~next
    variable = ''
    if (s~peek~kind == 'IDENT' | s~peek~kind == 'NUMBER' | s~is('.')) & s~lookAheadKind(1) == 'OP' & s~lookAheadText(1) == '=' then do
      t = s~next
      if t~kind == 'NUMBER' then s~fail('Error 31.2: Variable symbol must not start with a number; found "' || t~text || '"')
      if t~text~left(1) == '.' then s~fail('Error 31.3: Variable symbol must not start with a "."; found "' || t~text || '"')
      variable = t~text~upper
      s~next
      if s~peek~kind == 'SEP' | s~peek~kind == 'EOF' then s~fail('Error 20.936: Condition expected after "=" in a CATCH clause')
    end
    /* the conditions were read by the look-ahead (spec); here they are checked: name [code] {, name [code]} */
    do forever
      t = s~next
      name = t~text~upper
      if t~kind \== 'IDENT' | wordpos(name, 'ANY ERROR FAILURE HALT LOSTDIGITS NOMETHOD NOSTRING NOTREADY NOVALUE SYNTAX USER') = 0 then
        s~fail('Error 25.939: Unknown condition in a CATCH clause; found "' || t~text || '"')
      if name == 'USER' then do
        if s~peek~kind \== 'IDENT' then s~fail('Error 20.936: Symbol expected after USER in a CATCH clause')
        s~next
      end
      /* an optional code: a number, a literal string, a simple symbol, a signed number */
      if s~peek~kind \= 'SEP' & s~peek~kind \= 'EOF' & \(s~peek~kind == 'OP' & s~peek~text == ',') then do
        if s~peek~kind == 'OP' & wordpos(s~peek~text, '+ -') > 0 then s~next
        s~next
      end
      if \(s~peek~kind == 'OP' & s~peek~text == ',') then leave
      s~next
    end
    catchTrace = ''
    if traced then catchTrace = ctx~traceClauseCode('traceClause', catchToken, s~previous, s~peek)
    s~separator
    ctx~line(depth, 'if (_rxCaught' || id || ' == ' || clause || ') {')
    /* (TRACE A, R: the clause that took the condition, before its variable is set: RexxActivation, catch) */
    if state~biasVar \== '' then if ctx~biasSince(state~from) then ctx~line(depth + 1, '_rxCF.bias = ' || state~biasVar || ';')
    if traced then ctx~line(depth + 1, 'rx::traceIndentSet(' || state~indentVar || ');' catchTrace 'rx::traceIndentSet(' || state~indentVar || ' + 1);')
    if variable \== '' then
      ctx~line(depth + 1, .RxCompoundSymbols~store(variable, 'rx::CatchBlock::copyOf(_rxCatchObj' || id || ')') .RxNative~invalidate(variable))
    s~skipSeparators
    if ctx~hasMethod('TRACEBY') then ctx~traceBy(1)   /* (a CATCH clause's instructions are traced at the block's depth) */
    do while s~peek~kind \= 'EOF' & \s~atEnd & \s~atBlockClause & \s~is('::')
      ctx~statement(depth + 1)
      s~skipSeparators
    end
    if ctx~hasMethod('TRACEBY') then ctx~traceBy(-1)
    if traced then ctx~line(depth + 1, '/*RX2CPP:ENDTRACE-CLAUSE*/')
    ctx~line(depth, '}')
    clause = clause + 1
  end
  ctx~popLoop
  ctx~line(depth, '}')
/* The FINALLY clause: its code compiled into a lambda that comes before the block (and its CATCH clauses), which run
   inside a try with rx::FinallyClause declared before it. */
::method finallyClause class private
  use arg ctx, depth, state
  s = ctx~stream
  id = state~id
  line = state~finallyLine
  if \s~atFinally then s~fail('FINALLY expected')
  /* a FORWARD without CONTINUE ends the method at once: not in a block with a FINALLY clause (99.952) */
  forward = ctx~forwardSince(state~blockAt)
  if forward \= 0 then s~fail('Error 99.952: FORWARD without CONTINUE on line' forward 'must not be in a block with a FINALLY clause.')
  finallyToken = s~next
  /* (TRACE A, R: the clause when its code starts, RexxActivation::startFinally; the END when that code has run) */
  traced = self~traced(ctx)
  if traced then do
    /* (an instruction on its line follows a separator the lexer put after FINALLY: the keyword alone) */
    if s~lookAheadToken(1)~line == finallyToken~line & s~lookAheadKind(1) \== 'SEP' then finallyTrace = ctx~traceKeywordCode(finallyToken)
    else finallyTrace = ctx~traceClauseCode('traceClause', finallyToken, finallyToken, s~peek)
  end
  s~skipSeparators
  block = ctx~current~takeInstructions(state~mark)
  ctx~line(depth, 'auto _rxFinallyCode' || id || ' = [&]() -> std::optional<rx::Value> {')
  if state~biasVar \== '' then if ctx~biasSince(state~from) then ctx~line(depth + 1, '_rxCF.bias = ' || state~biasVar || ';')
  if traced then ctx~line(depth + 1, 'rx::traceIndentSet(' || state~indentVar || ');' finallyTrace 'rx::traceIndentSet(' || state~indentVar || ' + 1);')
  ctx~enterFinally(line)
  do while s~peek~kind \= 'EOF' & \s~atEnd & \s~is('::')
    if s~atBlockClause then s~fail('Error 10.15: A CATCH or FINALLY clause must not follow the FINALLY clause on line' line || '.')
    if ctx~hasMethod('TRACEBY') then ctx~traceBy(1)
    ctx~statement(depth + 1)
    if ctx~hasMethod('TRACEBY') then ctx~traceBy(-1)
    s~skipSeparators
  end
  ctx~leaveFinally
  if traced then ctx~line(depth + 1, '/*RX2CPP:ENDTRACE*/')
  ctx~line(depth, 'return std::nullopt; };')
  ctx~line(depth, 'rx::FinallyClause<decltype(_rxFinallyCode' || id || ')> _rxFinally' || id || '(_rxFinallyCode' || id || ', ' || line || ', &_rxTrap, _rxLine);')
  ctx~line(depth, 'try {')
  do l over block
    ctx~current~addRaw(l)
  end
  ctx~line(depth, '} catch (...) { _rxFinally' || id || '.caught(std::current_exception()); }')
  ctx~line(depth, '_rxFinally' || id || '.end();')
::requires 'core/RxQuote.cls'
::requires 'rules/CompoundSymbols.cls'
::requires 'rules/RxNative.cls'
