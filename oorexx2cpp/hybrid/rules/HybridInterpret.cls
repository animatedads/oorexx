/* INTERPRET expression in a compiled method or routine: the string runs in the interpreter with this activation's
   variables, arguments, NUMERIC settings and SELF (see rx::interpretInActivation); a RETURN or EXIT in it ends this
   activation. */
::class RxHybridInterpret public
::method accepts
  use arg ctx
  s = ctx~stream
  if s~peek~kind \= 'IDENT' | s~peek~text \== 'INTERPRET' then return .false
  /* INTERPRET = ... is an assignment, INTERPRET~x a message, INTERPRET: a label */
  return s~lookAheadText(1) \== '=' & s~lookAheadText(1) \== '~' & s~lookAheadText(1) \== ':'
::method emit
  use arg ctx
  s = ctx~stream
  s~expect('INTERPRET')
  if s~peek~kind == 'SEP' | s~peek~kind == 'EOF' then s~fail('INTERPRET requires an expression')
  /* a loop that ran in the interpreter goes on at this clause: with the string it evaluated there (RxLoopRoll) */
  resume = .local['RX2CPP.ROLLED']
  .local~remove('RX2CPP.ROLLED')
  expr = ctx~logicalExpr~parse(ctx)
  if resume \== .nil then do
    parse var resume suffix number
    expr = '(_rxRe' || suffix '==' number '? (_rxRe' || suffix '= 0, rx::Value(_rxRoll' || suffix || '.string)) : rx::Value(' || expr || '))'
  end
  /* in a FINALLY clause (RFE #31) a RETURN, EXIT, RAISE ... RETURN / EXIT or SIGNAL of the code would leave the clause:
     98.953 (RexxActivation::checkFinallyExit). The string runs in a FINALLY clause of the helper, so the interpreter
     names the instruction when it runs (rx::interpretInActivation, finallyLine); `leave` is for an interpreter without
     FINALLY, where the code's RETURN or EXIT comes back as a value: RETURN */
  leave = 'return *_rxInterpreted;'
  finallyLine = 0
  if ctx~hasMethod('FINALLYLINE') then finallyLine = ctx~finallyLine
  /* (a RETURN or EXIT without a value comes back as rx::noResult(), which marks the thread's noResultPending: the value
     is dropped here, so the mark is too, or the internal call whose CATCH takes the error reports 44.1 for its result) */
  if finallyLine \= 0 then leave = '{ rx::noResultPending() = false; throw rx::finallyExitError("RETURN", ' || finallyLine || '); }'
  /* the method's labels, for a SIGNAL ON in the string (rx::applyInterpretTraps) and for CALL / SIGNAL to them
     (rx::InterpretCall); only with trap settings to change */
  table = ''
  labelArg = ''
  exits = .false
  callCode = ''
  method = ctx~current
  if method~hasMethod('LABELS') & method~hasMethod('TRAPPED') then if method~trapped then do
    do name over method~labels~allIndexes
      if table \== '' then table = table || ', '
      table = table || '{' || .RxQuote~cpp(name) || ', ' || method~labels[name] || '}'
    end
    table = 'static const rx::InterpretLabels _rxIL{' || table || '}; '
    labelArg = ', &_rxIL'
    /* every label is an internal routine here (RxStream~methodBodyCalls): the string's CALL runs it as a CALL written
       in the method would (HybridFunctionCall~internalCall): SIGL the INTERPRET's line, NUMERIC given back, the
       activation's traps inherited, a PROCEDURE pool; an EXIT comes back as rx::MethodExit */
    if method~hasMethod('HASINTERNALCALLS') then if method~hasInternalCalls then do
      callCode = self~callback(method, ctx~traceDepth)
      labelArg = ', &_rxIL, &_rxIC, _rxLine'
      exits = .true
    end
  end
  /* the arguments after the string's: labels, calls, line, the FINALLY clause's line, the exit door, the clause
     boundary */
  labelPart = 'nullptr'; callPart = 'nullptr'; linePart = '0'; exitPart = 'nullptr'; boundaryPart = 'nullptr'
  if labelArg \== '' then labelPart = '&_rxIL'
  if exits then do; callPart = '&_rxIC'; linePart = '_rxLine'; end
  /* An EXIT in the string, in a method with internal routines: this may be one of them, and EXIT leaves the whole method
     (rx::InterpretExit; the same code as an EXIT written here, StmtExit). Elsewhere EXIT and RETURN are one. */
  exitCode = ''
  if exits & finallyLine = 0 then do
    exitPart = '&_rxIX'
    table = table || 'rx::InterpretExit _rxIX; '
    exitCode = ' if (_rxIX.exited) { if (!_rxInternal) { if (_rxIX.value) return *_rxIX.value; return rx::noResult(); } rx::finallyBodyCheck("EXIT"); if (_rxExitByReturn) { _rxExitPending.emplace(std::move(_rxIX.value)); return rx::Value::string(std::string()); } throw rx::MethodExit{std::move(_rxIX.value)}; }'
  end
  /* CALL ON in force here: a condition its trap takes in the string calls the handler at the string's own clause
     boundary (RexxActivation::processTraps), not after the string: _rxCallOn, run from the helper (rx::interpretCallback) */
  if method~hasMethod('CALLON') then if method~callOn then do
    table = table || 'const std::function<void()> _rxIB = [&] { _rxCallOn(' || ctx~traceDepth || '); }; '
    boundaryPart = '&_rxIB'
  end
  labelArg = ', ' || labelPart || ', ' || callPart || ', ' || linePart || ', ' || finallyLine || ', ' || exitPart || ', ' || boundaryPart
  /* (the clause's line and trace depth: TRACE of a command that fails in the string shows them) */
  labelArg = labelArg || ', ' || .local['RX2CPP.CLAUSELINE'] || ', ' || ctx~traceDepth
  /* what SOURCELINE and .CONTEXT~NAME, ~PACKAGE, ~EXECUTABLE in the string answer (rx::InterpretSite) */
  if value('RX2CPP_HOST_API', , 'ENVIRONMENT') \== '' & ctx~hasMethod('SOURCENAME') then if ctx~sourceName \== '' then do
    path = .RxExprAtom~filePath
    if path == '' then path = 'nullptr'
    else path = .RxQuote~cpp(path)
    table = table || 'const auto _rxIQ = [&]() -> rx::Value { return RX_ENV_SPECIAL("CONTEXT", ' || .RxExprAtom~contextOf(ctx, 'STRING') || '); }; ' || -
            'const rx::InterpretSite _rxIW(_rxIQ, &rx::sourceLineBif, &rx2cpp::sourceLines, ' || .RxHybridFunctionCall~sourceFileId(ctx~sourceName) || ', ' || path || '); '
    labelArg = labelArg || ', nullptr, &_rxIW'
  end
  ctx~current~addInstruction('{ ' || table || callCode || 'std::optional<rx::Value> _rxInterpreted = rx::interpretInActivation(vars, ' || expr || ', arguments' || labelArg || ');' || exitCode || ' if (_rxInterpreted)' leave '}')
  s~separator
/* const rx::InterpretCall _rxIC: run the internal routine at entry k with the arguments the string gave */
::method callback
  use arg method, traceDepth = 0
  run = '[&](rx::Variables &_rxTv) -> rx::Value { rx::FlagScope _rxFs(_rxExitByReturn, true); '
  if value('RX2CPP_HOST_API', , 'ENVIRONMENT') \== '' then
    run = run || 'try { return _rxBody(_rxE, _rxIa, _rxTv, true); } catch (const rx::RaiseToCaller &_rxR) { ' || -
          'if (_rxR.becomesError && !_rxTrap.internal) rx::untrappedRaiseError(_rxR); if (_rxR.exitForm || _rxR.delivered) throw; ' || -
          'rx::noResultPending() = false; auto _rxV = rx::raisedInCaller(_rxR); return _rxV ? *_rxV : rx::noResult(); } }'
  else run = run || 'return _rxBody(_rxE, _rxIa, _rxTv, true); }'
  code = 'const rx::InterpretCall _rxIC = [&](int _rxE, const std::vector<std::optional<rx::Value>> &_rxIa) -> std::optional<rx::Value> { '
  code = code || 'rx::set(vars, "SIGL", rx::Value::string(std::to_string(_rxLine))); '
  code = code || 'const rx::ActivationNumeric _rxSavedNumeric = vars.numeric; rx::noResultPending() = false; rx::InternalCallClock _rxClock(' || traceDepth || '); '
  code = code || 'const auto _rxKept = rx::keepSlots(_rxL); (void)_rxKept; rx::MethodTraps::inheritNext() = &_rxTrap; '
  code = code || 'auto _rxRun = ' || run || '; rx::Value _rxIr = rx::Value::string(std::string()); switch (_rxE) { '
  calls = method~internalCalls
  do name over calls~allIndexes
    info = calls[name]
    if \info~isA(.directory) then iterate
    if \info~procedure then iterate
    names = ''
    do n over info~expose
      if names \== '' then names = names || ', '
      names = names || .RxQuote~cpp(n)
    end
    code = code || 'case ' || method~labels[name] || ': { static const rx::ExposeTable _rxProcExposed{' || names || '}; '
    code = code || 'rx::Variables _rxProcVars(vars, _rxProcExposed); rx::Frame<std::remove_reference_t<decltype(_rxL)>::size> _rxProcF(_rxProcVars, _rxFN); const rx::NumericScope _rxProcNumeric(_rxProcVars.numeric); '
    code = code || '_rxIr = _rxRun(_rxProcVars); break; } '
  end
  code = code || 'default: _rxIr = _rxRun(vars); } '
  code = code || 'if (_rxExitPending) { std::optional<rx::Value> _rxX = *_rxExitPending; _rxExitPending.reset(); rx::noResultPending() = false; '
  code = code || 'vars.numeric = _rxSavedNumeric; throw rx::MethodExit{_rxX}; } '
  code = code || 'const bool _rxNone = std::exchange(rx::noResultPending(), false); vars.numeric = _rxSavedNumeric; '
  code = code || 'if (_rxNone) return std::nullopt; return _rxIr; }; '
  return code
::requires 'core/RxQuote.cls'
::requires 'rules/ExprAtom.cls'
::requires 'hybrid/rules/HybridFunctionCall.cls'
