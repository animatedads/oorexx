/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer. All rights reserved.                          */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*                                                                            */
/* Redistribution and use in source and binary forms, with or                 */
/* without modification, are permitted provided that the following            */
/* conditions are met:                                                        */
/*                                                                            */
/* Redistributions of source code must retain the above copyright             */
/* notice, this list of conditions and the following disclaimer.              */
/* Redistributions in binary form must reproduce the above copyright          */
/* notice, this list of conditions and the following disclaimer in            */
/* the documentation and/or other materials provided with the distribution.   */
/*                                                                            */
/* Neither the name of Tom Dyer nor the names of the contributors             */
/* may be used to endorse or promote products derived from this               */
/* software without specific prior written permission.                        */
/*                                                                            */
/* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS        */
/* "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT          */
/* LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS          */
/* FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT   */
/* OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,      */
/* SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED   */
/* TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,        */
/* OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY     */
/* OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING    */
/* NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS         */
/* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.               */
/*                                                                            */
/*----------------------------------------------------------------------------*/

/* OodFlowSql.cls -- a database design read from SQL DDL into an
   OodFlowGraph (v0.4): a TABLE node a table, a row a column, an FK edge a
   foreign key (from its column to the column it points at), and a TRIGGER
   node a trigger, with FIRES from its table, WRITES and READS to the tables
   its body touches, and its body as a flow chart of its own (double click
   it).

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   Nothing in this file needs ooDialog.  The SQL read is the part of SQLite's
   and PostgreSQL's DDL a design is written in:
     CREATE [TEMP] TABLE [IF NOT EXISTS] t ( column type [PRIMARY KEY]
       [NOT NULL] [UNIQUE] [REFERENCES p [(c)]] [DEFAULT x] [CHECK (..)], ...
       [CONSTRAINT n] PRIMARY KEY (a, b), FOREIGN KEY (a) REFERENCES p (c),
       UNIQUE (a) ) ...;
     ALTER TABLE t ADD [CONSTRAINT n] FOREIGN KEY (a) REFERENCES p (c);
     ALTER TABLE t ADD [COLUMN] c type ...;
     CREATE [OR REPLACE] TRIGGER n BEFORE|AFTER|INSTEAD OF INSERT|DELETE|
       UPDATE [OF a, b] [OR ...] ON t [FOR EACH ROW] [WHEN (x)]
       BEGIN s; s; END;   or   EXECUTE FUNCTION|PROCEDURE f();
   Anything else (indexes, views, inserts) is passed over to its ;.  Names
   may be quoted "x", `x` or [x].  -- and /* */ comments are passed over.
   A foreign key with no column named points at its table's primary key.

   In a trigger's body each statement is a step: INSERT INTO t, UPDATE t SET
   a, b and DELETE FROM t write t (UPDATE: the columns set); SELECT ... FROM
   t and a FROM t in any statement read t.  The step's touches say so, and
   the trigger has WRITES and READS edges to those tables.  WHEN becomes a
   decision at the top of the body.
*/

::class OodFlowSql public

::method read class                  -- a graph from SQL text (a string, or an array of lines)
  use strict arg text
  if text~isA(.Array) then text = text~makeString("L", "0a"x)
  return self~new~parse(text)

::method readFile class
  use strict arg path
  s = .stream~new(path)
  if s~open("READ") \== "READY:" then raise syntax 98.900 array("OodFlowSql: cannot read" path)
  text = s~charIn(1, s~chars)
  s~close
  return self~read(text)

::method parse
  expose graph toks kinds pos pending
  use strict arg text
  graph = .OodFlowGraph~new
  graph~diagram = "ER"
  self~tokenize(text)
  pending = .array~new                 -- foreign keys: (child, columns, parent, columns), resolved at the end
  pos = 1
  do while pos <= toks~items
    if self~isWord("CREATE") then do
      if self~ahead("TABLE") then self~createTable
      else if self~ahead("TRIGGER") then self~createTrigger
      else self~skipStatement
    end
    else if self~isWord("ALTER") & self~peekWord(1) == "TABLE" then self~alterTable
    else self~skipStatement
  end
  self~resolveKeys
  return graph

/* ---- tokens ---- */
::method tokenize private
  expose toks kinds
  use strict arg text
  toks = .array~new
  kinds = .array~new                   -- W a word, Q a quoted name, S a string, N a number, P punctuation
  i = 1
  n = text~length
  wordChars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_$#@"
  do while i <= n
    c = text~subchar(i)
    select
      when c == " " | c == "09"x | c == "0a"x | c == "0d"x then i = i + 1
      when c == "-" & text~subchar(i + 1) == "-" then do
        j = text~pos("0a"x, i)
        if j == 0 then i = n + 1; else i = j + 1
      end
      when c == "/" & text~subchar(i + 1) == "*" then do
        j = text~pos("*/", i + 2)
        if j == 0 then i = n + 1; else i = j + 2
      end
      when c == "'" then do
        j = i + 1
        v = ""
        do forever
          k = text~pos("'", j)
          if k == 0 then do
            v = v || text~substr(j); j = n + 1; leave
          end
          v = v || text~substr(j, k - j)
          if text~subchar(k + 1) == "'" then do
            v = v || "'"; j = k + 2
          end
          else do
            j = k + 1; leave
          end
        end
        toks~append(v); kinds~append("S")
        i = j
      end
      when c == '"' | c == "`" | c == "[" then do
        close = c
        if c == "[" then close = "]"
        k = text~pos(close, i + 1)
        if k == 0 then k = n + 1
        toks~append(text~substr(i + 1, k - i - 1)); kinds~append("Q")
        i = k + 1
      end
      when wordChars~pos(c) > 0 then do
        j = text~verify(wordChars, "N", i)
        if j == 0 then j = n + 1
        w = text~substr(i, j - i)
        toks~append(w)
        if datatype(w, "N") then kinds~append("N"); else kinds~append("W")
        i = j
      end
      otherwise do
        two = text~substr(i, 2)
        if wordPos(two, "<= >= <> != == || ::") > 0 then do
          toks~append(two); i = i + 2
        end
        else do
          toks~append(c); i = i + 1
        end
        kinds~append("P")
      end
    end
  end

::method isWord private              -- is the token at pos the keyword?
  expose toks kinds pos
  use strict arg word
  if pos > toks~items then return .false
  return kinds[pos] == "W" & toks[pos]~upper == word
::method peekWord private            -- the token k after pos, upper case if a word
  expose toks kinds pos
  use strict arg k
  if pos + k > toks~items then return ""
  if kinds[pos + k] == "W" then return toks[pos + k]~upper
  return toks[pos + k]
::method ahead private               -- is the word in this statement, before a ( or a ;?
  expose toks kinds pos
  use strict arg word
  do i = pos to min(pos + 8, toks~items)
    if toks[i] == "(" | toks[i] == ";" then return .false
    if kinds[i] == "W" & toks[i]~upper == word then return .true
  end
  return .false
::method take private                -- the token at pos, and pos moves on
  expose toks pos
  t = toks[pos]
  pos = pos + 1
  return t
::method accept private              -- the keyword at pos is passed over if it is there
  expose pos
  use strict arg word
  if self~isWord(word) then do
    pos = pos + 1
    return .true
  end
  return .false
::method name private                -- a name, schema.name taken as name
  expose toks pos
  n = self~take
  do while pos <= toks~items
    if toks[pos] \== "." then leave
    pos = pos + 1
    n = self~take
  end
  return n
::method skipGroup private           -- from a ( to its ), the tokens between as text
  expose toks pos
  depth = 0
  start = pos
  do while pos <= toks~items
    t = toks[pos]
    pos = pos + 1
    if t == "(" then depth = depth + 1
    if t == ")" then do
      depth = depth - 1
      if depth == 0 then leave
    end
  end
  return self~render(start + 1, pos - 2)
::method skipStatement private
  expose toks pos
  do while pos <= toks~items
    t = self~take
    if t == ";" then leave
  end
::method nameList private            -- ( a, b ) as an array of names
  expose toks pos
  out = .array~new
  if pos > toks~items | toks[pos] \== "(" then return out
  pos = pos + 1
  do while pos <= toks~items
    t = self~take
    if t == ")" then leave
    if t == "," then iterate
    if t == "(" then do                -- (an expression in an index: passed over)
      pos = pos - 1
      self~skipGroup
      iterate
    end
    out~append(t)
  end
  return out

/* Tokens from i to j as text, spaced as SQL is written. */
::method render
  expose toks kinds
  use strict arg i, j
  out = ""
  prev = ""
  do k = i to j
    t = toks[k]
    if kinds[k] == "S" then t = "'" || t~changeStr("'", "''") || "'"
    if kinds[k] == "Q" then t = '"' || t || '"'
    glue = (prev == "" | prev == "(" | prev == "." | t == "," | t == ")" | t == "." | (t == "(" & kinds[k - 1] == "W") | t == ";")
    if glue then out = out || t; else out = out t
    prev = toks[k]
  end
  return out

/* ---- CREATE TABLE ---- */
::method createTable private
  expose graph toks kinds pos pending
  do while \self~isWord("TABLE")
    pos = pos + 1
  end
  pos = pos + 1
  if self~isWord("IF") then pos = pos + 3       -- IF NOT EXISTS
  tname = self~name
  node = graph~addNode(tname, "TABLE", tname)
  if pos > toks~items | toks[pos] \== "(" then do          -- CREATE TABLE t AS SELECT ...
    self~skipStatement
    return
  end
  pos = pos + 1
  do while pos <= toks~items
    if toks[pos] == ")" then do
      pos = pos + 1
      leave
    end
    if toks[pos] == "," then do
      pos = pos + 1
      iterate
    end
    self~tableItem(node)
  end
  self~skipStatement

::method tableItem private           -- a column, or a table constraint; ends before its , or )
  expose graph toks kinds pos pending
  use strict arg node
  if self~accept("CONSTRAINT") then pos = pos + 1
  select
    when self~isWord("PRIMARY") then do
      pos = pos + 2                    -- PRIMARY KEY
      do c over self~nameList
        node~addRow(c, "", "COLUMN", "PK NN")
      end
      self~toItemEnd
    end
    when self~isWord("FOREIGN") then do
      pos = pos + 2                    -- FOREIGN KEY
      cols = self~nameList
      self~references(node, cols)
      self~toItemEnd
    end
    when self~isWord("UNIQUE") then do
      pos = pos + 1
      cols = self~nameList
      if cols~items == 1 then node~addRow(cols[1], "", "COLUMN", "UK")
      self~toItemEnd
    end
    when self~isWord("CHECK") | self~isWord("KEY") | self~isWord("INDEX") then self~toItemEnd
    otherwise self~column(node)
  end

::method references private          -- REFERENCES p [(c, ...)]: pending until every table is read
  expose pos pending
  use strict arg node, cols
  if \self~accept("REFERENCES") then return
  parent = self~name
  pcols = self~nameList
  pending~append(.array~of(node, cols, parent, pcols))
  do c over cols
    node~addRow(c, "", "COLUMN", "FK")
  end

::method toItemEnd private           -- on to the , or ) that ends this item
  expose toks pos
  do while pos <= toks~items
    t = toks[pos]
    if t == "," | t == ")" then return
    if t == "(" then self~skipGroup
    else pos = pos + 1
  end

::method column private
  expose toks kinds pos
  use strict arg node
  cname = self~take
  stops = "CONSTRAINT PRIMARY NOT NULL UNIQUE REFERENCES DEFAULT CHECK COLLATE GENERATED AUTOINCREMENT AUTO_INCREMENT IDENTITY AS ON"
  type = ""
  do while pos <= toks~items
    t = toks[pos]
    if t == "," | t == ")" then leave
    if kinds[pos] == "W" & wordPos(t~upper, stops) > 0 then leave
    if t == "(" then do
      type = type || "(" || self~skipGroup~space(0) || ")"
      iterate
    end
    type = (type t)~strip
    pos = pos + 1
  end
  marks = ""
  row = node~addRow(cname, type~upper, "COLUMN")
  do while pos <= toks~items
    t = toks[pos]
    if t == "," | t == ")" then leave
    select
      when self~isWord("PRIMARY") then do
        marks = marks "PK NN"
        pos = pos + 2
      end
      when self~isWord("NOT") & self~peekWord(1) == "NULL" then do
        marks = marks "NN"
        pos = pos + 2
      end
      when self~isWord("UNIQUE") then do
        marks = marks "UK"
        pos = pos + 1
      end
      when self~isWord("REFERENCES") then self~references(node, .array~of(cname))
      when self~isWord("DEFAULT") then do
        pos = pos + 1
        if toks[pos] == "(" then self~skipGroup
        else do
          if toks[pos] == "-" then pos = pos + 1
          pos = pos + 1
        end
      end
      when t == "(" then self~skipGroup
      otherwise pos = pos + 1
    end
  end
  if marks \== "" then row~addMarks(marks)

/* ---- ALTER TABLE t ADD ... ---- */
::method alterTable private
  expose graph toks pos
  pos = pos + 2
  if self~isWord("IF") then pos = pos + 2        -- IF EXISTS
  self~accept("ONLY")
  tname = self~name
  node = graph~node(tname)
  if node == .nil then node = graph~addNode(tname, "TABLE", tname)
  if self~accept("ADD") then do
    if self~isWord("CONSTRAINT") | self~isWord("FOREIGN") | self~isWord("PRIMARY") | self~isWord("UNIQUE") then self~tableItem(node)
    else do
      self~accept("COLUMN")
      self~column(node)
    end
  end
  self~skipStatement

/* Each foreign key: an FK edge from each column to the column it points at
   (the parent's primary key when none is named). */
::method resolveKeys private
  expose graph pending
  do p over pending
    child = p[1]; cols = p[2]; pname = p[3]; pcols = p[4]
    parent = graph~node(pname)
    if parent == .nil then do x over graph~nodes
      if x~id~caselessEquals(pname) then do
        parent = x
        leave
      end
    end
    if parent == .nil then parent = graph~addNode(pname, "TABLE", pname)
    if pcols~items == 0 then do r over parent~rows
      if r~has("PK") then pcols~append(r~name)
    end
    do i = 1 to cols~items
      target = ""
      if i <= pcols~items then target = pcols[i]
      e = graph~addRowEdge(child, cols[i], parent, target, "FK")
    end
  end

/* ---- CREATE TRIGGER ---- */
::method createTrigger private
  expose graph toks kinds pos
  do while \self~isWord("TRIGGER")
    pos = pos + 1
  end
  pos = pos + 1
  if self~isWord("IF") then pos = pos + 3
  tname = self~name
  timing = ""
  do while pos <= toks~items
    if self~isWord("BEFORE") | self~isWord("AFTER") then timing = self~take~upper
    else if self~isWord("INSTEAD") then do
      timing = "INSTEAD OF"
      pos = pos + 2
    end
    else leave
  end
  events = ""
  do while pos <= toks~items & \self~isWord("ON")
    t = toks[pos]
    if kinds[pos] == "W" & wordPos(t~upper, "INSERT UPDATE DELETE TRUNCATE") > 0 then events = events t~upper
    else if self~isWord("OF") then do       -- UPDATE OF a, b
      pos = pos + 1
      cols = ""
      do while pos <= toks~items & \self~isWord("ON") & \self~isWord("OR")
        if toks[pos] \== "," then cols = cols toks[pos]
        pos = pos + 1
      end
      events = events || "(" || cols~strip~changeStr(" ", ",") || ")"
      iterate
    end
    pos = pos + 1
  end
  self~accept("ON")
  table = self~name
  tableNode = graph~node(table)
  if tableNode == .nil then tableNode = graph~addNode(table, "TABLE", table)
  when = ""
  do while pos <= toks~items
    if self~isWord("FOR") then pos = pos + 3             -- FOR EACH ROW
    else if self~isWord("REFERENCING") then do
      do while pos <= toks~items & \self~isWord("FOR") & \self~isWord("WHEN") & \self~isWord("BEGIN") & \self~isWord("EXECUTE")
        pos = pos + 1
      end
    end
    else if self~isWord("WHEN") then do
      pos = pos + 1
      if toks[pos] == "(" then when = self~skipGroup
      else do
        s = pos
        do while pos <= toks~items & \self~isWord("BEGIN")
          pos = pos + 1
        end
        when = self~render(s, pos - 1)
      end
    end
    else leave
  end
  ev = events~strip~changeStr(" ", " or ")~lower
  text = tname || "0a"x || (timing~lower ev)~strip
  trig = graph~addNode(tname, "TRIGGER", text)
  fire = graph~addEdge(tableNode, trig, (timing~lower ev)~strip)
  fire~relation = "FIRES"
  body = .OodFlowGraph~new
  body~title = tname
  start = body~addNode("S", "START", "on" ev table)
  prev = .array~of(.array~of(start, ""))
  if when \== "" then do
    d = body~addNode("W", "DECISION", self~wrap(when, 26))
    self~join(body, prev, d)
    prev = .array~of(.array~of(d, "yes"))
    skip = .array~of(d, "no")
  end
  else skip = .nil
  count = 0
  if self~accept("BEGIN") then do
    do while pos <= toks~items & \self~isWord("END")
      s = pos
      depth = 0
      do while pos <= toks~items
        t = toks[pos]
        if t == "(" then depth = depth + 1
        if t == ")" then depth = depth - 1
        if t == ";" & depth == 0 then leave
        pos = pos + 1
      end
      if pos > s then do
        count = count + 1
        stmt = self~render(s, pos - 1)
        step = body~addNode("T"count, "STEP", self~wrap(stmt, 30))
        self~touchesOf(s, pos - 1, step)
        self~join(body, prev, step)
        prev = .array~of(.array~of(step, ""))
      end
      pos = pos + 1                     -- the ;
    end
    self~accept("END")
  end
  else if self~isWord("EXECUTE") then do      -- PostgreSQL: EXECUTE FUNCTION f()
    s = pos
    do while pos <= toks~items & toks[pos] \== ";"
      pos = pos + 1
    end
    count = count + 1
    step = body~addNode("T1", "SUB", self~wrap(self~render(s, pos - 1), 30))
    self~join(body, prev, step)
    prev = .array~of(.array~of(step, ""))
  end
  done = body~addNode("E", "END", "end")
  self~join(body, prev, done)
  if skip \== .nil then body~addEdge(skip[1], done, skip[2])
  trig~body = body
  do n over body~nodes                 -- the trigger's own edges to the tables its body touches
    do t over n~touches
      parse var t how ref
      parse var ref tbl "." .
      trig~addTouch(how, ref)
      target = graph~node(tbl)
      if target == .nil then do x over graph~nodes
        if x~id~caselessEquals(tbl) then do
          target = x
          leave
        end
      end
      if target == .nil then target = graph~addNode(tbl, "TABLE", tbl)
      have = .nil                        -- one edge a table: WRITES when it writes, its label what it does
      do e over graph~outOf(trig)
        if e~to == target & (e~relation == "READS" | e~relation == "WRITES") then have = e
      end
      if have == .nil then do
        e = graph~addEdge(trig, target, how~lower)
        e~relation = how
      end
      else if wordPos(how~lower, have~label~changeStr(",", " ")) == 0 then do
        if how == "WRITES" then do
          have~relation = "WRITES"
          have~label = "writes," have~label
        end
        else have~label = have~label"," how~lower
      end
    end
  end
  self~skipStatement

::method join private                -- every pending way out into a node
  use strict arg body, prev, node
  do p over prev
    body~addEdge(p[1], node, p[2])
  end

/* What a statement reads and writes: INSERT INTO t, UPDATE t SET a = ..,
   DELETE FROM t write; any other FROM t, JOIN t reads. */
::method touchesOf private
  expose toks kinds
  use strict arg i, j, step
  first = toks[i]~upper
  k = i
  do while k <= j
    t = toks[k]~upper
    if kinds[k] \== "W" then do
      k = k + 1
      iterate
    end
    select
      when t == "INTO" & first == "INSERT" then step~addTouch("WRITES", toks[k + 1])
      when t == "UPDATE" & k == i then do
        tbl = toks[k + 1]
        set = .false
        cols = 0
        do m = k + 2 to j
          if kinds[m] == "W" & toks[m]~upper == "SET" then set = .true
          else if kinds[m] == "W" & wordPos(toks[m]~upper, "WHERE FROM RETURNING") > 0 then leave
          else if set & m < j & toks[m + 1] == "=" & (toks[m - 1] == "SET" | toks[m - 1]~upper == "SET" | toks[m - 1] == ",") then do
            step~addTouch("WRITES", tbl"."toks[m])
            cols = cols + 1
          end
        end
        if cols == 0 then step~addTouch("WRITES", tbl)
      end
      when t == "FROM" & first == "DELETE" & k == i + 1 then step~addTouch("WRITES", toks[k + 1])
      when (t == "FROM" | t == "JOIN") & k < j then do
        if kinds[k + 1] \== "P" & wordPos(toks[k + 1]~upper, "NEW OLD") == 0 then step~addTouch("READS", toks[k + 1])
      end
      otherwise nop
    end
    k = k + 1
  end

::method wrap                        -- text in lines of at most width, at spaces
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
  return out || line

::requires "OodFlowModel.cls"
