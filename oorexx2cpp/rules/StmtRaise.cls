/* RAISE, as LanguageParser::raiseNew parses it and RexxInstructionRaise / RexxActivation::raise run it:

     RAISE SYNTAX code | ERROR rc | FAILURE rc | USER name | HALT | LOSTDIGITS | NOMETHOD | NOSTRING | NOTREADY | NOVALUE
           [DESCRIPTION expr] [ADDITIONAL expr | ARRAY (expr, ...)] [RETURN [expr] | EXIT [expr]]
     RAISE PROPAGATE [DESCRIPTION expr] [ADDITIONAL expr | ARRAY (expr, ...)] [RETURN [expr] | EXIT [expr]]
                     (the condition being handled again, in the caller, with what is given replaced)

   SYNTAX is raised in this activation (its traps apply). Any other condition ends the activation - with the RETURN /
   EXIT value as its result - and is raised in the caller, which traps it or ignores it (without RETURN it is an EXIT:
   an internal routine's ends the whole method or routine and is raised in its caller) (rx::RaiseToCaller; the native
   library lane hands it to the interpreter so the interpreted caller sees the condition). The code of SYNTAX, ERROR
   and FAILURE, DESCRIPTION, ADDITIONAL, RETURN and EXIT take a constant expression (LanguageParser::parseConstantExpression):
   a string, a number, an environment symbol, or any expression in parentheses. */
::class RxStmtRaise public
::method accepts
  use arg ctx
  s = ctx~stream
  return s~is('RAISE') & wordpos(s~lookAheadOp(1), '= ~ ~~ [ :') = 0
::method emit
  use arg ctx, depth
  s = ctx~stream
  s~expect('RAISE')
  if s~peek~kind \= 'IDENT' then s~fail('Error 20.914: Symbol expected after RAISE keyword')
  condition = s~next~text
  propagate = condition == 'PROPAGATE'
  conditions = 'PROPAGATE SYNTAX ERROR FAILURE USER HALT LOSTDIGITS NOMETHOD NOSTRING NOTREADY NOVALUE'
  if wordpos(condition, conditions) = 0 then s~fail('Error 25.906: RAISE must be followed by one of the keywords ERROR, FAILURE, HALT, LOSTDIGITS, NOMETHOD, NOSTRING, NOTREADY, NOVALUE, PROPAGATE, SYNTAX, or USER; found "' || condition || '"')
  rc = ''
  if wordpos(condition, 'SYNTAX ERROR FAILURE') > 0 then do
    t = s~peek
    if condition \== 'SYNTAX' & t~kind == 'OP' & wordpos(t~text, '+ -') > 0 then rc = .RxStmtRaise~signedCode(s)
    else if t~kind == 'NUMBER' | t~kind == 'INT' then do; s~next; rc = 'rx::Value::number(' || .RxQuote~cpp(t~text) || ')'; end
    else rc = .RxStmtRaise~constant(ctx, '35.1: Incorrect expression detected at ";"')
  end
  if condition == 'USER' then do
    condition = 'USER' .RxStmtRaise~userName(s)
  end
  omitted = 'rx::Value::string(std::string())'
  if value('RX2CPP_HOST_API', , 'ENVIRONMENT') \== '' then omitted = 'rx::omittedArgument()'
  description = ''; additional = ''; items = ''; isArray = .false; raiseResult = ''; hasResult = .false; returnForm = .false; exitKeyword = .false
  do while s~peek~kind \= 'SEP' & s~peek~kind \= 'EOF'
    if s~peek~kind \== 'IDENT' then .RxStmtRaise~unknownOption(s)
    option = s~peek~text
    select
      when option == 'DESCRIPTION' & description \== '' then s~fail('Error 25.908: Duplicate DESCRIPTION keyword found')
      when (option == 'ADDITIONAL' | option == 'ARRAY') & (additional \== '' | isArray) then s~fail('Error 25.909: Duplicate ADDITIONAL or ARRAY keyword found')
      when (option == 'RETURN' | option == 'EXIT') & (returnForm | exitKeyword) then s~fail('Error 25.911: Duplicate RETURN or EXIT keyword found')
      otherwise nop
    end
    s~next
    select
      when option == 'DESCRIPTION' then description = .RxStmtRaise~constant(ctx, '35.922: Missing expression following DESCRIPTION keyword of a RAISE instruction')
      when option == 'ADDITIONAL' then additional = .RxStmtRaise~constant(ctx, '35.923: Missing expression following ADDITIONAL keyword of a RAISE instruction')
      when option == 'ARRAY' then do
        isArray = .true
        if \s~is('(') then s~fail('Error 35.924: Missing "(" on expression list of the ARRAY keyword')
        s~expect('(')
        do while \s~is(')')
          if s~is(',') then items = items || omitted || ', '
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
          raiseResult = .RxStmtRaise~constant(ctx, '')
        end
      end
      otherwise do; s~position(s~cursorIndex - 1); .RxStmtRaise~unknownOption(s); end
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
  if propagate then do
    /* (evaluated in this order whatever the clause's order is, and then the active condition is looked for: 98.918) */
    code = '{ const std::optional<rx::Value> _rxD = ' || .RxStmtRaise~optional(description) || '; std::optional<rx::Value> _rxA = '
    if isArray then code = code || .RxStmtRaise~optional('rx::messageValue(rx::nativeArrayClass(), "OF", std::vector<rx::Value>{' || arrayItems || '}, false)')
    else code = code || .RxStmtRaise~optional(additional)
    code = code || '; '
    if isArray & traced then code = code || 'rx::traceKeywordResult("ARRAY", *_rxA, ' || ctx~traceDepth || '); '
    code = code || 'const std::optional<rx::Value> _rxR = ' || .RxStmtRaise~optional(raiseResult) || '; '
    trapped = .false
    if ctx~current~hasMethod('TRAPPED') then trapped = ctx~current~trapped
    if trapped then code = code || '_rxTrap.propagate(_rxD, _rxA, _rxR, ' || word('false true', returnForm + 1) || ', ' || word('false true', exitKeyword + 1) || '); }'
    /* (a method or routine that traps nothing never has a condition) */
    else code = code || '(void)_rxD; (void)_rxA; (void)_rxR; rx::raiseSyntaxCode(rx::Value::number("98.918"), {}); }'
    ctx~line(depth, code)
    return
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
::method optional class
  use arg code
  if code == '' then return 'std::optional<rx::Value>()'
  return 'std::optional<rx::Value>(' || code || ')'
/* An operand (LanguageParser::parseConstantExpression): a string, a constant symbol (a number, an environment symbol) or an
   expression in parentheses; it ends there, whatever follows is the next keyword. missing: the error when there is none. */
::method constant class
  use arg ctx, missing, unknown = 'Error 25.907: Unknown keyword on RAISE instruction'
  s = ctx~stream
  t = s~peek
  if t~kind == 'SEP' | t~kind == 'EOF' then s~fail('Error' missing)
  /* (in parentheses: any expression, or a list, which is an array: RxExprAtom) */
  if \s~is('('), wordpos(t~kind, 'STRING NUMBER INT DOTIDENT') = 0 then s~fail('Error 35.1: Incorrect expression detected at "' || t~text || '"')
  /* (a string or symbol right before a parenthesis is no function call here) */
  if \s~is('(') & s~lookAheadOp(1) == '(' then do; s~next; s~fail(unknown || '; found "("'); end
  return ctx~atomExpr~parse(ctx)
/* USER name: any symbol, a constant one too (LanguageParser::raiseNew) */
::method userName class
  use arg s
  t = s~peek
  if wordpos(t~kind, 'IDENT NUMBER INT DOTIDENT') = 0 then s~fail('Error 20.915: Symbol expected after USER keyword')
  s~next
  if t~kind == 'DOTIDENT' then return '.' || t~text
  return t~text~upper
::method unknownOption class
  use arg s
  s~fail('Error 25.907: Unknown keyword on RAISE instruction; found "' || s~peek~text || '"')
::requires 'core/RxQuote.cls'
