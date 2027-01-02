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

/* OodEditRexx.cls -- what the editor knows about ooRexx: completion and
   hover for an editor whose language is OodRexxLanguage.  Pluggable: an
   OodAssistProvider and an OodHoverProvider, added to the editor's broker
   and hovers like any other.
   Completion:
     .stri|            classes: .String, .StringTable
     .String~n|        what the class object understands: new
     x~ap|             what x is: from its assignment above (x = .Array~new)
     "abc"~le|         String's methods; self~ inside a ::class, its own
   Classes come from the text itself (::class, ::method, ::attribute), from
   classes the host adds (addClass, addPackage), and from .environment; what
   a loaded class understands comes from ooRexx itself (instanceMethods,
   methods).  A signature is the method's use arg line (from the text, or
   from the method's source), or the table of built-in signatures below.
   Design: docs/RICHEDIT.md ("Completion and hover").
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */

/* OodRexxScope: the classes the text declares, and how to find the others.
   A type is .array~of(kind, className): kind CLASS (the class object) or
   INSTANCE (an instance of it); .nil when it cannot be told. */
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodRexxScope public
::method init
  expose texts extra
  texts = .directory~new                -- upper name -> directory: NAME SUPER METHODS CLASSMETHODS LINE
  extra = .directory~new                -- upper name -> class object, added by the host
::method addClass                       -- a loaded class the host wants known (an ooDialog class, say)
  expose extra
  use strict arg cls
  extra[cls~id~upper] = cls
::method addPackage                     -- a package's own and imported public classes
  use strict arg pkg
  do c over pkg~classes~allItems
    self~addClass(c)
  end
  do c over pkg~importedClasses~allItems
    self~addClass(c)
  end
-- reads the text's directives: ::class name [subclass s], ::method name [class],
-- ::attribute name [class]; a method's signature is its first use arg line
::method read
  expose texts
  use strict arg text
  texts = .directory~new
  cur = .nil; pending = .nil
  lines = text~makeArray("0a"x)
  do i = 1 to lines~items
    t = lines[i]~strip
    lw = t~lower
    if lw~left(8) == "::class " then do
      parse var t . name rest
      name = name~strip("B", '"')~strip("B", "'")
      d = .directory~new
      d["NAME"] = name; d["SUPER"] = ""; d["LINE"] = i
      d["METHODS"] = .directory~new; d["CLASSMETHODS"] = .directory~new
      w = rest~lower~wordPos("subclass")
      if w > 0 then d["SUPER"] = rest~word(w + 1)~strip("B", '"')~strip("B", "'")
      w = rest~lower~wordPos("inherit")
      d["INHERIT"] = ""
      if w > 0 then d["INHERIT"] = rest~subWord(w + 1)
      texts[name~upper] = d
      cur = d; pending = .nil
      iterate
    end
    if lw~left(9) == "::method " | lw~left(12) == "::attribute " then do
      if cur == .nil then iterate
      parse var t kw name rest
      name = name~strip("B", '"')~strip("B", "'")
      isClass = rest~lower~wordPos("class") > 0
      sig = ""
      if kw~lower == "::attribute" then sig = "attribute"
      m = .directory~new; m["NAME"] = name; m["SIG"] = sig; m["LINE"] = i
      if isClass then cur["CLASSMETHODS"][name~upper] = m
      else cur["METHODS"][name~upper] = m
      pending = m
      if kw~lower == "::attribute" then pending = .nil
      iterate
    end
    if t~left(2) == "::" then do          -- ::routine, ::requires, ::options end a class; ::constant does not
      if wordPos(lw~word(1), "::routine ::requires ::options") > 0 then cur = .nil
      pending = .nil
      iterate
    end
    if pending \== .nil & t \== "" then do
      if lw~left(4) == "use " then pending["SIG"] = self~argsOf(t)
      pending = .nil
    end
  end
-- "(a, b = 1)" from "use strict arg a, b = 1"
::method argsOf
  use strict arg useLine
  p = useLine~caselessPos(" arg")
  if p = 0 then return "()"
  return "(" || useLine~substr(p + 4)~strip || ")"
::method textClass
  expose texts
  use strict arg name
  return texts[name~upper]
::method loadedClass
  expose extra
  use strict arg name
  if extra~hasIndex(name~upper) then return extra[name~upper]
  c = .environment[name~upper]
  if c~isA(.Class) then return c
  return .nil
-- class names starting with a prefix: [name, where] pairs, sorted, each once
::method classNames
  expose texts extra
  use strict arg prefix
  out = .directory~new
  do d over texts~allItems
    if d["NAME"]~left(prefix~length)~caselessEquals(prefix) then out[d["NAME"]~upper] = .array~of(d["NAME"], "class in this text")
  end
  do c over extra~allItems
    if c~id~left(prefix~length)~caselessEquals(prefix) & \out~hasIndex(c~id~upper) then out[c~id~upper] = .array~of(c~id, "class from" self~packageName(c))
  end
  do i over .environment~allIndexes
    c = .environment[i]
    if \c~isA(.Class) then iterate
    if c~id~left(prefix~length)~caselessEquals(prefix) & \out~hasIndex(c~id~upper) then out[c~id~upper] = .array~of(c~id, "built-in class")
  end
  return out~allItems~sortWith(.OodNameComparator~new)
::method packageName private
  use strict arg c
  signal on syntax name none
  return filespec("NAME", c~package~name)
none:
  return "the host"
-- the members of a type: name -> [name, detail], sorted
::method members
  use strict arg type, depth = 0
  out = .directory~new
  if type == .nil | depth > 8 then return out
  kind = type[1]; name = type[2]
  d = self~textClass(name)
  if d \== .nil then do
    which = "METHODS"; if kind == "CLASS" then which = "CLASSMETHODS"
    do m over d[which]~allItems
      out[m["NAME"]~upper] = .array~of(m["NAME"], m["NAME"] || m["SIG"])
    end
    -- and what it inherits: its superclass, or Class for a class object
    sup = d["SUPER"]; if sup == "" then sup = "Object"
    if kind == "CLASS" then do
      more = self~members(.array~of("CLASS", sup), depth + 1)
      do i over more~allIndexes; if \out~hasIndex(i) then out[i] = more[i]; end
    end
    else do
      more = self~members(.array~of("INSTANCE", sup), depth + 1)
      do i over more~allIndexes; if \out~hasIndex(i) then out[i] = more[i]; end
    end
    return out
  end
  c = self~loadedClass(name)
  if c == .nil then return out
  if kind == "CLASS" then s = c~instanceMethods
  else s = c~methods
  do while s~available
    n = s~index
    if n \== "" & n~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_!?.") = 0 & \out~hasIndex(n) then
      out[n] = .array~of(.OodRexxSignatures~spelling(c~id, n), self~signature(c~id, .OodRexxSignatures~spelling(c~id, n), s~item))
    s~next
  end
  return out
::method signature                       -- name(args) from the table, or the method's source, or just the name
  use strict arg className, name, method = .nil
  t = .OodRexxSignatures~at(className, name)
  if t \== .nil then return name || t
  if method \== .nil then do
    signal on syntax name plain
    src = method~source
    do l over src
      if l~strip~lower~left(4) == "use " then return name || self~argsOf(l~strip)
      if l~strip \== "" then leave
    end
  end
plain:
  return name
-- the type of an expression, from the text before the caret
::method typeOf
  use strict arg expr, textBefore, depth = 0
  e = expr~strip
  if e == "" | depth > 5 then return .nil
  if "'"""~pos(e~left(1)) > 0 then return .array~of("INSTANCE", "String")
  if e~datatype("N") then return .array~of("INSTANCE", "String")
  if e~right(1) == ")" then do            -- a call: drop its arguments
    p = self~openParen(e)
    if p = 0 then return .nil
    return self~typeOf(e~left(p - 1), textBefore, depth + 1)
  end
  t = e~lastPos("~")
  if t > 0 then do                        -- receiver~method
    recv = e~left(t - 1); m = e~substr(t + 1)~lower
    rt = self~typeOf(recv, textBefore, depth + 1)
    if rt == .nil then return .nil
    if rt[1] == "CLASS" & wordPos(m, "new of") > 0 then return .array~of("INSTANCE", rt[2])
    if m == "copy" then return rt
    return .OodRexxSignatures~returns(m)
  end
  if e~left(1) == "." then do
    n = e~substr(2)
    if self~textClass(n) \== .nil | self~loadedClass(n) \== .nil then do
      d = self~textClass(n)
      if d \== .nil then n = d["NAME"]
      else n = self~loadedClass(n)~id
      return .array~of("CLASS", n)
    end
    return .nil
  end
  if e~lower == "self" then return self~selfType(textBefore)
  if e~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_!?") = 0 then
    return self~variableType(e, textBefore, depth)
  return .nil
::method openParen private               -- where the parenthesis that closes e opens
  use strict arg e
  level = 0
  do i = e~length to 1 by -1
    c = e~substr(i, 1)
    if c == ")" then level += 1
    if c == "(" then do; level -= 1; if level = 0 then return i; end
  end
  return 0
::method selfType                        -- self in the ::class (and ::method ... class) the caret is in
  use strict arg textBefore
  lines = textBefore~makeArray("0a"x)
  isClass = .false; seen = .false
  do i = lines~items to 1 by -1
    t = lines[i]~strip; lw = t~lower
    if lw~left(9) == "::method " & \seen then do   -- only the method the caret is in
      isClass = (lw~subWord(3)~wordPos("class") > 0)
      seen = .true
    end
    if lw~left(8) == "::class " then do
      name = t~word(2)~strip("B", '"')~strip("B", "'")
      if isClass then return .array~of("CLASS", name)
      return .array~of("INSTANCE", name)
    end
  end
  return .nil
::method variableType                    -- from the last "name = expression" above the caret
  use strict arg name, textBefore, depth
  lines = textBefore~makeArray("0a"x)
  do i = lines~items to 1 by -1
    t = lines[i]~strip
    if t~lower~left(2) == "::" then return .nil   -- not past the method it is in
    p = t~pos("=")
    if p = 0 then iterate
    if t~left(p - 1)~strip~caselessEquals(name) & "=\<>"~pos(t~substr(p + 1, 1)) = 0 then
      return self~typeOf(t~substr(p + 1), lines~section(1, i - 1)~makeString("L", "0a"x), depth + 1)
  end
  return .nil

::class OodNameComparator
::method compare
  use strict arg a, b
  return a[1]~caselessCompareTo(b[1])

/* OodRexxSignatures: the arguments of common built-in methods (ooRexx 5
   reference), and what some of them return.  A host can add to it. */
::class OodRexxSignatures public
::method table class
  expose table
  if var("TABLE") then return table
  table = .directory~new
  self~load
  return table
::method add class                      -- class, method, "(args)"
  use strict arg className, name, args
  self~table[className~upper"."name~upper] = .array~of(name, args)
::method at class                       -- "(args)", or .nil
  use strict arg className, name
  e = self~table[className~upper"."name~upper]
  if e == .nil then return .nil
  return e[2]
::method spelling class                 -- the method's name as the reference writes it, else lower case
  use strict arg className, name
  e = self~table[className~upper"."name~upper]
  if e == .nil then return name~lower
  return e[1]
::method returns class                   -- the type a method's result has, if known
  use strict arg m
  if wordPos(m, "left right substr strip lower upper reverse changestr string makestring word subword translate space copies") > 0 then
    return .array~of("INSTANCE", "String")
  if wordPos(m, "makearray allitems allindexes sort sortwith") > 0 then return .array~of("INSTANCE", "Array")
  if wordPos(m, "length items size pos lastpos words wordpos") > 0 then return .array~of("INSTANCE", "String")
  return .nil
::method load class private
  s = "String"
  self~add(s, "left", "(length [, pad])");      self~add(s, "right", "(length [, pad])")
  self~add(s, "substr", "(n [, length [, pad]])"); self~add(s, "pos", "(needle [, start [, length]])")
  self~add(s, "lastPos", "(needle [, start [, length]])"); self~add(s, "strip", "([option [, chars]])")
  self~add(s, "word", "(n)");                   self~add(s, "words", "()")
  self~add(s, "subWord", "(n [, length])");     self~add(s, "wordPos", "(phrase [, start])")
  self~add(s, "changeStr", "(needle, newNeedle [, count])"); self~add(s, "caselessEquals", "(other)")
  self~add(s, "makeArray", "([separator])");    self~add(s, "length", "()")
  self~add(s, "lower", "([n [, length]])");     self~add(s, "upper", "([n [, length]])")
  self~add(s, "copies", "(n)");                 self~add(s, "reverse", "()")
  self~add(s, "space", "([n [, pad]])");        self~add(s, "verify", "(reference [, option [, start [, length]]])")
  self~add(s, "translate", "([tableo [, tablei [, pad [, n [, length]]]]])"); self~add(s, "datatype", "([type])")
  a = "Array"
  self~add(a, "append", "(item)");              self~add(a, "appendAll", "(other)")
  self~add(a, "at", "(index)")
  self~add(a, "put", "(item, index)");          self~add(a, "items", "()")
  self~add(a, "size", "()");                    self~add(a, "hasIndex", "(index)")
  self~add(a, "hasItem", "(item)");             self~add(a, "remove", "(index)")
  self~add(a, "insert", "(item [, index])");    self~add(a, "delete", "(index)")
  self~add(a, "makeString", "([format [, separator]])"); self~add(a, "sort", "()")
  self~add(a, "sortWith", "(comparator)");      self~add(a, "allItems", "()")
  self~add(a, "allIndexes", "()");              self~add(a, "first", "()")
  self~add(a, "last", "()");                    self~add(a, "index", "(item)")
  do d over .array~of("Directory", "StringTable")
    self~add(d, "put", "(item, index)");        self~add(d, "at", "(index)")
    self~add(d, "hasIndex", "(index)");         self~add(d, "remove", "(index)")
    self~add(d, "allIndexes", "()");            self~add(d, "allItems", "()")
    self~add(d, "items", "()")
  end
  t = "Stream"
  self~add(t, "open", "([options])");           self~add(t, "close", "()")
  self~add(t, "lineIn", "([line [, count]])");  self~add(t, "lineOut", "([string [, line]])")
  self~add(t, "charIn", "([start [, length]])"); self~add(t, "charOut", "([string [, start]])")
  self~add(t, "lines", "([option])");           self~add(t, "chars", "()")
  self~add(t, "query", "(command)")

/* OodRexxCompletion: the completion provider.  Opens by itself after . or ~;
   Ctrl+Space anywhere. */
::class OodRexxCompletion public subclass OodAssistProvider
::attribute scope
::method init
  expose scope
  use strict arg scope = (.OodRexxScope~new)
::method id
  return "rexx"
::method triggers
  return ".~"
::method propose
  expose scope
  use strict arg request
  out = .array~new
  if request~language \== "rexx" then return out
  before = request~before
  textBefore = request~text~left(request~caret - 1)
  scope~read(request~text)
  -- the word being typed, letters only (no dot)
  k = before~length
  do while k > 0
    if before~substr(k, 1)~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_!?") > 0 then leave
    k -= 1
  end
  prefix = before~substr(k + 1)
  start = request~caret - prefix~length
  mark = before~substr(k, 1)
  if k > 0 & mark == "~" then do          -- a member: what is the receiver?
    recv = self~receiverText(before~left(k - 1))
    type = scope~typeOf(recv, textBefore)
    if type == .nil then return out
    do m over scope~members(type)~allItems~sortWith(.OodNameComparator~new)
      if \m[1]~left(prefix~length)~caselessEquals(prefix) then iterate   -- caselessPos("") is 0: not used
      out~append(.OodProposal~new(m[1], start, request~caret, m[1], self~id, "METHOD", m[2], type[2]))
    end
    return out
  end
  if k > 0 & mark == "." then do          -- an environment symbol, unless the dot ends a number or a stem
    if k > 1 then if before~substr(k - 1, 1)~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_!?.") = 0 then return out
    do c over scope~classNames(prefix)
      out~append(.OodProposal~new(c[1], start, request~caret, "."c[1], self~id, "CLASS", c[2]))
    end
    return out
  end
  return out
-- the receiver before a ~: back over a balanced call, a string, a symbol
::method receiverText
  use strict arg s
  s = s~strip("T")
  i = s~length; level = 0
  do while i > 0
    c = s~substr(i, 1)
    if c == ")" then level += 1
    else if c == "(" then do; if level = 0 then leave; level -= 1; end
    else if c == "'" | c == '"' then do
      if level = 0 then do                 -- a whole string literal
        j = s~lastPos(c, i - 1)
        if j = 0 then leave
        i = j - 1
        iterate
      end
    end
    else if level = 0 & " =,;+-*/|&\<>"~pos(c) > 0 then leave
    i -= 1
  end
  return s~substr(i + 1)

/* OodRexxHover: a class name says where it comes from and what it has; a
   method after ~ its signature; a variable its type and where it was set. */
::class OodRexxHover public subclass OodHoverProvider
::attribute scope
::method init
  expose scope
  use strict arg scope = (.OodRexxScope~new)
::method id
  return "rexx"
::method hover
  expose scope
  use strict arg request
  if request~language \== "rexx" then return .nil
  w = request~word
  if w == "" then return .nil
  scope~read(request~text)
  a = request~wordStart
  textBefore = request~text~left(a - 1)
  if w~left(1) == "." & w~length > 1 then do
    n = w~substr(2)
    parse var n n "~" .
    d = scope~textClass(n)
    if d \== .nil then do
      sup = d["SUPER"]; if sup == "" then sup = "Object"
      ms = d["METHODS"]~allItems~sortWith(.OodNameKeyComparator~new)
      names = ""
      do m over ms; names = names m["NAME"]; end
      return .OodHover~new("class" d["NAME"] "(in this text, line" d["LINE"]"), subclass of" sup || "0a"x || "methods:" names~strip, a, w~length, self~id)
    end
    c = scope~loadedClass(n)
    if c == .nil then return .nil
    ci = 0; s = c~instanceMethods; do while s~available; ci += 1; s~next; end
    ii = 0; s = c~methods; do while s~available; ii += 1; s~next; end
    return .OodHover~new("class" c~id "("self~whereOf(c)"):" ci "class methods," ii "instance methods", a, w~length, self~id)
  end
  tilde = .false                          -- (Rexx evaluates both sides of &: no substr(0) here)
  if a > 1 then tilde = (request~text~substr(a - 1, 1) == "~")
  if tilde then do
    line = request~text~left(a - 2)
    line = line~substr(line~lastPos("0a"x) + 1)
    recv = .OodRexxCompletion~new(scope)~receiverText(line)
    type = scope~typeOf(recv, textBefore)
    if type == .nil then return .nil
    m = scope~members(type)[w~upper]
    if m == .nil then return .OodHover~new(type[2] "does not understand" w, a, w~length, self~id)
    who = type[2]; if type[1] == "CLASS" then who = "."who
    return .OodHover~new(who"~"m[2], a, w~length, self~id)
  end
  rest = request~text~substr(a)           -- the line the word is on counts too: "x = .Array~new" sets x
  eol = rest~pos("0a"x); if eol = 0 then eol = rest~length + 1
  type = scope~variableType(w, textBefore || rest~left(eol - 1), 0)
  if type \== .nil then do
    what = "an instance of" type[2]; if type[1] == "CLASS" then what = "the class object" type[2]
    return .OodHover~new("variable" w":" what, a, w~length, self~id)
  end
  return .nil
::method whereOf private
  use strict arg c
  if .environment[c~id~upper] == c then return "built-in"
  signal on syntax name host
  return "from" filespec("NAME", c~package~name)
host:
  return "from the host"

::class OodNameKeyComparator
::method compare
  use strict arg a, b
  return a["NAME"]~caselessCompareTo(b["NAME"])

/* OodRexxRequiresDrop: a .cls or .rex file dropped on an ooRexx editor
   becomes a ::requires of it, after the last ::requires there is (or at the
   end), unless the text requires it already.  Other files: not this one's. */
::class OodRexxRequiresDrop public subclass OodDropHandler
::method id
  return "rexx-requires"
::method accepts
  use strict arg editor, payload, offset
  if payload~kind \== "FILES" | editor~lang~name \== "rexx" then return .false
  do f over payload~data
    if wordPos(filespec("EXTENSION", f)~lower, "cls rex") > 0 then return .true
  end
  return .false
::method drop
  use strict arg editor, payload, offset
  buf = editor~buffer
  added = 0
  do f over payload~data
    if wordPos(filespec("EXTENSION", f)~lower, "cls rex") = 0 then iterate
    name = filespec("NAME", f~changeStr("\", "/"))
    line = '::requires "'name'"'
    last = 0; have = .false
    do i = 1 to buf~lineCount
      t = buf~line(i)~strip
      if t~lower~left(10) == "::requires" then do
        last = i
        if t~caselessPos('"'name'"') > 0 | t~caselessPos("'"name"'") > 0 then have = .true
      end
    end
    if have then iterate
    if last > 0 then at = buf~offsetOf(last, buf~line(last)~length + 1)
    else at = buf~length + 1
    lead = "0a"x
    if last = 0 & buf~length = 0 then lead = ""
    editor~edit(at, at, lead || line, "DROP:"self~id)
    added += 1
  end
  return added > 0

/* oodUseRexx: an editor made an ooRexx one: the language, completion first
   in its list, hover; one scope shared, to which the host may add classes.
   Answers the scope. */
::routine oodUseRexx public
  use strict arg editor, scope = (.OodRexxScope~new)
  editor~lang = .OodRexxLanguage~new
  editor~broker~addFirst(.OodRexxCompletion~new(scope))
  editor~hovers~add(.OodRexxHover~new(scope))
  editor~addDropHandler(.OodRexxRequiresDrop~new)
  return scope

::requires "OodEditAssist.cls"
::requires "OodEditLang.cls"
::requires "OodEditDrop.cls"
