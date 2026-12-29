/* THROW (RFE #31, trunk r13547+), as LanguageParser::raiseNew(true) parses it and RexxInstructionRaise::throwCondition
   runs it:

     THROW SYNTAX code | ERROR rc | FAILURE rc | USER name | HALT | LOSTDIGITS | NOMETHOD | NOSTRING | NOTREADY | NOVALUE
           [DESCRIPTION expr] [ADDITIONAL expr | ARRAY (expr, ...)]
     THROW PROPAGATE [DESCRIPTION expr] [ADDITIONAL expr | ARRAY (expr, ...)]

   The condition is raised in this activation (its CATCH clauses and SIGNAL ON traps; CALL ON never takes it) and,
   if nothing takes it, in its caller, and so on, as a SYNTAX error goes: no RETURN or EXIT (25.941). THROW SYNTAX is
   RAISE SYNTAX, with THROWN .true. THROW PROPAGATE throws the condition being handled (98.918 without one). THROW is
   not a reserved word: THROW = ..., THROW += ... are assignments. The activation has traps (RxStream
   methodBodySignals): the condition knows the activation that threw it (PROPAGATED). Native library lane only. */
::class RxStmtThrow public
::method accepts
  use arg ctx
  s = ctx~stream
  if \s~is('THROW') then return .false
  if wordpos(s~lookAheadOp(1), '= ~ ~~ [ :') > 0 then return .false
  return \.RxCompoundAssignmentOps~isSupported(s~lookAheadText(1))
::method emit
  use arg ctx, depth
  s = ctx~stream
  s~expect('THROW')
  if value('RX2CPP_HOST_API', , 'ENVIRONMENT') == '' then s~fail('THROW needs the native library lane')
  propagate = s~accept('PROPAGATE')
  condition = ''; rc = ''
  if \propagate then do
    if s~peek~kind \= 'IDENT' then s~fail('Error 20.937: Symbol expected after THROW keyword')
    condition = s~next~text
    conditions = 'SYNTAX ERROR FAILURE USER HALT LOSTDIGITS NOMETHOD NOSTRING NOTREADY NOVALUE'
    if wordpos(condition, conditions) = 0 then s~fail('Error 25.940: THROW must be followed by one of the keywords' conditions 'PROPAGATE; found "'condition'"')
    if wordpos(condition, 'SYNTAX ERROR FAILURE') > 0 then do
      t = s~peek
      if condition \== 'SYNTAX' & t~kind == 'OP' & wordpos(t~text, '+ -') > 0 then rc = .RxStmtRaise~signedCode(s)
      else if t~kind == 'NUMBER' | t~kind == 'INT' then do; s~next; rc = 'rx::Value::number(' || .RxQuote~cpp(t~text) || ')'; end
      else rc = .RxStmtRaise~constant(ctx, '35.1: Incorrect expression detected at ";"', 'Error 25.941: Unknown keyword on THROW instruction')
    end
    if condition == 'USER' then do
      condition = 'USER' .RxStmtRaise~userName(s)
    end
  end
  omitted = 'rx::Value::string(std::string())'
  if value('RX2CPP_HOST_API', , 'ENVIRONMENT') \== '' then omitted = 'rx::omittedArgument()'
  description = ''; additional = ''; items = ''; isArray = .false
  do while s~peek~kind \= 'SEP' & s~peek~kind \= 'EOF'
    option = s~peek~text
    if s~peek~kind \== 'IDENT' then option = ''
    select
      when option == 'DESCRIPTION' & description \== '' then s~fail('Error 25.908: Duplicate DESCRIPTION keyword found')
      when (option == 'ADDITIONAL' | option == 'ARRAY') & (additional \== '' | isArray) then s~fail('Error 25.909: Duplicate ADDITIONAL or ARRAY keyword found')
      when wordpos(option, 'DESCRIPTION ADDITIONAL ARRAY') = 0 then
        s~fail('Error 25.941: Unknown keyword on THROW instruction; found "' || s~peek~text || '"')
      otherwise nop
    end
    s~next
    select
      when option == 'DESCRIPTION' then description = .RxStmtRaise~constant(ctx, '35.938: Missing expression following DESCRIPTION keyword of a THROW instruction', 'Error 25.941: Unknown keyword on THROW instruction')
      when option == 'ADDITIONAL' then additional = .RxStmtRaise~constant(ctx, '35.939: Missing expression following ADDITIONAL keyword of a THROW instruction', 'Error 25.941: Unknown keyword on THROW instruction')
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
    end
  end
  s~separator
  arrayItems = items~strip('T', ' ')~strip('T', ',')
  if isArray then additional = 'rx::messageValue(rx::nativeArrayClass(), "OF", std::vector<rx::Value>{' || arrayItems || '}, false)'
  opt = 'std::optional<rx::Value>()'
  d = opt; if description \== '' then d = 'std::optional<rx::Value>(' || description || ')'
  a = opt; if additional \== '' then a = 'std::optional<rx::Value>(' || additional || ')'
  if propagate then do
    ctx~line(depth, '_rxTrap.throwPropagate(' || d || ', ' || a || ');')
    return
  end
  r = opt; if rc \== '' then r = 'std::optional<rx::Value>(' || rc || ')'
  ctx~line(depth, 'rx::throwCondition(' || .RxQuote~cpp(condition) || ', ' || r || ', ' || d || ', ' || a || ', &_rxTrap, _rxLine);')
::requires 'core/RxQuote.cls'
::requires 'rules/CompoundAssignmentOps.cls'
::requires 'rules/StmtRaise.cls'
