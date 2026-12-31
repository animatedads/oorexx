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

/* ScreensPlugin.cls -- character screens designed on the designer's own forms:
   a view plugin (docs/PLUGINVIEWS.md of the designer), so it has no dialog code
   and is the same on Windows, Linux Qt6 and the page.
     New screen     a form the size of a screen, and its record
     Form to source the form shown into the display file
     Source to form the chosen record onto a form
     Set            the chosen field's length, usage or keywords
     5250 check     the screen sent as a 5250 data stream to the estate's
                    Terminal Machine and read back, cell by cell
     Try            the screen worked on that terminal: NAME=text into the
                    fields, then a key; what the program would get is shown
   The display file is a document of the project (NAME.dspf), edited in the
   view's pane and checked as it is typed.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */

::requires "OodPlugins.cls"
::requires "OodPluginViews.cls"
::requires "OodProject.cls"
::requires "ScreenModel.cls"
::requires "ScreenTarget.cls"
::requires "ScreenForm.cls"
::requires "ScreenWorkstation.cls"

::class ScreensPlugin public subclass OodPlugin
::attribute targets get
::method module_version class
  return "0.1-dev24"
::method module_lastChanged class
  return "2026-12-27"
::method module_version
  return "0.1-dev24"
::method module_lastChanged
  return "2026-12-27"
::method resources
  return .resources
::method provides
  return "view"
::method init
  expose targets
  use strict arg id = "screens"
  self~init:super(id)
  self~language("")
  targets = .ScreenTargets~load(filespec("location", .context~package~name)~strip("T", .File~separator))
::method views                             -- one for each terminal in targets.txt
  expose targets
  out = .array~new
  do id over targets~allIndexes~sort
    out~append(.array~of(id~lower, targets[id]~title))
  end
  return out
::method openView
  expose targets
  use strict arg kind, context
  t = targets[kind~upper]
  if t == .nil then do
    text = self~nls("c.noTarget", kind)      -- (made first: ooRexx/WASM 0.2.5 can lose the number of a RAISE whose ARRAY calls)
    raise syntax 93.900 array(text)
  end
  return .ScreensView~new(self, context, t)

/* the Terminal Machine's 5250 reads what the target sends.  "" or what differs */
::method wireCheck
  expose machine
  use strict arg target, file, record
  why = self~terminal
  if why \== "" then return why
  if target~hasMethod("WIRECHECK") then return target~wireCheck(machine, file, record)
  return screenWireCheck(machine, target, file, record)
::method try                                -- .Array(status text, the screen and what the program gets)
  expose machine
  use strict arg target, file, record, input
  why = self~terminal
  if why \== "" then return .array~of(why, "")
  if target~hasMethod("TRYOUT") then return target~tryOut(machine, file, record, input)
  return screenTry(self, machine, target, file, record, input)
::method terminal private                  -- the Terminal Machine loaded: "" or why not
  expose machine
  if var("MACHINE") then return ""
  dir = ""
  if self~host \== .nil then dir = self~host~folder
  p = screenTerminal(dir)
  if p~isA(.String) then return self~nls("c.noMachine", p)
  machine = p
  return ""

::class ScreensView public subclass OodPluginView
::attribute plugin
::attribute target
::attribute file                           -- the ScreenFile the document holds, or .nil: it cannot be read
::attribute why                            -- why it cannot
::attribute found get                      -- its problems
::method init
  expose found trial
  use strict arg plugin, context, target
  trial = ""
  self~init:super(context)
  self~plugin = plugin; self~target = target
  self~label = target~title
  self~file = .nil; self~why = ""; found = .array~new
  d = self~document(.false)
  if d \== .nil then do; d~addView(self); self~readAgain(d); end
::method close
  d = self~document(.false)
  if d \== .nil then d~removeView(self)
::method refresh
  d = self~document(.false)
  if d \== .nil then self~readAgain(d)

/* the project's display file: one a project, its name the project's */
::method document
  use strict arg make = .true
  if self~context == .nil then return .nil
  pr = self~context~project
  if pr == .nil then return .nil
  do d over pr~docs
    if d~file~lower~right(self~target~extension~length) == self~target~extension then return d
  end
  if \make then return .nil
  n = pr~name~upper~translate("", xrange("20"x, "7E"x)~translate("", "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"), " ")~space(0)
  if n == "" then n = "SCREENS"
  if n~left(1)~dataType("W") then n = "D"n
  n = n~left(self~target~NAMEMAX)~strip
  name = n
  do i = 2 while pr~docNamed(name) \== .nil; name = n || i; end
  d = pr~addDoc(name, n || self~target~extension, "")
  d~addView(self)
  return d
::method docChanged                        -- typed into, here or on another tab
  use strict arg d, by = .nil
  self~readAgain(d)
  self~changed
::method readAgain private
  expose found trial
  trial = ""
  use strict arg d
  self~why = ""; self~file = .nil; found = .array~new
  if d~text~strip == "" then return
  signal on syntax name bad
  self~file = self~target~read(filespec("name", d~file)~makeArray(".")[1], d~text~changeStr("0d"x, "")~makeArray("0a"x))
  found = self~target~problems(self~file)
  return
bad:
  self~why = screenReason(condition("O"))
::method store private                     -- the file as source, into the document; "" or why not
  use strict arg file
  signal on syntax name bad
  text = self~target~write(file)~makeString("L", "0a"x) || "0a"x
  signal off syntax
  d = self~document
  if d == .nil then return self~plugin~nls("c.noProject")
  d~setText(text, self)
  self~readAgain(d)
  return ""
bad:
  return screenReason(condition("O"))

/* ---- the list: records and their fields ---- */
::method columns
  p = self~plugin
  return .array~of(.array~of(p~nls("c.col.name"), 48), .array~of(p~nls("c.col.kind"), 28), .array~of(p~nls("c.col.place"), 24), -
    .array~of(p~nls("c.col.cells"), 18), .array~of(p~nls("c.col.length"), 26), .array~of(p~nls("c.col.keys"), 60), .array~of(p~nls("c.col.state"), 28))
::method items                             -- .Array of .Array(record, field or .nil)
  out = .array~new
  if self~file == .nil then return out
  do r over self~file~records
    out~append(.array~of(r, .nil))
    do f over r~fields; out~append(.array~of(r, f)); end
  end
  return out
::method rows
  p = self~plugin
  out = .array~new
  do it over self~items
    r = it[1]; f = it[2]
    if f == .nil then do
      out~append(.array~of(r~name, p~nls("c.kind.record"), "", "", "", self~words(r~entries), self~state(r~name)))
      iterate
    end
    kind = p~nls("c.kind.text")
    if \f~isConstant then kind = p~nls("c.kind."f~usage~lower)
    place = ""; if f~row > 0 then place = f~row","f~column
    len = ""
    if \f~isConstant then do; len = f~digits; if f~decimals \== "" then len = len","f~decimals; len = len self~target~shiftOf(f); end
    out~append(.array~of("  "f~label, kind, place, self~target~cells(f), len, self~words(f~entries), self~state(f~label)))
  end
  return out
::method words private
  use strict arg entries
  t = ""
  do e over entries
    if e~condition~strip \== "" then t = t "["e~condition~strip"]"e~text
    else t = t e~text
  end
  return t~strip
::method state private
  expose found
  use strict arg name
  s = "ok"
  do x over found
    if x~where \== name then iterate
    if x~severity == "ERROR" then return "ERROR"
    s = "note"
  end
  return s
::method detail                            -- the record's picture and what is wrong; or the screen as it was last tried
  expose found trial
  use strict arg n
  p = self~plugin
  if self~why \== "" then return p~nls("c.unread", self~why)
  if trial \== "" then return trial
  its = self~items
  if its~items = 0 then return p~nls("c.howTo", self~target~extension)
  if n < 1 | n > its~items then n = 1
  out = self~target~picture(self~file, its[n][1])
  if found~items = 0 then out~append(p~nls("c.clean"))
  else do x over found; out~append(x~string); end
  return out~makeString("L", "0a"x)
::method doc
  use strict arg n
  return self~document(.false)

/* ---- the buttons ---- */
::method detailFixed                       -- a screen is columns: the studio gives the box a fixed font (a designer that has REQ-00016423)
  return .true
::method actions
  p = self~plugin
  return .array~of(.array~of("new", p~nls("c.act.new")), .array~of("tosource", p~nls("c.act.tosource")), .array~of("toform", p~nls("c.act.toform")), -
    .array~of("set", p~nls("c.act.set")), .array~of("check", p~nls("c.act.check")), .array~of("try", p~nls("c.act.try")))
::method inputCue
  return self~plugin~nls("c.cue")
::method act
  expose trial
  use strict arg id, n, input
  p = self~plugin
  trial = ""
  if self~context == .nil then return p~nls("c.noProject")
  if self~context~project == .nil then return p~nls("c.noProject")
  signal on syntax name failed
  select case id
    when "new" then return self~newScreen(input~strip)
    when "tosource" then return self~toSource(input~strip)
    when "toform" then return self~toForm(n)
    when "set" then return self~setField(n, input)
    when "check" then return self~wire(n)
    when "try" then return self~tryOut(n, input)
    otherwise return ""
  end
failed:
  return screenReason(condition("O"))

::method newScreen private
  use strict arg input
  p = self~plugin
  parse var input name size .
  if name == "" then return p~nls("c.needName")
  if size == "" then size = self~target~sizes~word(1)
  if self~target~sizes~wordPos(size~lower) = 0 then return p~nls("c.sizes", self~target~sizes)
  parse lower var size r "x" c
  if self~why \== "" then return p~nls("c.unread", self~why)
  if self~file \== .nil then if self~file~rows \= r | self~file~columns \= c then return p~nls("c.otherSize", self~file~rows"x"self~file~columns)
  pr = self~context~project
  d = .OodDesign~new(name)
  .ScreenForm~new(self~target)~sizeForm(d, r, c)
  d~setProp("form", "title", name)
  pr~addForm(d)
  return p~nls("c.made", name, r, c)

::method toSource private                  -- input: the form's name, else the form shown
  use strict arg input
  p = self~plugin
  if self~why \== "" then return p~nls("c.unread", self~why)
  design = self~context~design
  if input \== "" then do
    fm = self~context~project~formNamed(input)
    if fm == .nil then return p~nls("c.noForm", input)
    design = fm~design
  end
  if design == .nil then return p~nls("c.noForm", "")
  d = self~document
  work = self~workingCopy(d)
  form = .ScreenForm~new(self~target)
  r = form~toRecord(design, work)
  bad = 0; first = ""
  do x over form~report
    if x~severity == "ERROR" then do; bad += 1; if first == "" then first = x~string; end
  end
  if bad > 0 then return p~nls("c.notWritten", bad, first)
  why = self~store(work)
  if why \== "" then return why
  i = 0
  do it over self~items
    i += 1
    if it[1]~name == r~name then do; self~chosenRow = i; leave; end
  end
  left = ""
  do x over form~report; left = left x~string"."; end
  return p~nls("c.written", r~name, r~fields~items, d~file) || left
::method workingCopy private               -- read afresh, so a refusal leaves the shown file as it was
  use strict arg d
  if d~text~strip == "" then return .ScreenFile~new(filespec("name", d~file)~makeArray(".")[1])
  return self~target~read(filespec("name", d~file)~makeArray(".")[1], d~text~changeStr("0d"x, "")~makeArray("0a"x))

::method toForm private
  use strict arg n
  p = self~plugin
  its = self~items
  if self~why \== "" then return p~nls("c.unread", self~why)
  if n < 1 | n > its~items then return p~nls("c.choose")
  r = its[n][1]
  do x over self~found
    if x~severity == "ERROR" then return p~nls("c.fixFirst", x~string)
  end
  pr = self~context~project
  name = .ScreenForm~formName(r~name)
  fm = pr~formNamed(name)
  if fm == .nil then do
    d = .OodDesign~new(name)
    d~setProp("form", "title", r~name)
  end
  else d = fm~design
  form = .ScreenForm~new(self~target)
  form~toForm(self~file, r, d)
  if fm == .nil then pr~addForm(d)
  left = ""
  do x over form~report; left = left x~string"."; end
  return p~nls("c.onForm", r~name, name) || left

::method setField private
  use strict arg n, input
  p = self~plugin
  its = self~items
  if self~why \== "" then return p~nls("c.unread", self~why)
  if n < 1 | n > its~items then return p~nls("c.choose")
  if its[n][2] == .nil then return p~nls("c.chooseField")
  work = self~workingCopy(self~document)
  k = 0
  do r over work~records
    k += 1
    do f over r~fields
      k += 1
      if k = n then do
        why = self~target~setField(f, input)
        if why \== "" then return why
        why = self~store(work)
        if why \== "" then return why
        self~chosenRow = n
        return p~nls("c.set", f~label, self~target~cells(f))
      end
    end
  end
  return p~nls("c.choose")

::method tryOut private
  expose trial
  use strict arg n, input
  p = self~plugin
  its = self~items
  if self~why \== "" then return p~nls("c.unread", self~why)
  if its~items = 0 then return p~nls("c.howTo", self~target~extension)
  if n < 1 | n > its~items then n = 1
  r = p~try(self~target, self~file, its[n][1], input)
  trial = r[2]
  return r[1]

::method wire private
  use strict arg n
  p = self~plugin
  its = self~items
  if self~why \== "" then return p~nls("c.unread", self~why)
  if its~items = 0 then return p~nls("c.howTo", self~target~extension)
  if n < 1 | n > its~items then n = 1
  r = its[n][1]
  why = self~plugin~wireCheck(self~target, self~file, r)
  if why \== "" then return why
  return p~nls("c.wireOk", r~name)

/* send, read back with a decoder this plugin did not write, compare */
::routine screenWireCheck public
  use strict arg machine, target, file, shown
  record = target~expanded(file, target~resolved(shown, .directory~new))                       -- (as it is with every indicator off)
  model = machine~findClass("PresentationSpace5250")~new
  dec = machine~findClass("DataStream5250Machine")~new(model, machine~findClass("CodePage037")~new)
  s = target~stream(file, record)
  r = dec~consume(s~left(2))
  if \r~ok then return "The Terminal Machine refused CLEAR UNIT:" r~code
  r = dec~consume(s~substr(3))
  if \r~ok then return "The Terminal Machine refused the screen:" r~code r~message
  plain = .ScreenRecord~new(record~name)
  inputs = 0
  do f over record~fields
    if f~condition \== "" | f~row = 0 | target~cells(f) = 0 then iterate
    if f~isConstant then if f~text \== "" then plain~fields~append(f)
    if f~inputCapable then do
      inputs += 1
      at = (f~row - 1) * 80 + f~column
      x = model~field("F"at~right(4, "0"))
      if x == .nil then return "The 5250 has no field where" f~name "is (line" f~row "position" f~column")."
      if x~length \= target~cells(f) then return f~name "has" x~length "cells on the 5250 and" target~cells(f) "here."
      if x~nonDisplay \= f~hasWord("DSPATR", "ND") then return f~name "is shown on one and hidden on the other."
    end
  end
  if model~fieldsForDriver~items \= inputs then return "The 5250 has" model~fieldsForDriver~items "input fields; the record has" inputs"."
  want = target~picture(file, plain, .false)
  do f over record~fields                                                -- (the Terminal Machine shows a hidden input as stars)
    if f~row > 0 & f~condition == "" & f~inputCapable & f~hasWord("DSPATR", "ND") then do
      at = f~column; line = f~row
      do target~cells(f)
        if at > file~columns then do; at = 1; line += 1; end
        want[line] = want[line]~overlay("*", at); at += 1
      end
    end
  end
  do i = 1 to file~rows
    got = model~readLinearText(i, 1, file~columns)
    if got \== want[i] then return "Line" i "differs: the 5250 shows '"got~strip("T")"', the design '"want[i]~strip("T")"'."
  end
  return ""
/* The screen worked by hand on the Terminal Machine's 5250: its cursor, its
   typing, its keys.  input: NAME=text; NAME=text; KEY */
::routine screenTry public
  use strict arg plugin, machine, target, file, record, input
  files = .directory~new; files[file~name] = file
  ws = .ScreenWorkstation~new(machine, target, files)
  signal on syntax name stands
  sample = screenSample(target, file, record)
  ws~exchange(file~name, record~name, "EXFMT", sample)
stands:
  if ws~waiting == .nil then return .array~of(plugin~nls("c.tryRefused", condition("A")[1]), "")
  shown = ws~waiting
  why = ws~answer(input)
  if why \== "" then return .array~of(why, ws~screen~makeString("L", "0a"x))
  signal on syntax name failed
  if ws~waiting \== .nil & ws~waiting \== shown then if \ws~answered then return .array~of(plugin~nls("c.tried", record~name, "PAGE"), ws~screen~makeString("L", "0a"x))
  a = ws~exchange(file~name, record~name, "EXFMT", sample)
  key = a["AID"]
  if key == .nil then key = "*END"
  out = .array~new
  i = 0; do l over ws~screen; i += 1; out~append(i~right(2) l); end
  out~append("")
  out~append(plugin~nls("c.gets", record~name, key))
  ca = target~keyKind(file, shown, key) == "CA"
  do list over .array~of(file~entries, shown~entries)
    do e over list
      if key~left(1) \== "F" then iterate
      nn = key~substr(2)~right(2, "0")
      if wordpos(e~text~upper~left(4), "CA"nn "CF"nn) = 0 then iterate
      parse value e~text with "(" ind
      ind = ind~translate(" ", ")'")~word(1)
      if ind~datatype("W") then out~append("  *IN"ind "= 1")
    end
  end
  if ca then out~append(plugin~nls("c.caKey"))
  else do f over shown~fields
    if \f~inputCapable then iterate
    if f~name~pos(".") > 0 then do                                       -- a line of a list: only when it was typed in
      parse value f~name with nm "." n
      c = a["CHANGED"]; if c == .nil then iterate
      if c[n] == .nil then iterate
      if c[n][nm] \== .nil then out~append(" *" f~name~left(11) "'" || c[n][nm] || "'")
      iterate
    end
    v = a[f~name]; m = "*"; if v == .nil then do; v = ""; m = " "; end
    if f~hasWord("DSPATR", "ND") then v = copies("*", v~length)
    out~append(" "m f~name~left(11) "'" || v || "'")
  end
  return .array~of(plugin~nls("c.tried", record~name, key), out~makeString("L", "0a"x))
failed:
  return .array~of(plugin~nls("c.tryRefused", condition("O")~message), "")
/* what Try sends for a program: nothing, and for a list a page and two records more, with the list switched on */
::routine screenSample
  use strict arg target, file, record
  out = .directory~new
  sub = target~subfile(file, record)
  if sub == .nil then return out
  do e over record~entries
    if wordpos(e~text~upper~word(1), "SFLDSP SFLDSPCTL") = 0 then iterate
    do i = 1 to 3
      ind = e~condition~substr(3 * i - 1, 3, " ")
      if ind~left(1) \== "N" & ind~strip~datatype("W") then out["IN"ind~strip~right(2, "0")] = 1
    end
  end
  rows = .directory~new
  count = sub["PAGE"] + 2; if sub["SIZE"] = sub["PAGE"] then count = sub["PAGE"]
  do n = 1 to count
    d = .directory~new
    do f over sub["RECORD"]~fields
      if f~isConstant | f~inputCapable | f~name == "" then iterate
      if f~decimals == "" then d[f~name] = (f~name n)~left(f~digits)~strip("T")
      else d[f~name] = n
    end
    rows[n] = d
  end
  out["SUBFILE"] = rows
  return out
::routine screenReason public
  use strict arg c
  a = c["ADDITIONAL"]
  if a \== .nil then if a~items > 0 then if c["CODE"] = 93.900 then return a[1]
  return c["MESSAGE"] "(line" c["POSITION"]")"

::resource strings.en
c.col.name = Name
c.col.kind = Kind
c.col.place = Line, pos
c.col.cells = Cells
c.col.length = Length
c.col.keys = Keywords
c.col.state = Check
c.kind.record = record
c.kind.text = text
c.kind.o = output
c.kind.i = input
c.kind.b = both
c.kind.h = hidden
c.kind.m = message
c.kind.p = to system
c.act.new = New screen
c.act.tosource = Form to source
c.act.toform = Source to form
c.act.set = Set
c.act.check = Terminal check
c.act.try = Try
c.cue = New screen: a name, and 27x132 if wanted.  Form to source: the form's name (else the form shown).  Set: 30A, 7 2 S, USAGE B, EDTCDE(J), or -EDTCDE.  Try: NAME=Smith; LIMIT=500; F6.
c.howTo = No display file yet.  Type a name and press New screen, draw on its form, then press Form to source.  Or paste the source into the project's document (%1).
c.clean = No problems found by the rules checked here.  A real CRTDSPF has the last word.
c.unread = The source cannot be read.  %1
c.noProject = Open or save a project first.
c.noTarget = There is no terminal %1 in targets.txt.
c.noMachine = The Terminal Machine is not here (%1), so the terminal check was not made.
c.needName = Type the new screen's name.
c.sizes = The sizes are %1.
c.otherSize = The display file's screens are %1; a file has one size here.
c.made = Form %1 made: %2 lines of %3.  4 by 8 dialog units are one character.
c.noForm = There is no form %1.
c.notWritten = Not written, %1 problem(s).  %2
c.written = Record %1 written: %2 field(s) and texts, in %3.
c.choose = Choose a record or a field first.
c.chooseField = Choose a field, not the record.
c.fixFirst = Put this right first.  %1
c.onForm = Record %1 is on form %2.
c.set = %1 set; it takes %2 cells.
c.wireOk = Record %1: the Terminal Machine shows the same screen and the same input fields.
c.tryRefused = The terminal refused it: %1
c.gets = The program gets, from %1 with %2 (* typed into):
c.caKey =   no fields: a CA key sends none of what was typed.
c.tried = %1 tried, with %2.
::END
::resource strings.de
c.col.name = Name
c.col.kind = Art
c.col.place = Zeile, Pos
c.col.cells = Zellen
c.col.length = Länge
c.col.keys = Schlüsselwörter
c.col.state = Prüfung
c.kind.record = Satz
c.kind.text = Text
c.kind.o = Ausgabe
c.kind.i = Eingabe
c.kind.b = beides
c.kind.h = verborgen
c.kind.m = Nachricht
c.kind.p = ans System
c.act.new = Neuer Bildschirm
c.act.tosource = Formular zur Quelle
c.act.toform = Quelle zum Formular
c.act.set = Setzen
c.act.check = Terminalprüfung
c.act.try = Probieren
c.cue = Neuer Bildschirm: ein Name, auf Wunsch 27x132.  Formular zur Quelle: der Name des Formulars (sonst das gezeigte).  Setzen: 30A, 7 2 S, USAGE B, EDTCDE(J) oder -EDTCDE.  Probieren: NAME=Smith; LIMIT=500; F6.
c.howTo = Noch keine Bildschirmdatei.  Einen Namen eingeben, Neuer Bildschirm drücken, auf dem Formular zeichnen, dann Formular zur Quelle.  Oder DDS in das .dspf-Dokument des Projekts einfügen.
c.clean = Nach den hier geprüften Regeln keine Probleme.  Das letzte Wort hat ein echtes CRTDSPF.
c.unread = Die Quelle ist nicht lesbar.  %1
c.noProject = Zuerst ein Projekt öffnen oder speichern.
c.noTarget = In targets.txt steht kein Terminal %1.
c.noMachine = Die Terminal Machine ist nicht hier (%1), die Terminalprüfung fand nicht statt.
c.needName = Den Namen des neuen Bildschirms eingeben.
c.sizes = Die Größen sind %1.
c.otherSize = Die Bildschirme der Datei sind %1; eine Datei hat hier eine Größe.
c.made = Formular %1 angelegt: %2 Zeilen zu %3.  4 mal 8 Dialogeinheiten sind ein Zeichen.
c.noForm = Es gibt kein Formular %1.
c.notWritten = Nicht geschrieben, %1 Problem(e).  %2
c.written = Satz %1 geschrieben: %2 Felder und Texte, in %3.
c.choose = Zuerst einen Satz oder ein Feld wählen.
c.chooseField = Ein Feld wählen, nicht den Satz.
c.fixFirst = Zuerst dies berichtigen.  %1
c.onForm = Satz %1 ist auf Formular %2.
c.set = %1 gesetzt; es braucht %2 Zellen.
c.wireOk = Satz %1: die Terminal Machine zeigt denselben Bildschirm und dieselben Eingabefelder.
c.tryRefused = Das Terminal hat es abgelehnt: %1
c.gets = Das Programm bekommt, von %1 mit %2 (* beschrieben):
c.caKey =   keine Felder: eine CA-Taste sendet nichts vom Getippten.
c.tried = %1 probiert, mit %2.
::END
