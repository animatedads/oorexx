/* OodFlowRexx.cls -- ooRexx itself as charts (v0.4): live classes as a
   class diagram, and a method's (or any routine's) source as a flow chart.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   Nothing in this file needs ooDialog.

   OodFlowRexx~classes(what) -- what: a package, or an array of class
   objects.  A CLASS node a class; a row an attribute (ATTR), a constant
   (ATTR, CLASS) or a method (METHOD, PRIVATE, CLASS), in the order the
   source has them and spelt as it spells them (ooRexx keeps names in upper
   case; the source is read for the spelling).  Each method row's data is
   its Method object, so the chart can open its flow on a double click
   (bodyFor).  INHERITS from a class to its superclass and to each mixin
   it inherits, when those are in the chart; USES from a class to each
   other class in the chart its methods name (.Name).

   OodFlowRexx~flow(source, title) -- a FLOW graph of Rexx source (an array
   of lines): START, then a node a clause, steps of plain clauses put
   together up to three to a box; IF a DECISION with yes and no; DO with a
   loop spec a DECISION the loop goes back to (each, done), a plain DO a
   block; SELECT a chain of WHEN decisions and OTHERWISE; RETURN, EXIT,
   RAISE and SIGNAL an END; CALL a SUB; SAY and USE ARG an IO; LEAVE and
   ITERATE go to the loop's way out and back to its top.  Each node's data
   is the number of the line its clause starts on, so a tracer can call the
   chart's reached with nodeForLine.  Comments and continuations (a line
   ending in a comma) are understood; THEN, ELSE and OTHERWISE may be on the
   same line as what follows them.
*/

::class OodFlowRexx public

/* ---- classes ---- */
::method classes class
  use strict arg what
  graph = .OodFlowGraph~new
  graph~diagram = "CLASS"
  list = .array~new
  if what~isA(.Package) then do
    pkg = what
    t = pkg~classes
    do c over t~allItems
      list~append(c)
    end
  end
  else list = what
  order = .array~new                   -- by the line each class starts on in its source
  do c over list
    order~append(.array~of(self~classLine(c), order~items + 1, c))
  end
  order~sortWith(.OodFlowRexxKeyOrder~new)
  nodes = .identityTable~new
  do item over order
    c = item[3]
    n = graph~addNode(self~spelling(c), "CLASS")
    nodes[c] = n
    self~members(c, n)
  end
  do item over order                   -- INHERITS: to the superclass, then to the mixins
    c = item[3]
    do s over c~superClasses
      if nodes~hasIndex(s) then do
        e = graph~addEdge(nodes[c], nodes[s])
        e~relation = "INHERITS"
      end
    end
  end
  do item over order                   -- USES: other classes the methods name
    c = item[3]
    text = self~sourceOf(c)~makeString("L", " ")~upper
    do other over order
      o = other[3]
      if o == c | c~superClasses~hasItem(o) then iterate
      if self~names(text, o~id) then do
        e = graph~addEdge(nodes[c], nodes[o])
        e~relation = "USES"
      end
    end
  end
  return graph

::method names class private         -- does the text (upper case) name .ID as a word?
  use strict arg text, id
  key = "." || id~upper
  at = 1
  do forever
    at = text~pos(key, at)
    if at == 0 then return .false
    after = text~subchar(at + key~length)
    if "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_."~pos(after) == 0 | after == "" then return .true
    at = at + 1
  end

::method classLine class private     -- where the class starts in its package's source (0 when unknown)
  use strict arg c
  src = self~packageSource(c)
  do i = 1 to src~items
    l = src[i]~strip
    if l~left(7)~caselessEquals("::class") then if l~word(2)~strip("B", '"')~strip("B", "'")~caselessEquals(c~id) then return i
  end
  return 0

::method packageSource class private
  use strict arg c
  signal on syntax name none
  p = c~package
  if p == .nil then return .array~new
  return p~source
none:
  return .array~new

::method spelling class private      -- the class's name as its source spells it
  use strict arg c
  src = self~packageSource(c)
  i = self~classLine(c)
  if i > 0 then return src[i]~strip~word(2)~strip("B", '"')~strip("B", "'")
  return c~id

::method sourceOf class private      -- the lines of the class's directives, from its ::class to the next
  use strict arg c
  src = self~packageSource(c)
  i = self~classLine(c)
  out = .array~new
  if i == 0 then return out
  do j = i + 1 to src~items
    if src[j]~strip~left(7)~caselessEquals("::class") | src[j]~strip~left(10)~caselessEquals("::requires") | src[j]~strip~left(9)~caselessEquals("::routine") then leave
    out~append(src[j])
  end
  return out

/* The rows: the class's directives in the order written; without source,
   its methods as ooRexx has them. */
::method members class private
  use strict arg c, n
  lines = self~sourceOf(c)
  seen = .set~new
  if lines~items > 0 then do
    do l over lines
      t = l~strip
      if t~left(2) \== "::" then iterate
      parse var t dir name opts
      dir = dir~upper
      name = name~strip("B", '"')~strip("B", "'")
      opts = opts~upper
      if wordPos(dir, "::METHOD ::ATTRIBUTE ::CONSTANT") == 0 then iterate
      marks = ""
      if wordPos("PRIVATE", opts) > 0 then marks = "PRIVATE"
      if wordPos("CLASS", opts) > 0 then marks = marks "CLASS"
      if dir == "::CONSTANT" then do
        parse var t . . value
        value = value~strip
        if value~length > 18 then value = value~left(15) || "..."
        r = n~addRow(name, ("=" value)~strip, "ATTR", marks "CLASS")
        iterate
      end
      if dir == "::ATTRIBUTE" | name~right(1) == "=" then do
        base = name
        if base~right(1) == "=" then base = base~left(base~length - 1)
        if seen~hasIndex(base~upper) then iterate
        seen~put(base~upper)
        if dir == "::METHOD" then do      -- a setter written as a method: a row of its own
          if n~row(base) \== .nil then iterate
        end
        n~addRow(base, "", "ATTR", marks)
        iterate
      end
      if seen~hasIndex(name~upper "M") then iterate
      seen~put(name~upper "M")
      r = n~addRow(name, "", "METHOD", marks)
      r~data = self~methodOf(c, name, wordPos("CLASS", opts) > 0)
    end
    return
  end
  s = c~methods(.nil)
  names = .array~new
  do while s~available
    names~append(s~index)
    s~next
  end
  names~sortWith(.CaselessComparator~new)
  do name over names
    m = c~method(name)
    if name~right(1) == "=" then iterate
    marks = ""
    if m~isPrivate then marks = "PRIVATE"
    if names~hasItem(name"=") then n~addRow(name~lower, "", "ATTR", marks)
    else do
      r = n~addRow(name~lower, "", "METHOD", marks)
      r~data = m
    end
  end

::method methodOf class private
  use strict arg c, name, isClass
  signal on syntax name none
  if isClass then return c~instanceMethod(name~upper)
  return c~method(name~upper)
none:
  return .nil

::method bodyFor class               -- the flow of a row's method, or .nil
  use strict arg row
  m = row~data
  if m == .nil then return .nil
  if \m~isA(.Method) & \m~isA(.Routine) then return .nil
  src = m~source
  if src~items == 0 then return .nil
  g = self~flow(src, row~node~id"~"row~name)
  return g

/* ---- a flow from source ---- */
::method flow class
  use strict arg source, title = "routine"
  return .OodFlowRexxFlow~new~build(source, title)

::method nodeForLine class           -- the node of a flow whose clause is on (or nearest before) a line
  use strict arg graph, line
  best = .nil
  bestLine = 0
  do n over graph~nodes
    d = n~data
    if \datatype(d, "W") then iterate
    if d <= line & d > bestLine then do
      best = n
      bestLine = d
    end
  end
  return best

::class OodFlowRexxKeyOrder
::method compare
  use strict arg a, b
  if a[1] < b[1] then return -1
  if a[1] > b[1] then return 1
  if a[2] < b[2] then return -1
  if a[2] > b[2] then return 1
  return 0

/* The builder of one flow: clauses, then a walk that makes nodes and edges. */
::class OodFlowRexxFlow
::method build
  expose graph clauses k count lastStep lastLines loops
  use strict arg source, title
  graph = .OodFlowGraph~new
  graph~title = title
  clauses = self~clauses(source)
  k = 1
  count = 0
  lastStep = .nil
  lastLines = 0
  loops = .array~new
  start = self~node("START", title, 0)
  pending = .array~of(.array~of(start, ""))
  do while k <= clauses~items & count < 400
    pending = self~statement(pending)
  end
  if pending~items > 0 then do
    done = self~node("END", "end", 0)
    self~join(pending, done)
  end
  return graph

::method node private
  expose graph count lastStep
  use strict arg kind, text, line
  count = count + 1
  n = graph~addNode("n"count, kind, text)
  n~data = line
  lastStep = .nil
  return n

::method join private
  expose graph
  use strict arg pending, node
  do p over pending
    graph~addEdge(p[1], node, p[2])
  end

::method word1 private               -- the first word of clause k, upper case
  expose clauses k
  if k > clauses~items then return ""
  return clauses[k][1]~word(1)~upper
::method text private
  expose clauses k
  return clauses[k][1]
::method line private
  expose clauses k
  return clauses[k][2]

::method short private               -- a clause as a box's line: at most 40 characters
  use strict arg t
  t = t~space
  if t~length > 40 then t = t~left(37) || "..."
  return t
::method wrap private
  use strict arg text, width
  out = ""
  line = ""
  do w over text~space~makeArray(" ")
    if line \== "" & (line w)~length > width then do
      out = out || line || "0a"x
      line = w
    end
    else line = (line w)~strip
  end
  out = out || line
  lines = out~makeArray("0a"x)
  if lines~items > 3 then out = lines[1] || "0a"x || lines[2] || "0a"x || lines[3]~left(max(1, width - 3)) || "..."
  return out

::method statement private           -- one statement at clause k; the ways out of it
  expose clauses k lastStep lastLines loops graph
  use strict arg pending
  w = self~word1
  t = self~text
  line = self~line
  select
    when w == "IF" then do
      d = self~node("DECISION", self~wrap(t~subWord(2) || "?", 24), line)
      self~join(pending, d)
      k = k + 1
      if self~word1 == "THEN" then k = k + 1
      out = self~statement(.array~of(.array~of(d, "yes")))
      if self~word1 == "ELSE" then do
        k = k + 1
        no = self~statement(.array~of(.array~of(d, "no")))
      end
      else no = .array~of(.array~of(d, "no"))
      out~appendAll(no)
      return out
    end
    when w == "DO" | w == "LOOP" then do
      spec = t~subWord(2)
      k = k + 1
      if spec == "" & w == "DO" then do        -- a block
        p = pending
        do while k <= clauses~items & self~word1 \== "END"
          p = self~statement(p)
        end
        k = k + 1
        return p
      end
      if spec == "" then spec = "forever"
      top = self~node("DECISION", self~wrap(w~lower spec, 24), line)
      self~join(pending, top)
      loops~append(.array~of(top, .array~new))
      p = .array~of(.array~of(top, "each"))
      do while k <= clauses~items & self~word1 \== "END"
        p = self~statement(p)
      end
      k = k + 1
      self~join(p, top)
      ctx = loops[loops~items]
      loops~delete(loops~items)
      out = ctx[2]
      if spec~word(1)~upper \== "FOREVER" then out~append(.array~of(top, "done"))
      else if out~items == 0 then out~append(.array~of(top, "done"))
      lastStep = .nil
      return out
    end
    when w == "SELECT" then do
      k = k + 1
      exits = .array~new
      no = pending
      do while k <= clauses~items & self~word1 \== "END"
        if self~word1 == "WHEN" then do
          d = self~node("DECISION", self~wrap(self~text~subWord(2) || "?", 24), self~line)
          self~join(no, d)
          k = k + 1
          if self~word1 == "THEN" then k = k + 1
          exits~appendAll(self~statement(.array~of(.array~of(d, "yes"))))
          no = .array~of(.array~of(d, "no"))
        end
        else if self~word1 == "OTHERWISE" then do
          k = k + 1
          p = no
          do while k <= clauses~items & self~word1 \== "END"
            p = self~statement(p)
          end
          exits~appendAll(p)
          no = .array~new
        end
        else k = k + 1
      end
      k = k + 1
      exits~appendAll(no)
      return exits
    end
    when wordPos(w, "RETURN EXIT RAISE") > 0 | (w == "SIGNAL" & wordPos(t~word(2)~upper, "ON OFF") == 0) then do
      e = self~node("END", self~short(t), line)
      self~join(pending, e)
      k = k + 1
      return .array~new
    end
    when w == "LEAVE" & loops~items > 0 then do
      loops[loops~items][2]~appendAll(pending)
      k = k + 1
      return .array~new
    end
    when w == "ITERATE" & loops~items > 0 then do
      self~join(pending, loops[loops~items][1])
      k = k + 1
      return .array~new
    end
    when w == "NOP" | w == "EXPOSE" | wordPos(w, "END THEN ELSE WHEN OTHERWISE") > 0 then do
      k = k + 1
      return pending
    end
    when w == "CALL" & wordPos(t~word(2)~upper, "ON OFF") == 0 then do
      n = self~node("SUB", self~short(t), line)
      self~join(pending, n)
      k = k + 1
      return .array~of(.array~of(n, ""))
    end
    when w == "SAY" | (w == "USE") | w == "PARSE" & wordPos(t~word(2)~upper, "ARG PULL") > 0 then do
      n = self~node("IO", self~short(t), line)
      self~join(pending, n)
      k = k + 1
      return .array~of(.array~of(n, ""))
    end
    otherwise do                       -- a plain clause: put with the step before when it can be
      k = k + 1
      if lastStep \== .nil & lastLines < 3 & pending~items == 1 then do
        if pending[1][1] == lastStep & pending[1][2] == "" then do
          lastStep~text = lastStep~text || "0a"x || self~short(t)
          lastLines = lastLines + 1
          return pending
        end
      end
      n = self~node("STEP", self~short(t), line)
      self~join(pending, n)
      lastStep = n
      lastLines = 1
      return .array~of(.array~of(n, ""))
    end
  end

/* The clauses of the source: (text, line), comments gone, continuations
   joined, split at ; and after THEN, ELSE and OTHERWISE. */
::method clauses private
  use strict arg source
  out = .array~new
  depth = 0                            -- comments inside comments
  cur = ""
  curLine = 0
  do ln = 1 to source~items
    l = source[ln]
    buf = ""
    q = ""
    i = 1
    n = l~length
    do while i <= n
      c = l~subchar(i)
      if depth > 0 then do
        if l~substr(i, 2) == "*/" then do
          depth = depth - 1; i = i + 2
        end
        else if l~substr(i, 2) == "/*" then do
          depth = depth + 1; i = i + 2
        end
        else i = i + 1
        iterate
      end
      if q \== "" then do
        buf = buf || c
        if c == q then q = ""
        i = i + 1
        iterate
      end
      if c == "'" | c == '"' then q = c
      else if l~substr(i, 2) == "/*" then do
        depth = 1; i = i + 2
        buf = buf || " "
        iterate
      end
      else if l~substr(i, 2) == "--" then leave
      else if c == ";" then do
        if curLine == 0 then curLine = ln
        self~add(out, cur || buf, curLine)
        cur = ""; curLine = 0; buf = ""
        i = i + 1
        iterate
      end
      buf = buf || c
      i = i + 1
    end
    b = buf~strip("T")
    if curLine == 0 & b~strip \== "" then curLine = ln
    if b~right(1) == "," then do       -- a continuation
      cur = cur || b~left(b~length - 1) || " "
      iterate
    end
    self~add(out, cur || buf, curLine)
    cur = ""; curLine = 0
  end
  if cur \== "" then self~add(out, cur, curLine)
  return out

::method add private                 -- a clause, split after THEN, ELSE, OTHERWISE
  use strict arg out, text, line
  text = text~strip
  do while text \== ""
    w = text~word(1)~upper
    if wordPos(w, "ELSE OTHERWISE THEN") > 0 then do
      out~append(.array~of(w, line))
      text = text~subWord(2)
      iterate
    end
    at = self~thenAt(text)
    if at == 0 then do
      if text~right(1) == ":" & text~words == 1 then return     -- a label
      out~append(.array~of(text, line))
      return
    end
    out~append(.array~of(text~left(at - 1)~strip, line))
    out~append(.array~of("THEN", line))
    text = text~substr(at + 4)~strip
  end

::method thenAt private              -- where THEN is as a word, outside quotes and brackets; 0 if not
  use strict arg text
  q = ""
  depth = 0
  up = text~upper
  do i = 1 to text~length
    c = text~subchar(i)
    if q \== "" then do
      if c == q then q = ""
      iterate
    end
    if c == "'" | c == '"' then do
      q = c
      iterate
    end
    if c == "(" then depth = depth + 1
    if c == ")" then depth = depth - 1
    if depth == 0 & up~substr(i, 4) == "THEN" then do
      before = text~subchar(i - 1)
      after = text~subchar(i + 4)
      if i > 1 & (before == " " | before == ")" | before == "'" | before == '"') & (after == " " | after == "") then return i
    end
  end
  return 0

::requires "OodFlowModel.cls"
