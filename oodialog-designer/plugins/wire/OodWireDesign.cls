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

/* OodWireDesign.cls -- (the wire plugin) a Wire application as a design:
   its definition (OodWireDefinition), its properties, its elements'
   events, and the behaviour bound to them, drafted, checked and committed
   through Wire's own Builder (WireBuilderSession, WireBehaviourDraft), as
   Wire Direct Linux's VisPro-style Builder does.  No dialog here: the Wire
   studio (OodWireStudio.cls) shows it; t28_wire_design tests it.
   Architecture: Tom Dyer.  Wire's Builder session and drafts: ChatGPT.
   This design model: Claude (Opus 5.5).

     d = .OodWireDesign~fromFile("greeter.wire")   -- and greeter_behaviour.cls beside it, if there
     d~elements                 .array of directories ID KIND DEPTH LABEL, document order
     d~eventsOf(id)             the element's events: words of Click Changed SelectionChanged RangeRequested
     d~propertiesOf(id)         .array of .array(key, value): the kind's editable properties
     d~setProperty(id, key, v)  "" or why it is refused
     d~draft(id, trigger)       the behaviour's source: committed, or Wire's scaffold
     d~commit(id, trigger, src) "" or why it is refused (WIRE_DRAFT_METHOD_MISMATCH, ...)
     d~unbind(id, trigger)      d~bound(id, trigger)
     d~session                  a WireBuilderSession holding every committed binding
     d~source(id, trigger)      a committed binding's source (the design keeps it)
     d~behaviourSource          the behaviour class file: bindings as "-- wire.bind" lines, then the methods
     d~save                     the .wire file and the behaviour class file beside it
     d~application(renderer[, sources])  an OodWireApp, loaded and bound, ready to run
     d~dataOf(id)               a VirtualList's database feed: .array of .array(key, value):
                                database table key subject from date ("" when not set)
     d~setData(id, key, value)  "" or why; the feed is kept in the behaviour file as
                                -- wire.source <source> <database> <table> <key> <subject> <from> <date>
                                ("-" for none); at Run that list is the table (the database
                                plugin's OodWireTableSource), the others synthetic rows

   The behaviour class file is ordinary ooRexx: one class, a method for
   each binding, named on_<element>_<event>; above it a line for each
   binding:  -- wire.bind <bindingId> <element> <event> <method>.
   At run time the committed methods are defined on a new class with
   .Method~new, and the bindings are compiled by WireBindingCompiler, so
   what runs is what was committed through Wire's own draft checks.        */

::class OodWireDesign public
::attribute definition get
::attribute path get
::attribute dirty
::attribute data                           -- the list sources fed from a database table
::method events class                      -- the events each kind reports (the ooDialog renderer's)
  d = .directory~new
  d["Button"] = "Click"
  d["TextInput"] = "Changed"
  d["VirtualList"] = "SelectionChanged RangeRequested"
  return d
::method editable class                    -- the properties each kind takes (wire_renderer's, as the ooDialog renderer takes them)
  d = .directory~new
  d["Window"] = "title width height"
  d["Split"] = "orientation position"
  d["Stack"] = "width height expand visible"
  d["Scroll"] = "expand"
  d["Label"] = "text width height expand visible enabled"
  d["Button"] = "text width height expand visible enabled"
  d["TextInput"] = "value width height expand visible enabled"
  d["Document"] = "value expand visible"
  d["VirtualList"] = "source start count expand visible enabled"
  return d
::method fromFile class
  use strict arg path
  d = self~new(.OodWireDefinition~fromFile(path), path)
  b = d~behaviourPath
  if b \== "" then if .stream~new(b)~query("exists") \== "" then do
    s = .stream~new(b)
    text = s~charIn(1, s~chars)
    s~close
    d~readBehaviour(text)
  end
  d~dirty = .false
  return d
::method init
  expose definition path bound order
  use strict arg definition, path = ""
  bound = .directory~new                   -- element"."trigger -> .array(method, source)
  order = .array~new                       -- the binding ids, in the order committed
  self~data = .directory~new               -- a list source's name -> directory DATABASE TABLE KEY SUBJECT FROM DATE (v0.51)
  self~dirty = .false
::method name                              -- the root element's id
  expose definition
  return definition~root["ID"]
::method className
  n = self~clean(self~name)
  return n~left(1)~upper || n~substr(2) || "WireBehaviour"
::method behaviourPath                     -- greeter.wire -> greeter_behaviour.cls
  expose path
  if path == "" then return ""
  base = path
  dot = base~lastPos(".")
  slash = max(base~lastPos("/"), base~lastPos("\"))
  if dot > slash then base = base~left(dot - 1)
  return base"_behaviour.cls"
::method clean private                     -- an identifier made of an id
  use strict arg s
  out = ""
  do i = 1 to s~length
    c = s~subchar(i)
    if c~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_") = 0 then out ||= c
    else out ||= "_"
  end
  if out == "" | out~left(1)~datatype("W") then out = "w"out
  return out
::method methodName
  use strict arg id, trigger
  return "on_" || self~clean(id) || "_" || trigger
::method bindingId
  use strict arg id, trigger
  return id"."trigger

-- the structure, as the tree shows it
::method elements
  expose definition
  out = .array~new
  self~walk(definition~root, 0, out)
  return out
::method walk private
  use strict arg n, depth, out
  e = .directory~new
  e["ID"] = n["ID"]; e["KIND"] = n["KIND"]; e["DEPTH"] = depth
  e["LABEL"] = n["KIND"] n["ID"]
  out~append(e)
  do c over n["CHILDREN"]
    self~walk(c, depth + 1, out)
  end
::method node private
  expose definition
  use strict arg id
  n = definition~byId(id)
  if n == .nil then raise syntax 88.900 array("WIRE_ELEMENT_UNKNOWN", id)
  return n
::method kindOf
  use strict arg id
  return self~node(id)["KIND"]
::method eventsOf
  use strict arg id
  e = .OodWireDesign~events[self~kindOf(id)]
  if e == .nil then return ""
  return e

-- properties
::method propertiesOf
  expose definition
  use strict arg id
  n = self~node(id)
  out = .array~new
  keys = .OodWireDesign~editable[n["KIND"]]
  if keys == .nil then keys = ""
  do p over n["PROPS"]                     -- any the definition has that the kind does not list, too
    if keys~wordPos(p[1]) = 0 then keys = keys p[1]
  end
  do k over keys~space~makeArray(" ")
    out~append(.array~of(k, definition~prop(n, k, "")))
  end
  return out
::method setProperty
  expose definition
  use strict arg id, key, value
  n = self~node(id)
  value = value~string~strip
  select
    when wordPos(key, "width height position count") > 0 then
      if \value~datatype("W") | value <= 0 then return key "is a whole number above 0"
    when key == "start" then
      if \value~datatype("W") | value < 0 then return key "is a whole number, 0 or more"
    when wordPos(key, "visible enabled expand") > 0 then
      if wordPos(value, "true false") = 0 then return key "is true or false"
    when key == "orientation" then
      if wordPos(value, "horizontal vertical") = 0 then return key "is horizontal or vertical"
    when key == "source" then
      if value == "" | value~pos(" ") > 0 then return key "is a name"
    otherwise nop
  end
  definition~setProp(n, key, value)
  self~dirty = .true
  return ""

-- a list fed from a database table (the database plugin)
::method dataKeys class
  return "database table key subject from date"
::method sourceOf private
  expose definition
  use strict arg id
  n = self~node(id)
  if n["KIND"] \== "VirtualList" then raise syntax 88.900 array("WIRE_NOT_A_LIST", id)
  return definition~prop(n, "source", "")
::method dataOf
  use strict arg id
  src = self~sourceOf(id)
  f = self~data[src]
  out = .array~new
  do k over .OodWireDesign~dataKeys~makeArray(" ")
    v = ""
    if f \== .nil then v = f[k~upper]
    out~append(.array~of(k, v))
  end
  return out
::method setData
  use strict arg id, key, value
  if self~kindOf(id) \== "VirtualList" then return id "is not a list"
  src = self~sourceOf(id)
  if src == "" then return "set the list's source first"
  if .OodWireDesign~dataKeys~wordPos(key) = 0 then return key "is not a database setting"
  value = value~string~strip
  if key == "database" then do
    if value~verify(" " || "09"x, "MATCH") > 0 then return key "is a folder name without blanks"
  end
  else if value \== "" & value~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_") > 0 then
    return key "is a table or column name"
  f = self~data[src]
  if f == .nil then do
    f = .directory~new
    do k over .OodWireDesign~dataKeys~makeArray(" "); f[k~upper] = ""; end
    self~data[src] = f
  end
  f[key~upper] = value
  if f["DATABASE"] == "" & f["TABLE"] == "" & f["KEY"] == "" & f["SUBJECT"] == "" then self~data~remove(src)
  self~dirty = .true
  return ""
::method feeds                              -- .array of .array(source, database, table, key, subject, from, date), complete ones
  out = .array~new
  do src over self~data~allIndexes~sort
    f = self~data[src]
    if f["DATABASE"] == "" | f["TABLE"] == "" | f["KEY"] == "" | f["SUBJECT"] == "" then iterate
    out~append(.array~of(src, f["DATABASE"], f["TABLE"], f["KEY"], f["SUBJECT"], f["FROM"], f["DATE"]))
  end
  return out
::method dataFolder private                 -- a database folder: as given if absolute, else beside the .wire file
  expose path
  use strict arg folder
  if folder~left(1) == "/" | folder~left(1) == "\" | folder~substr(2, 1) == ":" then return folder
  if path == "" then return folder
  return .File~new(path)~absoluteFile~parent || .File~separator || folder

-- behaviour: drafted, checked and committed through Wire's own Builder
::method bound
  expose bound
  use strict arg id, trigger
  return bound~hasIndex(self~bindingId(id, trigger))
::method draft
  expose bound
  use strict arg id, trigger
  b = bound[self~bindingId(id, trigger)]
  if b \== .nil then return b[2]
  s = .WireBuilderSession~new
  s~selectElement(id)~selectEvent(trigger)
  return s~newBehaviourDraft(self~className, self~methodName(id, trigger))~source
::method commit
  expose bound order
  use strict arg id, trigger, source
  if self~eventsOf(id)~wordPos(trigger) = 0 then return id "has no event" trigger
  source = source~changeStr("0d0a"x, "0a"x)
  if source~right(1) \== "0a"x then source ||= "0a"x
  m = self~methodName(id, trigger)
  bid = self~bindingId(id, trigger)
  signal on syntax name refused
  s = .WireBuilderSession~new                -- Wire's own checks: the draft's entry point, no other directive
  s~selectElement(id)~selectEvent(trigger)
  d = s~newBehaviourDraft(self~className, m)
  s~acceptEditorSource(d, source)
  s~bindBehaviour(bid, d~behaviour, d~method)   -- (not commitBehaviourDraft: see the note at the end of the file)
  .Method~new(m, self~body(source))         -- and it must compile
  signal off syntax
  if \bound~hasIndex(bid) then order~append(bid)
  bound[bid] = .array~of(m, source)
  self~dirty = .true
  return ""
refused:
  c = condition("O")
  a = c~at("ADDITIONAL")
  if c~at("CODE") == 88.900 & a \== .nil then return a[1]
  return c~at("MESSAGE")
::method unbind
  expose bound order
  use strict arg id, trigger
  bid = self~bindingId(id, trigger)
  if \bound~hasIndex(bid) then return .false
  bound~remove(bid)
  order~removeItem(bid)
  self~dirty = .true
  return .true
::method body private                      -- a method's source after its ::method line
  use strict arg source
  lines = source~makeArray("0a"x)
  out = .array~new
  do i = 2 to lines~items
    out~append(lines[i])
  end
  return out
::method session                           -- every committed binding, in a Builder session of Wire's own
  expose bound order
  s = .WireBuilderSession~new
  do bid over order
    parse var bid id "." trigger
    s~selectElement(id)~selectEvent(trigger)
    d = s~newBehaviourDraft(self~className, bound[bid][1])
    s~acceptEditorSource(d, bound[bid][2])
    s~bindBehaviour(bid, d~behaviour, d~method)
  end
  return s
::method bindings                           -- .array of .array(bindingId, element, event, method)
  expose bound order
  out = .array~new
  do bid over order
    parse var bid id "." trigger
    out~append(.array~of(bid, id, trigger, bound[bid][1]))
  end
  return out

-- the behaviour class file
::method behaviourSource
  expose bound order
  nl = "0a"x
  t = "/* The behaviour of the Wire application" self~name", bound in the ooDialog" nl || -
      "   Designer's Wire studio.  Each method is one binding's behaviour. */" nl
  do b over self~bindings
    t ||= "-- wire.bind" b[1] b[2] b[3] b[4] || nl
  end
  do f over self~feeds
    line = "-- wire.source"
    do v over f
      if v == "" then v = "-"
      line = line v
    end
    t ||= line || nl
  end
  t ||= nl"::class" self~className "public" || nl
  do bid over order
    t ||= bound[bid][2]
  end
  return t
::method readBehaviour
  expose bound order
  use strict arg text
  lines = text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
  binds = .directory~new                    -- method -> .array(bindingId, element, event)
  methods = .directory~new                  -- method -> source
  cur = ""
  do l over lines
    if l~word(1) == "--" & l~word(2) == "wire.bind" then do
      binds[l~word(6)] = .array~of(l~word(3), l~word(4), l~word(5))
      iterate
    end
    if l~word(1) == "--" & l~word(2) == "wire.source" then do
      f = .directory~new
      ks = .OodWireDesign~dataKeys
      do i = 1 to ks~words
        v = l~word(3 + i)
        if v == "-" then v = ""
        f[ks~word(i)~upper] = v
      end
      self~data[l~word(3)] = f
      iterate
    end
    if l~word(1)~caselessEquals("::method") then do
      cur = l~word(2)
      methods[cur] = l || "0a"x
      iterate
    end
    if l~left(2) == "::" then do; cur = ""; iterate; end
    if cur \== "" then methods[cur] = methods[cur] || l || "0a"x
  end
  do l over lines                           -- in the file's order of bindings
    if \(l~word(1) == "--" & l~word(2) == "wire.bind") then iterate
    m = l~word(6)
    if \methods~hasIndex(m) then iterate
    src = methods[m]
    do while src~right(2) == "0a0a"x; src = src~left(src~length - 1); end
    why = self~commit(binds[m][2], binds[m][3], src)
    if why \== "" then raise syntax 88.900 array("WIRE_BEHAVIOUR_FILE", m":" why)
  end
::method save
  expose definition path
  use strict arg to = (path)
  if to == "" then raise syntax 88.900 array("WIRE_DESIGN_PATH_REQUIRED")
  path = to
  call write to, definition~toWire
  call write self~behaviourPath, self~behaviourSource
  self~dirty = .false
  return to

-- running it: the committed methods on a new class, bound through Wire's compiler
::method behaviourObject
  expose bound order
  c = .Object~subclass(self~className)
  do bid over order
    body = self~body(bound[bid][2])
    body~append("return .nil")              -- Wire's controller keeps each behaviour's result: a method that ends without one would raise (note below)
    c~define(bound[bid][1], .Method~new(bound[bid][1], body))
  end
  return c~new
::method previewSources                      -- each list's rows: its database table when it is fed from one, else synthetic
  expose definition
  out = .directory~new
  feeds = self~feeds
  if feeds~items > 0 then do                -- the database plugin, loaded only when a list is fed from a table
    pkg = .context~package~loadPackage("DatabasePlugin.cls")
    db = pkg~findClass("DatabasePlugin")~new("database")
    do f over feeds
      folder = self~dataFolder(f[2])
      why = db~seed(folder, folder".sql")  -- a database not there yet is made from <folder>.sql beside it, if there is one
      if why \== "" then raise syntax 88.900 array("WIRE_DB_MISSING", why)
      out[f[1]] = db~tableSource(folder, f[3], f[4], f[5], f[6], f[7])
    end
  end
  do n over definition~nodes
    if n["KIND"] \== "VirtualList" then iterate
    nm = definition~prop(n, "source", "")
    if nm \== "" & \out~hasIndex(nm) then out[nm] = .OodWireSyntheticRows~new(1000, nm)
  end
  return out
::method application
  expose definition
  use strict arg renderer, sources = (self~previewSources)
  app = .OodWireApp~new(definition, sources, renderer)
  app~behaviour("design", self~behaviourObject)
  app~load
  do b over self~bindings
    app~bind(b[1], b[2], b[3], "design", b[4])
  end
  return app

::method source
  expose bound
  use strict arg id, trigger
  b = bound[self~bindingId(id, trigger)]
  if b == .nil then return .nil
  return b[2]

/* Note (v0.50): WireBuilderSession~commitBehaviourDraft cannot succeed in
   wire_direct_linux v0.1-dev45/dev46: WireBuilderBindingSpec makes its
   metadata with .collection~new, an abstract class, so the commit's
   metadata['wire.behaviour.source'] = ... raises "Method []= is ABSTRACT".
   Reported to the Wire Direct Linux lane.  Until it is fixed, a commit here
   runs every one of Wire's draft checks (newBehaviourDraft, then
   acceptEditorSource: the entry point, no other directive), and records
   the binding with bindBehaviour, which makes the same
   WireBuilderBindingSpec; the source is kept by this design.  t27 reports
   whether commitBehaviourDraft works yet.

   Note (v0.50): WireApplicationController~dispatch appends each
   behaviour's result (results~append(binding~target~sendWith(...))), and
   Wire's scaffold (WireBehaviourDraft) has no RETURN, so a behaviour as
   drafted raises "did not return a result" when it runs.  The method run
   here is the committed source with "return .nil" after it: unreachable
   when the behaviour returns, its result when it does not.  The source
   kept and saved is the committed one.  Reported with the other note. */

::routine write
  use strict arg path, text
  s = .stream~new(path)
  s~open("WRITE REPLACE")
  s~charOut(text)
  s~close

::requires "OodWireApp.cls"
::requires "WireBuilderSession.cls"
