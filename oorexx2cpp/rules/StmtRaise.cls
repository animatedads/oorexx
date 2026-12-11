/* RAISE, as LanguageParser::raiseNew parses it and RexxInstructionRaise / RexxActivation::raise run it:

     RAISE SYNTAX code | ERROR rc | FAILURE rc | USER name | HALT | LOSTDIGITS | NOMETHOD | NOSTRING | NOTREADY | NOVALUE
           [DESCRIPTION expr] [ADDITIONAL expr | ARRAY (expr, ...)] [RETURN [expr] | EXIT [expr]]
     RAISE PROPAGATE (in a trap handler)

   SYNTAX is raised in this activation (its traps apply). Any other condition ends the activation - with the RETURN /
   EXIT value as its result - and is raised in the caller, which traps it or ignores it (without RETURN it is an EXIT:
   an internal routine's ends the whole method or routine and is raised in its caller) (rx::RaiseToCaller; the native
   library lane hands it to the interpreter so the interpreted caller sees the condition). The code of SYNTAX, ERROR
   and FAILURE may be any expression (a literal 40.12, or (num)). */
::class RxStmtRaise public
::method accepts
  use arg ctx
  s = ctx~stream
  return s~is('RAISE') & wordpos(s~lookAheadOp(1), '= ~ ~~ [ :') = 0
::method emit
  use arg ctx, depth
  .local['RX2CPP.CLAUSEWORDS'] = 'ARRAY ADDITIONAL DESCRIPTION RETURN EXIT'   /* keywords of this clause end its expressions */
  s = ctx~stream
  s~expect('RAISE')
  /* RAISE PROPAGATE in a compiled trap handler: the trapped condition again, to the caller. */
  if s~accept('PROPAGATE') then do
    trapped = .false
    if ctx~current~hasMethod('TRAPPED') then trapped = ctx~current~trapped
    if \trapped then s~fail('RAISE PROPAGATE needs a SIGNAL ON trap in this method')
    ctx~line(depth, '_rxTrap.propagate();')
    s~separator
    return
  end
  if s~peek~kind \= 'IDENT' then s~fail('RAISE: a condition name is expected')
  condition = s~next~text
  conditions = 'SYNTAX ERROR FAILURE USER HALT LOSTDIGITS NOMETHOD NOSTRING NOTREADY NOVALUE'
  if wordpos(condition, conditions) = 0 then s~fail('RAISE: unknown condition ' || condition)
  rc = ''
  if wordpos(condition, 'SYNTAX ERROR FAILURE') > 0 then do
    t = s~peek
    if condition \== 'SYNTAX' & t~kind == 'OP' & wordpos(t~text, '+ -') > 0 then rc = .RxStmtRaise~signedCode(s)
    else if t~kind == 'NUMBER' | t~kind == 'INT' then do; s~next; rc = 'rx::Value::number(' || .RxQuote~cpp(t~text) || ')'; end
    else rc = ctx~logicalExpr~parse(ctx)
  end
  if condition == 'USER' then do
    if s~peek~kind \= 'IDENT' then s~fail('RAISE USER needs a condition name')
    condition = 'USER' s~next~text
  end
  description = ''; additional = ''; items = ''; isArray = .false; raiseResult = ''; hasResult = .false; returnForm = .false; exitKeyword = .false
  do while s~peek~kind \= 'SEP' & s~peek~kind \= 'EOF'
    option = s~next~text
    select
      when option == 'DESCRIPTION' then description = ctx~logicalExpr~parse(ctx)
      when option == 'ADDITIONAL' then additional = ctx~logicalExpr~parse(ctx)
      when option == 'ARRAY' then do
        isArray = .true
        s~expect('(')
        do while \s~is(')')
          if s~is(',') then items = items || 'rx::Value::string(std::string()), '
          else items = items || ctx~logicalExpr~parse(ctx) || ', '
          if \s~accept(',') then leave
        end
        s~expect(')')
      end
      when option == 'RETURN' | option == 'EXIT' then do
        if ctx~hasMethod('CHECKFINALLYEXIT') then ctx~checkFinallyExit('RAISE')
        returnForm = option == 'RETURN'
        exitKeyword = option == 'EXIT'
        if s~peek~kind \= 'SEP' & s~peek~kind \= 'EOF' then do
          hasResult = .true
          raiseResult = ctx~logicalExpr~parse(ctx)
        end
      end
      otherwise s~fail('RAISE: unexpected ' || option)
    end
  end
  s~separator
  arrayItems = items~strip('T', ' ')~strip('T', ',')
  /* TRACE R (RexxInstructionRaise): the code (keyword: the condition), DESCRIPTION, ARRAY (the array) or ADDITIONAL,
     RESULT, each as a keyword result, in that order */
  traced = .false
  if ctx~hasMethod('TRACED') then traced = ctx~traced
  if traced then do
    d = ctx~traceDepth
    if rc \== '' then rc = 'rx::tracedKeyword(' || .RxQuote~cpp(condition) || ', ' || rc || ', ' || d || ')'
    if description \== '' then description = 'rx::tracedKeyword("DESCRIPTION", ' || description || ', ' || d || ')'
    if additional \== '' then additional = 'rx::tracedKeyword("ADDITIONAL", ' || additional || ', ' || d || ')'
    if hasResult then raiseResult = 'rx::tracedKeyword("RESULT", ' || raiseResult || ', ' || d || ')'
  end
  if condition == 'SYNTAX' then do
    if isArray then args = 'std::vector<rx::Value>{' || arrayItems || '}'
    else if additional \== '' then args = 'rx::additionalItems(' || additional || ')'
    else args = 'std::vector<rx::Value>{}'
    /* (the RAISE's line: a RAISE without RETURN in an internal routine is taken at the top level, POSITION is still here) */
    raiseLine = .local['RX2CPP.CLAUSELINE']
    if raiseLine == .nil then raiseLine = 0
    if traced then do
      /* (in order: the code, then the additional information) */
      arrayTrace = ''
      if isArray then arrayTrace = ' rx::traceKeywordResult("ARRAY", rx::Value::string("an Array"), ' || ctx~traceDepth || ');'
      ctx~line(depth, '{ const rx::Value _rxRc = ' || rc || '; auto _rxArgs = ' || args || ';' || arrayTrace || -
        ' rx::raiseSyntaxCode(_rxRc, std::move(_rxArgs), ' || word('true false', returnForm + 1) || ', ' || raiseLine || '); }')
      return
    end
    ctx~line(depth, 'rx::raiseSyntaxCode(' || rc || ', ' || args || ', ' || word('true false', returnForm + 1) || ', ' || raiseLine || ');')
    return
  end
  if value('RX2CPP_HOST_API', , 'ENVIRONMENT') == '' then s~fail('RAISE ' || condition || ' needs the native library lane')
  code = '{ rx::RaiseToCaller _rxRaise; _rxRaise.name = ' || .RxQuote~cpp(condition) || '; '
  if rc \== '' then code = code || '_rxRaise.rc = ' || rc || '; '
  if description \== '' then code = code || '_rxRaise.description = ' || description || '; '
  if isArray then do
    code = code || '_rxRaise.additional = rx::messageValue(rx::nativeArrayClass(), "OF", std::vector<rx::Value>{' || arrayItems || '}, false); '
    if traced then code = code || 'rx::traceKeywordResult("ARRAY", _rxRaise.additional, ' || ctx~traceDepth || '); '
  end
  else if additional \== '' then code = code || '_rxRaise.additional = ' || additional || '; '
  if hasResult then code = code || '_rxRaise.result = ' || raiseResult || '; '
  /* without RETURN the raise is an EXIT: from an internal routine it ends the method or routine (raiseExit) */
  if \returnForm then code = code || '_rxRaise.exitForm = true; '
  /* (RAISE ... EXIT written: an internal routine's must not leave a FINALLY clause of its caller, 98.953 RAISE) */
  if exitKeyword then code = code || '_rxRaise.exitKeyword = true; rx::finallyBodyCheck("RAISE"); '
  /* an untrapped HALT / NOMETHOD becomes its error here, with the blocks active (trunk r13762, bug #2202) */
  if condition == 'HALT' | condition == 'NOMETHOD' then code = code || 'rx::raiseBecomesError(_rxRaise); '
  ctx~line(depth, code || 'throw _rxRaise; }')
/* RAISE / THROW ERROR | FAILURE with a signed number (feature request #892, trunk r13681; LanguageParser::raiseNew, as
   catchNew): the sign must be right before a constant symbol that is a number (anything else is 35.1), and the code
   is the sign and the number as written ("-03" stays "-03"; a plus sign is dropped), so that THROW ERROR -3 is caught
   by CATCH ERROR -3. Returns the C++ value of the code. */
::method signedCode class
  use arg s
  sign = s~next~text
  if sign == '+' then sign = ''
  n = s~peek
  if n~kind \== 'NUMBER' & n~kind \== 'INT' then s~fail('Error 35.1: Incorrect expression detected at "' || n~text || '"')
  s~next
  return 'rx::Value::string(' || .RxQuote~cpp(sign || n~text) || ')'
::requires 'core/RxQuote.cls'
