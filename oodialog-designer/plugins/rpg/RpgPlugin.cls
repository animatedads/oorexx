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

/* RpgPlugin.cls -- RPG III, RPG IV, CL and COBOL in the designer: a view plugin.
     New    a member: NAME rpg | rpgle | clp | cbl (COBOL/400) | cob (ANS COBOL, MVS) | pf
     Line   a line by its fields: 12 shows it, 12 OP=ADD LEN=7 changes it,
            +12 C OP=MULT puts a new one behind it, -12 takes it away
     Check  is it right?  the engine says, and the place is shown
     Run    run it: what it prints, and where it stopped
     Step   through the last run by statements: +1, -1, 25 (the line), start
     Send   when the program waits at a screen: NAME=Jones; QTY=5; F6
     Test   the project's tests; keep NAME makes one of the last run
     Punch  the program and what it calls as a deck: JCL for AlchemyOS3xx, a job stream for AlchemyOS4
   The members are documents of the project; the engines are in engines.txt.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */

::requires "OodPlugins.cls"
::requires "OodPluginViews.cls"
::requires "OodProject.cls"
::requires "OodLanguages.cls"
::requires "RpgColumns.cls"
::requires "RpgLanguage.cls"
::requires "RpgEngine.cls"
::requires "RpgTests.cls"
::requires "CobolLanguage.cls"
::requires "PliLanguage.cls"
::requires "Decks.cls"
::requires "KicksRun.cls"

::class RpgPlugin public subclass OodPlugin
::attribute columns get
::attribute folder get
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
  expose columns folder kits
  use strict arg id = "rpg"
  self~init:super(id)
  self~language("")
  folder = filespec("location", .context~package~name)~strip("T", .File~separator)
  columns = .RpgColumns~new(folder)
  kits = .directory~new
  .OodLanguages~register("rpg", folder"/RpgLanguage.cls", "oodUseRpg", "rpg rpg36 sqlrpg")
  .OodLanguages~register("rpgle", folder"/RpgLanguage.cls", "oodUseRpgle", "rpgle sqlrpgle")
  .OodLanguages~register("clp", folder"/RpgLanguage.cls", "oodUseClp", "clp cl clle")
  .OodLanguages~register("cbl", folder"/CobolLanguage.cls", "oodUseCbl", "cbl cblle")
  .OodLanguages~register("cob", folder"/CobolLanguage.cls", "oodUseCob", "cob cobol")
  .OodLanguages~register("pli", folder"/PliLanguage.cls", "oodUsePli", "pli pl1")
::method kit
  expose columns kits
  use strict arg dialect
  if kits[dialect] == .nil then do
    if wordpos(dialect, "cbl cob") > 0 then kits[dialect] = .CobolKit~new(columns, dialect)
    else if dialect == "pli" then kits[dialect] = .PliKit~new(columns, dialect)
    else kits[dialect] = .RpgKit~new(columns, dialect)
  end
  return kits[dialect]
::method workstation                       -- the screens of the project at work, or in words why there are none
  expose screens folder
  use strict arg docs, draws = .false      -- docs: .Array of .Array(name, text) of display files; draws: a program calls GDDM
  if docs~items = 0 & \draws then return .nil
  signal on syntax name none
  if \var("SCREENS") then screens = .context~package~loadPackage(folder"/../screens/ScreenWorkstation.cls")
  target = .context~package~loadPackage(folder"/../screens/Dspf5250Target.cls")~findClass("Dspf5250Target")~new
  dir = ""; if self~host \== .nil then dir = self~host~folder
  t = screens~findPublicRoutine("SCREENTERMINAL")~call(dir)
  if t~isA(.String) then return self~nls("g.noTerminal", t)
  files = .directory~new
  do d over docs; files[d[1]] = target~read(d[1], d[2]~changeStr("0d"x, "")~makeArray("0a"x)); end
  return screens~findClass("ScreenWorkstation")~new(t, target, files)
none:
  c = condition("O")
  if c~code = 93.900 then return self~nls("g.noScreens", c~additional[1])
  return self~nls("g.noScreens", c~message)
::method engines
  expose engines folder
  if \var("ENGINES") then do
    dir = ""; if self~host \== .nil then dir = self~host~folder
    engines = .RpgEngines~load(folder, dir)
    do e over engines; e~owner = self; end
  end
  return engines
::method rest                              -- no view any more: a machine that waits at a screen may go
  expose engines
  if var("ENGINES") then do e over engines; if e~hasMethod("CLOSE") then e~close; end
::method settingLines                      -- which engine
  ids = ""
  do e over self~engines; ids = ids || "|" || e~id; end
  t = "09"x; out = "engine" || t || "choice:" || ids~substr(2) || t || self~nls("g.engine")
  do n over .array~of("home", "volumes", "work", "kicks"); out = out || "0a"x || "os3."n || t || "text" || t || self~nls("g.os3."n); end
  return out || "0a"x || "os4.library" || t || "text" || t || self~nls("g.os4.library")
::method engine                            -- for a language: the one that is set, if it takes it; else the first that does
  use strict arg dialect = "rpgle"
  want = self~setting("engine")
  do e over self~engines; if e~id == want & e~takes(dialect) then return e; end
  do e over self~engines; if e~takes(dialect) then return e; end
  return self~engines[1]
::method views
  return .array~of(.array~of("rpg", self~nls("g.label")))
::method openView
  use strict arg kind, context
  return .RpgView~new(self, context)

::class RpgView public subclass OodPluginView
::attribute plugin
::attribute lastRun get                    -- the last RpgResult
::method init
  expose results prompt lastRun tests testsWhy watched
  use strict arg plugin, context
  self~init:super(context)
  self~plugin = plugin; self~label = plugin~nls("g.label")
  results = .directory~new                  -- member -> .Array(text it was for, RpgResult)
  prompt = ""; lastRun = .nil; tests = .array~new; testsWhy = ""; watched = .identityTable~new
  self~readTests
::method members                           -- .Array of .Array(name, dialect, document)
  expose watched
  out = .array~new
  if self~context == .nil then return out
  pr = self~context~project
  if pr == .nil then return out
  do d over pr~docs
    k = rpgDialectOf(d~file)
    if k == "" then iterate
    if \rpgIsData(k) then if d~kit == .nil then d~kit = self~plugin~kit(k)
    if watched[d] == .nil then do; watched[d] = 1; d~addView(self); end
    out~append(.array~of(filespec("name", d~file)~makeArray(".")[1]~upper, k, d))
  end
  return out
::method close
  expose watched
  do d over watched~allIndexes; d~removeView(self); end
  self~plugin~rest
::method docChanged
  use strict arg d, by = .nil
  if d~file~lower~right(8) == ".rpgtest" then self~readTests
  self~changed
::method refresh
  self~readTests
::method testDoc
  expose watched
  use strict arg make = .false
  if self~context == .nil then return .nil
  pr = self~context~project
  if pr == .nil then return .nil
  t = .nil
  do d over pr~docs; if d~file~lower~right(8) == ".rpgtest" then do; t = d; leave; end; end
  if t == .nil & make then do
    n = "Tests"; i = 1
    do while pr~docNamed(n) \== .nil; i += 1; n = "Tests"i; end
    t = pr~addDoc(n, n".rpgtest", "")
  end
  if t \== .nil then if watched[t] == .nil then do; watched[t] = 1; t~addView(self); end
  return t
::method readTests private
  expose tests testsWhy
  old = .directory~new
  do t over tests; old[t~name] = t~said; end
  tests = .array~new; testsWhy = ""
  d = self~testDoc
  if d == .nil then return
  signal on syntax name bad
  tests = .RpgTests~read(d~text)
  do t over tests; if old[t~name] \== .nil then t~said = old[t~name]; end
  return
bad:
  testsWhy = condition("A")[1]

::method columns
  p = self~plugin
  return .array~of(.array~of(p~nls("g.col.member"), 48), .array~of(p~nls("g.col.kind"), 28), .array~of(p~nls("g.col.lines"), 18), .array~of(p~nls("g.col.slips"), 20), -
    .array~of(p~nls("g.col.check"), 60), .array~of(p~nls("g.col.tests"), 24))
::method rows
  expose results tests
  out = .array~new
  do m over self~members
    text = m[3]~text
    said = ""; slips = ""
    if \rpgIsData(m[2]) then do
      slips = self~plugin~kit(m[2])~slips(text)~items
      r = results[m[1]]
      if r \== .nil then do
        said = r[2]~status
        if said == "REFUSED" then said = r[2]~code "line" r[2]~line
        if r[1] \== text then said = said self~plugin~nls("g.changed")
      end
    end
    n = 0; ok = 0
    do t over tests; if t~program == m[1] then do; n += 1; if t~said == "PASS" then ok += 1; end; end
    tt = ""; if n > 0 then tt = ok"/"n
    out~append(.array~of(m[1], self~plugin~nls("g.kind."m[2]), text~makeArray("0a"x)~items, slips, said, tt))
  end
  return out
::method detail
  expose prompt testsWhy
  use strict arg n
  p = self~plugin
  ms = self~members
  if ms~items = 0 then return p~nls("g.howTo")
  out = ""
  if testsWhy \== "" then out = p~nls("g.badTests", testsWhy) || "0a"x
  if prompt \== "" then return out || prompt
  if n < 1 | n > ms~items then return out || p~nls("g.engineIs", self~plugin~engine~title)
  if rpgIsData(ms[n][2]) then return out || p~nls("g.engineIs", self~plugin~engine~title)
  k = 0
  do s over p~kit(ms[n][2])~slips(ms[n][3]~text)
    k += 1; if k > 12 then do; out = out || "..." || "0a"x; leave; end
    out = out || p~nls("g.slip", s[5], s[4]) || "0a"x
  end
  if k = 0 then out = out || p~nls("g.noSlips") || "0a"x
  return out || p~nls("g.engineIs", p~engine(ms[n][2])~title)
::method doc
  use strict arg n
  ms = self~members
  if n < 1 | n > ms~items then return .nil
  return ms[n][3]
::method detailFixed                       -- a screen is columns: the studio gives the box a fixed font (a designer that has REQ-00016423)
  return .true
::method actions
  p = self~plugin
  return .array~of(.array~of("new", p~nls("g.act.new")), .array~of("line", p~nls("g.act.line")), .array~of("check", p~nls("g.act.check")), -
    .array~of("run", p~nls("g.act.run")), .array~of("step", p~nls("g.act.step")), .array~of("send", p~nls("g.act.send")), .array~of("test", p~nls("g.act.test")), .array~of("punch", p~nls("g.act.punch")))
::method inputCue
  return self~plugin~nls("g.cue")
::method act
  expose prompt
  use strict arg id, n, input
  p = self~plugin
  if self~context == .nil then return p~nls("g.noProject")
  if self~context~project == .nil then return p~nls("g.noProject")
  input = input~strip
  signal on syntax name failed
  if id == "new" then return self~newMember(input)
  if id == "test" then return self~test(n, input)
  if id == "step" then return self~step(input)
  if id == "send" then return self~send(input)
  ms = self~members
  if n < 1 | n > ms~items then return p~nls("g.choose")
  m = ms[n]
  if rpgIsData(m[2]) then return p~nls("g.isFile", m[1])
  select case id
    when "line" then return self~line(m, input)
    when "check" then return self~check(m)
    when "run" then return self~run(m, input)
    when "punch" then return self~punch(m)
    otherwise return ""
  end
failed:
  c = condition("O")
  if c~code = 93.900 then return c~additional[1]
  return c~message "("c~program "line" c~position")"

::method newMember private
  use strict arg input
  p = self~plugin
  parse var input name kind .
  kind = kind~lower; if kind == "" then kind = "rpgle"
  if name == "" then return p~nls("g.needName")
  if wordpos(kind, "rpg rpgle clp cbl cob pli pf") = 0 then return p~nls("g.kinds")
  if name~length > 10 | name~upper~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_#@$") > 0 | name~left(1)~datatype("W") then return p~nls("g.badName", name)
  pr = self~context~project
  if pr~docNamed(name) \== .nil then return p~nls("g.taken", name)
  c = p~columns
  select case kind
    when "rpg" then t = .array~of("      *" name, c~put("rpg", c~put("rpg", c~blank("rpg", "C"), "OP", "SETON"), "EQ", "LR"))
    when "rpgle" then t = .array~of("      *" name, c~put("rpgle", c~put("rpgle", c~blank("rpgle", "C"), "OP", "SETON"), "EQ", "LR"))
    when "clp" then t = .array~of("PGM", "ENDPGM")
    when "cbl", "cob" then t = .array~of("IDENTIFICATION DIVISION.", "PROGRAM-ID." name~upper"." , "ENVIRONMENT DIVISION.", "DATA DIVISION.", "WORKING-STORAGE SECTION.", -
      "PROCEDURE DIVISION.", "BEGIN.", "    STOP RUN.")
    when "pli" then t = .array~of(" " name~upper": PROCEDURE OPTIONS(MAIN);", "   PUT SKIP LIST('" || name~upper || " RAN');", " END" name~upper";")
    otherwise t = .array~of("     A          R" name~upper"R")
  end
  if wordpos(kind, "cbl cob") > 0 then do i = 1 to t~items; t[i] = "       "t[i]; end
  d = pr~addDoc(name~upper, name~upper"."kind, t~makeString("L", "0a"x) || "0a"x)
  i = 0
  do m over self~members; i += 1; if m[3] == d then self~chosenRow = i; end
  return p~nls("g.made", name~upper, d~file)

::method lineState private                 -- the dialect a line is written in there, "" when it is on no sheet
  use strict arg kit, lines, n
  state = ""
  do i = 1 to n - 1; state = kit~language~stateFor(lines[i], state)[1]; end
  return kit~language~stateFor(lines[n], state)
::method line private
  expose prompt
  use strict arg m, input
  p = self~plugin; c = p~columns
  kit = p~kit(m[2])
  lines = m[3]~text~makeArray("0a"x)
  parse var input at rest
  mode = ""; if at~left(1) == "+" | at~left(1) == "-" then do; mode = at~left(1); at = at~substr(2); end
  if \at~datatype("W") then return p~nls("g.needLine")
  if at < 0 | at > lines~items | (at = 0 & mode \== "+") then return p~nls("g.noLine", at, lines~items)
  at = at + 0
  if mode == "-" then do
    lines~delete(at)
    self~store(m, lines)
    self~showLine(m, lines, max(1, min(at, lines~items)))
    prompt = ""
    return p~nls("g.lineGone", at)
  end
  if mode == "+" then do
    parse var rest kind rest
    if kind == "" then return p~nls("g.needKind")
    d = m[2]; if at > 0 then d = self~lineState(kit, lines, at)[3]
    if wordpos(d, "rpg rpgle") = 0 then return p~nls("g.noSheets", d)
    l = c~blank(d, kind)
    st = .array~of(d, "SHEET", d)
    at += 1
  end
  else do
    l = lines[at]; st = self~lineState(kit, lines, at)
    if st[2] \== "SHEET" then do
      prompt = right(at, 5) l
      if rest \== "" then return p~nls("g.notByFields", at)
      return p~nls("g.shown", at)
    end
  end
  if rest \== "" | mode == "+" then do
    ps = .RpgColumns~pairs(rest)
    do x over ps; if x[1] == "OP" then l = c~put(st[3], l, "OP", x[2]); end         -- (the operation says which sheet)
    do x over ps; if x[1] \== "OP" then l = c~put(st[3], l, x[1], x[2]); end
    if mode == "+" then lines~insert(l, at - 1)
    else lines[at] = l
    self~store(m, lines)
    prompt = rpgPrompt(c, st[3], l, at)
    self~showLine(m, lines, at)
    return p~nls("g.lineSet", at)
  end
  prompt = rpgPrompt(c, st[3], l, at)
  self~showLine(m, lines, at)
  return p~nls("g.shown", at)
::method store private
  use strict arg m, lines
  m[3]~setText(lines~makeString("L", "0a"x) || "0a"x, self)
/* the line chosen in the source the view itself shows ("HERE", designer v0.85): the person stays where Check, Step and Send are */
::method showLine private
  use strict arg m, lines, at
  if at < 1 | at > lines~items then return
  s = 1; do i = 1 to at - 1; s += lines[i]~length + 1; end
  self~showDoc = .array~of(m[3], s, lines[at]~length, "HERE")
::method unitOf private
  use strict arg m
  others = .array~new
  do o over self~members; if o[3] \== m[3] then others~append(.array~of(o[1], o[2], o[3]~text)); end
  u = .RpgUnit~new(m[1], m[2], m[3]~text, others)
  if m[2] == "cob" then do d over self~context~project~docs                                  -- what a transaction needs beside its program
    f = d~file; e = f~lower~substr(f~lastPos(".") + 1); if wordPos(e, "bms kicks jcl cob cobol") > 0 then u~beside~append(.array~of(filespec("name", f), d~text))
  end
  return u
::method check private
  expose results prompt lastRun
  use strict arg m
  p = self~plugin
  e = p~engine(m[2])
  r = e~check(self~unitOf(m))
  results[m[1]] = .array~of(m[3]~text, r)
  prompt = ""
  if r~status == "OK" then do; prompt = r~hint; return p~nls("g.right", m[1], e~title); end
  return self~sayRefusal(r, e)
::method sayRefusal private
  expose prompt
  use strict arg r, e
  p = self~plugin
  if r~status == "UNAVAILABLE" then return p~nls("g.noEngine", e~title, r~message)
  prompt = r~code || "0a"x || p~nls("g.at", r~member, r~line) || "0a"x || r~message || "0a"x || r~hint
  if r~line > 0 then do
    i = 0
    do o over self~members
      i += 1
      if o[1] \== r~member then iterate
      ls = o[3]~text~makeArray("0a"x)
      if r~line <= ls~items then do
        prompt = prompt || "0a0a"x || rpgPrompt(p~columns, self~lineState(p~kit(o[2]), ls, r~line)[3], ls[r~line], r~line)
        self~chosenRow = i; self~showLine(o, ls, r~line)
      end
    end
  end
  return p~nls("g.refused", r~member, r~line, r~message)
::method workstation private               -- for one run: the project's display files, on a new terminal
  docs = .array~new; draws = .false
  do m over self~members
    if m[2] == "dspf" then docs~append(.array~of(m[1], m[3]~text))
    else if m[3]~text~caselessPos("'GDDM'") > 0 | m[3]~text~caselessPos("PGM(GDDM)") > 0 | m[3]~text~caselessPos("CALL GDDM") > 0 then draws = .true
  end
  return self~plugin~workstation(docs, draws)
::method run private
  expose runLimit
  use strict arg m, input
  p = self~plugin
  runLimit = 400000; if input~datatype("W") then if input > 0 then runLimit = input + 0
  ws = self~workstation
  if ws~isA(.String) then return ws
  self~ranMember = m[1]
  self~ranText = m[3]~text; self~ranEngine = p~engine(m[2])
  u = self~unitOf(m); if input \== "" & \input~datatype("W") then u~transaction = input~word(1)~upper
  return self~cameTo(self~ranEngine~run(u, runLimit, ws))
::method send private                      -- what is typed at the screen the program waits at
  expose lastRun runLimit
  use strict arg input
  p = self~plugin
  if lastRun == .nil then return p~nls("g.runFirst")
  if lastRun~status \== "WAITING" then return p~nls("g.notWaiting")
  if lastRun~session \== .nil then if \lastRun~session~atEnd then return p~nls("g.forwardFirst")
  if input~upper == "*PICTURE" then return self~keepPicture
  why = lastRun~workstation~answer(input)
  if why \== "" then return why
  return self~cameTo(self~ranEngine~resume(lastRun, runLimit))
::method punch private                     -- the deck, as a document of the project
  expose prompt
  use strict arg m
  p = self~plugin; pr = self~context~project
  if m[2] == "pli" then return p~nls("g.noPliDeck")
  if m[2] == "cob" then do; cards = os3Deck(self~unitOf(m)); file = m[1]".jcl"; host = "AlchemyOS3xx"; end
  else do; cards = os4Deck(self~unitOf(m), .true, p~setting("os4.library")); file = m[1]".jobs"; host = "AlchemyOS4"; end
  text = cards~makeString("L", "0a"x) || "0a"x
  d = .nil; do x over pr~docs; if x~file~caselessEquals(file) then d = x; end
  if d == .nil then do
    n = m[1]"-DECK"; i = 1
    do while pr~docNamed(n) \== .nil; i += 1; n = m[1]"-DECK"i; end
    d = pr~addDoc(n, file, text)
  end
  else d~setText(text, self)
  prompt = text
  return p~nls("g.punched", cards~items, file, host)
::method keepPicture private               -- the picture that stands there, as a document of the project
  expose lastRun
  p = self~plugin; ws = lastRun~workstation
  if \ws~inPicture then return p~nls("g.noPicture")
  pr = self~context~project; i = 1
  do while pr~docNamed(self~ranMember"PIC"i) \== .nil; i += 1; end
  d = pr~addDoc(self~ranMember"PIC"i, self~ranMember"PIC"i".svg", ws~graphics~svg)
  return p~nls("g.pictureKept", d~file)
::method cameTo private                    -- a run or its next part has stopped: shown and said
  expose results prompt lastRun runLimit
  use strict arg r
  p = self~plugin
  lastRun = r
  results[self~ranMember] = .array~of(self~ranText, r)
  if r~status == "UNAVAILABLE" then return p~nls("g.noEngine", self~ranEngine~title, r~message)
  out = r~output~makeString("L", "0a"x)
  ws = r~workstation
  if r~status == "WAITING" then do
    prompt = ""
    do l over ws~screen; prompt = prompt || l~strip("T") || "0a"x; end
    if ws~inPicture then do
      prompt = prompt || p~nls("g.picture") || "0a"x || p~nls("g.drawnTexts") || "0a"x
      do w over ws~graphics~words; prompt = prompt || "  " || w || "0a"x; end
    end
    else prompt = prompt || p~nls("g.fields") || self~fieldText(ws) || "0a"x
    if out \== "" then prompt = prompt || "0a"x || p~nls("g.printed") || "0a"x || out
    if r~line = 0 then return p~nls("g.waitsHost", r~message)
    prompt = prompt || "0a"x || r~member r~line":" self~showWhere(r~member, r~line)~strip || "0a"x
    if ws~inPicture then return p~nls("g.waitsPicture", r~member, r~line)
    return p~nls("g.waits", r~member, r~line, r~message)
  end
  if out == "" then out = p~nls("g.printedNone")
  last = ""
  if ws \== .nil then if ws~screen~items > 0 then do
    last = p~nls("g.lastScreen") || "0a"x
    do l over ws~screen; if l~strip \== "" then last = last || l~strip("T") || "0a"x; end
    last = last || "0a"x
  end
  if r~status == "REFUSED" then do
    said = self~sayRefusal(r, self~ranEngine)
    prompt = last || p~nls("g.printed") || "0a"x || out || "0a0a"x || prompt
    return said
  end
  prompt = last || p~nls("g.printed") || "0a"x || out || "0a0a"x || self~valueText(r~session)
  if r~status == "LIMIT" then return p~nls("g.limit", runLimit, r~member, r~line)
  if r~session == .nil & ws~isA(.KicksTerminal) then return p~nls("g.ranHost", r~message)~strip
  if r~session == .nil then do; prompt = prompt || r~hint; return p~nls("g.ranHost", self~ranMember, r~message)~strip; end
  said = "g.ran"; if self~ranEngine~languages == "pli" then said = "g.ranStatements"
  return p~nls(said, self~ranMember, r~steps)
::method fieldText private
  use strict arg ws
  t = ""
  do f over ws~waiting~fields; if f~inputCapable & f~row > 0 then t = t f~name; end
  return t
::method showWhere private                 -- the member chosen in the list; the line's text
  use strict arg member, line
  i = 0
  do o over self~members
    i += 1
    if o[1] \== member then iterate
    ls = o[3]~text~makeArray("0a"x)
    if line < 1 | line > ls~items then iterate
    self~chosenRow = i
    self~showLine(o, ls, line)
    return ls[line]
  end
  return ""
::attribute ranText
::attribute ranEngine
::attribute ranMember
::method valueText private
  use strict arg s
  if s == .nil then return ""
  t = ""
  do v over s~values; t = t || v[1]~left(max(14, v[1]~length + 1)) || v[2]~left(12) || v[3] || "0a"x; end
  return t
::method step private
  expose prompt lastRun
  use strict arg input
  p = self~plugin
  if lastRun == .nil then return p~nls("g.runFirst")
  s = lastRun~session
  if s == .nil then return p~nls("g.cannotStep")
  moved = .true
  select
    when input == "start" then ok = s~start
    when input == "" | input == "+" then moved = s~forward
    when input == "-" then moved = s~back
    when input~left(1) == "+" & input~substr(2)~datatype("W") then do input~substr(2) + 0; moved = s~forward; if \moved then leave; end
    when input~left(1) == "-" & input~substr(2)~datatype("W") then do input~substr(2) + 0; moved = s~back; if \moved then leave; end
    when input~datatype("W") then do                                     -- forward until that line of the program that was run
      moved = .false
      do 100000
        if \s~forward then leave
        w = s~statement
        if w[2] = input & w[1] == self~ranMember then do; moved = .true; leave; end
        if s~ended then leave
      end
      if \moved then return p~nls("g.notReached", input)
    end
    otherwise return p~nls("g.steps")
  end
  w = s~statement
  text = self~showWhere(w[1], w[2])
  prompt = p~nls("g.standsAt", w[1], w[2]) || "0a"x || text || "0a0a"x || self~valueText(s) || "0a"x || p~nls("g.printed") || "0a"x || s~output~makeString("L", "0a"x)
  if s~ended then return p~nls("g.ended")
  if \moved then return p~nls("g.noFurther")
  return p~nls("g.standsAt", w[1], w[2])

::method test private
  expose tests testsWhy prompt lastRun
  use strict arg n, input
  p = self~plugin
  parse var input verb name
  if verb == "keep" then do
    if lastRun == .nil then return p~nls("g.runFirst")
    if lastRun~status \== "RAN" & lastRun~status \== "REFUSED" then return p~nls("g.runFirst")
    name = name~strip; if name == "" then return p~nls("g.needTestName")
    do t over tests; if t~name == name then return p~nls("g.testTaken", name); end
    d = self~testDoc(.true)
    text = d~text; if text \== "" then text = text || "0a"x
    d~setText(text || .RpgTests~keep(name, self~ranMember, lastRun), self)
    self~readTests
    return p~nls("g.kept", name)
  end
  self~readTests
  if testsWhy \== "" then return p~nls("g.badTests", testsWhy)
  if tests~items = 0 then return p~nls("g.noTests")
  ok = 0; prompt = ""; ran = 0; used = .array~new
  ms = self~members
  do t over tests
    if input \== "" then if t~name~caselessPos(input) = 0 then iterate
    ran += 1
    m = .nil; do x over ms; if x[1] == t~program & \rpgIsData(x[2]) then m = x; end
    if m == .nil then t~said = "FAIL: there is no program" t~program
    else do
      ws = self~workstation
      if ws~isA(.String) then t~said = "NOT RUN:" ws
      else do; e = p~engine(m[2]); if \used~hasItem(e) then used~append(e); t~play(e, self~unitOf(m), ws); end
    end
    if t~said == "PASS" then ok += 1
    prompt = prompt || t~said~word(1)~strip("T", ":")~left(5) t~name "("t~program"," t~from")" || "0a"x
    if t~said \== "PASS" then prompt = prompt || "      "t~said || "0a"x
  end
  kept = 0; do t over tests; if t~from == "kept" then kept += 1; end
  real = used~items > 0; with = ""; do e over used; if \e~real then real = .false; with = with", "e~title; end
  if kept > 0 & \real then prompt = prompt || "0a"x || p~nls("g.keptMeans", kept)
  return p~nls("g.tested", ok, ran, with~substr(3))

/* a line by its fields: what stands where */
::routine rpgPrompt public
  use strict arg c, dialect, l, n
  out = right(n, 5) l || "0a"x
  sh = c~sheetOf(dialect, l)
  if sh == .nil then return out
  have = .directory~new
  do v over c~values(dialect, l); have[v[1][1]] = v[2]; end
  out = out || sh~title || "0a"x
  do f over sh~fields
    v = have[f[1]]; if v == .nil then v = "."
    out = out || " " f[1]~left(9) (f[2]"-"f[3])~left(6) v~left(max(16, v~length)) f[5] || "0a"x
  end
  return out
::routine rpgIsData public                 -- a file's DDS: nothing to run
  use strict arg dialect
  return dialect == "dds" | dialect == "dspf"
::routine rpgDialectOf public              -- by the file's type; "" none of ours
  use strict arg file
  t = file~lower; t = t~substr(t~lastPos(".") + 1)
  select
    when wordpos(t, "rpg rpg36 sqlrpg") > 0 then return "rpg"
    when wordpos(t, "rpgle sqlrpgle") > 0 then return "rpgle"
    when wordpos(t, "clp cl clle") > 0 then return "clp"
    when wordpos(t, "cbl cblle") > 0 then return "cbl"
    when wordpos(t, "cob cobol") > 0 then return "cob"
    when wordpos(t, "pli pl1") > 0 then return "pli"
    when t == "pf" then return "dds"
    when t == "dspf" then return "dspf"
    otherwise return ""
  end

::resource strings.en
g.label = Programs (RPG, COBOL, CL, PL/I)
g.engine = What checks and runs programs
g.col.member = Member
g.col.kind = Language
g.col.lines = Lines
g.col.slips = Columns
g.col.check = Last check or run
g.col.tests = Tests
g.kind.rpg = RPG III
g.kind.rpgle = RPG IV
g.kind.clp = CL
g.kind.cbl = COBOL/400
g.kind.cob = ANS COBOL (MVS)
g.kind.pli = PL/I
g.kind.dds = file (DDS)
g.kind.dspf = screens (DDS)
g.changed = (changed since)
g.act.new = New
g.act.line = Line
g.act.check = Check
g.act.run = Run
g.act.step = Step
g.act.send = Send
g.act.test = Test
g.act.punch = Punch
g.os3.home = AlchemyOS3xx: its folder alchemyos3xx
g.os3.volumes = AlchemyOS3xx: the disks of TK5
g.os3.work = AlchemyOS3xx: its work folder
g.os3.kicks = AlchemyOS3xx: its work folder with KICKS, if that is another one
g.waitsHost = The transaction %1 is at the terminal.  Type NAME=text; NAME=text; KEY and press Send.
g.os4.library = AlchemyOS4: the library for punched jobs (CURLIB)
g.punched = %1 cards punched for %3: %2 of the project.
g.ranHost = %1 ran to its end. %2
g.cue = New: NAME rpg, rpgle, clp, cbl, cob, pli or pf.  Line: 12, or 12 OP=ADD LEN=7, or +12 C OP=MULT, or -12.  Step: +1, -1, 25, start.  Send: NAME=Jones; F6.  Test: keep NAME.
g.howTo = No programs yet.  Type a name and a language (PAY rpgle) and press New, or add a .rpg, .rpgle, .clp, .cbl, .cob or .pli document to the project.
g.badTests = The tests cannot be read.  %1
g.engineIs = Check and Run use: %1.
g.slip = Line %1: %2
g.noSlips = Nothing stands outside its columns.
g.noProject = Open or save a project first.
g.choose = Choose a member first.
g.isFile = %1 describes a file; the programs that use it take it along.
g.needName = Type the member's name, and rpg, rpgle, clp, cbl, cob, pli or pf.
g.kinds = The languages are rpg, rpgle, clp, cbl (COBOL/400), cob (ANS COBOL for MVS), pli (PL/I) and pf.
g.badName = %1 is no name: 10 letters or digits at most, a letter first.
g.taken = There is a document %1 already.
g.made = %1 made, in %2.
g.needLine = Type a line's number: 12, 12 OP=ADD, +12 C OP=ADD, or -12.
g.noLine = There is no line %1; the member has %2.
g.lineGone = Line %1 taken away.
g.needKind = Say which specification: +12 C OP=ADD.
g.noSheets = %1 does not go by columns: type into the source.
g.notByFields = Line %1 has no fields: type into the source.
g.shown = Line %1.
g.lineSet = Line %1 written.
g.right = %1 is right, says the %2.
g.at = %1, line %2
g.refused = %1 line %2: %3
g.noEngine = The %1 cannot be used here: %2
g.printed = It printed:
g.printedNone = (nothing)
g.limit = Stopped after %1 instructions, in %2 line %3.  An endless loop?
g.ran = %1 ran to its end in %2 instructions.
g.ranStatements = %1 ran to its end in %2 statements.
g.noPliDeck = A PL/I member cannot be punched yet.  Check, Run and Step it here.
g.runFirst = Run a program first.
g.cannotStep = This engine cannot step.
g.steps = Step takes +1, -1, a line's number, or start.
g.notReached = Line %1 was not reached.
g.standsAt = Before %1 line %2.
g.ended = The program has ended.
g.noFurther = It goes no further that way.
g.needTestName = Type keep and the test's name.
g.testTaken = There is a test %1 already.
g.kept = Test %1 kept from the last run.  Read what it expects before you trust it.
g.noTests = No tests yet.  Run a program, then type keep NAME and press Test.
g.tested = %1 of %2 tests pass on the %3.
g.keptMeans = %1 test(s) were kept from a run here: they show that nothing changed, not that it is what IBM's system does.
g.waits = %1 line %2 waits at the screen %3.  Type NAME=text; NAME=text; KEY and press Send.
g.fields = Fields:
g.waitsPicture = %1 line %2 waits at a picture (GDDM, ASREAD).  Type a key such as F3 and press Send.
g.picture = This is the picture in quarters of characters.  Send *PICTURE keeps it as it is, as an SVG document of the project.
g.drawnTexts = The texts drawn in it:
g.pictureKept = The picture is the document %1 of the project.
g.noPicture = The program does not wait at a picture.
g.lastScreen = The screen at the end:
g.notWaiting = No program is waiting at a screen.
g.forwardFirst = You have stepped back.  Step forward to the screen, or run it again.
g.noTerminal = The Terminal Machine is not here (%1), so no screen can be shown.
g.noScreens = The project's screens cannot be used: %1
::END
::resource strings.de
g.label = Programme (RPG, COBOL, CL, PL/I)
g.engine = Was Programme prüft und ausführt
g.col.member = Teildatei
g.col.kind = Sprache
g.col.lines = Zeilen
g.col.slips = Spalten
g.col.check = Letzte Prüfung
g.col.tests = Tests
g.kind.rpg = RPG III
g.kind.rpgle = RPG IV
g.kind.clp = CL
g.kind.cbl = COBOL/400
g.kind.cob = ANS COBOL (MVS)
g.kind.pli = PL/I
g.kind.dds = Datei (DDS)
g.kind.dspf = Bildschirme (DDS)
g.changed = (seither geändert)
g.act.new = Neu
g.act.line = Zeile
g.act.check = Prüfen
g.act.run = Ausführen
g.act.step = Schritt
g.act.send = Senden
g.act.test = Testen
g.act.punch = Stanzen
g.os3.home = AlchemyOS3xx: sein Ordner alchemyos3xx
g.os3.volumes = AlchemyOS3xx: die Platten von TK5
g.os3.work = AlchemyOS3xx: sein Arbeitsordner
g.os3.kicks = AlchemyOS3xx: sein Arbeitsordner mit KICKS, falls das ein anderer ist
g.waitsHost = Die Transaktion %1 steht am Bildschirm.  NAME=Text; NAME=Text; TASTE eingeben und Senden drücken.
g.os4.library = AlchemyOS4: die Bibliothek für gestanzte Jobs (CURLIB)
g.punched = %1 Karten gestanzt für %3: %2 im Projekt.
g.ranHost = %1 lief bis zum Ende. %2
g.cue = Neu: NAME rpg, rpgle, clp, cbl, cob, pli oder pf.  Zeile: 12, 12 OP=ADD LEN=7, +12 C OP=MULT oder -12.  Schritt: +1, -1, 25, start.  Senden: NAME=Jones; F6.  Testen: keep NAME.
g.howTo = Noch keine Programme.  Einen Namen und eine Sprache eingeben (PAY rpgle) und Neu drücken, oder dem Projekt ein Dokument .rpg, .rpgle, .clp, .cbl, .cob oder .pli hinzufügen.
g.badTests = Die Tests sind nicht lesbar.  %1
g.engineIs = Prüfen und Ausführen mit: %1.
g.slip = Zeile %1: %2
g.noSlips = Nichts steht außerhalb seiner Spalten.
g.noProject = Zuerst ein Projekt öffnen oder speichern.
g.choose = Zuerst eine Teildatei wählen.
g.isFile = %1 beschreibt eine Datei; die Programme, die sie verwenden, nehmen sie mit.
g.needName = Den Namen eingeben, und rpg, rpgle, clp, cbl, cob, pli oder pf.
g.kinds = Die Sprachen sind rpg, rpgle, clp, cbl (COBOL/400), cob (ANS COBOL für MVS), pli (PL/I) und pf.
g.badName = %1 ist kein Name: höchstens 10 Buchstaben oder Ziffern, zuerst ein Buchstabe.
g.taken = Es gibt schon ein Dokument %1.
g.made = %1 angelegt, in %2.
g.needLine = Die Nummer einer Zeile eingeben: 12, 12 OP=ADD, +12 C OP=ADD oder -12.
g.noLine = Es gibt keine Zeile %1; die Teildatei hat %2.
g.lineGone = Zeile %1 entfernt.
g.needKind = Die Bestimmung angeben: +12 C OP=ADD.
g.noSheets = %1 geht nicht nach Spalten: in die Quelle schreiben.
g.notByFields = Zeile %1 hat keine Felder: in die Quelle schreiben.
g.shown = Zeile %1.
g.lineSet = Zeile %1 geschrieben.
g.right = %1 ist richtig, sagt: %2.
g.at = %1, Zeile %2
g.refused = %1 Zeile %2: %3
g.noEngine = %1 ist hier nicht verwendbar: %2
g.printed = Es druckte:
g.printedNone = (nichts)
g.limit = Nach %1 Befehlen angehalten, in %2 Zeile %3.  Eine Endlosschleife?
g.ran = %1 lief in %2 Befehlen bis zum Ende.
g.ranStatements = %1 lief in %2 Anweisungen bis zum Ende.
g.noPliDeck = Ein PL/I-Member kann noch nicht gestanzt werden.  Hier prüfen, ausführen und schrittweise ablaufen lassen.
g.runFirst = Zuerst ein Programm ausführen.
g.cannotStep = Dieses Prüfwerk geht nicht schrittweise.
g.steps = Schritt nimmt +1, -1, die Nummer einer Zeile oder start.
g.notReached = Zeile %1 wurde nicht erreicht.
g.standsAt = Vor %1 Zeile %2.
g.ended = Das Programm ist zu Ende.
g.noFurther = Weiter geht es in dieser Richtung nicht.
g.needTestName = keep und den Namen des Tests eingeben.
g.testTaken = Es gibt schon einen Test %1.
g.kept = Test %1 aus dem letzten Lauf behalten.  Vor dem Vertrauen lesen, was er erwartet.
g.noTests = Noch keine Tests.  Ein Programm ausführen, dann keep NAME eingeben und Testen drücken.
g.tested = %1 von %2 Tests bestanden: %3.
g.keptMeans = %1 Test(s) stammen aus einem Lauf hier: sie zeigen, dass sich nichts änderte, nicht dass IBMs System es so macht.
g.waits = %1 Zeile %2 wartet am Bildschirm %3.  NAME=Text; NAME=Text; TASTE eingeben und Senden drücken.
g.fields = Felder:
g.waitsPicture = %1 Zeile %2 wartet an einem Bild (GDDM, ASREAD).  Eine Taste wie F3 eingeben und Senden drücken.
g.picture = Das ist das Bild in Viertelzeichen.  Senden mit *PICTURE behält es, wie es ist, als SVG-Dokument des Projekts.
g.drawnTexts = Die gezeichneten Texte:
g.pictureKept = Das Bild ist das Dokument %1 des Projekts.
g.noPicture = Das Programm wartet an keinem Bild.
g.lastScreen = Der Bildschirm am Ende:
g.notWaiting = Kein Programm wartet an einem Bildschirm.
g.forwardFirst = Sie sind zurückgegangen.  Vorwärts bis zum Bildschirm gehen oder neu ausführen.
g.noTerminal = Die Terminal Machine ist nicht hier (%1), kein Bildschirm kann gezeigt werden.
g.noScreens = Die Bildschirme des Projekts sind nicht verwendbar: %1
::END
