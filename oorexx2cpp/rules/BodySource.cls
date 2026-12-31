/* .CONTEXT~EXECUTABLE~SOURCE: where each method, routine and the main program begins and ends, as the parser sets a
   code object's location (LanguageParser): it begins right after its directive's clause (after a ; on the same line,
   else at the next line) and ends at the next directive's :: ; a :: at the start of a line ends it at the end of the line
   before. The lines are taken from that location when asked (rx::bodySourceLines, ProgramSource::extractSourceLines).
   Claude (Sonnet 5.6), 2026-12-31 */
::class RxBodySource public
/* the file's lines, as the interpreter splits them: LF, a CR before it dropped */
::method lines class
  use arg source
  lines = source~makeArray('0a'x)
  do i = 1 to lines~items
    if lines[i]~right(1) == '0d'x then lines[i] = lines[i]~left(lines[i]~length - 1)
  end
  return lines
/* a Directory: "M CLASS NAME", "C CLASS NAME" (class method), "R  NAME" (routine) -> "line offset endLine endOffset"
   (lines from 1, offsets from 0; line 0: nothing) */
::method locations class
  use arg lines
  text = .mutableBuffer~new
  resource = .false
  do i = 1 to lines~items
    oneLine = lines[i]
    /* (the data of a ::RESOURCE is not Rexx: the lexer does not see it) */
    if resource then do
      if oneLine~strip~upper~abbrev('::END') then resource = .false
      text~append('0a'x)
    end
    else do
      text~append(oneLine, '0a'x)
      if oneLine~word(1)~upper == '::RESOURCE' then resource = .true
    end
  end
  tokens = .RxLexer~new(text~string)~scan
  found = .directory~new
  className = ''
  key = 'R  RX2CPP_MAIN'
  second = ''
  startLine = 1; startOffset = 0
  i = 1
  do while i <= tokens~items
    tok = tokens[i]
    atStart = i == 1
    if \atStart then atStart = tokens[i - 1]~kind == 'SEP'
    if \(atStart & tok~kind == 'OP' & tok~text == '::') then do
      i = i + 1
      iterate
    end
    if key \== '' then do
      if tok~col == 1 then do
        previous = tok~line - 1
        if startLine > previous then location = '0 0 0 0'
        else location = startLine startOffset previous lines[previous]~length
      end
      else location = startLine startOffset tok~line (tok~col - 1)
      found[key] = location
      if second \== '' then found[second] = location
    end
    words = .array~new
    do j = i + 1 to tokens~items while tokens[j]~kind \== 'SEP' & tokens[j]~kind \== 'EOF'
      words~append(tokens[j])
    end
    key = ''; second = ''
    if words~items >= 2 then do
      what = words[1]~text~upper
      name = words[2]~text~upper
      side = 'M'; options = ''
      do k = 3 to words~items
        if words[k]~kind == 'IDENT' then options = options words[k]~text~upper
      end
      if wordpos('CLASS', options) > 0 then side = 'C'
      select
        when what == 'CLASS' then className = name
        when what == 'ROUTINE' then key = 'R  ' || name
        when what == 'METHOD' then key = side className name
        when what == 'ATTRIBUTE' then do
          if wordpos('SET', options) > 0 then key = side className name || '='
          else do
            key = side className name
            if wordpos('GET', options) == 0 then second = key || '='
          end
        end
        otherwise nop
      end
    end
    /* the body starts after the clause's separator; a directive that ends the file has nothing after it */
    startLine = lines~items + 1; startOffset = 0
    if j <= tokens~items then if tokens[j]~kind == 'SEP' then do
      startLine = tokens[j]~endLine; startOffset = tokens[j]~endCol - 1
    end
    i = j + 1
  end
  if key \== '' then do
    count = lines~items
    if count == 0 then location = '0 0 0 0'
    else location = startLine startOffset count lines[count]~length
    found[key] = location
    if second \== '' then found[second] = location
  end
  return found
::requires 'core/RxLexer.cls'
