/* A PARSE template, as LanguageParser::parseNew builds it: a list of triggers, each a pattern with the variables
   written before it (the last trigger, the template's end, has no pattern). Patterns:
     'string' | (expr)                    search (CASELESS: caseless search)
     n | =n | =(expr)                     absolute position
     +n | +(expr)   -n | -(expr)          relative position (- : the backward rule)
     >n | >(expr)   <n | <(expr)          length positions
   A variable is a symbol, a message term (d~name, a[i]) or the placeholder '.'.
   parse answers an array of triggers; each trigger is an array: the C++ movement call on the cursor _pc (or '' for
   the end), then the targets. emit writes the C++ that runs them in order, so a pattern's expression is evaluated
   when its trigger runs (after the variables before it are assigned), as interpreted (RexxTarget, ParseTrigger). */
::class RxParseTemplateRules public
::method parse class
  use arg ctx, commaDelimited
  if arg(2, O) then commaDelimited = .false
  s = ctx~stream
  /* TRACE R (ParseTrigger): each pattern's value when its trigger runs, each variable's value once assigned */
  traced = .false
  if ctx~hasMethod('TRACED') then traced = ctx~traced
  depth = 0
  if traced then depth = ctx~traceDepth
  triggers = .array~new
  current = .array~new                  /* the targets waiting for the next pattern */
  do while s~peek~kind \= 'SEP' & s~peek~kind \= 'EOF' & \s~is(',')
    t = s~peek
    move = ''
    select
      when t~kind == 'IDENT' & .RxMessageTarget~isTarget(ctx) then current~append(.RxMessageTarget~parse(ctx))
      when t~kind == 'IDENT' then current~append('VAR:' || s~next~text)
      when s~accept('.') then current~append('.')
      when t~kind == 'INT' | t~kind == 'NUMBER' then move = 'absolute(' || self~tracedPosition(s~next~text, traced, depth) || ')'
      when t~kind == 'OP' & wordpos(t~text, '= + - < >') > 0 then do
        op = s~next~text
        select
          when op == '=' then call = 'absolute'
          when op == '+' then call = 'forward'
          when op == '-' then call = 'backward'
          when op == '>' then call = 'forwardLength'
          otherwise call = 'backwardLength'
        end
        if s~accept('(') then do
          expr = ctx~logicalExpr~parse(ctx)
          s~expect(')')
          if traced then expr = 'rx::tracedResult(' || expr || ', ' || depth || ')'
          move = call || '(rx::ParseCursor::position(' || expr || ', vars.numeric))'
        end
        else if s~peek~kind == 'INT' | s~peek~kind == 'NUMBER' then move = call || '(' || self~tracedPosition(s~next~text, traced, depth) || ')'
        else if s~peek~kind == 'SEP' | s~peek~kind == 'EOF' then s~fail('PARSE: a position is expected after' op)
        else s~fail('PARSE: a position (a number or an expression in parentheses) is expected after' op)
      end
      when t~kind == 'STRING' then do
        pattern = 'rx::Value::string(' || .RxQuote~cpp(s~next~text) || ')'
        if traced then pattern = 'rx::tracedResult(' || pattern || ', ' || depth || ')'
        move = 'search(' || pattern || ')'
      end
      when s~accept('(') then do
        expr = ctx~logicalExpr~parse(ctx)
        s~expect(')')
        if traced then expr = 'rx::tracedResult(' || expr || ', ' || depth || ')'
        move = 'search(' || expr || ')'
      end
      otherwise s~fail('unsupported PARSE template component')
    end
    if move \== '' then do
      trigger = .array~of(move)
      do target over current; trigger~append(target); end
      triggers~append(trigger)
      current = .array~new
    end
  end
  trigger = .array~of('')
  do target over current; trigger~append(target); end
  triggers~append(trigger)
  /* (traced: the depth of its variables' traces, after the triggers) */
  if traced then triggers~append(.array~of('TRACED', depth))
  return triggers
/* A constant position, traced as written when TRACE R is on (ParseTrigger::integerTrigger) */
::method tracedPosition class private
  use arg text, traced, depth
  position = self~constantPosition(text)
  if \traced then return position
  return '(rx::traceResult(rx::Value::string(' || .RxQuote~cpp(text) || '), ' || depth || '), ' || position || ')'
/* A constant symbol position: a whole number of digits is used as is; any other (1e1, 3.0) is converted when it runs. */
::method constantPosition class private
  use arg text
  if verify(text, '0123456789') == 0 & text~length <= 18 then return text
  return 'rx::ParseCursor::position(rx::Value::number(' || .RxQuote~cpp(text) || '), vars.numeric)'
/* The C++ of one template's triggers on the cursor _pc. */
::method emit class
  use arg ctx, depth, triggers
  traceDepth = ''
  if triggers~items > 0 then if triggers[triggers~items][1] == 'TRACED' then do
    traceDepth = triggers[triggers~items][2]
    triggers = triggers~section(1, triggers~items - 1)
  end
  do trigger over triggers
    count = trigger~items - 1
    if trigger[1] == '' then do
      if count == 0 then iterate      /* the end with no variables: nothing to do */
      ctx~line(depth, '_pc.toEnd();')
    end
    else ctx~line(depth, '_pc.' || trigger[1] || ';')
    do i = 1 to count
      target = trigger[i + 1]
      last = i == count
      if target == '.' then do
        if last then ctx~line(depth, '_pc.skipRest();')
        else ctx~line(depth, '_pc.skipWord();')
        iterate
      end
      if last then piece = '_pc.rest()'
      else piece = '_pc.word()'
      if traceDepth \== '' then do
        /* (the value assigned, then traced) */
        if target~left(4) == 'VAR:' then store = .RxCompoundSymbols~store(target~substr(5), '_rxPv')
        else store = target~changeStr('RX2CPP_TARGET_VALUE', '_rxPv')
        ctx~line(depth, '{ rx::Value _rxPv = ' || piece || '; ' || store || ' rx::traceResult(_rxPv, ' || traceDepth || '); }')
        iterate
      end
      if target~left(4) == 'VAR:' then ctx~line(depth, .RxCompoundSymbols~store(target~substr(5), piece))
      else ctx~line(depth, target~changeStr('RX2CPP_TARGET_VALUE', piece))
    end
  end
::requires 'rules/CompoundSymbols.cls'
::requires 'rules/MessageTarget.cls'
::requires 'core/RxQuote.cls'
