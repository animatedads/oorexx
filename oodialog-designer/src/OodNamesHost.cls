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

/* OodNamesHost.cls -- the names of SQL, COBOL and JCL (OodNames.cls).
   SQL: tables, views, indexes, procedures and a table's columns; of a column's use the
   table is found by its qualifier, or by the tables its statement names.
   COBOL: the program, sections, paragraphs, data by level numbers, files, indexes; what
   stands in EXEC SQL is COBOL's only behind a colon.
   JCL: jobs, steps, DD names, procedures, symbols.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
call oodNamesReader .OodNamesSql, "sql"
call oodNamesReader .OodNamesCobol, "cobol"
call oodNamesReader .OodNamesJcl, "jcl"

::class OodNamesSql public subclass OodNames
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::method reserved
  return .context~package~local~oodSqlWords
::method activate class
  w = .directory~new
  do x over ("SELECT FROM WHERE AND OR NOT NULL IN IS LIKE BETWEEN EXISTS AS ON USING JOIN INNER LEFT RIGHT FULL OUTER CROSS NATURAL GROUP BY ORDER HAVING" -
             "LIMIT OFFSET FETCH UNION ALL DISTINCT INSERT INTO VALUES UPDATE SET DELETE CREATE ALTER DROP TABLE VIEW INDEX UNIQUE PRIMARY FOREIGN KEY" -
             "REFERENCES CONSTRAINT CHECK DEFAULT CASCADE RESTRICT CASE WHEN THEN ELSE END BEGIN DECLARE PROCEDURE FUNCTION TRIGGER RETURN RETURNS IF WHILE" -
             "LOOP REPEAT CALL COMMIT ROLLBACK GRANT REVOKE TO WITH RECURSIVE ASC DESC ADD COLUMN RENAME TRUNCATE MERGE MATCHED EACH ROW AFTER BEFORE")~makeArray(" ")
    w[x] = 1
  end
  .context~package~local~oodSqlWords = w
::method read
  expose tables
  tables = .directory~new                 -- a use's statement -> what it calls its tables
  n = self~count
  do i = 1 to n
    k = self~k(i)
    if k \== "CREATE" & k \== "DECLARE" & k \== "ADD" & k \== "WITH" then iterate
    if k == "ADD" then do                 -- alter table t add column c
      j = i + 1; if self~k(j) == "COLUMN" then j += 1
      t = self~statementWord(i, "TABLE")
      if t > 0 & self~isName(j) then self~define(j, "COLUMN", self~k(self~last(t + 1)))
      iterate
    end
    if k == "DECLARE" then do; if self~isName(i + 1) then self~define(i + 1, "VARIABLE"); iterate; end
    if k == "WITH" then do
      j = i + 1; if self~k(j) == "RECURSIVE" then j += 1
      do while self~isName(j)
        self~define(j, "VIEW"); j += 1
        if self~k(j) == "(" then do; self~columns(j, self~k(j - 1)); j = self~to(j) + 1; end
        if self~k(j) == "AS" then j += 1
        if self~k(j) == "(" then j = self~to(j) + 1
        if self~k(j) \== "," then leave
        j += 1
      end
      iterate
    end
    j = i + 1
    do while j <= min(n, i + 6) & wordPos(self~k(j), "TABLE VIEW INDEX PROCEDURE FUNCTION TRIGGER ;") = 0; j += 1; end
    what = self~k(j)
    if what == ";" | wordPos(what, "TABLE VIEW INDEX PROCEDURE FUNCTION TRIGGER") = 0 then iterate
    j += 1
    if self~k(j) == "IF" then j += 3      -- if not exists
    j = self~last(j)
    if \self~isName(j) then iterate
    if what == "FUNCTION" | what == "TRIGGER" then kind = "PROCEDURE"; else kind = what
    self~define(j, kind)
    if (what == "TABLE" | what == "VIEW") & self~k(j + 1) == "(" then self~columns(j + 1, self~k(j))
  end
::method last private                     -- schema.table: the table's token
  use strict arg j
  do while self~k(j + 1) == "."; j += 2; end
  return j
::method columns private
  use strict arg o, table
  do j = o + 1 to self~to(o) - 1
    if self~in(j) \= o then iterate
    if (j = o + 1 | self~k(j - 1) == ",") & self~isName(j) then self~define(j, "COLUMN", table)
  end
::method statementWord private            -- a word of the statement, before i
  use strict arg i, word
  do j = i to 1 by -1
    if self~k(j) == ";" then return 0
    if self~k(j) == word then return j
  end
  return 0
::method say
  use strict arg u
  i = u~tok
  if u~how == "DEFINED" then return
  b = self~k(i - 1); a = self~k(i + 1)
  if self~names(i) then do                -- a table's place
    u~how = "TABLE"
    u~def = self~resolve(u~name, i)
    return
  end
  if b == "AS" | a == "(" then do         -- an alias; a function
    if a == "(" then do; u~how = "CALLED"; u~def = self~resolve(u~name, i); return; end
    u~how = ""; return
  end
  if b == "." then do
    u~how = "MEMBER"; t = self~aliases(i); q = self~k(i - 2)
    u~cls = q; if t~hasIndex(q) then u~cls = t[q]
    return
  end
  if a == "." then do                     -- the qualifier: a table's name, or an alias
    t = self~aliases(i)
    if t~hasIndex(u~name~upper) then if t[u~name~upper] \== u~name~upper then do; u~how = ""; return; end
    u~how = "TABLE"; u~def = self~resolve(u~name, i); return
  end
  if b == "CONSTRAINT" then do; u~how = ""; return; end
  u~how = "MEMBER"                        -- a column, of one of the tables its SELECT names, or of one round that
  u~cls = "?"self~around(i)
  if u~cls~words = 1 & u~cls~pos("|") = 0 then u~cls = u~cls~substr(2)
  d = self~resolve(u~name, i)
  if d \== .nil then if d~kind == "VARIABLE" then do; u~how = "NAMED"; u~def = d; u~cls = ""; end
::method names private                    -- does a table stand here?
  use strict arg i
  j = i
  do while self~k(j - 1) == "."; j -= 2; end
  if j < i then return self~names(j)
  b = self~k(j - 1)
  if self~k(i + 1) == "." & \self~names2(j) then return .false
  return self~names2(j)
::method names2 private
  use strict arg j
  b = self~k(j - 1)
  if wordPos(b, "FROM JOIN INTO UPDATE TABLE REFERENCES VIEW INDEX CALL PROCEDURE EXISTS") > 0 then return \(b == "EXISTS" & self~k(j) == "(")
  if b == "ON" then do                    -- create index x on t
    do x = j - 1 to max(1, j - 8) by -1; if self~k(x) == "INDEX" | self~k(x) == "TRIGGER" then return .true; if self~k(x) == ";" then leave; end
    return .false
  end
  if b == "," then do                     -- from a, b
    do x = j - 2 to 1 by -1
      if self~in(x) \= self~in(j) then iterate
      if wordPos(self~k(x), "SELECT WHERE SET VALUES ON ORDER GROUP BY ; HAVING USING") > 0 then return .false
      if self~k(x) == "FROM" then return .true
    end
  end
  return .false
::method around private                   -- the tables round a token, the nearest first: "A B|C"
  use strict arg i
  a = i; do while a > 1 & self~k(a - 1) \== ";"; a -= 1; end
  out = ""; o = self~in(i)
  do forever
    one = .set~new
    e = a; if o > 0 then e = o + 1
    do while e <= self~count & self~k(e) \== ";"
      if o > 0 then if e >= self~to(o) then leave
      if self~in(e) = o & self~isName(e) & self~k(e + 1) \== "." then if self~names(e) then
        if wordPos(self~k(e - 1), "INDEX PROCEDURE") = 0 then one~put(self~k(e))
      e += 1
    end
    if one~items > 0 then do
      if out \== "" then out = out"|"
      out = out || one~allItems~sort~makeString("L", " ")
    end
    if o = 0 then leave
    o = self~in(o)
  end
  return out
::method aliases private                  -- of the statement round a token: name or alias -> table
  expose tables
  use strict arg i
  a = i; do while a > 1 & self~k(a - 1) \== ";"; a -= 1; end
  if tables~hasIndex(a) then return tables[a]
  t = .directory~new
  e = a
  do while e <= self~count & self~k(e) \== ";"
    if self~isName(e) & self~k(e + 1) \== "." then if self~names(e) then do
      t[self~k(e)] = self~k(e)
      x = e + 1; if self~k(x) == "AS" then x += 1
      if self~isName(x) & self~k(x + 1) \== "." & \self~names(x) then if self~k(x) \== "SET" then t[self~k(x)] = self~k(e)
    end
    e += 1
  end
  tables[a] = t
  return t

/* ---- COBOL ---- */
::class OodNamesCobol public subclass OodNames
::method reserved
  return .context~package~local~oodCobolWords
::method activate class
  w = .directory~new
  do x over ("ACCEPT ACCESS ADD ADVANCING AFTER ALL ALPHABETIC ALSO ALTER ALTERNATE AND ANY ARE AREA ASCENDING ASSIGN AT BEFORE BINARY BLANK BLOCK BY CALL" -
             "CANCEL CHARACTER CHARACTERS CLOSE COMP COMP-1 COMP-2 COMP-3 COMP-4 COMP-5 COMPUTE CONFIGURATION CONTAINS CONTENT CONTINUE COPY CORR CORRESPONDING" -
             "COUNT DATA DATE DAY DEPENDING DESCENDING DISPLAY DIVIDE DIVISION DOWN DUPLICATES DYNAMIC ELSE END END-ADD END-CALL END-COMPUTE END-DIVIDE" -
             "END-EVALUATE END-EXEC END-IF END-MULTIPLY END-PERFORM END-READ END-RETURN END-REWRITE END-SEARCH END-START END-STRING END-SUBTRACT END-UNSTRING" -
             "END-WRITE ENVIRONMENT EQUAL ERROR EVALUATE EXCEPTION EXEC EXIT EXTERNAL FALSE FD FILE FILE-CONTROL FILLER FIRST FOR FROM FUNCTION GIVING GLOBAL GO GOBACK" -
             "GREATER HIGH-VALUE HIGH-VALUES I-O I-O-CONTROL IDENTIFICATION ID IF IN INDEX INDEXED INITIAL INITIALIZE INPUT INPUT-OUTPUT INSPECT INTO INVALID IS JUST" -
             "JUSTIFIED KEY LABEL LEADING LENGTH LESS LINE LINES LINKAGE LOCAL-STORAGE LOW-VALUE LOW-VALUES MERGE MODE MOVE MULTIPLY NEGATIVE NEXT NO NOT NULL NULLS" -
             "NUMERIC OBJECT-COMPUTER OCCURS OF OFF OMITTED ON OPEN OPTIONAL OR ORGANIZATION OTHER OUTPUT OVERFLOW PACKED-DECIMAL PAGE PERFORM PIC PICTURE POINTER" -
             "POSITIVE PROCEDURE PROCEED PROGRAM PROGRAM-ID QUOTE QUOTES RANDOM READ RECORD RECORDS REDEFINES REFERENCE REMAINDER RENAMES REPLACING RETURN RETURNING" -
             "REWRITE RIGHT ROUNDED RUN SEARCH SECTION SELECT SENTENCE SEPARATE SEQUENTIAL SET SIGN SIZE SORT SOURCE-COMPUTER SPACE SPACES SPECIAL-NAMES STANDARD" -
             "START STATUS STOP STRING SUBTRACT SYNC SYNCHRONIZED TALLYING TEST THAN THEN THROUGH THRU TIME TIMES TO TRAILING TRUE UNSTRING UNTIL UP UPON USAGE USE" -
             "USING VALUE VALUES VARYING WHEN WITH WORKING-STORAGE WRITE ZERO ZEROES ZEROS LEFT TITLE EJECT SKIP1 SKIP2 SKIP3")~makeArray(" "); w[x] = 1; end
  .context~package~local~oodCobolWords = w
::method isWord                           -- (1000-READ-CARD is a name)
  use strict arg i
  k = self~k(i)
  if i < 1 | i > self~count | k == "" | k~length \= self~source~len[i] then return .false
  return k~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ", "M") > 0 & k~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_") = 0
::method read
  expose groups sql copies
  groups = .identityTable~new; sql = .array~new; copies = .array~new      -- a data item -> what it is in
  n = self~count; code = .false; stack = .array~new; inSql = 0
  do i = 1 to n
    k = self~k(i); b = self~k(i - 1)
    if k == "EXEC" then do; if wordPos(self~k(i + 1), "SQL CICS DLI") > 0 then do; inSql = i; what = self~k(i + 1); end; end
    if k == "END-EXEC" & inSql > 0 then do; sql~append(.array~of(inSql, i, what)); inSql = 0; end
    if inSql > 0 then iterate
    starts = (b == "." | i = 1)
    if k == "COPY" & self~isName(i + 1) then copies~append(self~k(i + 1))
    if k == "PROCEDURE" & self~k(i + 1) == "DIVISION" then do; code = .true; iterate; end
    if k == "DIVISION" & wordPos(b, "IDENTIFICATION ID ENVIRONMENT DATA") > 0 then code = .false
    if k == "PROGRAM-ID" then do
      j = i + 1; if self~k(j) == "." then j += 1
      if self~isName(j) then self~define(j, "PROGRAM")
      iterate
    end
    if (k == "FD" | k == "SD" | k == "SELECT") & starts then do
      j = i + 1; if self~k(j) == "OPTIONAL" then j += 1
      if self~isName(j) then self~define(j, "FILE")
      stack~empty
      iterate
    end
    if k == "INDEXED" then do
      j = i + 1; if self~k(j) == "BY" then j += 1
      do while self~isName(j); self~define(j, "DATA"); j += 1; end
      iterate
    end
    if code & starts & self~isName(i) then do
      if self~k(i + 1) == "SECTION" then self~define(i, "SECTION")
      else if self~k(i + 1) == "." then self~define(i, "PARAGRAPH")
      iterate
    end
    if \code & starts & k~dataType("W") & k~length <= 2 & self~isName(i + 1) then do
      level = k + 0
      do while stack~items > 0
        if stack[stack~items][1] < level & level \= 66 & level \= 77 then leave
        stack~delete(stack~items)
      end
      d = self~define(i + 1, "DATA")
      up = .array~new; do g over stack; up~append(g[2]); end
      groups[d] = up
      if level \= 88 then stack~append(.array~of(level, self~k(i + 1)))
    end
  end
::attribute copies get
::method whole                            -- SELECT and FD are one file; data of one name are several
  use strict arg d
  if d~kind == "DATA" then return d
  return self~whole:super(d)
::method say
  expose groups sql
  use strict arg u
  i = u~tok
  if u~how == "DEFINED" then return
  b = self~k(i - 1)
  do e over sql
    if e[1] > i then leave
    if e[2] < i then iterate
    if e[3] == "CICS" & self~in(i) > e[1] then leave
    if b \== ":" then do; u~how = ""; return; end
  end
  if b == "COPY" then do; u~how = ""; return; end
  if wordPos(b, "PERFORM TO THRU THROUGH") > 0 | b == "PROCEDURE" then u~how = "CALLED"
  same = .array~new
  do d over self~defs; if d~name~upper == u~name~upper & (d~kind == "DATA" | self~whole(d) == d) then same~append(d); end
  q = .array~new; j = i + 1               -- name OF group IN file
  do while wordPos(self~k(j), "OF IN") > 0 & self~isName(j + 1); q~append(self~k(j + 1)); j += 2; end
  if same~items > 1 & q~items > 0 then do
    fits = .array~new
    do d over same
      up = groups[d]; if up == .nil then iterate
      all = .true; do x over q; if \up~hasItem(x) then all = .false; end
      if all then fits~append(d)
    end
    same = fits
  end
  if same~items = 1 then u~def = same[1]
  else if same~items > 1 then do
    u~cls = "?"                           -- which of them the text does not say
    if wordPos(b, "PERFORM TO THRU THROUGH") > 0 then do d over same; if d~kind \== "DATA" & u~def == .nil & self~k(i - 2) \== "MOVE" then u~def = d; end
  end

/* ---- JCL ---- */
::class OodNamesJcl public subclass OodNames
::method isWord
  use strict arg i
  return .false                           -- (an operand is one token: names are found inside, as extras)
::method read
  n = self~count; step = ""; first = .false
  i = 1
  do while i <= n
    k = self~k(i); l = self~lineAt(i); c = self~source~col[i]
    b = self~k(i - 1)
    if k~left(2) == "//" & c = 1 then do
      op = self~k(i + 1); name = k~substr(3)
      p = name~pos(".")                   -- //STEP.DD DD: a DD in a procedure's step
      select case op
        when "JOB" then kind = "JOB"
        when "EXEC" then do; kind = "STEP"; step = name; end
        when "PROC" then kind = "PROC"
        when "DD" then kind = "DD"
        otherwise kind = ""
      end
      if name \== "" & kind \== "" & p = 0 then do
        d = .OodName~new(name, kind, i, l, 3)
        if kind == "DD" then d~owner = step
        d~scope = "FILE"
        self~defs~append(d); self~extraDefined(d, l, 3)
      end
      else if p > 0 then do
        self~extraIs(name~left(p - 1), i, l, 3, "STEP")
        self~extraIs(name~substr(p + 1), i, l, 3 + p, "DD")
      end
      if op == "EXEC" then do             -- EXEC name, EXEC PROC=name
        x = self~k(i + 2); at = 0
        if x~left(5) == "PROC=" then at = 5
        if x~pos("=") = 0 | at = 5 then self~extraIs(x~substr(at + 1), i + 2, self~lineAt(i + 2), self~source~col[i + 2] + at, "PROC")
      end
      if op == "EXEC" then if self~k(i + 2)~left(4) \== "PGM=" then do j = i + 3 to n while self~lineAt(j) = l      -- PROC's symbols
        x = self~k(j); q = x~pos("=")
        if q < 2 | x~left(max(0, q - 1))~pos(".") > 0 then iterate
        if wordPos(x~left(q - 1), "PGM PROC PARM COND REGION TIME ACCT DYNAMNBR PERFORM ADDRSPC MEMLIMIT RD") = 0 then self~extraIs(x~left(q - 1), j, l, self~source~col[j], "SYMBOL")
      end
      if op == "SET" | op == "PROC" then do j = i + 2 to n while self~k(j)~left(2) \== "//" | self~source~col[j] > 1
        x = self~k(j); q = x~pos("=")
        if q < 2 then iterate
        d = .OodName~new(x~left(q - 1), "SYMBOL", j, self~lineAt(j), self~source~col[j])
        d~scope = "FILE"; self~defs~append(d); self~extraDefined(d, d~line, d~col)
      end
    end
    else if k~left(1) \== "R" | self~source~len[i] = k~length then self~operand(i, k, l, c)
    i += 1
  end
::method extraIs private
  use strict arg name, tok, line, at, kind
  if name == "" | name~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@#$") > 0 then return
  self~addExtra(name, tok, line, at, "IS", kind)
::method operand private
  use strict arg i, k, l, c
  p = k~pos("&")
  do while p > 0                          -- &SYM and &SYM.
    e = k~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@#$", "N", p + 1); if e = 0 then e = k~length + 1
    if k~substr(p + 1, 1) == "&" then e = p + 2           -- &&TEMP is a data set's
    else self~extraIs(k~substr(p + 1, e - p - 1), i, l, c + p, "SYMBOL")
    p = k~pos("&", e)
  end
  p = k~pos("*.")
  do while p > 0                          -- *.STEP.DD, *.STEP.PROCSTEP.DD, *.DD
    e = k~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@#$.", "N", p + 2); if e = 0 then e = k~length + 1
    w = k~substr(p + 2, e - p - 2); parts = w~makeArray("."); at = c + p + 1
    do x = 1 to parts~items
      what = "STEP"; if x = parts~items then what = "DD"
      self~extraIs(parts[x], i, l, at, what)
      at += parts[x]~length + 1
    end
    p = k~pos("*.", e)
  end
  o = self~head(i)                        -- COND=(4,LT,STEP1)
  if o == "COND" then do
    t = k~strip("T", ")")
    if wordPos(self~k(i - 2), "GT GE EQ LT LE NE") > 0 then self~extraIs(t, i, l, c, "STEP")
  end
  if k~right(3) == ".RC" then self~extraIs(k~left(k~length - 3)~strip("L", "("), i, l, c + k~verify("("), "STEP")
::method head private                     -- the KEY of KEY=(a,b,c) that an operand stands in, or ""
  use strict arg i
  do j = i to max(1, i - 12) by -1
    x = self~k(j); p = x~pos("=(")
    if p > 0 then return x~left(p - 1)
    if x~left(2) == "//" then return ""
  end
  return ""
::method sayExtra
  use strict arg u, before, kind, after
  several = .false
  do d over self~defs
    if d~name \== u~name~upper | d~kind \== kind then iterate
    if u~def \== .nil then several = .true
    else u~def = d
  end
  if kind == "SYMBOL" then u~how = "NAMED"; else u~how = "CALLED"
  if u~def == .nil then u~cls = kind
  if several then do; u~def = .nil; u~cls = "?"kind; end      -- (a step of each job, a symbol of each procedure)
::method whole
  use strict arg d
  return d

::requires "OodNames.cls"
