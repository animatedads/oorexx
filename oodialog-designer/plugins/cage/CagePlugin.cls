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

/* CagePlugin.cls -- Steel Cage on a tab: a virtual network of emulated
   machines from a project document, to type at, break and wind back (v0.86).

   Steel Cage (oorexx_steel_cage, lane steel-cage) is used unchanged and does
   all the work: the network, the machines, the faults, the rematch, the
   judge.  This view only shows it: the machines as rows, the network on the
   chart, what a machine showed in the detail; the input line is its keyboard.

   Two states.  Without an open network the rows are the project's documents
   that end in .cage (a network) or .match (a network with a fault in it, and
   a judge).  With one, the rows are its machines.

   It runs in the studio's own process, not in the sealed room of the cage's
   cage.sh.  The machines are emulated and their disks are in a temporary
   folder; since Steel Cage v0.1-dev3 (here v0.87) an AS/400 talks only on the
   virtual switch, so nothing of a network listens at the computer's own.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).  Steel Cage and the AS/400:
   Claude (Opus 5.6); switch, router, clouds: Muse; bash: Claude (Opus 5.5);
   PowerShell, machines: Claude (Fable 5.2); 5250: ChatGPT. */
::class CagePlugin public subclass OodPlugin
::method resources
  return .resources
::method provides
  return "view"
::method init
  use strict arg id = "cage"
  self~init:super(id)
  self~language("")
::method views
  return .array~of(.array~of("cage", self~nls("g.label")))
::method openView
  use strict arg kind, context
  return .CageView~new(self, context)

::class CageView public subclass OodPluginView
::attribute plugin
::attribute cage                           -- the .SteelCage, or .nil
::attribute match                          -- the .Match, or .nil
::attribute plan                           -- a .CagePlan: the model's lines as machines
::attribute opened                         -- the document it was opened from
::attribute played                         -- .array of (name, line, shown, steps before it)
::method init
  use strict arg plugin, context = .nil
  self~init:super(context)
  self~plugin = plugin
  self~label = plugin~nls("g.label")
  self~cage = .nil; self~match = .nil; self~plan = .nil; self~opened = .nil; self~played = .array~new; self~verdict = ""
::method folder private                    -- a folder of its own under the system's temporary one: not the run folder, whose files are the person's
  return .CageClasses~temp
::method models                            -- the project's documents that are networks or matches
  out = .array~new
  if self~context == .nil then return out
  if self~context~project == .nil then return out
  do d over self~context~project~docs
    if wordPos(cageType(d~file), "CAGE MATCH") > 0 then out~append(d)
  end
  return out
::method enterAct                          -- Enter in the input line: typed at the machine
  if self~cage == .nil then return ""
  return "type"
::method columns
  p = self~plugin
  if self~cage == .nil then return .array~of(.array~of(p~nls("g.col.network"), 70), .array~of(p~nls("g.col.kind"), 60))
  return .array~of(.array~of(p~nls("g.col.machine"), 40), .array~of(p~nls("g.col.what"), 75), .array~of(p~nls("g.col.address"), 50), .array~of(p~nls("g.col.line"), 60))
::method rows
  p = self~plugin; out = .array~new
  if self~cage == .nil then do
    do d over self~models; out~append(.array~of(d~name, p~nls("g.kind."cageType(d~file)~lower))); end
    return out
  end
  do m over self~plan~machines
    out~append(.array~of(m~name, m~about, m~address, self~lineOf(m)))
  end
  return out
::method lineOf private                    -- where a machine is plugged in, and whether the line is alive
  use strict arg m
  p = self~plugin
  if self~cage~has(m~name) then if self~cage~isOff(m~name) then return p~nls("g.off")
  if m~kind == "cable" then do
    s = self~cage~cableState(m~name)
    if s == "" then return m~port
    return p~nls("g.cable."s, m~port)
  end
  if m~cloud \== "" then return p~nls("g.line.cloud", m~cloud)
  if m~port == "" then return ""
  if self~isDead(m) then return p~nls("g.line.dead", m~vlan, m~port)
  return p~nls("g.line", m~vlan, m~port)
::method isDead private                    -- no link: the cable cut or without power at an end, or the port shut
  use strict arg m
  if self~cage~has(m~name) then if self~cage~isOff(m~name) then return .true
  if self~cage~cableNames~hasItem(m~name) then if wordPos(self~cage~cableState(m~name), "cut dark") > 0 then return .true
  if m~port == "" | m~kind == "cable" then return .false
  signal on syntax name no
  t = self~cage~thing(m~name)
  if m~kind \== "cloud" then t = t~nic
  if t~hasMethod("PORT") then t = t~port
  return t~linkState~caselessEquals("notconnect")
no:
  return .false
::method detail
  use strict arg n
  p = self~plugin
  if self~cage == .nil then return self~before(n)
  out = .array~new
  if n < 1 | n > self~plan~machines~items then do
    if self~match \== .nil then do; out~append(cageWrap(self~match~call)); out~append(""); end
    out~append(p~nls("g.opened", self~opened~name, self~plan~machines~items))
    out~append(cageWrap(p~nls("g.howTo")))
    if self~verdict \== "" then do; out~append(""); out~append(self~verdict); end
    return out~makeString("L", "0a"x)
  end
  m = self~plan~machines[n]
  out~append(m~name "-" m~about || copies("," m~address, m~address \== ""))
  hint = "g.hint."m~kind
  if wordPos(m~kind, "switch router cloud as400 terminal terminal3270 linux windows mac cable") > 0 then out~append(cageWrap(p~nls(hint)))
  shown = 0
  do i = self~played~items to 1 by -1 while shown < 30     -- the last first: a long history does not hide it
    e = self~played[i]
    if e[1] \== m~name then iterate
    shown += 1
    out~append(""); out~append(m~name">" e[2])
    if e[3] \== "" then out~append(e[3])
  end
  return out~makeString("L", "0a"x)
::method before private
  use strict arg n
  p = self~plugin
  if n >= 1 & n <= self~models~items then return p~nls("g.ready", self~models[n]~name)
  return cageWrap(p~nls("g.start"))
::method doc                               -- before it is opened, the network's text is written here
  use strict arg n
  if self~cage \== .nil then return .nil
  ms = self~models
  if n < 1 | n > ms~items then return .nil
  return ms[n]
::method actions
  p = self~plugin
  if self~cage == .nil then ids = "open new"
  else ids = "type cable spoil power back rematch" copies("judge", self~match \== .nil) "close"
  out = .array~new
  do a over ids~makeArray(" "); if a \== "" then out~append(.array~of(a, p~nls("g.act."a))); end
  return out
::method inputCue
  if self~cage == .nil then return self~plugin~nls("g.cue.new")
  return self~plugin~nls("g.cue.type")
::method act
  use strict arg id, n, input
  p = self~plugin
  if self~context == .nil then return p~nls("g.noProject")
  if self~context~project == .nil then return p~nls("g.noProject")
  signal on syntax name failed
  if self~cage == .nil then do
    if id == "new" then return self~newModel(input~strip)
    if id == "open" then return self~open(n)
    return ""
  end
  select case id
    when "type" then return self~typeAt(n, input)
    when "cable", "spoil" then return self~fault(id, n, input~strip)
    when "power" then return self~power(n)
    when "back" then return self~back
    when "rematch" then return self~again
    when "judge" then return self~judge
    when "close" then do; self~shut; return p~nls("g.closed"); end
    otherwise return ""
  end
failed:
  return cageReason(condition("O"))
::method close                             -- its tab closed
  self~shut
::method shut private
  self~cage = .nil; self~match = .nil; self~plan = .nil; self~opened = .nil; self~played = .array~new; self~verdict = ""

/* ---- a new network, and a network opened ---- */
::method newModel private                  -- NAME, or NAME and one of the cage's own models
  use strict arg text
  p = self~plugin; pr = self~context~project
  parse var text name from .
  if name == "" then return p~nls("g.needName")
  if \name~translate("", "_-")~space(0)~datatype("A") then return p~nls("g.badName", name)
  if pr~docNamed(name) \== .nil then return p~nls("g.taken", name)
  if from == "" then do; pr~addDoc(name, name".cage", .resources["START.CAGE"]~makeString("L", "0a"x) || "0a"x); end
  else do
    home = self~home; f = ""
    do c over .array~of("models/"from".cage", "matches/"from".match")
      if SysIsFile(home"/"c) then do; f = home"/"c; leave; end
    end
    if f == "" | \from~translate("", "_-")~space(0)~datatype("A") then return p~nls("g.noModel", from, self~own)
    t = cageRead(f)
    if f~right(6) == ".match" then do                   -- its network too, when the project has not got it
      parse value ("0a"x || t) with ("0a"x"cage ") net ("0a"x)
      base = net~strip~substr(net~strip~lastPos("/") + 1); own = base~left(base~length - 5)
      if pr~docNamed(own) == .nil then pr~addDoc(own, base, cageRead(home"/models/"base))
      t = t~changeStr("cage "net, "cage "base)
    end
    pr~addDoc(name, name || f~substr(f~lastPos(".")), t)
  end
  self~chosenRow = self~models~items
  return p~nls("g.made", name)
::method own private                       -- the names of the cage's own models and matches
  home = self~home; out = ""
  do m over .array~of("models/*.cage", "matches/*.match")
    call SysFileTree home"/"m, "OW.", "FO"
    do i = 1 to ow.0; f = ow.i~substr(ow.i~lastPos("/") + 1); out = out f~left(f~lastPos(".") - 1); end
  end
  return out~strip
::method home private
  dir = ""
  if self~plugin~host \== .nil then dir = self~plugin~host~folder
  return .CageClasses~home(dir, self~folder)
::method engine class private              -- Steel Cage's classes, loaded once: .array(match class's package, its own machines, the machines package's)
  expose engine
  use strict arg home
  if var("engine") then return engine
  m = .context~package~loadPackage(home"/src/Match.cls")
  cage = m~findClass("SteelCage")
  own = cage~kinds~copy
  .context~package~loadPackage(home"/src/CageMachines.cls")
  engine = .array~of(m, own, cage~kinds~copy, cage)
  -- an AS/400's session asks the screen designer's screenTerminal() for the Terminal Machine, and that looks in the estate's
  -- own folders, which a page has not: it is given the cage's copy, unless somebody has found one already
  if \.local~hasIndex("OOD.SCREEN.TERMINAL") then .local["OOD.SCREEN.TERMINAL"] = .context~package~loadPackage(home"/src/DataStream5250.cls")
  return engine
::method use class                         -- the classes, with the machines that the model asks for: a kind once taken over stays so, and the next model may not say "uses"
  use strict arg home, newer
  e = self~engine(home)
  from = e[2]; if newer then from = e[3]
  do k over from~allIndexes; e[4]~kind(k, from[k]); end
  return e[1]
::method open private
  use strict arg n
  p = self~plugin; ms = self~models
  if n < 1 | n > ms~items then return p~nls("g.chooseModel")
  d = ms[n]
  base = self~folder"/steelcage"
  k = 1; do while SysIsFileDirectory(base"/"k); k += 1; end            -- each opening its own folder: an AS/400 keeps its disk there
  work = base"/"k
  call cageMakeDirs work"/net"; call cageMakeDirs work"/disks"
  self~lay(work"/net")
  f = work"/net/"d~file~substr(d~file~lastPos("/") + 1)
  newer = .false
  do x over ms
    if x == d | (cageType(d~file) == "MATCH" & d~text~pos(x~file) > 0) then if x~text~lower~space(1)~pos("uses cagemachines.cls") > 0 then newer = .true
  end
  classes = self~class~use(self~home, newer)
  call time "R"
  if cageType(d~file) == "MATCH" then do
    self~match = classes~findClass("Match")~new(f, work"/disks"); self~cage = self~match~cage
  end
  else self~cage = classes~findClass("SteelCage")~fromFile(f, work"/disks")
  self~played = .array~new
  self~plan = .CagePlan~new(self~cage)
  self~opened = d
  self~chosenRow = 0
  return p~nls("g.isOpen", d~name, self~plan~machines~items, time("E")~format(, 1))
::method lay private                       -- the project's networks, matches and AS/400 sources as the files that the cage reads
  use strict arg dir
  sources = .array~new; folders = .set~new
  do d over self~context~project~docs
    t = cageType(d~file); base = d~file~substr(d~file~lastPos("/") + 1)
    if wordPos(t, "CAGE MATCH") > 0 then do
      call cageWrite dir"/"base, d~text
      do l over d~text~makeArray("0a"x)
        l = l~space
        if l~word(1)~lower \== "as400" then iterate
        do w over l~makeArray(" ")
          if w~left(2) == "./" then if w~substr(3)~translate("", "_-")~space(0)~datatype("A") then folders~put(w~substr(3))
        end
      end
    end
    if wordPos(t, "PF LF DSPF MENU CLP CLLE RPG RPGLE MI") > 0 then sources~append(d)
  end
  do f over folders
    call cageMakeDirs dir"/"f
    if sources~items > 0 then do
      do d over sources; call cageWrite dir"/"f"/"d~file~substr(d~file~lastPos("/") + 1), d~text; end
      iterate
    end
    if f == "shop" then do                 -- a project without AS/400 sources: the cage's own shop
      call SysFileTree self~home"/models/shop/*", "SH.", "FO"
      do i = 1 to sh.0; call cageWrite dir"/"f"/"sh.i~substr(sh.i~lastPos("/") + 1), cageRead(sh.i); end
    end
  end
  return

/* ---- in an open network ---- */
::method step private                      -- one line for the cage, kept with what it showed
  use strict arg name, line, words
  before = self~cage~steps~items
  if self~match == .nil then o = self~cage~do(line); else o = self~match~do(line)
  o = o~changeStr("0d"x, "")~strip("T", "0a"x)
  self~played~append(.array~of(name, words, o, before))
  self~plan~grown(name)
  return o
::method typeAt private
  use strict arg n, input
  p = self~plugin
  if input~strip == "" then return p~nls("g.needLine")
  name = ""; line = input
  parse var input who ":" rest
  if rest \== "" & who~words = 1 then if self~plan~find(who) > 0 then do      -- NAME: line, as at the cage's console
    self~chosenRow = self~plan~find(who); name = who~strip~upper; line = rest~strip
  end
  if name == "" then do
    if n < 1 | n > self~plan~machines~items then return p~nls("g.chooseMachine")
    name = self~plan~machines[n]~name
  end
  m = self~plan~machines[self~plan~find(name)]
  if m~kind == "router" then return p~nls("g.router", name)
  if m~kind == "cable" then return p~nls("g.hint.cable")
  shown = line
  if m~kind~abbrev("terminal") then do
    parse value self~atTerminal(name, line) with line "0a"x shown
    if line == "" then return shown
  end
  o = self~step(name, name":" line, shown)
  if self~chosenRow == 0 then self~chosenRow = self~plan~find(name)
  if m~kind~abbrev("terminal") then do                     -- (a screen: its title is at the top)
    do l over o~makeArray("0a"x); if l~strip \== "" then return name":" l~space; end
  end
  return name":" cageLast(o)
::method fault private
  use strict arg id, n, words
  p = self~plugin
  if n < 1 | n > self~plan~machines~items then return p~nls("g.chooseMachine")
  m = self~plan~machines[n]
  cables = self~cage~cablesAt(m~name); cable = m~name
  if \self~cage~cableNames~hasItem(cable) then do        -- a router has one for each leg, a switch those of others: the input line says which
    cable = words~word(1)~upper
    if cables~items = 0 & m~kind \== "cable" then return p~nls("g.noCable", m~name)
    if \cables~hasItem(cable) then return p~nls("g.whichCable", m~name, cables~makeString("L", ", "))
    words = words~subword(2)
  end
  if id == "spoil" & words == "" then return p~nls("g.needFault", self~cage~class~package~findClass("NetworkConnection")~faultTypes~makeString("L", ", "))
  if id == "cable" then do                 -- one button: cut when it is well, else mended
    words = ""; id = "cut"
    if self~cage~cableState(cable) \== "" then id = "mend"
  end
  o = self~step(m~name, (id cable words)~strip, (p~nls("g.did."id) cable words)~strip)
  return cable":" cageLast(o)
::method power private                     -- off, or on again
  use strict arg n
  p = self~plugin
  if n < 1 | n > self~plan~machines~items then return p~nls("g.chooseMachine")
  m = self~plan~machines[n]
  if m~kind == "cable" then return p~nls("g.hint.cable")
  to = "off"; if self~cage~isOff(m~name) then to = "on"
  o = self~step(m~name, "power" to m~name, p~nls("g.did.power"to))
  return cageLast(o)
::method atTerminal private                -- what is typed at a 5250 or 3270, as the cage's line, a line end, and as it is shown; or "" and why not
  use strict arg name, line
  p = self~plugin; w = line~word(1)~upper; lf = "0a"x
  if wordPos(w, "CONNECT SHOW OFF") > 0 then return line || lf || line
  if self~isKey(w) & line~words > 1 then if line~word(2)~dataType("W") then return line || lf || line      -- the cage's own: KEY row column text / ...
  t = self~cage~thing(name)
  scr = t~screen
  if scr == .nil then return "" || lf || p~nls("g.notConnected", name)
  parts = line~makeArray(";"); key = "ENTER"; last = parts[parts~items]~strip~upper
  if self~isKey(last) then do; key = last; parts = parts~section(1, parts~items - 1); end
  fields = scr["FIELDS"]
  if parts~items > fields~items then return "" || lf || p~nls("g.fewFields", fields~items)
  out = ""; shown = ""
  do i = 1 to parts~items                  -- the input fields in their order; an empty part leaves its field as it is
    x = parts[i]~strip; f = fields[i]
    if x == "" then iterate
    if x~length > f["LENGTH"] then return "" || lf || p~nls("g.longField", i, f["LENGTH"])
    if x~pos(" / ") > 0 then return "" || lf || p~nls("g.slash")
    out = out copies("/ ", out \== "") || f["ROW"] f["COL"] x
    if f["HIDDEN"] then x = "*****"
    shown = shown || x"; "
  end
  return (key out)~strip || lf || shown || key
::method isKey private
  use strict arg w
  if wordPos(w, "ENTER PAGEUP PAGEDOWN HELP CLEAR PA1 PA2 PA3") > 0 then return .true
  n = w~strip("L", "P"); if n~left(1) \== "F" then return .false
  n = n~substr(2); if \n~dataType("W") then return .false
  return n >= 1 & n <= 24
::method back private                      -- the last thing done, undone (the cage builds itself again and repeats what was before)
  p = self~plugin; k = self~played~items
  if k = 0 then return p~nls("g.nothing")
  e = self~played[k]
  self~cage~rematch(self~cage~steps~items - e[4])
  self~played~delete(k)
  self~plan = .CagePlan~new(self~cage)
  return p~nls("g.undone", e[1], e[2])
::method again private
  if self~match == .nil then self~cage~rematch(self~cage~steps~items); else self~match~rematch
  self~played = .array~new
  self~plan = .CagePlan~new(self~cage)
  return self~plugin~nls("g.again")
::method judge private
  p = self~plugin
  before = self~cage~steps~items
  r = self~match~judge
  t = p~nls("g.judged", r)
  do l over self~match~lines                                      -- (not what came instead: the switch's own words there name the culprit)
    k = l~pos("; came:"); if k > 0 then l = l~left(k - 1)
    t = t || "0a"x || "  "l
  end
  self~cage~rematch(self~cage~steps~items - before)                 -- (the judge types too: that is taken back)
  self~plan = .CagePlan~new(self~cage)
  self~verdict = t
  self~chosenRow = 0
  return p~nls("g.judged", r)
::attribute verdict                        -- what the judge said last, or ""

/* ---- the network on the chart ---- */
::method graph
  use strict arg n
  if self~cage == .nil then return .nil
  g = .OodFlowGraph~new
  g~title = self~opened~name
  across = self~plan~machines~items > 7
  if across then g~direction = "LR"            -- (many side by side do not fit: under each other)
  hub = ""
  do m over self~plan~machines
    if m~kind == "cable" then iterate
    kind = "STEP"
    if m~kind == "switch" then do; kind = "SUB"; if hub == "" then hub = m~name; end
    if m~kind == "router" then kind = "DECISION"
    if m~kind == "cloud" then kind = "IO"
    if m~kind~abbrev("terminal") then kind = "START"
    dead = self~isDead(m)
    text = m~name || copies("0a"x || m~address, m~address \== "" & m~kind \== "router")
    if across then do                        -- (its VLAN in the box: between boxes side by side a label has no room)
      if dead then text = text || "0a"x || self~plugin~nls("g.dead")
      else if m~vlan \== "" & m~kind \== "router" then text = text || "0a"x || "VLAN" m~vlan
    end
    nd = g~addNode(cageId(m~name), kind, text)
    if dead then nd~state = "FAILED"
  end
  do m over self~plan~machines
    select
      when m~kind == "switch" then iterate
      when m~kind == "cable" then do       -- between two switches
        ed = g~addEdge(cageId(m~name~makeArray("-")[1]), cageId(m~name~makeArray("-")[2]), copies(self~plugin~nls("g.dead"), self~isDead(m)))
        ed~weight = 0.5
      end
      when m~kind == "router" then ed = g~addEdge(cageId(m~name), cageId(hub), copies("VLAN" m~vlan, \across))
      when m~cloud \== "" then ed = g~addEdge(cageId(m~cloud), cageId(m~name), "")
      otherwise do
        label = "VLAN" m~vlan
        if self~isDead(m) then label = self~plugin~nls("g.dead")
        if across then label = ""
        at = hub; if m~port~pos(":") > 0 then parse value m~port~upper with at ":" .
        ed = g~addEdge(cageId(at), cageId(m~name), label)
      end
    end
  end
  if n >= 1 & n <= self~plan~machines~items then do
    nd = g~node(cageId(self~plan~machines[n]~name))
    if nd~state == "" then nd~state = "CURRENT"
  end
  g~touch
  return g
::method graphEvent                        -- a click on a machine: its row
  use strict arg event, node, n
  if event \== "CLICK" | node == .nil | self~cage == .nil then return ""
  k = 0
  do i = 1 to self~plan~machines~items
    if cageId(self~plan~machines[i]~name) == node~id then k = i
  end
  if k = 0 then return ""
  self~chosenRow = k
  return self~plan~machines[k]~name":" self~plan~machines[k]~about

/* ---- where its classes are (CageEstate.cls tells it) ---- */
::class CageClasses public
::method temp class                        -- made once in a session
  expose temp
  if var("temp") then return temp
  dir = value("TMPDIR", , "ENVIRONMENT")
  if dir == "" then dir = "/tmp"
  temp = SysTempFileName(dir~strip("T", "/")"/steelcage-?????")
  call cageMakeDirs temp
  return temp
::method home class                        -- HOME, made when it has to be; refused in words when it cannot
  expose home
  use strict arg pluginsDir, workDir
  if \var("home") then home = ""
  if home \== "" then return home
  if SysIsFile(pluginsDir"/estate/steelcage/src/SteelCage.cls") then do; home = pluginsDir"/estate/steelcage"; return home; end
  e = value("ESTATE_PACKAGES", , "ENVIRONMENT")
  dst = workDir"/steelcage-classes"
  if e \== "" then if SysIsFileDirectory(e"/".CageEstate~folders[2]) then do; .CageEstate~gather(e, dst); home = dst; return home; end
  if oodOnWasm() then do; self~fetch(dst); home = dst; return home; end
  call oodRefuse oodT("view.err.noEstate", .CageEstate~folders[2])
::method fetch class private               -- on a page: beside the page (the worker that runs ooRexx asks for it)
  use strict arg dst
  if SysIsFile(dst"/src/SteelCage.cls") then return
  .context~package~loadPackage("fetch.cls")
  call cageMakeDirs dst
  address fetch "TIMEOUT 120"
  address fetch "SAVE plugins/steelcage.data" dst"/pack.data"
  if rc \= 0 then call oodRefuse oodT("plug.err.read", "plugins/steelcage.data", rc)
  .CageEstate~unpack(cageRead(dst"/pack.data"), dst)
  call SysFileDelete dst"/pack.data"
  return

/* ---- the plan: which machines there are, read from the model's own lines
   (the format is in Steel Cage's README); the cage itself says the rest ---- */
::class CagePlan public
::attribute machines get
::method init
  expose machines cage
  use strict arg cage
  machines = .array~new
  do l over cage~model
    parse var l l "#"; parse value l~space with kind name rest; kind = kind~lower; name = name~upper
    if kind == "" | wordPos(kind, "vlan uses in at pair cable") > 0 then iterate
    if self~find(name) > 0 then iterate
    m = .CageMachineRow~new(name, kind)
    select case kind
      when "switch" then m~about = "Cisco switch"
      when "router" then do
        w = rest~makeArray(" "); a = ""; v = ""
        do i = 1 to w~items
          if w[i]~lower == "vlan" & i > 1 then do; a = a w[i - 1]; if i < w~items then v = v w[i + 1]; end
        end
        m~address = a~space(1, ","); m~vlan = v~space(1, ","); m~about = "Cisco router"
      end
      otherwise do
        if kind == "cloud" then parse var rest provider rest
        m~address = rest~word(1)
        if rest~word(2)~lower == "cloud" then m~cloud = rest~word(3)~upper
        else do; parse var rest "vlan" v "port" t .; m~vlan = v~strip; m~port = t~strip; end
        if kind == "cloud" then m~about = provider~upper "cloud"; else m~about = cage~thing(name)~about
      end
    end
    machines~append(m)
  end
  do m over machines~copy; if m~kind == "cloud" then self~grown(m~name); end
  do c over cage~cableNames                -- those between two switches are nobody's own: a row each
    if cage~has(c) | c~pos("-") = 0 | c~pos(":") > 0 then iterate
    m = .CageMachineRow~new(c, "cable"); m~about = "trunk"; m~port = c~changeStr("-", " - ")
    machines~append(m)
  end
::method grown                             -- a server that was started in a cloud is a machine now
  expose machines cage
  use strict arg name
  k = self~find(name)
  if k = 0 then return
  if machines[k]~kind \== "cloud" then return
  do l over cage~thing(name)~holds~makeArray("0a"x)
    if l~word(1) \== "instance" then iterate
    i = l~word(2)~upper
    if \cage~has(i) | self~find(i) > 0 then iterate
    t = cage~thing(i); if \t~hasMethod("ABOUT") then iterate
    m = .CageMachineRow~new(i, "linux")
    if t~about~lower~pos("windows") > 0 then m~kind = "windows"
    m~about = t~about; m~cloud = name~upper
    c = cage~thing(name)~cloud~instance(l~word(2)); if c \== .nil then m~address = c["privateIp"]
    machines~append(m)
  end
::method find                              -- its row, or 0
  expose machines
  use strict arg name
  do i = 1 to machines~items; if machines[i]~name == name~strip~upper then return i; end
  return 0
::class CageMachineRow public
::attribute name
::attribute kind
::attribute about
::attribute address
::attribute vlan
::attribute port
::attribute cloud                          -- the cloud that it is in, or ""
::method init
  use strict arg name, kind
  self~name = name; self~kind = kind; self~about = kind; self~address = ""; self~vlan = ""; self~port = ""; self~cloud = ""

::routine cageType                         -- a file's type, in capitals
  use strict arg f
  if f~lastPos(".") = 0 then return ""
  return f~substr(f~lastPos(".") + 1)~upper
::routine cageId                           -- a name as a node's id
  use strict arg name
  return "M_"name~translate("__", "-.")
::routine cageLast                         -- the last line that says something, for the status line: a command's result is there
  use strict arg t
  a = t~makeArray("0a"x)
  do i = a~items to 1 by -1; l = a[i]~space; if l \== "" then return l~left(min(120, l~length)); end
  return "ok"
::routine cageWrap                         -- prose in lines of at most 62
  use strict arg t
  out = ""; l = ""
  do w over t~space~makeArray(" ")
    if l~length + w~length > 61 then do; out = out || l || "0a"x; l = ""; end
    l = (l w)~strip
  end
  return out || l
::routine cageReason                       -- why it was refused, in words
  use strict arg c
  a = c["ADDITIONAL"]
  if c["CODE"] == "93.900" then if a \== .nil then if a~items > 0 then return a[1]
  if c["MESSAGE"] \== .nil then return c["MESSAGE"]
  return c["ERRORTEXT"]

::requires "OodPluginViews.cls"
::requires "OodPlugins.cls"
::requires "OodFlowModel.cls"
::requires "CageEstate.cls"

::resource "START.CAGE"
# A small network. One line for each thing: kind, name, address, where it is plugged in.
switch   CORE
vlan     10  OFFICE
vlan     20  SERVERS
uses     CageMachines.cls
router   EDGE    10.0.10.1 vlan 10 port 23   10.0.20.1 vlan 20 port 24
linux    WEB     10.0.20.40 vlan 20 port 3   Debian 12 with bash.
linux    ADMIN   10.0.10.40 vlan 10 port 4   Debian 12 with bash.
windows  OFFICE  10.0.10.50 vlan 10 port 5
::END
::resource strings.en
g.label = Networks (Steel Cage)
g.col.network = Network
g.col.machine = Machine
g.col.kind = Kind
g.col.what = What it is
g.col.address = Address
g.col.line = Plugged in
g.kind.cage = network
g.kind.match = match: find the fault
g.line = VLAN %1, port %2
g.line.dead = VLAN %1, port %2: NO LINK
g.line.cloud = in %1
g.off = POWER OFF
g.cable.cut = %1: CUT
g.cable.dark = %1: no power at one end
g.cable.spoiled = %1: spoiled
g.dead = no link
g.start = A virtual network of emulated machines: a Cisco switch and router, Linux, Windows and macOS shells, AS/400s, clouds.  Type at any of them, cut a cable, and wind it all back.  Nothing real is behind it.  Type a name in the input line and press New.
g.ready = %1: its text is below.  Open builds the network (a few seconds).
g.opened = %1 is open, with %2 machines.
g.howTo = Choose a machine in the list or on the chart, type in the input line and press Enter.  Cut / mend is for its cable, Power for the machine.  Step back undoes the last thing; Rematch undoes everything.
g.hint.switch = The switch: show vlan brief; show mac address-table; configure terminal; interface GigabitEthernet0/3; shutdown (lines separated by ;)
g.hint.router = The router carries the traffic between the networks.  It has no console here.
g.hint.cable = A cable between two switches: Cut / mend, or Spoil with a fault.
g.hint.cloud = The cloud: show; audit; test FROM TO tcp 22; or its own commands
g.hint.as400 = AS/400 commands: DSPLIBL; RUNSQL SQL('SELECT * FROM CUSTOMER')
g.hint.terminal = connect NAME; then what goes into the fields, in their order: QSECOFR; SESAME (Enter is pressed), or a key: F3; show
g.hint.terminal3270 = connect NAME; then what goes into the fields, in their order: QSECOFR; SESAME (Enter is pressed), or a key: PF3, PA1, CLEAR; show
g.hint.linux = bash: ping -c 1 ADDRESS; ip addr; ls -l; ssh USER@ADDRESS
g.hint.windows = PowerShell: Test-NetConnection ADDRESS -Port 22; Get-NetIPAddress; Get-Service
g.hint.mac = zsh: ping -c 1 ADDRESS; ifconfig; sw_vers
g.act.open = Open
g.act.new = New
g.act.type = Type
g.act.cable = Cut / mend
g.act.spoil = Spoil
g.act.power = Power
g.act.back = Step back
g.act.rematch = Rematch
g.act.judge = Judge
g.act.close = Close
g.did.cut = cut
g.did.mend = mended
g.did.spoil = spoiled
g.did.poweroff = power off
g.did.poweron = power on
g.cue.new = New: a name; or a name and one of the cage's own: shop, hybrid, ring, pair, 3am
g.cue.type = What to type at the machine; for Spoil, a fault: loss 30, latency 5
g.noProject = There is no project open.
g.needName = Type the new network's name in the input line.
g.badName = %1: a name is letters, digits, - and _.
g.taken = The project has a document named %1 already.
g.noModel = The cage has no model named %1.  It has: %2
g.made = %1 made.  Change its text below, or press Open.
g.chooseModel = Choose a network in the list first.
g.isOpen = %1 is open: %2 machines, built in %3 s.
g.closed = The network is closed.
g.chooseMachine = Choose a machine first.
g.needLine = Type something in the input line first.
g.router = %1 has no console in Steel Cage; the switch has.
g.noCable = %1 has no cable of its own.
g.whichCable = %1 has more than one cable.  Type which in the input line: %2
g.notConnected = %1 is not connected: type connect and the name of an AS/400.
g.fewFields = The screen has only %1 input fields.
g.longField = Field %1 has only %2 places.
g.slash = A slash with a blank on each side separates fields in the cage: leave the blanks out.
g.needFault = Type the fault in the input line: %1
g.nothing = Nothing has been done yet.
g.undone = Undone: %1, %2.
g.again = Everything is as it was when it was opened.
g.judged = The judge says: %1.
::END
::resource strings.de
g.label = Netze (Steel Cage)
g.col.network = Netz
g.col.machine = Maschine
g.col.kind = Art
g.col.what = Was es ist
g.col.address = Adresse
g.col.line = Angeschlossen
g.kind.cage = Netz
g.kind.match = Aufgabe: Fehler finden
g.line = VLAN %1, Port %2
g.line.dead = VLAN %1, Port %2: KEINE VERBINDUNG
g.line.cloud = in %1
g.off = STROM AUS
g.cable.cut = %1: GETRENNT
g.cable.dark = %1: an einem Ende kein Strom
g.cable.spoiled = %1: gestört
g.dead = keine Verbindung
g.start = Ein virtuelles Netz aus emulierten Maschinen: Cisco-Switch und -Router, Linux-, Windows- und macOS-Shells, AS/400, Clouds.  Tippen Sie an jeder, trennen Sie ein Kabel, und spulen Sie alles zurück.  Dahinter ist nichts Echtes.  Namen in die Eingabezeile schreiben und Neu drücken.
g.ready = %1: der Text steht unten.  Öffnen baut das Netz auf (einige Sekunden).
g.opened = %1 ist offen, mit %2 Maschinen.
g.howTo = Eine Maschine in der Liste oder im Diagramm wählen, in die Eingabezeile tippen, Eingabetaste.  Kabel trennt und verbindet, Strom schaltet die Maschine.  Schritt zurück nimmt das Letzte zurück, Von vorn alles.
g.hint.switch = Der Switch: show vlan brief; show mac address-table; configure terminal; interface GigabitEthernet0/3; shutdown (Zeilen durch ; getrennt)
g.hint.router = Der Router leitet zwischen den Netzen.  Eine Konsole hat er hier nicht.
g.hint.cable = Ein Kabel zwischen zwei Switches: Kabel trennt und verbindet, Stören mit einem Fehler.
g.hint.cloud = Die Cloud: show; audit; test VON NACH tcp 22; oder ihre eigenen Befehle
g.hint.as400 = AS/400-Befehle: DSPLIBL; RUNSQL SQL('SELECT * FROM CUSTOMER')
g.hint.terminal = connect NAME; dann was in die Felder kommt, der Reihe nach: QSECOFR; SESAME (die Eingabetaste wird gedrückt), oder eine Taste: F3; show
g.hint.terminal3270 = connect NAME; dann was in die Felder kommt, der Reihe nach: QSECOFR; SESAME (die Eingabetaste wird gedrückt), oder eine Taste: PF3, PA1, CLEAR; show
g.hint.linux = bash: ping -c 1 ADRESSE; ip addr; ls -l; ssh BENUTZER@ADRESSE
g.hint.windows = PowerShell: Test-NetConnection ADRESSE -Port 22; Get-NetIPAddress; Get-Service
g.hint.mac = zsh: ping -c 1 ADRESSE; ifconfig; sw_vers
g.act.open = Öffnen
g.act.new = Neu
g.act.type = Tippen
g.act.cable = Kabel
g.act.spoil = Stören
g.act.power = Strom
g.act.back = Schritt zurück
g.act.rematch = Von vorn
g.act.judge = Prüfen
g.act.close = Schließen
g.did.cut = getrennt:
g.did.mend = verbunden:
g.did.spoil = gestört:
g.did.poweroff = Strom aus
g.did.poweron = Strom an
g.cue.new = Neu: ein Name; oder ein Name und ein Modell des Käfigs: shop, hybrid, ring, pair, 3am
g.cue.type = Was an der Maschine getippt wird; für Stören ein Fehler: loss 30, latency 5
g.noProject = Es ist kein Projekt offen.
g.needName = Den Namen des neuen Netzes in die Eingabezeile schreiben.
g.badName = %1: ein Name besteht aus Buchstaben, Ziffern, - und _.
g.taken = Das Projekt hat schon ein Dokument namens %1.
g.noModel = Der Käfig hat kein Modell namens %1.  Er hat: %2
g.made = %1 angelegt.  Den Text unten ändern oder Öffnen drücken.
g.chooseModel = Zuerst ein Netz in der Liste wählen.
g.isOpen = %1 ist offen: %2 Maschinen, aufgebaut in %3 s.
g.closed = Das Netz ist geschlossen.
g.chooseMachine = Zuerst eine Maschine wählen.
g.needLine = Zuerst etwas in die Eingabezeile schreiben.
g.router = %1 hat in Steel Cage keine Konsole; der Switch hat eine.
g.noCable = %1 hat kein eigenes Kabel.
g.whichCable = %1 hat mehrere Kabel.  In die Eingabezeile schreiben, welches: %2
g.notConnected = %1 ist nicht verbunden: connect und den Namen einer AS/400 tippen.
g.fewFields = Der Bildschirm hat nur %1 Eingabefelder.
g.longField = Feld %1 hat nur %2 Stellen.
g.slash = Ein Schrägstrich mit Leerzeichen trennt im Käfig die Felder: bitte ohne Leerzeichen.
g.needFault = Den Fehler in die Eingabezeile schreiben: %1
g.nothing = Es wurde noch nichts getan.
g.undone = Zurückgenommen: %1, %2.
g.again = Alles ist wie beim Öffnen.
g.judged = Das Urteil: %1.
::END
