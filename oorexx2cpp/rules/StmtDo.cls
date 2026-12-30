/* DO and LOOP, every form, as LanguageParser::createLoop parses them and the interpreter runs them
   (RexxInstructionBaseLoop::execute / reExecute, DoBlock::checkControl / checkOver, ForLoop::setup):

     DO|LOOP [LABEL name] [COUNTER var] [repetitor] [conditional]
       repetitor   : control = expri [TO exprt] [BY exprb] [FOR exprf]   (TO BY FOR in any order, evaluated as written)
                   | control OVER expro [FOR exprf]
                   | WITH [INDEX vari] [ITEM varx] OVER exprs [FOR exprf]   (at least one of the two, either order)
                   | FOREVER
                   | exprr                                              (repetition count)
       conditional : WHILE exprw | UNTIL expru                           (a comma list is allowed)

   A DO with neither is a simple block (it can carry a LABEL; LEAVE label leaves it); a LOOP with neither loops forever.
   Every pass: the pass count goes up, the iteration test runs (the first pass skips UNTIL and the increment), and if
   it passes the COUNTER variable gets the pass count. ITERATE goes to the next pass's test, LEAVE past the END.
   The label of a controlled or OVER loop is its control variable unless LABEL names one. LOOP arrives from the lexer
   as DO followed by the marker token <LOOP>. */
::class RxStmtDo public
::method accepts
  use arg ctx
  return ctx~stream~is('DO')
::method emit
  use arg ctx, depth
  s = ctx~stream
  catchState = .RxCatchClauses~open(ctx, depth)   /* CATCH clauses (RFE #31): .nil when the block has none */
  /* TRACE A, R (RexxInstructionBaseLoop): the DO clause when the loop starts and before every later pass, the keyword
     results of its setup (TO, BY, FOR, OVER; COUNTER 0), then those of each pass (UNTIL, the control variable's value
     and new value, WHILE, COUNTER) one deeper: the block's indentation (DoBlock::getIndent) is kept in _rxTI, set back
     at the END and before each later pass, and when the loop ends (one less after a second pass: endLoop) */
  traced = .false
  if ctx~hasMethod('TRACED') then traced = ctx~traced
  doToken = s~peek
  s~expect('DO')
  isLoop = s~accept('<LOOP>')
  label = ''; counter = ''
  /* LABEL name / COUNTER name, in either order, before the repetitor (a control variable may be named LABEL) */
  do while (s~is('LABEL') & label == '') | (s~is('COUNTER') & counter == '')
    if s~lookAheadText(1) == '=' then leave
    option = s~next~text
    if s~peek~kind \= 'IDENT' then s~fail('symbol expected after ' || option)
    if option == 'LABEL' then label = s~next~text
    else counter = s~next~text
  end
  form = ''
  select
    when s~peek~kind == 'SEP' | s~peek~kind == 'EOF' then do
      if isLoop then form = 'FOREVER'
      else do
        if counter \== '' then s~fail('COUNTER is not allowed on a simple DO')
        form = 'BLOCK'
      end
    end
    when s~peek~kind == 'IDENT' & s~lookAheadText(1) == '=' then form = 'CONTROLLED'
    when s~peek~kind == 'IDENT' & s~lookAheadText(1) == 'OVER' then form = 'OVER'
    when s~is('WITH') & wordpos(s~lookAheadText(1), 'INDEX ITEM') > 0 then form = 'WITH'
    when s~is('FOREVER') then do; s~next; form = 'FOREVER'; end
    when s~is('WHILE') | s~is('UNTIL') then form = 'FOREVER'      /* a conditional alone */
    otherwise form = 'COUNT'
  end
  suffix = ctx~label
  iterLabel = '_rx_iter_' || suffix
  exitLabel = '_rx_exit_' || suffix
  /* An untraced body keeps only what the ends of loops take off the indentation (rx::CodeFrame::bias), for tracebacks
     and traced commands: a loop, and a block or loop with one inside that sets its own indentation back */
  biasVar = ''
  if \traced & ctx~hasMethod('KEEPSFRAME') then if ctx~keepsFrame then do
    biasVar = '_rxTB' || suffix
    ctx~line(depth, 'const int ' || biasVar || ' = _rxCF.bias; (void)' || biasVar || ';')
    biasFrom = ctx~current~instructions~items
  end
  indentVar = ''
  if traced then do
    if catchState \== .nil then indentVar = catchState~indentVar
    else if form \== 'BLOCK' | label \== '' then do
      indentVar = '_rxTI' || suffix
      ctx~line(depth, 'const int ' || indentVar || ' = rx::traceIndentNow();')
    end
  end
  if form == 'BLOCK' then do
    /* (a simple DO indents and its END unindents; one with a LABEL or CATCH clauses has a block: its END sets the
       block's indentation back, as LEAVE does) */
    endCode = ''
    if traced then do
      ctx~line(depth, ctx~traceClauseCode('traceClause', doToken, s~previous, s~peek) 'rx::traceIndent();')
      if indentVar == '' then endCode = 'rx::traceUnindent();'
      else endCode = 'rx::traceIndentSet(' || indentVar || ');'
    end
    s~separator
    ctx~line(depth, '{')
    ctx~line(depth + 1, 'if (false) { goto ' || exitLabel || '; }')
    ctx~line(depth + 1, '{')
    ctx~pushLoop(label, '', exitLabel, .false)
    ctx~block(depth + 2, .true, label, catchState \== .nil, endCode)
    ctx~popLoop
    ctx~line(depth + 1, '}')
    ctx~line(depth + 1, exitLabel || ':;')
    if traced & indentVar \== '' then ctx~line(depth + 1, 'rx::traceIndentSet(' || indentVar || ');')
    if biasVar \== '' & (label \== '' | catchState \== .nil) then if ctx~biasSince(biasFrom) then ctx~line(depth + 1, '_rxCF.bias = ' || biasVar || ';')
    ctx~line(depth, '}')
    if catchState \== .nil then .RxCatchClauses~close(ctx, depth, catchState, label, .false)
    return
  end
  setup = .array~new          /* C++ lines run once before the first pass */
  test = .array~new           /* C++ lines of the iteration test: each may break */
  increment = .array~new      /* controlled loops: run on every pass but the first, before the TO / FOR tests */
  control = ''
  hasFor = .false
  select
    when form == 'CONTROLLED' then do
      control = s~next~text
      if label == '' then label = control
      s~expect('=')
      .local['RX2CPP.CLAUSEWORDS'] = 'TO BY FOR UNTIL WHILE'
      initial = ctx~logicalExpr~parse(ctx)
      setup~append('const rx::Value _rxStart' || suffix || ' = rx::sendUnary("+", ' || initial || ', vars.numeric);')
      hasTo = .false; hasBy = .false
      do while s~is('TO') | s~is('BY') | s~is('FOR')
        keyword = s~next~text
        if (keyword == 'TO' & hasTo) | (keyword == 'BY' & hasBy) | (keyword == 'FOR' & hasFor) then
          s~fail('duplicate ' || keyword || ' in DO')
        expr = ctx~logicalExpr~parse(ctx)
        if traced then expr = 'rx::tracedKeyword(' || .RxQuote~cpp(keyword) || ', ' || expr || ', 0)'
        select
          when keyword == 'TO' then do
            hasTo = .true
            setup~append('const rx::Value _rxTo' || suffix || ' = rx::sendUnary("+", ' || expr || ', vars.numeric);')
          end
          when keyword == 'BY' then do
            hasBy = .true
            setup~append('const rx::Value _rxBy' || suffix || ' = rx::sendUnary("+", ' || expr || ', vars.numeric);')
            setup~append('const bool _rxDown' || suffix || ' = rx::isOne(rx::sendBinary(_rxBy' || suffix || ', "<", ([]() -> const rx::Value & { static const rx::Value _rxLit = rx::Value::number("0"); return _rxLit; }()), vars.numeric));')
          end
          otherwise do
            hasFor = .true
            setup~append('const std::uint64_t _rxFor' || suffix || ' = rx::loopCount(' || expr || ', true, vars.numeric);')
          end
        end
      end
      if \hasBy then do
        setup~append('const rx::Value _rxBy' || suffix || ' = ([]() -> const rx::Value & { static const rx::Value _rxLit = rx::Value::number("1"); return _rxLit; }());')
        setup~append('const bool _rxDown' || suffix || ' = false;')
      end
      setup~append('(void)_rxDown' || suffix || ';')
      setup~append(.RxCompoundSymbols~store(control, '_rxStart' || suffix) .RxNative~invalidate(control))
      /* the control variable read in place (nothing runs between reading it and the operator) */
      current = .RxCompoundSymbols~load(control)
      if current~left(8) == 'RX_VGET(' then current = 'RX_VREF(' || current~substr(9)
      generic = .RxCompoundSymbols~store(control, 'rx::opAdd(' || current || ', _rxBy' || suffix || ', vars.numeric)') .RxNative~invalidate(control)
      pastTest = 'rx::loopPast(' || current || ', _rxDown' || suffix || ', _rxTo' || suffix || ', vars.numeric)'
      if traced then
        generic = '{ rx::Value _rxCv = rx::tracedResult(' || current || ', 0); ' || -
          .RxCompoundSymbols~store(control, 'rx::tracedResult(rx::opAdd(_rxCv, _rxBy' || suffix || ', vars.numeric), 0)') || ' }'
      if current~left(8) == 'RX_VREF(' & \traced then do
        /* a simple control variable: the loop runs on a machine integer while its values are plain whole numbers
           (rx::loopInts / loopHolds / loopStep); otherwise, or once anything else happens, the message path above */
        n = '_rxN' || suffix
        toRef = 'nullptr'
        if hasTo then toRef = '&_rxTo' || suffix
        setup~append('std::int64_t ' || n || ' = 0, ' || n || 'By = 0, ' || n || 'To = 0;')
        setup~append('bool ' || n || 'On = rx::loopInts(_rxStart' || suffix || ', _rxBy' || suffix || ', ' || toRef || ', vars.numeric, ' || n || ', ' || n || 'By, ' || n || 'To);')
        setup~append('(void)' || n || 'To;')
        /* (the native register still holding n: nothing has written the variable since the loop did) */
        holds = .RxNative~holds(control, n)
        if holds \== '' then
          increment~append('if (' || n || 'On && ' || holds || ' && rx::loopStep(' || n || ', ' || n || 'By, vars.numeric)) ' || .RxNative~set(control, n) || ' else')
        increment~append('{ ::rx::Value *_rxH = ' || n || 'On ? rx::loopHolds(' || current || ', ' || n || ') : nullptr;')
        increment~append('  if (_rxH && rx::loopStep(' || n || ', ' || n || 'By, vars.numeric)) { rx::loopStore(*_rxH, ' || n || '); ' || .RxNative~put(control, n) || ' }')
        increment~append('  else { ' || n || 'On = false; ' || generic || ' } }')
        if hasTo then
          test~append('if (' || n || 'On && vars.numeric.fuzz == 0 ? (_rxDown' || suffix || ' ? ' || n || ' < ' || n || 'To : ' || n || ' > ' || n || 'To) : ' || pastTest || ') break;')
      end
      else do
        increment~append(generic)
        if hasTo then test~append('if (' || pastTest || ') break;')
      end
    end
    when form == 'OVER' then do
      control = s~next~text
      if label == '' then label = control
      s~expect('OVER')
      .local['RX2CPP.CLAUSEWORDS'] = 'FOR UNTIL WHILE'
      collection = .RxExprList~parse(ctx)
      if traced then collection = 'rx::tracedKeyword("OVER", ' || collection || ', 0)'
      setup~append('rx::OverItems _rxItems' || suffix || '(' || collection || ');')
      test~append('{ rx::Value _rxItem = rx::nil(); if (!_rxItems' || suffix || '.next(_rxItem)) break;')
      test~append(.RxCompoundSymbols~store(control, 'std::move(_rxItem)') .RxNative~invalidate(control) '}')
      if s~accept('FOR') then do
        hasFor = .true
        forExpr = ctx~logicalExpr~parse(ctx)
        if traced then forExpr = 'rx::tracedKeyword("FOR", ' || forExpr || ', 0)'
        setup~append('const std::uint64_t _rxFor' || suffix || ' = rx::loopCount(' || forExpr || ', true, vars.numeric);')
      end
    end
    /* a supplier (WithLoop::setup, ::checkIteration; the loop has no label but its LABEL) */
    when form == 'WITH' then do
      s~expect('WITH')
      indexName = ''; itemName = ''
      do while s~is('INDEX') | s~is('ITEM')
        which = s~next~text
        if (which == 'INDEX' & indexName \== '') | (which == 'ITEM' & itemName \== '') then s~fail('duplicate ' || which || ' in DO WITH')
        if s~peek~kind \= 'IDENT' then s~fail('symbol expected after ' || which)
        if which == 'INDEX' then indexName = s~next~text
        else itemName = s~next~text
      end
      s~expect('OVER')
      .local['RX2CPP.CLAUSEWORDS'] = 'FOR UNTIL WHILE'
      source = ctx~logicalExpr~parse(ctx)
      if traced then source = 'rx::tracedKeyword("WITH", ' || source || ', 0)'
      setup~append('const rx::Value _rxSupplier' || suffix || ' = rx::loopSupplier(' || source || ');')
      increment~append('rx::loopSupplierNext(_rxSupplier' || suffix || ');')
      test~append('if (!rx::loopSupplierAvailable(_rxSupplier' || suffix || ')) break;')
      if indexName \== '' then test~append(.RxCompoundSymbols~store(indexName, 'rx::loopSupplierValue(_rxSupplier' || suffix || ', "INDEX")') .RxNative~invalidate(indexName))
      if itemName \== '' then test~append(.RxCompoundSymbols~store(itemName, 'rx::loopSupplierValue(_rxSupplier' || suffix || ', "ITEM")') .RxNative~invalidate(itemName))
      if s~accept('FOR') then do
        hasFor = .true
        forExpr = ctx~logicalExpr~parse(ctx)
        if traced then forExpr = 'rx::tracedKeyword("FOR", ' || forExpr || ', 0)'
        setup~append('const std::uint64_t _rxFor' || suffix || ' = rx::loopCount(' || forExpr || ', true, vars.numeric);')
      end
    end
    when form == 'COUNT' then do
      .local['RX2CPP.CLAUSEWORDS'] = 'UNTIL WHILE'
      hasFor = .true
      forExpr = ctx~logicalExpr~parse(ctx)
      if traced then forExpr = 'rx::tracedKeyword("FOR", ' || forExpr || ', 0)'
      setup~append('const std::uint64_t _rxFor' || suffix || ' = rx::loopCount(' || forExpr || ', false, vars.numeric);')
    end
    otherwise nop    /* FOREVER */
  end
  if hasFor then test~append('if (_rxPass' || suffix || ' > _rxFor' || suffix || ') break;')
  .local['RX2CPP.CLAUSEWORDS'] = 'UNTIL WHILE'
  whileCond = ''; untilCond = ''
  condToken = .nil
  if s~is('WHILE') | s~is('UNTIL') then condToken = s~peek
  if s~accept('WHILE') then whileCond = .RxConditionList~parse(ctx, 'WHILE')
  else if s~accept('UNTIL') then untilCond = .RxConditionList~parse(ctx, 'UNTIL')
  if s~is('WHILE') | s~is('UNTIL') then s~fail('only one of WHILE and UNTIL is allowed')
  doTrace = ''
  if traced then doTrace = ctx~traceClauseCode('traceClause', doToken, s~previous, s~peek)
  headerEnd = s~previous
  s~separator
  /* a loop of INTERPRETs that can run in the interpreter as a whole (RxLoopRoll, rx::rollLoop) */
  roll = .nil
  if catchState == .nil then do   /* (a body with an INTERPRET is one that can trace: rollLoop asks whether it does) */
    rollTo = .false
    if form == 'CONTROLLED' then rollTo = hasTo
    roll = .RxLoopRoll~of(ctx, doToken, suffix, form, control, label, counter, condToken, headerEnd, rollTo, hasFor)
  end
  if roll \== .nil then doEntry = ctx~current~clauses~items - 1
  if traced then ctx~line(depth, doTrace)
  ctx~line(depth, '{')
  if traced & counter \== '' then ctx~line(depth + 1, ctx~traceKeywordResultCode('COUNTER', 'rx::Value::number("0")'))
  do line over setup
    ctx~line(depth + 1, line)
  end
  if traced then ctx~line(depth + 1, 'rx::traceIndent(); bool _rxAgain' || suffix || ' = false;')
  if biasVar \== '' then ctx~line(depth + 1, 'bool _rxAgain' || suffix || ' = false;')
  /* the pass count, only for a loop that reads it (DO n / FOR, COUNTER): set but never read it is a warning (g++ 16
     -Wunused-but-set-variable counts ++ as a set, and builds use -Werror) */
  needPass = hasFor | counter \== ''
  if roll \== .nil then ctx~line(depth + 1, '/*RX2CPP:ROLL' || suffix || '*/')   /* (written when its body is compiled) */
  if needPass then ctx~line(depth + 1, 'std::uint64_t _rxPass' || suffix || ' = 0;')
  ctx~line(depth + 1, 'bool _rxFirst' || suffix || ' = true;')
  ctx~line(depth + 1, 'if (false) { goto ' || iterLabel || '; goto ' || exitLabel || '; }')
  if roll \== .nil then do
    /* it ran there: left, ended by its own test, or to go on in a pass at the clause _rxRe */
    ctx~line(depth + 1, 'if (_rxRoll' || suffix || '.left) goto ' || exitLabel || ';')
    if needPass then ctx~line(depth + 1, 'if (_rxRe' || suffix || ') _rxPass' || suffix || ' = _rxRoll' || suffix || '.passes - 1;')
    if biasVar \== '' | traced then ctx~line(depth + 1, 'if (_rxRolled' || suffix || ') _rxAgain' || suffix || ' = _rxRoll' || suffix || '.passes > 0;')
    ctx~line(depth + 1, 'while (!_rxRolled' || suffix '|| _rxRe' || suffix || ') {')
    ctx~line(depth + 1, '_rxRolled' || suffix || ' = false;')
  end
  else ctx~line(depth + 1, 'while (true) {')
  if needPass then ctx~line(depth + 2, '++_rxPass' || suffix || ';')
  if traced then ctx~line(depth + 2, 'if (!_rxFirst' || suffix || ') { _rxAgain' || suffix || ' = true; rx::traceIndentSet(' || indentVar || '); ' || doTrace || ' rx::traceIndent(); }')
  if biasVar \== '' then ctx~line(depth + 2, '_rxAgain' || suffix || ' = !_rxFirst' || suffix || ';')
  if roll \== .nil then ctx~line(depth + 2, 'if (!_rxRe' || suffix || ') {')   /* (a pass begun there has had its tests) */
  /* UNTIL is tested (on every pass but the first) before the increment; WHILE after the other tests */
  if untilCond \== '' then ctx~line(depth + 2, 'if (!_rxFirst' || suffix || ' && ' || untilCond || ') break;')
  if increment~items > 0 then do
    ctx~line(depth + 2, 'if (!_rxFirst' || suffix || ') {')
    do line over increment
      ctx~line(depth + 3, line)
    end
    ctx~line(depth + 2, '}')
  end
  if roll \== .nil then ctx~line(depth + 2, '}')
  ctx~line(depth + 2, '_rxFirst' || suffix || ' = false; (void)_rxFirst' || suffix || ';')
  if roll \== .nil then ctx~line(depth + 2, 'if (!_rxRe' || suffix || ') {')
  do line over test
    ctx~line(depth + 2, line)
  end
  if whileCond \== '' then ctx~line(depth + 2, 'if (!' || whileCond || ') break;')
  if roll \== .nil then ctx~line(depth + 2, '}')
  if counter \== '' then do
    passValue = 'rx::Value::number(std::to_string(_rxPass' || suffix || '))'
    if traced then passValue = 'rx::tracedKeyword("COUNTER", ' || passValue || ', 0)'
    ctx~line(depth + 2, .RxCompoundSymbols~store(counter, passValue) .RxNative~invalidate(counter))
  end
  ctx~line(depth + 2, '{')
  ctx~pushLoop(label, iterLabel, exitLabel, .true)
  endCode = ''
  if traced then endCode = 'rx::traceIndentSet(' || indentVar || ');'
  ctx~block(depth + 3, .true, label, catchState \== .nil, endCode, roll)
  if roll \== .nil then do
    given = ''
    if form == 'CONTROLLED' then given = '{"RX2CPPLB", _rxBy' || suffix || '}'
    if form == 'CONTROLLED' & rollTo then given = given || ', {"RX2CPPLT", _rxTo' || suffix || '}'
    if hasFor then do
      if given \== '' then given = given || ', '
      given = given || '{"RX2CPPLF", rx::Value::number(std::to_string(_rxFor' || suffix || '))}'
    end
    from = 'rx::Value::number("1")'
    if form == 'CONTROLLED' then from = '_rxStart' || suffix
    labelTable = ''
    lineArg = 'nullptr'
    if ctx~current~trapped then do
      lineArg = '&_rxLine'
      do name over ctx~current~labels~allIndexes
        if labelTable \== '' then labelTable = labelTable || ', '
        labelTable = labelTable || '{' || .RxQuote~cpp(name) || ', ' || ctx~current~labels[name] || '}'
      end
    end
    clauseOffset = 0
    if ctx~hasMethod('LINEOFFSET') then clauseOffset = ctx~lineOffset
    code = 'static const rx::InterpretLabels _rxRollL' || suffix || '{' || labelTable || '}; static const rx::RolledClauses _rxRollC' || suffix || -
      '{' || doEntry || ', ' || (ctx~current~clauses~items - 1) || '}; rx::InterpretLoop _rxRoll' || suffix || '{' || .RxQuote~cpp(roll~text) || ', {' || given || '}}; ' || -
      'bool _rxRolled' || suffix '= rx::rollLoop(vars, _rxRoll' || suffix || ', ' || from || ', _rxRollC' || suffix || ', arguments, &_rxRollL' || suffix || ', ' || lineArg || ', ' || -
      (doToken~line + clauseOffset) || ', ' || (ctx~traceDepth - traced) || '); int _rxRe' || suffix '= _rxRoll' || suffix || '.at;'
    /* (a body that can trace has the loop's indentation set by now: the helper's own DO adds it) */
    lines = ctx~current~instructions
    do k = lines~items to 1 by -1
      if lines[k] == '/*RX2CPP:ROLL' || suffix || '*/' then do; lines[k] = code; leave; end
    end
  end
  ctx~popLoop
  ctx~line(depth + 2, '}')
  ctx~line(depth + 2, iterLabel || ':;')
  inside = .false
  if biasVar \== '' then inside = ctx~biasSince(biasFrom)
  if inside then ctx~line(depth + 2, '_rxCF.bias = ' || biasVar || ';')
  ctx~line(depth + 1, '}')
  /* (the loop's own test ended it: endLoop; LEAVE goes to the exit, which sets the block's indentation back) */
  if traced then ctx~line(depth + 1, 'rx::traceLoopEnd(' || indentVar || ', _rxAgain' || suffix || '); goto _rx_done_' || suffix || ';')
  if biasVar \== '' then do
    ctx~line(depth + 1, '_rxCF.loopEnd(' || biasVar || ', _rxAgain' || suffix || ', ' || ctx~traceDepth || ');')
    if inside then ctx~line(depth + 1, 'goto _rx_done_' || suffix || ';')
  end
  ctx~line(depth + 1, exitLabel || ':;')
  if inside then ctx~line(depth + 1, '_rxCF.bias = ' || biasVar || '; _rx_done_' || suffix || ':;')
  if traced then do
    ctx~line(depth + 1, 'rx::traceIndentSet(' || indentVar || ');')
    ctx~line(depth + 1, '_rx_done_' || suffix || ':;')
  end
  ctx~line(depth, '}')
  if catchState \== .nil then .RxCatchClauses~close(ctx, depth, catchState, label, .true)
::requires 'core/RxQuote.cls'
::requires 'rules/CatchClauses.cls'
::requires 'rules/CompoundSymbols.cls'
::requires 'rules/ConditionList.cls'
::requires 'rules/ExprList.cls'
::requires 'rules/LoopRoll.cls'
::requires 'rules/RxNative.cls'
