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

/* OodFindFiles.cls -- find and replace over many texts, and what is defined
   and used where in ooRexx programs.  No dialog here (OodFindDlg.cls).
     places = oodProjectPlaces(project)          -- the forms' code, the documents
     places = oodFolderPlaces(folder, "*.rex *.cls", .true)
     f = .OodFindFiles~new(places, options)      -- OodSearchOptions
     f~hits                                      -- OodHit objects
     f~replace(hits)                             -- .array~of(replaced, places, whyNot)
     f~undoReplace
     x = .OodSymbolIndex~new(places)
     x~definitions("total"); x~references("total")
   Design: docs/FINDING.md.  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

/* A place: a text with a name, and where a changed one goes. */
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodPlace public
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-30"
::attribute label
::attribute kind                          -- CODE (an event's or method's body), DOC, FILE
::attribute isRexx
::method init
  expose label kind isRexx text
  use strict arg label, kind, text = "", isRexx = .false
::method codeKind                         -- which reader (OodSource.cls) its text needs
  use strict arg text = ""
  if self~isRexx then return "rexx"
  if self~kind == "DOC" then return "text"
  return oodSourceKind(self~label, text)
::method code                             -- (v0.102) the OodCodePlace this is, or stands for (an open text); .nil
  if self~kind == "CODE" then return self
  return .nil
::method text
  expose text
  return text
::method put                              -- "" or why the new text could not be kept
  expose text
  use strict arg text
  return ""

/* an event's or a method's code in a design */
::class OodCodePlace public subclass OodPlace
::attribute form get                      -- the OodProjectForm
::attribute target get                    -- .array~of("EVENT", control, event) or .array~of("METHOD", name)
::attribute method get                    -- the name of the ::method it becomes
::method init
  expose form target method
  use strict arg form, target, method
  if target[1] == "EVENT" then what = target[2] target[3]
  else what = target[2]
  forward class (super) array (form~name":" what, "CODE", "", .true)
::method text
  expose form target
  if target[1] == "EVENT" then return form~design~getEventCode(target[2], target[3])
  return form~design~getMethod(target[2])
::method put
  expose form target
  use strict arg text
  signal on syntax name refused
  d = form~design
  if target[1] == "EVENT" then d~setEventCode(target[2], target[3], text)
  else d~setMethod(target[2], text)
  d~noteChange
  form~dirty = .true
  return ""
refused:
  return condition("O")~message

::method rename                           -- (v0.102) a form's own method gets another name: "" or why not
  expose form target method
  use strict arg new
  signal on syntax name refused
  if target[1] == "EVENT" then return "an event's method has its name from the event"
  form~design~renameMethod(target[2], new)
  target = .array~of("METHOD", new); method = new
  self~label = form~name":" new
  form~design~noteChange
  form~dirty = .true
  return ""
refused:
  return condition("O")~message

::class OodDocPlace public subclass OodPlace
::attribute doc get
::method init
  expose doc
  use strict arg doc
  forward class (super) array (doc~name, "DOC")
::method text
  expose doc
  return doc~text
::method put
  expose doc
  use strict arg text
  doc~setText(text)
  return ""

/* a file; read when it is asked for, its bytes as they are */
::class OodFilePlace public subclass OodPlace
::attribute path get
::attribute textSet get                   -- (v0.110) the character set it was read in last, or is written in (OodTextSet.cls)
::attribute readAs                        -- "": found out; else the person's word
::attribute writeSet                      -- the set that the next put changes to; .nil: as it was read
::method "textSet="
  expose textSet readAs
  use strict arg textSet
  readAs = textSet~name
::method init
  expose path textSet readAs
  use strict arg path, label = (path)
  textSet = .OodTextSet~of("UTF-8"); readAs = ""; self~writeSet = .nil
  e = path~substr(path~lastPos(".") + 1)~lower
  forward class (super) array (label, "FILE", "", wordPos(e, "rex cls rexx orx testgroup") > 0)
::method text                             -- in UTF-8
  expose path textSet readAs
  bytes = oodReadFile(path)
  if readAs == "" then textSet = .OodTextSet~detect(bytes)
  else textSet = .OodTextSet~of(readAs)
  return textSet~decode(bytes)
::method put
  expose path textSet writeSet
  use strict arg text
  set = textSet; if writeSet \== .nil then set = writeSet
  text = set~encode(text); if text == .nil then return set~why
  signal on notready name unwritten
  signal on syntax name unwritten
  s = .stream~new(path)
  if s~open("WRITE REPLACE")~left(5) \== "READY" then return "cannot be written:" path
  s~charOut(text)
  s~close
  if writeSet \== .nil then do; self~textSet = writeSet; writeSet = .nil; end
  return ""
unwritten:
  return "cannot be written:" path

::routine oodProjectPlaces public         -- a project's texts: every form's code, every document
  use strict arg project
  out = .array~new
  do f over project~forms
    tab = "09"x
    do l over f~design~allCode~makeArray("0a"x)
      if l~left(3) \== "@@"tab then iterate
      parse var l "@@" (tab) what (tab) owner (tab) ev (tab) meth (tab) .
      if what == "EVENT" then t = .array~of("EVENT", owner, ev)
      else t = .array~of("METHOD", meth)
      out~append(.OodCodePlace~new(f, t, meth))
    end
  end
  do d over project~docs; out~append(.OodDocPlace~new(d)); end
  return out
::routine oodFolderPlaces public          -- a folder's files that match one of the masks ("" or "*": all)
  use strict arg folder, masks = "*", deep = .true, skip = ".git .svn CVS"
  sep = .File~separator
  folder = folder~strip("T", sep)
  if folder == "" then folder = sep
  if \.File~new(folder)~isDirectory then raise syntax 93.900 array("no folder:" folder)
  masks = masks~translate("  ", ",;")
  if masks~strip == "" then masks = "*"
  out = .array~new
  todo = .queue~of("")
  do while \todo~isEmpty
    rel = todo~pull
    if rel~countStr(sep) > 24 then iterate   -- (deeper than anybody's folders: a link that leads back up)
    list = .File~new(folder || sep || rel)~listFiles
    if list == .nil then iterate
    names = .directory~new
    do f over list; names[f~name] = f; end
    do n over names~allIndexes~sort
      r = n; if rel \== "" then r = rel || sep || n
      if names[n]~isDirectory then do
        if deep then if skip~wordPos(n) = 0 then todo~queue(r)
        iterate
      end
      do m over masks~makeArray(" ")
        if m == "" then iterate
        if oodMaskFits(m~lower, n~lower) then do; out~append(.OodFilePlace~new(folder || sep || r, r)); leave; end
      end
    end
  end
  return out
::routine oodMaskFits public              -- * any run of characters, ? any one
  use strict arg mask, name
  i = 1; j = 1; star = 0; back = 0
  do while j <= name~length
    c = mask~substr(i, 1, "00"x)
    if c == "*" then do; star = i; back = j; i += 1; end
    else if c == "?" | c == name~substr(j, 1) then do; i += 1; j += 1; end
    else if star > 0 then do; back += 1; j = back; i = star + 1; end
    else return .false
  end
  return mask~substr(i)~strip("B", "*") == ""
/* the programs that some texts require, as places: beside the program, then
   along REXX_PATH and PATH; each file once, and those that they require */
::routine oodLibraryPlaces public
  use strict arg texts, folder = ".", most = 60
  sep = .File~separator
  path = .array~of(folder)
  do v over .array~of("REXX_PATH", "PATH")
    p = value(v, , "ENVIRONMENT")
    do d over p~makeArray(.File~pathSeparator); if d \== "" then path~append(d); end
  end
  out = .array~new; seen = .set~new
  todo = .queue~new
  do t over texts; todo~queue(t); end
  do while \todo~isEmpty & out~items < most
    t = todo~pull
    if t~caselessPos("::requires") = 0 then iterate
    do l over t~makeArray("0a"x)
      l = l~strip~strip("T", "0d"x)
      if \l~caselessStartsWith("::requires") then iterate
      parse var l . n rest
      if rest~caselessWordPos("library") > 0 then iterate
      if "'"""~pos(n~left(1)) > 0 then n = n~substr(2)~left(max(0, n~pos(n~left(1), 2) - 2))
      if n == "" | seen~hasItem(n~lower) then iterate
      seen~put(n~lower)
      do d over path
        f = d~strip("T", sep) || sep || n
        if \SysIsFile(f) then f = f".cls"
        if \SysIsFile(f) then iterate
        o = .OodFilePlace~new(f, filespec("name", f))
        o~isRexx = .true
        out~append(o)
        todo~queue(o~text)
        leave
      end
    end
  end
  return out

/* A hit.  start: where it is in the place's text as it is kept (a file's
   bytes); line, column and lineText are for a person. */
::class OodHit public
::attribute place
::attribute line
::attribute column
::attribute length
::attribute start
::attribute lineText
::attribute text                          -- what was found, when it goes over more than its line; else .nil
::attribute pieces                        -- as code: what $1 to $9 stood for
::attribute what                          -- for a symbol: DEFINED, SENT, CLASS, CALLED, IN A STRING, NAMED; else ""
::method init
  expose place line column length start lineText what text pieces
  use strict arg place, line, column, length, start, lineText, what = ""
  text = .nil; pieces = .nil
::method string
  expose place line column lineText
  return place~label"("line","column"):" lineText~strip

/* Finding.  A pattern is looked for in one line at a time.  progress:
   findProgress(n, of, label) answers .false to stop, or .nil. */
::class OodFindFiles public
::attribute places get
::attribute options get
::attribute hits get
::attribute skipped get                   -- files that could not be read, or are no text: .array~of(label, why)
::attribute stopped get                   -- .true: the person stopped it, or there were more than most
::method init
  expose places options hits skipped stopped searcher where most undone
  use strict arg places, options, where = "", progress = .nil, most = 20000   -- where: ALL, or see oodLooksIn
  if where == .true then where = "CODE"
  if where == .false | where == "ALL" then where = ""
  hits = .array~new; skipped = .array~new; stopped = .false; undone = .array~new
  searcher = .OodRexxSearch~new
  why = searcher~check(options)
  if why \== "" then raise syntax 93.900 array(why)
  do i = 1 to places~items while \stopped
    p = places[i]
    if progress \== .nil then if progress~findProgress(i, places~items, p~label) == .false then do; stopped = .true; leave; end
    self~findIn(p)
  end
::method findIn private
  expose options hits skipped stopped searcher where most
  use strict arg p
  signal on syntax name unread
  if p~hasMethod("ISLARGE") then if p~isLarge then do; skipped~append(.array~of(p~label, .OodUi~text("ew.tooLarge"))); return; end   -- (an open one: find in it itself)
  text = p~text
  signal off syntax
  if p~kind == "FILE" then if text~left(min(8000, text~length))~pos("00"x) > 0 then do
    skipped~append(.array~of(p~label, "no text"))
    return
  end
  source = .nil
  if options~asCode | where \== "" then do
    code = p~codeKind(text)
    if where \== "" then source = oodSourceOf(code, text)
  end
  if options~asCode then do               -- as code: over the whole text
    options~codeKind = code
    if \codeMayBe(text, options) then return
    starts = .nil
    n = 0; at = 1; e = 0
    do m over searcher~findAll(text, options)
      do while e < m~start                -- the line it starts on
        if n > 0 then at = e + 1
        n += 1
        e = text~pos("0a"x, at)
        if e = 0 then e = text~length + 1
      end
      if source \== .nil then if \oodLooksIn(source, n, m~start - at + 1, where) then iterate
      if hits~items >= most then do; stopped = .true; return; end
      h = .OodHit~new(p, n, m~start - at + 1, m~length, m~start, text~substr(at, e - at)~strip("T", "0d"x))
      h~text = m~text; h~pieces = m~pieces
      hits~append(h)
    end
    return
  end
  if \options~regex then if text~caselessPos(options~pattern) = 0 then return   -- (most files: done)
  at = 1; n = 0
  do l over text~makeArray("0a"x)
    n += 1
    start = at
    at += l~length + 1
    l = l~strip("T", "0d"x)
    if \options~regex then if l~caselessPos(options~pattern) = 0 then iterate
    do m over searcher~findAll(l, options)
      if m~length = 0 then iterate
      if source \== .nil then if \oodLooksIn(source, n, m~start, where) then iterate
      if hits~items >= most then do; stopped = .true; return; end
      hits~append(.OodHit~new(p, n, m~start, m~length, start + m~start - 1, l))
    end
  end
  return
unread:
  skipped~append(.array~of(p~label, "cannot be read"))
  return
::method count                            -- .array~of(hits, places with one)
  expose hits
  s = .identityTable~new
  do h over hits; s[h~place] = 1; end
  return .array~of(hits~items, s~items)
/* changed: a place's text with some of its hits replaced; .nil when the
   place is not as it was when it was searched */
::method changed
  expose options searcher
  use strict arg p, some
  text = p~text
  out = .mutableBuffer~new
  at = 1
  do h over some
    old = h~text
    if old == .nil then old = h~lineText~substr(h~column, h~length)
    if text~substr(h~start, h~length) \== old then return .nil
    out~append(text~substr(at, h~start - at), searcher~replacementFor(matchOf(h, old), options))
    at = h~start + h~length
  end
  out~append(text~substr(at))
  return out~string
/* replace: the hits given, place by place; a place that has changed since,
   or that cannot be written, is left as it is and named */
::method replace
  expose hits undone
  use strict arg some = (hits)
  byPlace = .identityTable~new; order = .array~new
  do h over some
    if \byPlace~hasIndex(h~place) then do; byPlace[h~place] = .array~new; order~append(h~place); end
    byPlace[h~place]~append(h)
  end
  undone = .array~new; n = 0; why = .array~new
  do p over order
    was = p~text
    new = self~changed(p, byPlace[p])
    if new == .nil then do; why~append(p~label": it has changed since it was searched"); iterate; end
    say_ = p~put(new)
    if say_ \== "" then do; why~append(p~label":" say_); iterate; end
    undone~append(.array~of(p, was, p~text))   -- (as it is kept: a design tidies code)
    n += byPlace[p]~items
  end
  done = .array~new; gone = .identityTable~new
  do h over some; gone[h] = 1; end
  do h over hits; if \gone~hasIndex(h) then done~append(h); end
  hits = done
  return .array~of(n, undone~items, why)
::method takeUndo                         -- what another finder replaced last can be taken back from here
  expose undone
  use strict arg other
  undone = other~undone
::method undone
  expose undone
  return undone
::method canUndo
  expose undone
  return undone~items > 0
::method undoReplace                      -- the last replace taken back, where nobody has changed the text since: .array~of(places, whyNot)
  expose undone
  n = 0; why = .array~new
  do u over undone
    if u[1]~text \== u[3] then do; why~append(u[1]~label": it has changed since"); iterate; end
    say_ = u[1]~put(u[2])
    if say_ == "" then n += 1
    else why~append(u[1]~label":" say_)
  end
  undone = .array~new
  return .array~of(n, why)

::routine matchOf
  use strict arg h, old
  m = .OodSearchMatch~new(h~start, h~length, old)
  m~pieces = h~pieces
  return m
::routine codeMayBe                       -- is the pattern's longest word in the text at all?  (Reading a text as code costs more than looking)
  use strict arg text, options
  best = ""
  do w over oodTokens(options~pattern)
    if w~length > best~length & w~strip \== "" & w~verify("0123456789") > 0 then best = w
  end
  if best == "" then return .true
  return text~caselessPos(best) > 0
/* Where a match may stand.  CODE: not in a comment; COMMENTS; STRINGS; NAMES:
   neither in a comment nor in a string.  Its first character decides. */
::routine oodLooksIn public
  use strict arg s, line, col, where
  is = "CODE"
  t = s~firstOf(line); best = 0           -- the nearest token at or before it on its line
  do i = t to s~firstOf(line + 1) - 1
    if s~col[i] > col & best > 0 then leave
    best = i
    if s~col[i] > col then leave
  end
  bestCol = 0
  if best > 0 then do
    bestCol = s~col[best]
    if bestCol <= col & col < bestCol + max(1, s~len[best]) then do
      k = s~key[best]; if k~length > 1 & k~left(1) == "+" then k = k~substr(2)
      quoted = k~left(1) == '"' | ("'`" || '"')~pos(s~lines[line]~substr(bestCol, 1)) > 0
      if s~kind == "rexx" then quoted = "SXB"~pos(k~left(1)) > 0
      if quoted then is = "STRINGS"
      return says(is, where)
    end
    if bestCol > col then bestCol = 0
  end
  c = s~note                              -- not on a token: a comment, if one is nearer
  do i = c~firstOf(line) to c~firstOf(line + 1) - 1
    if c~col[i] > col then do; if bestCol = 0 & (best = 0 | c~col[i] < tokenCol(s, best)) then is = "COMMENTS"; leave; end
    if c~col[i] >= bestCol then is = "COMMENTS"
  end
  return says(is, where)
::routine tokenCol
  use strict arg s, i
  return s~col[i]
::routine says
  use strict arg is, where
  select case where
    when "CODE" then return is \== "COMMENTS"
    when "NAMES" then return is == "CODE"
    otherwise return is == where
  end
::routine inRun                           -- is a column in a run of this style?
  use strict arg runs, col, style
  do r over runs; if r[3] == style then if col >= r[1] & col < r[1] + r[2] then return .true; end
  return .false

/* ---- symbols ---- */
::class OodSymbol public
::attribute name
::attribute kind                          -- CLASS METHOD ATTRIBUTE CONSTANT ROUTINE RESOURCE LABEL
::attribute owner                         -- a method's class, or ""
::attribute hit                           -- where
::method init
  expose name kind owner hit
  use strict arg name, kind, owner, hit
::method string
  expose name kind owner
  t = kind~lower name
  if owner \== "" then t = t "of" owner
  return t

/* What some places define, and where a name is used.  A name in a string
   counts: ooDialog connects a method by its name in one. */
::class OodSymbolIndex public
::attribute symbols get
::method init
  expose places symbols lang
  use strict arg places
  symbols = .array~new
  lang = .OodRexxLanguage~new
  do p over places; if p~isRexx then self~read(p); end
::method read private
  expose symbols lang
  use strict arg p
  signal on syntax name unread
  text = p~text
  signal off syntax
  code = p~code
  if code \== .nil then symbols~append(.OodSymbol~new(code~method, "METHOD", code~form~name, .OodHit~new(p, 1, 1, 0, 1, firstLine(text), "DEFINED")))
  owner = ""; state = ""; at = 1; n = 0; resource = ""
  do l over text~makeArray("0a"x)
    n += 1; start = at; at += l~length + 1
    l = l~strip("T", "0d"x)
    if resource \== "" then do             -- (a resource's lines are data)
      if l~caselessStartsWith(resource) then resource = ""
      iterate
    end
    was = state
    if l~pos("*/") = 0 & l~pos("/*") = 0 then nop
    else state = lang~tokens(l, state)[2]
    if was \== "" then iterate            -- (it starts in a comment)
    s = l~strip("L")
    if s~left(2) == "::" then do
      parse var s d n1 rest
      d = d~substr(3)~lower
      if d == "" then do; parse var s "::" d n1 rest; d = d~lower; end
      n1 = n1~strip("B", '"')~strip("B", "'")
      select case d
        when "class" then do; k = "CLASS"; o = ""; owner = n1; end
        when "method" then do; k = "METHOD"; o = owner; end
        when "attribute" then do; k = "ATTRIBUTE"; o = owner; end
        when "constant" then do; k = "CONSTANT"; o = owner; end
        when "routine" then do; k = "ROUTINE"; o = ""; owner = ""; end
        when "resource" then do
          k = "RESOURCE"; o = ""
          resource = "::END"
          w = rest~caselessWordPos("end")
          if w > 0 then resource = rest~word(w + 1)~strip("B", '"')~strip("B", "'")
        end
        otherwise k = ""
      end
      if k == "" | n1 == "" then iterate
      c = max(1, l~caselessPos(n1, l~pos("::") + 2 + d~length))
      symbols~append(.OodSymbol~new(n1, k, o, .OodHit~new(p, n, c, n1~length, start + c - 1, l, "DEFINED")))
    end
    else do
      e = s~verify(lang~wordChars)
      if e < 2 then iterate
      if s~substr(e, 1) \== ":" | s~substr(e + 1, 1) == ":" then iterate
      c = l~length - s~length + 1
      symbols~append(.OodSymbol~new(s~left(e - 1), "LABEL", owner, .OodHit~new(p, n, c, e - 1, start + c - 1, l, "DEFINED")))
    end
  end
  return
unread:
  return
/* definitions of a name; kind narrows them: METHOD (attributes and constants
   too), CLASS, ROUTINE (labels too) or "" */
::method definitions
  expose symbols
  use strict arg name, kind = ""
  out = .array~new
  do s over symbols
    if \s~name~caselessEquals(name) then iterate
    if kind == "" | self~fits(s~kind, kind) then out~append(s)
  end
  return out
::method fits private
  use strict arg is, wanted
  select case wanted
    when "METHOD" then return wordPos(is, "METHOD ATTRIBUTE CONSTANT") > 0
    when "ROUTINE" then return wordPos(is, "ROUTINE LABEL") > 0
    otherwise return is == wanted
  end
/* references: every place a name is used, and where it is defined.  In code,
   the character before says how: ~name, .name, name( */
::method references
  expose places lang symbols
  use strict arg name
  out = .array~new
  own = .directory~new                    -- place and position of the definitions
  do s over self~definitions(name); own[s~hit~place~identityHash s~hit~start] = 1; end
  do p over places
    if \p~isRexx then iterate
    out~appendAll(self~usesIn(p, name, own))
  end
  return out
::method usesIn private
  expose lang
  use strict arg p, name, own
  out = .array~new
  signal on syntax name unread
  text = p~text
  signal off syntax
  code = p~code
  if code \== .nil then if code~method~caselessEquals(name) then out~append(.OodHit~new(p, 1, 1, 0, 1, "::method" code~method, "DEFINED"))
  if text~caselessPos(name) = 0 then return out
  chars = lang~wordChars~changeStr(".", "")
  state = ""; at = 1; n = 0; resource = ""
  do l over text~makeArray("0a"x)
    n += 1; start = at; at += l~length + 1
    l = l~strip("T", "0d"x)
    if resource \== "" then do; if l~caselessStartsWith(resource) then resource = ""; iterate; end
    if l~strip("L")~lower~startsWith("::resource") then do
      resource = "::END"
      w = l~caselessWordPos("end"); if w > 0 then resource = l~word(w + 1)~strip("B", '"')~strip("B", "'")
    end
    runs = .nil; before = state
    if l~pos("*/") > 0 | l~pos("/*") > 0 then do; k = lang~tokens(l, state); runs = k[1]; state = k[2]; end
    c = l~caselessPos(name)
    do while c > 0
      e = c + name~length
      b = ""; if c > 1 then b = l~substr(c - 1, 1)
      whole = chars~pos(l~substr(e, 1)) = 0
      if whole & b \== "" then if chars~pos(b) > 0 then whole = .false
      if whole then do
        if runs == .nil then runs = lang~tokens(l, before)[1]
        if \inRun(runs, c, "comment") then do
          select
            when own~hasIndex(p~identityHash start + c - 1) then w = "DEFINED"
            when inRun(runs, c, "string") then w = "IN A STRING"
            when b == "~" then w = "SENT"
            when b == "." then do
              w = "CLASS"
              if c > 2 then if chars~pos(l~substr(c - 2, 1)) > 0 then w = "NAMED"   -- (a tail: stem.name)
            end
            when l~substr(e, 1) == "(" then w = "CALLED"
            when l~left(c - 1)~strip~lower~right(5) == " call" | l~left(c - 1)~strip~lower == "call" then w = "CALLED"
            when l~left(c - 1)~strip~lower~right(9) == " subclass" | l~left(c - 1)~strip~lower~right(8) == " inherit" then w = "CLASS"
            otherwise w = "NAMED"
          end
          out~append(.OodHit~new(p, n, c, name~length, start + c - 1, l, w))
        end
      end
      c = l~caselessPos(name, e)
    end
  end
  return out
unread:
  return out
/* at: what a caret's word asks for: .array~of(name, kind), kind "" when it
   cannot be told; .nil: no word there */
::method at class
  use strict arg line, column
  chars = .OodRexxLanguage~new~wordChars~changeStr(".", "")
  a = column; e = column
  do while a > 1; if chars~pos(line~substr(a - 1, 1)) = 0 then leave; a -= 1; end
  do while e <= line~length; if chars~pos(line~substr(e, 1)) = 0 then leave; e += 1; end
  if a = e then return .nil
  name = line~substr(a, e - a)
  b = ""; if a > 1 then b = line~substr(a - 1, 1)
  kind = ""
  select
    when b == "~" then kind = "METHOD"
    when b == "." then kind = "CLASS"
    when line~substr(e, 1) == "(" | line~left(a - 1)~strip~lower~right(4) == "call" then kind = "ROUTINE"
    otherwise nop
  end
  return .array~of(name, kind)

::routine firstLine
  use strict arg t
  return t~makeArray("0a"x)~~append("")[1]

::requires "OodTextSet.cls"
::requires "OodSource.cls"
::requires "OodCompare.cls"
::requires "OodEditSearch.cls"
::requires "OodEditLang.cls"
