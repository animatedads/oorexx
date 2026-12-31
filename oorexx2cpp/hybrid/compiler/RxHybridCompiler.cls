/* The first genuine OO class-compiler ruleset.
   Deliberately limited to one ::CLASS with ::METHOD, EXPOSE, USE ARG,
   assignment, arithmetic/comparisons and scalar RETURN. Unknown constructs
   are rejected, never handed to an implicit interpreter fallback. */
::class RxHybridCompiler public
::attribute stream get
::attribute atomExpr get
::attribute builtinExpr get
::attribute localRoutines get
::attribute messageExpr get
/* SELF is a variable in a routine (unset unless assigned) and in a method that uses it as one (methodBodySelfVariable) */
::method selfIsVariable
  expose className current
  if className == 'RX2CPP_ROUTINE_IMPL' then return .true
  if current == .nil then return .false
  if \current~hasMethod('SELFVARIABLE') then return .false
  return current~selfVariable
::attribute unaryExpr get
::attribute mulExpr get
::attribute addExpr get
::attribute compareExpr get
::attribute logicalExpr get
::attribute current get
::attribute className get
::attribute parentName get
::attribute externalParent get
::attribute isMixin get
::attribute mixinNames get
::attribute allowInheritance get
::attribute methods get
::attribute classMethods get
::attribute constants get
::method init
  expose stream atomExpr builtinExpr localRoutines messageExpr unaryExpr mulExpr addExpr compareExpr logicalExpr rules current className methods classMethods constants parentName externalParent allowInheritance isMixin mixinNames controlDepth scopes sourceLines traceDepth
  use arg source, allowInheritance, localRoutines = .nil
  sourceLines = source~makeArray   /* (for the text of a traced clause) */
  traceDepth = 0
  if localRoutines == .nil then localRoutines = .array~new
  /* native registers (rules/RxNative.cls): this lane's bodies have slot tables */
  if .RxCompoundSymbols~slots then .local['RX2CPP.NATIVE'] = 1
  if arg(2, 'O') then allowInheritance = .false
  parentName = ''
  externalParent = ''
  isMixin = .false
  mixinNames = .array~new
  scopes = .RxWhenDealingWith~new
  stream = .RxStream~new(.RxLexer~new(source)~scan)
  atomExpr = .RxExprAtom~new
  builtinExpr = .RxHybridFunctionCall~new
  messageExpr = .RxHybridExprNoMessage~new
  unaryExpr = .RxExprUnary~new
  mulExpr = .RxExprMultiply~new
  addExpr = .RxExprConcat~new
  compareExpr = .RxExprLogical~new(.RxExprCompare~new)
  logicalExpr = compareExpr
  rules = .RxHybridRules~new
  current = .nil
  controlDepth = 0
  className = ''
  methods = .array~new
  classMethods = .array~new
  constants = .array~new
::method setDeclaredName
  expose declaredName
  use arg declaredName
::method declaredName
  expose declaredName
  if var('DECLAREDNAME') then return declaredName
  return ''
/* The original source file of this class (PARSE SOURCE in its methods). */
::method setSourceName
  expose sourceName
  use arg sourceName
::method sourceName
  expose sourceName className current
  /* A package routine: its own file (routines of several combined files share one implementation class). */
  if className == 'RX2CPP_ROUTINE_IMPL' & var('CURRENT') then if .local['RX2CPP.ROUTINESOURCES']~isA(.directory) then do
    routineSource = .local['RX2CPP.ROUTINESOURCES'][current~selector~upper]
    if routineSource \== .nil then return routineSource
  end
  if var('SOURCENAME') then return sourceName
  return ''
/* ::CLASS ... PUBLIC: visible to packages that require this one; otherwise (PRIVATE, the default) only to its own. */
::method setPublic
  expose isPublic
  use arg isPublic
::method isPublic
  expose isPublic
  if var('ISPUBLIC') then return isPublic
  return .false
::method setParentName
  expose parentName allowInheritance
  use arg name
  if \allowInheritance then self~stream~fail('inheritance requires the native package compiler')
  parentName = name
/* A parent that is an interpreter class outside this package: the class is a native root whose stub subclasses it. */
::method useExternalParent
  expose parentName externalParent
  externalParent = parentName
  parentName = ''
  self~ensureInit
/* The interpreter's default INIT (accepts and ignores its arguments) for a native root class that declares none. */
::method ensureInit
  expose methods externalParent className
  do method over methods
    if method~selector == 'INIT' then return
  end
  init = .RxHybridMethod~new('INIT')
  init~setSynthetic(.true)
  /* A class that declares no INIT runs the inherited one with NEW's arguments: with an interpreter parent (ooTestCase,
     Stream, ...) that is the parent's INIT, reached through this class's super helper (see NativeLibraryEmitter). */
  if var('EXTERNALPARENT') then if externalParent \== '' then
    init~addRaw('{ std::vector<rx::Value> _fa; _fa.push_back(rx::Value::string("INIT")); _fa.push_back(rx::argumentArray(arguments)); ' || -
                '(void)rx2cpp::selfSendValues(' || .RxQuote~cpp('RX2CPP_SUPERA_' || className) || ', _fa); }')
  methods~append(init)
::method setMixinParentName
  expose isMixin
  use arg name
  self~setParentName(name)
  isMixin = .true
::method addMixin
  expose mixinNames allowInheritance
  use arg name
  if \allowInheritance then self~stream~fail('INHERIT requires native package compiler')
  mixinNames~append(name)
::method isClassSide
  return .false
::method checkName private
  expose methods classMethods constants
  use arg name, mode = 'BOTH', classSide = .false
  if name == 'INIT' | name == 'UNINIT' | name == 'COPY' | name == 'RX2CPP_NATIVE_TOKEN' then
    self~stream~fail('reserved class selector ' || name)
  /* ::ATTRIBUTE x GET and ::ATTRIBUTE x SET declare the two halves separately (on the side the directive names). */
  side = methods
  if classSide then side = classMethods
  do m over side
    if (mode \== 'SET' & m~selector == name) | (mode \== 'GET' & m~selector == name || '=') then
      self~stream~fail('duplicate class selector ' || name)
  end
  do entry over constants
    if entry[1] == name then self~stream~fail('duplicate class selector ' || name)
  end
::method addAttribute
  expose methods classMethods
  use arg name, mode, options
  classSide = .false
  if arg(3, 'E') then classSide = options~isClass
  self~checkName(name, mode, classSide)
  target = methods
  if arg(3, 'E') then if options~isClass then target = classMethods
  if mode == 'BOTH' | mode == 'GET' then do
    getter = .RxHybridMethod~new(name)
    if arg(3, 'E') then getter~setOptions(options)
    /* a stem attribute (name.) answers the stem object of that object variable, as the interpreter's getter does */
    if name~right(1) == '.' & pos('.', name) == length(name) then getter~returnValue('rx::stemArg(fields_, ' || .RxQuote~cpp(name) || ')')
    else do
      getter~returnValue('rx::get(fields_, ' || .RxQuote~cpp(name) || ')')
      getter~attributeName = name
    end
    target~append(getter)
  end
  if mode == 'BOTH' | mode == 'SET' then do
    setter = .RxHybridMethod~new(name || '=')
    if arg(3, 'E') then setter~setOptions(options)
    setter~markAttributeSetter
    setter~setParameter('VALUE')
    setter~addInstruction('rx::set(fields_, ' || .RxQuote~cpp(name) || ', (arguments.size() > 0 && arguments[0] ? *arguments[0] : rx::Value::string(std::string())));')
    setter~returnValue('rx::Value::string("")')
    target~append(setter)
  end
::method addConstant
  expose constants
  use arg name, value, nameText = (name)
  self~checkName(name)
  constants~append(.array~of(name, value, nameText))
/* Control forms and method bodies must resolve statements through the same
   shared hybrid rule registry. Nested RETURN compiles a C++ branch return,
   but is not an unconditional method terminator. */
::method controlDepth
  expose controlDepth
  return controlDepth
/* The trace indentation of the clause being compiled, relative to its routine's (RexxActivation's traceIndent: a DO,
   LOOP or SELECT block 1, the instruction of THEN / ELSE 2 more, OTHERWISE 1; CATCH and FINALLY clauses as the block). */
::method traceDepth
  expose traceDepth
  /* (a body that can trace: its clauses' depth is 0, the indentation is kept at run time, rx::traceIndent...) */
  if self~traced then return 0
  return traceDepth
::method traceBy
  expose traceDepth
  use arg n
  traceDepth += n
/* A command clause as TRACE shows it (rx::CommandTrace): first is its first token, the stream is at its separator. The
   text is the source from the first token to the clause's end as ProgramSource::extract gives it: through the ';' that
   ends it, or to the end of the line (a comment there included); the lines of a continued clause joined as they are. */
::method commandTrace
  use arg first
  s = self~stream
  return self~clauseTrace(first, s~previous, s~peek)
/* A clause as TRACE shows it (rx::CommandTrace), from its first token to its last, ended by the separator sep: through
   the ';' that ends it, or to the end of its last line (a comment there included). extra: its trace depth beyond the
   current one. */
::method clauseTrace
  expose sourceLines
  use arg first, last, sep, extra = 0
  semicolon = .false
  if sep~kind == 'SEP' then if sep~line <= sourceLines~items then semicolon = sourceLines[sep~line]~subchar(sep~col) == ';'
  if semicolon then return self~traceText(first, sep~line, sep~col, extra)
  return self~traceText(first, last~endLine, sourceLines[last~endLine]~length, extra)
/* The source from token first to line l2, column c2 (included), as ProgramSource::extract gives it, as an
   rx::CommandTrace at the current trace depth (+ extra). */
::method traceText
  expose sourceLines lineOffset
  use arg first, l2, c2, extra = 0
  l1 = first~line; c1 = first~col
  if l1 >= l2 then text = sourceLines[l1]~substr(c1, max(c2 - c1 + 1, 0))
  else do
    text = sourceLines[l1]~substr(c1)
    do l = l1 + 1 to l2 - 1
      text = text || sourceLines[l]
    end
    text = text || sourceLines[l2]~left(c2)
  end
  offset = 0
  if var('LINEOFFSET') then offset = lineOffset
  return 'rx::CommandTrace{' || (l1 + offset) || ', ' || .RxQuote~cpp(text) || ', ' || (self~traceDepth + extra) || '}'
/* The code of a traced clause, label or result in a body that can turn tracing on (RxStream~methodBodyTrace):
   traceClause, traceLabel... with the clause given (an rx::CommandTrace initializer), '' in any other body. */
::method traced
  if \self~current~hasMethod('TRACED') then return .false
  return self~current~traced
::method traceCall
  use arg function, clause
  if \self~traced then return ''
  return '{ static const rx::CommandTrace _rxTC = ' || clause || '; rx::' || function || '(_rxTC); }'
/* the clause of tokens first .. last, ended by sep */
::method traceClauseCode
  use arg function, first, last, sep, extra = 0
  if \self~traced then return ''
  return self~traceCall(function, self~clauseTrace(first, last, sep, extra))
/* a keyword alone (THEN, ELSE, OTHERWISE, END...): its own characters */
::method traceKeywordCode
  use arg token, extra = 0
  if \self~traced then return ''
  return self~traceCall('traceClause', self~traceText(token, token~endLine, token~endCol - 1, extra))
/* a result (RexxActivation::traceResult): the C++ value expression, at the clause's depth (+ extra) */
::method traceResultCode
  use arg value, extra = 0
  if \self~traced then return ''
  return 'rx::traceResult(' || value || ', ' || (self~traceDepth + extra) || ');'
::method traceKeywordResultCode
  use arg keyword, value, extra = 0
  if \self~traced then return ''
  return 'rx::traceKeywordResult(' || .RxQuote~cpp(keyword) || ', ' || value || ', ' || (self~traceDepth + extra) || ');'
::method enterControl
  expose controlDepth
  controlDepth += 1
::method leaveControl
  expose controlDepth
  if controlDepth <= 0 then self~stream~fail('control stack underflow')
  controlDepth -= 1
/* processTraps for CALL ON: each queued condition whose trap is not delayed calls its handler, an internal routine,
   with the condition object as its argument; one queued meanwhile waits for the next clause boundary (the trap delayed meanwhile, SIGL = the clause's line, RESULT untouched). */
::method emitCallOnDispatch
  use arg method, calls
  method~addRaw('/* RX2CPP CALL ON routine handlers */')
  slot = method~instructions~items
  code = 'auto _rxCallOn = [&](int _rxDepth = 0) { _rxTrap.orderTraps(); for (std::size_t _rxN = _rxTrap.queue.size(); _rxN > 0 && _rxTrap.ready(); --_rxN) { const rx::MethodTraps::Queued _rxQ = _rxTrap.take(vars); '
  code = code || 'struct _rxUndelay { rx::MethodTraps &m; int slot; ~_rxUndelay() { m.undelay(slot); } } _rxU{_rxTrap, _rxQ.slot}; '
  code = code || 'rx::set(vars, "SIGL", rx::Value::string(std::to_string(_rxLine))); '
  code = code || 'std::vector<std::optional<rx::Value>> _rxQa{std::optional<rx::Value>(rx::Value::fromObject(_rxQ.object))}; '
  code = code || 'const rx::ActivationNumeric _rxSavedNumeric = vars.numeric; rx::InternalCallClock _rxClock(_rxDepth); rx::noResultPending() = false; '
  code = code || 'try { switch (_rxTrap.label[_rxQ.slot]) { '
  do name over calls~allIndexes
    info = calls[name]
    entry = method~labels[name]
    target = 'vars'
    code = code || 'case ' || entry || ': { '
    if info~procedure then do
      names = ''
      do n over info~expose
        if names \== '' then names = names || ', '
        names = names || .RxQuote~cpp(n)
      end
      code = code || 'rx::Variables _rxProcVars(vars, std::vector<std::string>{' || names || '}); '
      code = code || 'rx::Frame<std::remove_reference_t<decltype(_rxL)>::size> _rxProcF(_rxProcVars, _rxFN); '
      code = code || 'const rx::NumericScope _rxProcNumeric(_rxProcVars.numeric); '
      target = '_rxProcVars'
    end
    code = code || '{ rx::FlagScope _rxFs(_rxExitByReturn, false); (void)_rxBody(' || entry || ', _rxQa, ' || target || ', true); } break; } '
  end
  code = code || 'default: rx::MethodTraps::inheritNext() = nullptr; rx::MethodTraps::handing() = rx::MethodTraps::Handing(); '
  code = code || 'if (_rxTrap.label[_rxQ.slot] <= -2) { _rxCallOnRoutine(-2 - _rxTrap.label[_rxQ.slot], _rxQa); break; } '
  /* (-1: a CALL ON an INTERPRET string set, with no label of that name: called by name, MethodTraps::setCallNamed) */
  code = code || 'if (_rxTrap.label[_rxQ.slot] == -1) { _rxCallOnNamed(_rxTrap.missing(_rxQ.slot), _rxQa); break; } '
  code = code || 'throw std::runtime_error("CALL ON handler is not an internal routine of this method"); } '
  /* an EXIT in a handler ends the program: the other pending handlers are dropped, also when the EXIT runs FINALLY
     clauses first (RexxActivation::processTraps, discardTraps: bugs #2212, #2217) */
  code = code || '} catch (const rx::MethodExit &) { _rxTrap.discardTraps(); throw; } '
  /* RAISE ... RETURN in the handler: it returns, and the condition is raised here (an EXIT form goes on) */
  if value('RX2CPP_HOST_API', , 'ENVIRONMENT') \== '' then -
    code = code || 'catch (const rx::RaiseToCaller &_rxR) { if (_rxR.becomesError && !_rxTrap.internal) rx::untrappedRaiseError(_rxR); if (_rxR.exitForm || _rxR.delivered) throw; (void)rx::raisedInCaller(_rxR); } '
  code = code || 'rx::noResultPending() = false; vars.numeric = _rxSavedNumeric; } }; (void)_rxCallOn;'
  method~addRaw(code)
  return slot
/* CALL ON handlers that are routines: a package ::ROUTINE runs compiled, any other one through the interpreter; the
   argument is the condition object; RESULT is not touched (the trap's CALL). */
::method callOnExternalCode
  use arg method
  code = 'auto _rxCallOnRoutine = [&](int _rxK, const std::vector<std::optional<rx::Value>> &_rxA) { (void)_rxA; switch (_rxK) { '
  names = method~callOnExternal
  do k = 1 to names~items
    name = names[k]
    if self~isPackageRoutine(name) then do
      invoke = 'rx2cpp::makeGeneratedObject_RX2CPP_ROUTINE_IMPL()->invokeValues(' || .RxQuote~cpp(name) || ', _rxA)'
      code = code || 'case ' || (k - 1) || ': rx::pendingCallType() = "SUBROUTINE"; (void)rx::runRaising([&] { return ' || invoke || '; }); break; '
    end
    else code = code || 'case ' || (k - 1) || ': (void)rx::interpreterCall(vars, ' || .RxQuote~cpp(name) || ', _rxA); break; '
  end
  code = code || 'default: break; } }; '
  /* a handler by name (a CALL ON of an INTERPRET string): a package ::ROUTINE compiled, any other through the interpreter */
  code = code || 'auto _rxCallOnNamed = [&](const std::string &_rxN, const std::vector<std::optional<rx::Value>> &_rxA) { '
  do name over self~packageRoutineNames
    invoke = 'rx2cpp::makeGeneratedObject_RX2CPP_ROUTINE_IMPL()->invokeValues(' || .RxQuote~cpp(name) || ', _rxA)'
    code = code || 'if (_rxN == ' || .RxQuote~cpp(name~upper) || ') { rx::pendingCallType() = "SUBROUTINE"; (void)rx::runRaising([&] { return ' || invoke || '; }); return; } '
  end
  return code || '(void)rx::interpreterCall(vars, _rxN, _rxA); }; (void)_rxCallOnNamed;'
/* The routines of this package, compiled (CALL name finds them before an external one) */
::method packageRoutineNames
  names = .array~new
  if self~className == 'RX2CPP_ROUTINE_IMPL' then list = self~localRoutines
  else list = .local~rx2cpp.localroutines
  if \list~isA(.array) then return names
  if .RxBuiltinRules~externalEnabled then do name over list; names~append(name); end
  else do name over list
    if \.RxBuiltinRules~isBuiltinName(name) then names~append(name)
  end
  return names
/* The line of a clause that is not a statement of its own (END, WHEN, the CATCH or FINALLY clause a body runs into): the
   interpreter's current instruction while it runs, so SIGL and POSITION of an error in it - a loop's later tests run
   from its END (RexxInstructionEnd::execute). '' in a body without traps, which keeps no line. */
::method clauseLineCode
  expose lineOffset
  use arg token, extra = 0
  offset = 0
  if var('LINEOFFSET') then offset = lineOffset
  if self~traced then extra = 0   /* (its indentation is kept at run time) */
  code = self~clauseEntry(token, extra)
  if self~current~hasMethod('TRAPPED') then if self~current~trapped then do
    if code \== '' then code = code || ', '
    code = code || '_rxLine = ' || (token~line + offset)
  end
  if code \== '' then code = code || ';'
  return code
/* The ITERATE that goes to a loop's next test: its clause again, at the depth of the loop's body, when that differs */
::method iterateEntry
  expose loopScopes
  use arg token, target
  if \self~keepsFrame | self~traced then return ''
  do scope over loopScopes
    if scope~size < 5 then iterate
    if scope[2] \== target then iterate
    if scope[5] + 1 = self~traceDepth then return ''
    return self~clauseEntry(token, scope[5] + 1 - self~traceDepth) || '; '
  end
  return ''
/* Does the body being compiled have a frame (rx::CodeFrame _rxCF)? */
::method keepsFrame
  if value('RX2CPP_HOST_API', , 'ENVIRONMENT') == '' then return .false
  return self~current~hasMethod('CLAUSES')
/* Did the code after instruction `from` end a loop (which can change the frame's bias)? */
::method biasSince
  use arg from
  code = self~current~instructions
  do i = from + 1 to code~items
    if code[i]~pos('_rxCF.loopEnd(') > 0 then return .true
  end
  return .false
/* The clause that starts at token becomes the frame's running clause (rx::CodeFrame): its line, block depth (+ extra) and
   source text go into the body's table. Its end is the next separator, or the THEN of an IF or WHEN. '' where the code
   has no frame (not the native library's). */
::method clauseEntry
  expose sourceLines lineOffset
  use arg token, extra = 0
  if value('RX2CPP_HOST_API', , 'ENVIRONMENT') == '' then return ''
  if \self~current~hasMethod('CLAUSES') then return ''
  s = self~stream
  i = 0
  do while s~lookAheadToken(i) \== token & s~lookAheadKind(i) \== 'EOF' & i < 4; i += 1; end
  if s~lookAheadToken(i) \== token then i = -1   /* (a WHEN: already taken, the stream is after it) */
  conditional = token~kind == 'IDENT' & wordpos(token~text~upper, 'IF WHEN') > 0
  alone = token~kind == 'IDENT' & wordpos(token~text~upper, 'THEN ELSE OTHERWISE') > 0
  last = token
  text = .nil
  if alone then text = self~sourceText(token, token~line, token~endCol - 1)
  else do j = i + 1
    next = s~lookAheadToken(j)
    if next~kind == 'EOF' | next~kind == 'SEP' then do
      semicolon = .false
      if next~kind == 'SEP' then if next~line <= sourceLines~items then semicolon = sourceLines[next~line]~subchar(next~col) == ';'
      if semicolon then text = self~sourceText(token, next~line, next~col)
      else if last~endLine <= sourceLines~items then text = self~sourceText(token, last~endLine, sourceLines[last~endLine]~length)
      leave
    end
    if conditional & next~kind == 'IDENT' then if next~text~upper == 'THEN' then do
      text = self~sourceText(token, next~line, next~col - 1)
      leave
    end
    last = next
  end
  if text == .nil then text = ''
  offset = 0
  if var('LINEOFFSET') then offset = lineOffset
  clauses = self~current~clauses
  clauses~append('{' || (token~line + offset) || 'u, ' || (self~traceDepth + extra) || ', ' || .RxQuote~cpp(text) || '}')
  return '_rxCF.at = ' || (clauses~items - 1)
/* The source from token first to line l2, column c2 (included), as ProgramSource::extract gives it */
::method sourceLineAt
  expose sourceLines
  use arg l
  if l > sourceLines~items then return ''
  return sourceLines[l]
::method sourceText
  expose sourceLines
  use arg first, l2, c2
  l1 = first~line; c1 = first~col
  if l1 > sourceLines~items | l2 > sourceLines~items then return ''
  if l1 >= l2 then return sourceLines[l1]~substr(c1, max(c2 - c1 + 1, 0))
  text = sourceLines[l1]~substr(c1)
  do l = l1 + 1 to l2 - 1
    text = text || sourceLines[l]
  end
  return text || sourceLines[l2]~left(c2)
::method emitStatement
  expose scopes lineOffset
  use arg depth
  /* SIGL: the line (in the original source file) of the clause running when a condition is trapped. */
  lineCode = self~clauseLineCode(self~stream~peek)
  if lineCode \== '' then self~current~addRaw(lineCode)
  /* Each statement starts without clause keywords (a DO body does not inherit its header's TO/BY/...). */
  saved = .local['RX2CPP.CLAUSEWORDS']
  .local['RX2CPP.CLAUSEWORDS'] = ''
  before = self~current~instructions~items
  /* .LINE: the line (in the original source file) of the clause being compiled. */
  clauseOffset = 0
  if var('LINEOFFSET') then clauseOffset = lineOffset
  .local['RX2CPP.CLAUSELINE'] = self~stream~peek~line + clauseOffset
  .local['RX2CPP.RAWLINE'] = self~stream~peek~line   /* (its line in the compiled source: RX2CPP.SOURCEMAP) */
  scopes~rexxLogic(self, depth)
  .local['RX2CPP.CLAUSEWORDS'] = saved
  /* the clause boundary: pending CALL ON conditions call their handlers now */
  if self~current~hasMethod('CALLON') then if self~current~callOn then
    self~current~addRaw('if (!_rxTrap.queue.empty()) { _rxCallOn(' || self~traceDepth || ');' .RxNative~invalidateAll '}')
  /* A clause that calls TIME or DATE starts with a fresh clause time stamp (rx::ActivationScope::clauseBoundary). */
  if value('RX2CPP_HOST_API', , 'ENVIRONMENT') \== '' then do
    code = self~current~instructions
    do i = before + 1 to code~items
      if code[i]~pos('"TIME"') > 0 | code[i]~pos('"DATE"') > 0 then do
        if before == 0 then code~insert('rx::ActivationScope::clauseBoundary();', .nil)
        else code~insert('rx::ActivationScope::clauseBoundary();', before)
        leave
      end
    end
  end
/* Lines of this unit's source are lines of the original file plus this offset (combined packages, class sections). */
::method setLineOffset
  expose lineOffset stream
  use arg lineOffset
  stream~setLineOffset(lineOffset)
::method lineOffset
  expose lineOffset
  if var('LINEOFFSET') = 0 then return 0
  return lineOffset
::method rexxInstruction
  expose rules
  use arg depth
  s = self~stream
  /* ELSE = 1 / END = 1 are assignments: a symbol followed by = is an assignment whatever the symbol */
  isAssignment = s~peek~kind == 'IDENT' & s~lookAheadText(1) == '=' & s~lookAheadKind(1) == 'OP'
  if s~peek~kind == 'EOF' | s~is('::') | ((s~is('ELSE') | s~is('END')) & \isAssignment) then
    s~fail('expected executable statement')
  rule = rules~find(self)
  if rule == .nil then s~fail('unsupported class method instruction')
  inner = rule
  if rule~hasMethod('INNER') then inner = rule~inner
  /* TRACE A, R (RexxActivation::traceInstruction): the clause, before it runs. IF, DO, SELECT trace their own clauses
     (THEN, ELSE, END...), a command and ADDRESS with a command theirs (traceCommand, rx::interpreterCommand). */
  ownTrace = wordpos(inner~class~id~upper, 'RXSTMTIF RXSTMTDO RXSTMTSELECT RXHYBRIDCOMMAND RXSTMTADDRESS') > 0
  traceAt = 0
  /* (CALL: its result, RexxInstructionCall: RESULT when the call set it) */
  tracedCall = self~traced & inner~class~id~upper == 'RXSTMTCALL' & \(wordpos(s~lookAheadText(1), 'ON OFF') > 0 & s~lookAheadKind(2) == 'IDENT')
  if self~traced & \ownTrace then do
    traceAt = s~cursorIndex
    traceSlot = self~current~instructions~items
  end
  rule~emit(self)
  if traceAt > 0 then do
    tokens = s~tokens
    k = traceAt
    do while k < tokens~items & wordpos(tokens[k]~kind, 'SEP EOF') == 0
      k += 1
    end
    code = self~traceClauseCode('traceClause', tokens[traceAt], tokens[max(k - 1, traceAt)], tokens[k])
    if traceSlot == 0 then self~current~instructions~insert(code, .nil)
    else self~current~instructions~insert(code, traceSlot)
  end
  if tracedCall then self~current~addInstruction('rx::traceCallResult(vars, ' || self~traceDepth || ');')
  /* Native registers (RxNative): an instruction that may write variables the registers do not see clears them all.
     Assignments, IF, DO, SELECT, SAY... keep them (their own writes and calls are handled where they are compiled). */
  if wordpos(inner~class~id~upper, 'RXSTMTASSIGN RXSTMTIF RXSTMTDO RXSTMTSELECT RXSTMTLEAVEITERATE RXSTMTNOP RXSTMTSAY' -
             'RXSTMTTRACE RXSTMTEXIT RXHYBRIDNUMERIC RXHYBRIDRETURN') == 0 then do
    clear = .RxNative~invalidateAll
    if clear \== '' then self~current~addRaw(clear)
  end
/* ExprAtom is shared with the standalone compiler. Native classes have no program-class table and no
   hosted tier, so those environment-symbol branches are closed: .TRUE/.FALSE/.NIL work, other .NAMEs fail closed. */
/* Adapters so the standalone statement rules (DO forms, LEAVE/ITERATE) run unchanged in this lane. */
::method line
  use arg depth, source
  self~current~addInstruction(source)
::method statement
  use arg depth
  self~enterControl
  self~emitStatement(depth)
  self~leaveControl
::method block
  /* roll: the plan of a loop that can run in the interpreter (RxLoopRoll), .nil for others: the loop can then go on at
     any clause of its body (_rxRe: its number, 0 when it runs from the top) */
  use arg depth, hasEnd, expectedName, stopAtCatch = .false, endCode = '', roll = .nil
  number = 0
  entries = .directory~new
  if arg(3, 'O') then expectedName = ''
  s = self~stream
  s~skipSeparators
  self~enterControl
  self~traceBy(1)
  do while s~peek~kind \= 'EOF' & \s~atEnd & \s~is('::')
    if s~is('ELSE') & s~lookAheadText(1) \== '=' then s~fail('ELSE without matching IF')
    if s~atBlockClause then do
      if stopAtCatch then leave
      if s~atCatch then s~fail('CATCH has no corresponding DO, LOOP, or SELECT')
      s~fail('Error 10.12: FINALLY has no corresponding DO, LOOP, or SELECT')
    end
    if roll \== .nil then do
      number += 1
      self~line(depth, 'if (_rxRe' || roll~suffix '<=' number || ') {')
      if roll~clauses~hasIndex(number) then do
        entries[number] = self~current~clauses~items
        .local['RX2CPP.ROLLED'] = roll~suffix number
      end
    end
    self~emitStatement(depth)
    if roll \== .nil then do
      self~line(depth, '}')
      if .local['RX2CPP.ROLLED'] \== '' then do
        if .local['RX2CPP.ROLLED'] \== .nil then s~fail('internal: the clauses of a rolled loop')
      end
    end
    s~skipSeparators
  end
  if roll \== .nil then roll~place(entries)
  self~traceBy(-1)
  self~leaveControl
  if stopAtCatch & s~atBlockClause then do
    lineCode = self~clauseLineCode(s~peek, 1)
    if lineCode \== '' then self~current~addRaw(lineCode)
    /* (TRACE: the END when the body has run, as the block's clauses decide: RxCatchClauses~close) */
    if self~traced then self~current~addInstruction('/*RX2CPP:ENDTRACE-BODY*/')
    return 'CATCH'   /* the clauses and END are the block rule's (RxCatchClauses) */
  end
  endToken = s~peek
  s~expect('END')
  lineCode = self~clauseLineCode(endToken, 1)   /* (a loop tests from it at its body's indentation) */
  if lineCode \== '' then self~current~addRaw(lineCode)
  if s~peek~kind == 'IDENT' then do
    suffix = s~next~text
    if expectedName == '' | suffix \= expectedName then s~fail('END control name mismatch: ' || suffix)
  end
  /* TRACE A, R: the END, at the block's own depth, when the block's code has run (a loop's: before the next pass) */
  if self~traced then self~current~addInstruction(endCode self~traceClauseCode('traceClause', endToken, s~previous, s~peek))
  s~separator
::method pushLoop
  expose loopScopes
  if var('LOOPSCOPES') = 0 then loopScopes = .array~new
  use arg name, continueLabel, exitLabel, isLoop = .true
  loopScopes~append(.array~of(name, continueLabel, exitLabel, isLoop, self~traceDepth))
::method popLoop
  expose loopScopes
  loopScopes~remove(loopScopes~items)
::method loopTarget
  expose loopScopes
  use arg kind, name
  if var('LOOPSCOPES') = 0 then loopScopes = .array~new
  /* RexxActivation::leaveLoop / iterate: no name - the innermost repetitive loop; a name - the innermost loop or labeled
     block with that label (ITERATE only a loop). No match is a run-time error (28.1 - 28.5), as interpreted.
     Answers the C++ label to go to, or 'ERROR code'. */
  do i = loopScopes~items to 1 by -1
    frame = loopScopes[i]
    /* the code of a FINALLY clause (RFE #31): a target outside it would leave the clause (99.951) */
    if frame~size >= 4 then if frame[4] == 'FINALLY' then return 'FINALLY' frame[2]
    isLoop = frame~size < 4 | frame[4] == .true
    if name == '' then do
      if \isLoop then iterate
      if kind == 'ITERATE' then return frame[2]
      return frame[3]
    end
    if frame[1] == name then do
      if kind == 'ITERATE' then do
        if \isLoop then return 'ERROR 28.5'
        return frame[2]
      end
      return frame[3]
    end
  end
  if name == '' & kind == 'LEAVE' then return 'ERROR 28.1'
  if name == '' then return 'ERROR 28.2'
  if kind == 'LEAVE' then return 'ERROR 28.3'
  return 'ERROR 28.4'
/* The code of FINALLY clauses being compiled (RFE #31): the line of the innermost, 0 outside any. RETURN, EXIT, SIGNAL,
   RAISE ... RETURN / EXIT, REPLY and FORWARD there leave the clause: 99.951 (LanguageParser::checkFinallyExit). */
::method enterFinally
  expose finallyLines
  use arg line
  if var('FINALLYLINES') = 0 then finallyLines = .array~new
  finallyLines~append(line)
  self~pushLoop('', line, line, 'FINALLY')
::method leaveFinally
  expose finallyLines
  finallyLines~remove(finallyLines~items)
  self~popLoop
::method finallyLine
  expose finallyLines
  if var('FINALLYLINES') = 0 then return 0
  if finallyLines~items = 0 then return 0
  return finallyLines[finallyLines~items]
/* An instruction that leaves the code it is in, in a FINALLY clause: 99.951 at translation. */
::method checkFinallyExit
  use arg keyword
  line = self~finallyLine
  if line \= 0 then self~stream~fail('Error 99.951:' keyword 'must not leave the FINALLY clause on line' line || '.')
/* FORWARD without CONTINUE (its line and token position): a block with a FINALLY clause that has one is 99.952. */
::method noteForward
  expose lastForward
  use arg line
  lastForward = .array~of(line, self~stream~cursorIndex)
::method forwardSince
  expose lastForward
  use arg start
  if var('LASTFORWARD') = 0 then return 0
  if lastForward[2] > start then return lastForward[1]
  return 0
::method scope
  return .RxHybridScopeView~new
::method routineName
  return self~current~selector
::method label
  expose labelCounter
  if var('LABELCOUNTER') = 0 then labelCounter = 0
  labelCounter += 1
  return labelCounter
::method hasProgramClass
  return .false
::method hostedEnabled
  return .false
/* CALL in a native package: package ::ROUTINEs resolve like function calls (HybridFunctionCall). */
::method isPackageRoutine
  use arg name
  if \.RxBuiltinRules~isBuiltinName(name) | \.RxBuiltinRules~externalEnabled then do
    if self~className == 'RX2CPP_ROUTINE_IMPL' & self~localRoutines~hasItem(name) then return .true
    if self~className \= 'RX2CPP_ROUTINE_IMPL' & .local~rx2cpp.localroutines~isA(.array) then
      do routineName over .local~rx2cpp.localroutines
        if routineName~upper == name~upper then return .true
      end
  end
  return .false
::method hasRoutine
  return .false
::method hasHostRoutine
  return .false
::method hasLibraries
  return .false
/* A native package is never a hosted unit. */
::method hasHostUnit
  return .false
::method parse
  expose stream className methods classMethods constants current rules scopes isMixin parentName
  s = stream
  s~skipSeparators
  className = .RxHybridClassDirective~new~parse(self)
  /* Can another activity change this class's object variables while one of its methods runs? Only through an UNGUARDED
     method or after GUARD OFF: without either, every method of the class holds the object's lock for its scope, so a
     method's EXPOSEd variables change only by what it runs itself (native registers, RxHybridMethod~useLocalSlots). */
  concurrent = 0
  n = 0
  do while s~lookAheadKind(n) \= 'EOF'
    if s~lookAheadKind(n) == 'IDENT' then do
      if s~lookAheadText(n) == 'UNGUARDED' then concurrent = 1
      if s~lookAheadText(n) == 'GUARD' & s~lookAheadText(n + 1) == 'OFF' then concurrent = 1
    end
    if concurrent then leave
    n += 1
  end
  .local['RX2CPP.CLASSCONCURRENT'] = concurrent
  /* Synthetic class is an implementation detail: its bodies are package ROUTINEs. */
  if className \= 'RX2CPP_ROUTINE_IMPL' then scopes~setScope('::class ' || className, 'CLASS')
  s~skipSeparators
  do while s~peek~kind \= 'EOF'
    bodied = .nil
    if s~lookAheadText(1) == 'ATTRIBUTE' then do
      bodied = .RxHybridAttributeDirective~new~parse(self)
      if bodied == .nil then do
        s~skipSeparators
        iterate
      end
    end
    /* ::METHOD name [options] ATTRIBUTE [options] is the method-directive spelling of ::ATTRIBUTE name (getter and
       setter); the options may come before or after ATTRIBUTE, as the interpreter's directive parser allows. */
    isAttributeMethod = .false
    if s~lookAheadText(1) == 'METHOD' then do
      k = 3
      do while s~lookAheadKind(k) \= 'SEP' & s~lookAheadKind(k) \= 'EOF'
        if s~lookAheadKind(k) == 'IDENT' & s~lookAheadText(k) == 'ATTRIBUTE' then isAttributeMethod = .true
        k = k + 1
      end
    end
    if isAttributeMethod then do
      s~expect('::'); s~expect('METHOD')
      attributeName = s~next~text
      attributeOptions = .RxHybridMethodOptions~new
      do while s~peek~kind == 'IDENT'
        word = s~next~text~upper
        if word \== 'ATTRIBUTE' then attributeOptions~add(s, word)
      end
      s~separator
      self~addAttribute(attributeName, 'BOTH', attributeOptions)
      s~skipSeparators
      iterate
    end
    if s~lookAheadText(1) == 'CONSTANT' then do
      .RxHybridConstantDirective~new~parse(self)
      s~skipSeparators
      iterate
    end
    if bodied \== .nil then directive = .array~of(bodied[1], '', bodied[2])
    else directive = .RxHybridMethodDirective~new~parse(self)
    methodName = directive[1]
    do entry over constants
      if entry[1] == methodName then s~fail('duplicate method and constant ' || methodName)
    end
    do method over methods
      if method~selector == methodName & \directive[3]~isClass then s~fail('duplicate method ' || methodName)
    end
    do method over classMethods
      if method~selector == methodName & directive[3]~isClass then s~fail('duplicate class method ' || methodName)
    end
    if className == 'RX2CPP_ROUTINE_IMPL' then scopes~setScope('::routine ' || methodName, 'ROUTINE')
    else scopes~setScope('::method ' || methodName, 'METHOD')
    current = .RxHybridMethod~new(methodName)
    current~setOptions(directive[3])
    /* a package routine is numbered as the file it came from (the combine marker before it: NativePackageRoutines) */
    if className == 'RX2CPP_ROUTINE_IMPL' & .local['RX2CPP.ROUTINEOFFSETS']~isA(.directory) then do
      routineOffset = .local['RX2CPP.ROUTINEOFFSETS'][methodName~upper]
      if routineOffset == .nil then routineOffset = 0
      self~setLineOffset(routineOffset)
    end
    s~skipSeparators
    /* Labels or SIGNAL: the body runs in a trap loop. Each label starts a case; SIGNAL label and a trapped condition
       continue the loop at that case (all active DO loops end, as in Rexx). */
    bodyLabels = s~methodBodyLabels
    callOn = s~methodBodyCallOn
    current~setTraps(bodyLabels, bodyLabels~items > 0 | s~methodBodySignals | callOn)
    /* Internal routines (CALL label / label(...)): the body becomes one function entered at label k with the call's
       arguments and variable pool (the caller's, or a PROCEDURE pool); RETURN goes back to the caller, EXIT leaves the
       method. Each activation has its own trap state. */
    internalCalls = s~methodBodyCalls(bodyLabels)
    current~setInternalCalls(internalCalls)
    current~setCallOn(callOn)
    /* TRACE A, R, L: the clauses and results of a body that can turn tracing on are traced (no native registers there:
       a traced value is the variable's) */
    current~setTraced(s~methodBodyTrace)
    .local['RX2CPP.TRACEDBODY'] = current~traced
    callOnSlot = 0
    current~setReplies(s~methodBodyReply & className \== 'RX2CPP_ROUTINE_IMPL')
    /* SELF as a variable (set here, in the method's own pool); a routine's SELF is an ordinary variable, unset */
    if className \== 'RX2CPP_ROUTINE_IMPL' then do
      current~setSelfVariable(s~methodBodySelfVariable)
      if current~selfVariable then current~addRaw('rx::set(vars, "SELF", rx::selfObject());')
    end
    if current~hasInternalCalls then do
      /* EXIT in an internal routine that a CALL instruction called (_rxExitByReturn) leaves it with the value in
         _rxExitPending, and each CALL instruction on the way out returns at once: the method's own body returns the
         value. A C++ exception through these bodies cost the compiled Rexx Parser 9,110 throws a pass, each a scan
         of this function's whole unwind table (about 10% of the run). Called as a function (an expression) the
         routine still throws MethodExit. */
      current~addRaw('std::optional<std::optional<rx::Value>> _rxExitPending; bool _rxExitByReturn = false; (void)_rxExitPending; (void)_rxExitByReturn;')
      current~addRaw('std::function<rx::Value(int, const std::vector<std::optional<rx::Value>> &, rx::Variables &, bool)> _rxBody;')
      current~addRaw('_rxBody = [&](int _rxEntry, const std::vector<std::optional<rx::Value>> &arguments, rx::Variables &vars, bool _rxInternal) -> rx::Value {')
      current~addRaw('(void)_rxInternal; (void)arguments;')
      current~addRaw('/*RX2CPP:CLAUSETABLE*/')
      tableSlot = current~instructions~items
      /* PARSE ARG / ARG read this activation's own arguments (an internal routine's, not the method's). */
      current~addRaw('std::vector<rx::Value> _rxProgramArgs; _rxProgramArgs.reserve(arguments.size()); for (const auto &_a : arguments) _rxProgramArgs.push_back(_a ? *_a : rx::Value::string(std::string())); (void)_rxProgramArgs;')
      current~addRaw('rx::MethodTraps _rxTrap; int _rxAt = _rxEntry; std::size_t _rxLine = 0; (void)_rxLine;')
      if current~callOn then callOnSlot = self~emitCallOnDispatch(current, internalCalls)
      current~addRaw('_rxSignal: for (;;) { try { switch (_rxAt) { case 0: { if (false) goto _rxSignal;' .RxNative~invalidateAll)
    end
    else if current~trapped then do
      current~addRaw('rx::MethodTraps _rxTrap; int _rxAt = 0; std::size_t _rxLine = 0; (void)_rxLine;')
      if current~callOn then callOnSlot = self~emitCallOnDispatch(current, internalCalls)
      current~addRaw('_rxSignal: for (;;) { try { switch (_rxAt) { case 0: { if (false) goto _rxSignal;' .RxNative~invalidateAll)
    end
    afterLabel = .false
    entryChecked = .false
    do while s~peek~kind \= 'EOF' & \s~is('::')
      if current~trapped & s~atLabel then do
        labelToken = s~next
        labelName = labelToken~text
        colon = s~peek
        s~expect(':')
        current~addRaw('} [[fallthrough]]; case ' || current~labels[labelName] || ': {')
        /* TRACE A, R, L (RexxActivation::traceLabel): the label, its name and colon */
        if current~traced then current~addRaw(self~traceCall('traceLabel', self~traceText(labelToken, colon~line, colon~col)))
        /* entered by SIGNAL, a trapped condition or an internal routine call: the native registers start empty */
        clear = .RxNative~invalidateAll
        if clear \== '' then current~addRaw(clear)
        afterLabel = .true
        s~skipSeparators
        iterate
      end
      if current~hasReturn & \current~trapped then s~fail('statement after RETURN')
      if current~isAbstract then s~fail('an ABSTRACT method has no body')
      /* TRACE A, R, L, I turned on by the first instruction of a method or routine (after EXPOSE): its entry is traced
         (RexxActivation::traceEntry: >I>), and its end (<I<, rx::InvocationTrace) */
      entryCheck = current~traced & \entryChecked & \afterLabel & \(className == 'RX2CPP_ROUTINE_IMPL' & methodName == 'RX2CPP_MAIN') & \s~is('EXPOSE')
      if current~traced & \s~is('EXPOSE') then entryChecked = .true
      self~emitStatement
      if entryCheck then current~addRaw('_rxInvocation.enter();')
      s~skipSeparators
    end
    /* the routine handlers of CALL ON, now that the body named them all */
    if callOnSlot > 0 then current~instructions[callOnSlot] = self~callOnExternalCode(current)
    if current~selector \= 'INIT' & \current~hasReturn & \current~isAbstract & \current~trapped then current~returnValue('rx::noResult()')
    if current~trapped then do
      /* (running off the end in an internal routine is an EXIT: 98.953 when a FINALLY clause of its caller runs, raised
         here, inside the trap loop, so that the routine's traps see it as the interpreter's exitFrom does) */
      if current~hasInternalCalls then current~addRaw('if (_rxInternal) rx::finallyBodyCheck("EXIT");')
      current~addRaw('} } break; }')
      current~addRaw('catch (const rx::SignalJump &_rxJump) { _rxAt = _rxJump.target; rx::traceIndentReset(); rx::set(vars, "SIGL", rx::Value::string(std::to_string(_rxJump.line))); }')
      current~addRaw('catch (const rx::MethodExit &) { throw; }')   /* EXIT from an internal routine is not a condition */
      current~addRaw('catch (...) { _rxAt = _rxTrap.fire(vars, _rxLine, std::current_exception()); if (_rxAt < 0) throw; rx::traceIndentReset(); } }')
      /* an internal routine that runs off the end of the code ends the method or program, as EXIT does (RexxActivation:
         the end of the code is exitFrom(OREF_NULL)): through the CALL instructions (_rxExitPending) or MethodExit */
      if current~hasInternalCalls then
        current~addRaw('if (_rxInternal) { if (_rxExitByReturn) { _rxExitPending.emplace(std::nullopt); return rx::Value::string(std::string()); } throw rx::MethodExit{std::nullopt}; }')
      if current~selector \= 'INIT' then current~addRaw('return rx::noResult();')
    end
    if current~hasInternalCalls then do
      if current~selector == 'INIT' then current~addRaw('return rx::Value::string(std::string());')
      current~addRaw('};')
      if current~clauses~items > 0 then current~instructions[tableSlot] = current~clauseTable(className, className == 'RX2CPP_ROUTINE_IMPL' & current~selector == 'RX2CPP_MAIN')
      current~addRaw('try { return _rxBody(0, arguments, vars, false); }')
      current~addRaw('catch (const rx::MethodExit &_rxExit) { if (_rxExit.value) return *_rxExit.value; return rx::noResult(); }')
    end
    current~useLocalSlots(current~hasInternalCalls)
    if directive[3]~isClass then classMethods~append(current)
    else methods~append(current)
    scopes~endScope
  end
  /* An empty class (::class X subclass Y) is valid Rexx: it only inherits. */
  if className \= 'RX2CPP_ROUTINE_IMPL' & parentName == '' & \isMixin then self~ensureInit
  if className \= 'RX2CPP_ROUTINE_IMPL' then scopes~endScope
  return self
::requires 'core/RxStream.cls'
::requires 'core/RxLexer.cls'
::requires 'rules/ExprAtom.cls'
::requires 'hybrid/rules/HybridExprNoMessage.cls'
::requires 'rules/ExprUnary.cls'
::requires 'rules/ExprMultiply.cls'
::requires 'rules/ExprAdd.cls'
::requires 'rules/ExprConcat.cls'
::requires 'rules/ExprCompare.cls'
::requires 'rules/ExprLogical.cls'
::requires 'hybrid/compiler/RxHybridMethod.cls'
::requires 'core/RxQuote.cls'
::requires 'hybrid/compiler/RxHybridRules.cls'
::requires 'hybrid/rules/HybridClassDirective.cls'
::requires 'hybrid/rules/HybridMethodDirective.cls'
::requires 'hybrid/rules/HybridAttributeDirective.cls'
::requires 'hybrid/rules/HybridConstantDirective.cls'
::requires 'hybrid/rules/HybridFunctionCall.cls'

::requires 'core/RxWhenDealingWith.cls'
/* The statement rules ask the scope what it allows; native methods and routines always bind arguments. */
::class RxHybridScopeView public
::method bindsArguments
  return .true
::method isEntryFunction
  return .false
/* The class-object side of a native class: its CLASS methods and attributes, with their own generated state object.
   It is declared inside the same ::class section and shares no fields with the instances. */
::class RxHybridClassSide public
::attribute owner get
::attribute className get
::attribute methods get
::method init
  expose owner className methods
  use arg owner
  className = owner~className || '__CLASS'
  methods = owner~classMethods
::method constants
  return .array~new
::method parentName
  return ''
::method externalParent
  return ''
::method isMixin
  return .false
::method mixinNames
  return .array~new
::method isClassSide
  return .true
::method classMethods
  return .array~new
::requires 'rules/RxBuiltinRules.cls'
::requires 'rules/RxNative.cls'
::requires 'rules/CompoundSymbols.cls'
