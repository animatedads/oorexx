/* A loop with INTERPRET clauses in its body, run in the interpreter as a whole (Tom Dyer's design, 2026-12-26: detect
   the conditions, roll the loop into the same code). Every INTERPRET is a trip to the interpreter; a loop of them makes
   one trip when the loop goes along (rx::rollLoop).

   This is the translator's part: does the loop qualify, and its text. It qualifies when
     - it is a DO / LOOP with a control variable, a count, FOREVER or a WHILE / UNTIL alone (no OVER, WITH, COUNTER, or
       LABEL that is not the control variable), without CATCH or FINALLY clauses (rollLoop asks whether TRACE is on);
     - its body has an INTERPRET as a clause of its own (not after THEN or ELSE);
     - its other clauses are assignments, messages, SAY, NOP, PARSE VAR / VALUE, IF, LEAVE and ITERATE (of this loop), and their
       functions are built in and keep nothing with the activation (streams, clock, the seed of RANDOM): what the
       interpreter runs as compiled code does, and reaches no label of the body.
   The text is the source from the first clause to the END, on its own lines (a traceback, a command's trace and SIGL give
   line numbers), after a DO that takes the start, BY, TO and FOR as compiled code evaluated them. Changed in it:
     INTERPRET expr   the string goes through RX2CPP_ROLL, which hands it back, or ends the loop when it cannot run there:
                      the compiled loop then goes on at that clause (rx::InterpretLoop)
     LEAVE            leaves a mark first (a loop left has no last test)
   Claude (Opus 5.6), 2026-12-26. */
::class RxLoopRoll public
::attribute suffix get
::attribute text get
::attribute clauses get        /* number of an INTERPRET clause in the body -> .true */
/* The plan of the loop whose header has just been read (the stream is at its body), or .nil. condition: the first token
   of WHILE / UNTIL, .nil without one; last: the header's last token. */
::method of class
  use arg ctx, doToken, suffix, form, control, label, counter, condition, last, hasTo, hasFor
  if value('RX2CPP_HOST_API', , 'ENVIRONMENT') == '' then return .nil
  if wordpos(form, 'CONTROLLED COUNT FOREVER') == 0 | counter \== '' | (label \== '' & label \== control) then return .nil
  if control~pos('.') > 0 then return .nil
  if \ctx~hasMethod('SOURCELINEAT') then return .nil
  if \ctx~current~hasMethod('CLAUSES') then return .nil
  if ctx~hasMethod('FINALLYLINE') then if ctx~finallyLine \= 0 then return .nil
  plan = self~new(ctx, suffix, control, label)
  if condition \== .nil then if condition~line \= doToken~line | last~endLine \= doToken~line then return .nil
  if \plan~body then return .nil
  if \plan~header(doToken, form, condition, last, hasTo, hasFor) then return .nil
  return plan
::method init
  expose ctx suffix control label clauses edits
  use arg ctx, suffix, control, label
  clauses = .directory~new
  edits = .array~new
/* the clauses of the body, by their tokens */
::method body private
  expose ctx control label clauses edits first endToken
  s = ctx~stream
  s~skipSeparators
  first = s~peek
  i = 0; number = 0
  found = .false; continues = .false     /* continues: an ELSE belongs to the IF before it */
  do forever
    t = s~lookAheadToken(i)
    if t~kind == 'SEP' then do; i += 1; iterate; end
    if t~kind \== 'IDENT' then return .false
    if t~text == 'END' then do
      if \found then return .false
      endToken = t
      return self~edited
    end
    if t~text == 'ELSE' & continues then nop
    else number += 1
    continues = .false
    /* one clause of the body: an instruction, or an IF with the instructions after its THEN and ELSE */
    nested = .false
    do forever
      t = s~lookAheadToken(i); next = s~lookAheadToken(i + 1)
      if t~kind \== 'IDENT' then return .false
      word = t~text
      isOp = next~kind == 'OP'
      select
        when word == 'ELSE' then do; nested = .true; i += 1; iterate; end
        when isOp & wordpos(next~text, '= += -= *= /= %= //= **= ||= &= |= &&= ~ ~~ [') > 0 then nop
        when word == 'INTERPRET' then do
          if nested then return .false
          e = self~clauseEnd(i + 1, .true)
          if e <= i then return .false
          l = s~lookAheadToken(e)
          if l~endLine \= t~line then return .false
          clauses[number] = .true
          edits~append(.array~of(t~line, t~col, l~endCol, number, next~col))
          found = .true
        end
        when wordpos(word, 'SAY NOP') > 0 then nop
        when word == 'PARSE' then do     /* (of this level: no source, version, arguments, queue or input) */
          k = i + 1
          do while wordpos(s~lookAheadText(k), 'UPPER LOWER CASELESS') > 0; k += 1; end
          if wordpos(s~lookAheadText(k), 'VAR VALUE') = 0 then return .false
        end
        when word == 'IF' then do
          e = self~clauseEnd(i + 1, .false)
          if e < 0 then return .false
          i = e + 1
          do while s~lookAheadToken(i)~kind == 'SEP'; i += 1; end
          if s~lookAheadToken(i)~kind \== 'IDENT' | s~lookAheadToken(i)~text \== 'THEN' then return .false
          i += 1
          do while s~lookAheadToken(i)~kind == 'SEP'; i += 1; end
          nested = .true; continues = .true
          iterate
        end
        when word == 'LEAVE' | word == 'ITERATE' then do
          l = t
          if next~kind == 'IDENT' then do
            if next~text \== control | control == '' then return .false
            l = next
          end
          if word == 'LEAVE' then edits~append(.array~of(t~line, t~col, l~endCol, 0, 0))
          if l~endLine \= t~line then return .false
        end
        otherwise return .false
      end
      e = self~clauseEnd(i, .false)
      if e < 0 then return .false
      i = e + 1
      if nested then do   /* (an ELSE on its own line belongs to it) */
        k = i
        do while s~lookAheadToken(k)~kind == 'SEP'; k += 1; end
        if s~lookAheadToken(k)~kind == 'IDENT' then if s~lookAheadToken(k)~text == 'ELSE' & s~lookAheadText(k + 1) \== '=' then do
          i = k + 1
          do while s~lookAheadToken(i)~kind == 'SEP'; i += 1; end
          iterate
        end
      end
      leave
    end
  end
/* The last token of the clause (before its separator, or the THEN of an IF), when all of it can run in the interpreter as
   in compiled code; -1 when not. whole: a comma outside parentheses is no part of it. */
::method clauseEnd private
  expose ctx
  use arg i, whole
  s = ctx~stream
  conditional = i > 0
  if conditional then conditional = s~lookAheadText(i - 1) == 'IF' & s~lookAheadKind(i - 1) == 'IDENT'
  depth = 0
  do forever
    t = s~lookAheadToken(i)
    select
      when t~kind == 'EOF' then return -1
      when t~kind == 'SEP' then return i - 1
      when t~kind == 'IDENT' & depth == 0 & t~text == 'THEN' & conditional then return i - 1
      when t~kind == 'DOTIDENT' then if wordpos(t~text, 'CONTEXT LINE METHODS ROUTINES RESOURCES') > 0 then return -1
      when t~kind == 'OP' then select
        when wordpos(t~text, '( [') > 0 then depth += 1
        when wordpos(t~text, ') ]') > 0 then depth -= 1
        when t~text == ',' & whole & depth <= 0 then return -1
        when wordpos(t~text, ': :: ...') > 0 then return -1
        otherwise nop
      end
      when t~kind == 'IDENT' | t~kind == 'STRING' then do
        if t~kind == 'IDENT' then if wordpos(t~text, 'SUPER') > 0 | t~text~left(6) == 'RX2CPP' then return -1
        n = s~lookAheadToken(i + 1)
        if n~kind == 'OP' then if n~text == '(' & n~line = t~endLine & n~col = t~endCol then do
          message = .false
          if i > 0 then message = s~lookAheadKind(i - 1) == 'OP' & wordpos(s~lookAheadText(i - 1), '~ ~~') > 0
          if \message then do
            if t~kind == 'STRING' then return -1
            if wordpos(t~text, self~class~builtins) == 0 then return -1
            if ctx~current~hasMethod('LABELS') then if ctx~current~labels \== .nil then if ctx~current~labels~hasIndex(t~text) then return -1
          end
        end
      end
      otherwise nop
    end
    i += 1
  end
::method builtins class
  return 'ABBREV ABS ADDRESS ARG B2X BITAND BITOR BITXOR C2D C2X CENTER CENTRE CHANGESTR  COMPARE' -
         'COPIES COUNTSTR D2C D2X DATATYPE DELSTR DELWORD DIGITS ERRORTEXT FILESPEC FORM FORMAT FUZZ INSERT LASTPOS' -
         'LEFT LENGTH LOWER MAX MIN OVERLAY POS REVERSE RIGHT SIGN SPACE STRIP' -
         'SUBSTR SUBWORD TRANSLATE TRUNC UPPER VERIFY WORD WORDINDEX WORDLENGTH WORDPOS WORDS X2B X2C X2D XRANGE'
/* the source of the body with its edits, first clause to END */
::method edited private
  expose ctx edits first endToken bodyText
  bodyText = ''
  at = 1
  do l = first~line to endToken~line
    source = ctx~sourceLineAt(l)
    if l = endToken~line then source = source~left(endToken~endCol - 1)
    from = 1
    if l = first~line then from = first~col
    out = ''
    do while at <= edits~items
      e = edits[at]
      if e[1] \= l then leave
      out = out || source~substr(from, e[2] - from)
      if e[4] = 0 then out = out || 'do; rx2cpplx = -1; leave; end'
      else out = out || "interpret RX2CPP_ROLL('" || '01'x || "', " || e[4] || ", @" || e[4] || "@, " || source~substr(e[5], e[3] - e[5]) || "); if rx2cpplx \== 0 then leave"
      from = e[3]
      at += 1
    end
    if bodyText \== '' | l > first~line then bodyText = bodyText || '0a'x
    bodyText = bodyText || out || source~substr(from)
  end
  return at > edits~items
::method header private
  expose control text bodyText first ctx
  use arg doToken, form, condition, last, hasTo, hasFor
  text = 'do counter rx2cpplc'
  select
    when form == 'CONTROLLED' then do
      text = text control '=' control 'by rx2cpplb'
      if hasTo then text = text 'to rx2cpplt'
      if hasFor then text = text 'for rx2cpplf'
    end
    when form == 'COUNT' then text = text 'rx2cpplf'
    otherwise if condition == .nil then text = text 'forever'
  end
  if condition \== .nil then do
    s = ctx~stream
    do i = 0 to -200 by -1 until s~lookAheadToken(i) == condition; end    /* (its tokens: run there on every pass) */
    if i < -200 then return .false
    if self~clauseEnd(i, .false) < 0 then return .false
    text = text ctx~sourceLineAt(condition~line)~substr(condition~col, last~endCol - condition~col)
  end
  text = text || ';' || copies('0a'x, first~line - doToken~line) || bodyText
  return .true
/* The clause numbers of the INTERPRETs become the entries of their clauses in the table (known once the body is compiled) */
::method place
  expose text
  use arg entries
  do n over entries~allIndexes
    text = text~changeStr('@' || n || '@', entries[n])
  end
  return text
::requires 'core/RxQuote.cls'
