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

/* AgentboxPlugin.cls -- an optional extra for the ooDialog Designer: the
   agent box.  The coding agent the person already uses (Claude Code, Codex,
   Gemini CLI) sits in a box in the studio and helps when asked, with the
   estate's Cornerman Code-Assist saying first what exists and what a change
   would break.  Architecture: Tom Dyer.  Design and code: Claude (Opus 5.5).
   German: Claude (Opus 5.5), for a native speaker to check.

   Its manners (AgentManners, AgentCore.cls):
   - it speaks when spoken to: nothing starts until the person asks, and one
     ask runs at a time;
   - it never changes the code: it proposes, and the person applies the
     proposal, which must compile, have no :: line, pass Boston Crab, and be
     for the code as it still is;
   - it opens no window and takes no focus: everything is said in the box,
     one line at a time, as the agent works;
   - it is bounded: read-only (the agents' own read-only modes), a time
     limit, Claude Code's budget, no session kept;
   - it is short: three lines of notes, then the code; the rest is in the
     run's log and folder;
   - it says what failed and what to do about it, once.

   The agents are in agents.txt, one adapter file each: a new agent is a new
   file and its lines there.  The box runs them as commands (ADDRESS SYSTEM),
   so it works outside a browser; in the page they say so. */

::requires "OodPlugins.cls"
::requires "AgentCore.cls"

::class AgentboxPlugin public subclass OodPlugin
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"

::attribute running get              -- the run going now, or the last one (.nil: none yet)
::attribute lang get

::method init
  expose registry order adapters running lang progressService progressTarget lastFolder
  use strict arg id
  self~init:super(id)
  registry = .nil
  order = .array~new
  adapters = .directory~new
  running = .nil
  lang = "en"
  progressService = .nil
  progressTarget = .nil
  lastFolder = ""
  self~setSetting("agent", "claude-code")
  self~setSetting("timeout", "300")
  self~setSetting("cornerman.first", "1")
  self~setSetting("keep", "0")
  self~setSetting("claude-code.budget", "0.50")

::method resources unguarded
  return .resources

::method provides unguarded
  return "assist agent"

::method language unguarded
  expose lang
  use strict arg l = ""
  if l \== "" then lang = l
  return self~language:super(l)

-- agents.txt, read once: agent id, then key = value lines, as index.txt
::method registry unguarded
  expose registry order
  if registry \== .nil then return registry
  registry = .directory~new
  text = ""
  if self~host~isA(.OodPluginHost) then text = self~host~readText("agentbox/agents.txt")
  else text = readFile(self~folder || "agents.txt")
  cur = .nil
  do l over text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
    s = l~strip
    if s == "" | s~left(2) == "--" then iterate
    if s~word(1) == "agent" then do
      cur = .directory~new
      cur["ID"] = s~word(2)
      registry[s~word(2)~upper] = cur
      order~append(s~word(2))
      iterate
    end
    if cur == .nil then iterate
    parse var s key "=" value
    cur[key~strip~upper] = value~strip
  end
  return registry

-- .true in the page (the plugins came over http): no programs to run there
::method onPage unguarded                   -- in a browser: no program can be started
  -- (v0.80) the studio page has its plugins as files, not over http; ooRexx in
  -- WebAssembly under Node has the computer's shell, in a browser it has none
  if .RexxInfo~platform~caselessPos("EMSCRIPTEN") > 0, \SysFileExists("/bin/sh") then return .true
  if \self~host~isA(.OodPluginHost) then return .false
  return self~host~base~left(4)~caselessEquals("http")

-- the folder this file is in
::method folder unguarded
  f = .context~package~name
  return f~left(max(f~lastPos("/"), f~lastPos("\")))

::method agentIds unguarded
  expose order
  self~registry
  return order~makeString("L", " ")

-- one agent's adapter, its file loaded when it is first wanted
::method adapter unguarded
  expose adapters
  use strict arg agentId
  a = adapters[agentId~upper]
  if a \== .nil then return a
  e = self~registry[agentId~upper]
  if e == .nil then raise syntax 93.900 array(self~nls("err.noAgent", agentId))
  pkg = .context~package~loadPackage(self~folder || e["FILE"])
  cls = pkg~findClass(e["CLASS"])
  if cls == .nil then raise syntax 93.900 array(self~nls("err.noAgent", agentId))
  a = cls~new(self, e)
  adapters[agentId~upper] = a
  return a

-- each agent: id TAB title TAB 1 (can run here) or 0 TAB the reason
::method agentLines unguarded
  out = .array~new
  do agentId over self~agentIds~makeArray(" ")
    a = self~adapter(agentId)
    why = a~unavailable
    out~append(agentId || "09"x || a~title || "09"x || (why == "") || "09"x || why)
  end
  return out~makeString("L", "0a"x)

::method settingLines unguarded
  out = .array~new
  out~append("agent" || "09"x || "choice:" || self~agentIds~changeStr(" ", "|") || "09"x || self~nls("set.agent"))
  out~append("timeout" || "09"x || "text" || "09"x || self~nls("set.timeout"))
  out~append("cornerman.first" || "09"x || "choice:1|0" || "09"x || self~nls("set.cornermanFirst"))
  out~append("keep" || "09"x || "choice:0|1" || "09"x || self~nls("set.keep"))
  do agentId over self~agentIds~makeArray(" ")
    do l over self~adapter(agentId)~settingLines~makeArray("0a"x)
      if l \== "" then out~append(l)
    end
  end
  return out~makeString("L", "0a"x)

-- the run's progress log: the estate's logging framework, one LogService
-- with a memory target the box reads (a Queue Fabric target can be added
-- beside it by whoever hosts the box)
::method progress unguarded
  expose progressService progressTarget
  if progressService \== .nil then return progressService
  progressService = .LogService~new("oodialog-designer.agentbox")
  progressTarget = .LogMemoryTarget~new("agentbox", .Log~INTERNAL)
  progressService~addTarget(progressTarget)
  rule = .LogRule~new("agentbox-progress", "agentbox", "AgentRun", "RUN", .Log~INTERNAL, .Log~INTERNAL, .Log~INFO, .LogConditionAlways~new, .array~of("agentbox"), .array~of(.Log~BODY))
  progressService~addRule(rule)
  return progressService

::method progressTarget unguarded
  expose progressTarget
  self~progress
  return progressTarget

-- one run's lines, as the box shows them
::method progressLines unguarded
  use strict arg runId
  out = .array~new
  do e over self~progressTarget~events
    p = e~payload
    if \p~isA(.Array) then iterate
    if p[1] == runId then out~append(p[2])
  end
  return out

-- a new folder for a run; the one before removed unless keep is 1
::method scratchFolder unguarded
  expose lastFolder
  if lastFolder \== "", self~setting("keep", "0") \== "1" then call removeTree lastFolder
  tmp = value("TMPDIR", , "ENVIRONMENT")
  if tmp == "" then tmp = value("TEMP", , "ENVIRONMENT")
  if tmp == "" then tmp = "/tmp"
  lastFolder = SysTempFileName(tmp || "/oodagent-?????")
  call SysMkDir lastFolder
  return lastFolder

-- the agents an ask runs: Cornerman first when it can say something here
-- and the setting asks for it, then the chosen agent
::method agentsFor unguarded
  use strict arg job, agentId
  chosen = self~adapter(agentId)
  out = .array~new
  if chosen~proposes, self~setting("cornerman.first", "1") == "1", \job~isPage then do   -- (Cornerman reads code, not pages)
    if self~registry~hasIndex("CORNERMAN") then do
      cm = self~adapter("cornerman")
      if cm~unavailable == "", cm~canSay(job) then out~append(cm)
    end
  end
  out~append(chosen)
  return out

-- a job for an ask, from what a host has: the task, the code, the context,
-- the kind (BODY, DOC, ASK); Boston Crab's findings for the code added
::method newJob unguarded
  use strict arg task, code, context = "", kind = "BODY", member = "", program = "", programName = "program.rex"
  job = .AgentJob~new(task, code, context, kind)
  job~member = member
  job~program = program
  job~programName = programName
  out = .array~new
  if \job~isPage then do f over .RexxPitfallChecker~new~check(code~changeStr("0d0a"x, "0a"x)~makeArray("0a"x))
    out~append(f~rule "line" f~line)
  end
  job~findings = out~makeString("L", "0a"x)
  return job

-- an ask, from the box: refused (93.900, with the reason) by the manners,
-- else started; answers the run
::method ask unguarded
  expose running
  use strict arg job, agentId = "", listener = .nil
  if agentId == "" then agentId = self~setting("agent", "claude-code")
  job~language = self~lang
  chosen = self~adapter(agentId)
  why = .AgentManners~mayStart(running, job, chosen)
  if why == "man.unavailable" then raise syntax 93.900 array(chosen~unavailable)
  if why \== "" then raise syntax 93.900 array(self~nls(why))
  self~progressTarget~clear
  running = .AgentRun~new(self, job, self~agentsFor(job, agentId), listener)
  running~launch
  return running

::method stop unguarded
  expose running
  if running == .nil then return .false
  return running~stop

-- told by a run as it ends
::method runEnded unguarded
  use strict arg run
  return

-- the lines of notes a host shows (AgentManners)
::method noteLines unguarded
  return .AgentManners~noteLines

-- "" when the person may apply the last run's proposal to codeNow, else why
::method mayApply unguarded
  expose running
  use strict arg codeNow
  why = .AgentManners~mayApply(running, codeNow)
  if why == "" then return ""
  return self~nls(why)

-- the host's assist (OodPluginHost~assist): one ask, waited for.  Answers a
-- directory as AssistPlugin's propose does
::method propose unguarded
  use strict arg task, code, context, kind = "BODY"
  job = .AgentJob~new(task, code, context, kind)
  r = .directory~new
  r["STATUS"] = "failed"; r["CODE"] = ""; r["NOTES"] = .array~new; r["MODEL"] = ""; r["COST"] = ""
  signal on syntax name refused
  run = self~ask(job)
  signal off syntax
  run~waitEnd(self~setting("timeout", 300) + 30)
  res = run~outcome
  if res == .nil then return r
  do i over .array~of("STATUS", "CODE", "MODEL", "COST")
    if res~hasIndex(i) then r[i] = res[i]
  end
  if res~hasIndex("SAID") then do n over res["SAID"]
    r["NOTES"]~append(n)
  end
  do n over res["NOTES"]
    r["NOTES"]~append(n)
  end
  if r["STATUS"] == "answer" then r["STATUS"] = "refused"     -- an answer has no code to apply
  return r
refused:
  r["NOTES"]~append(condition("O")["ADDITIONAL"][1])
  return r


::routine readFile
  use strict arg path
  s = .stream~new(path)
  if s~query("exists") == "" then return ""
  s~open("read")
  t = s~charIn(1, s~chars)
  s~close
  return t

-- a scratch folder and what is in it (only ever one of ours: oodagent-)
::routine removeTree
  use strict arg dir
  if dir~pos("oodagent-") = 0 then return
  if \SysIsFileDirectory(dir) then return
  call SysFileTree dir || "/*", "f.", "FSO"
  do i = 1 to f.0
    call SysFileDelete f.i
  end
  call SysFileTree dir || "/*", "d.", "DSO"
  do i = d.0 to 1 by -1
    call SysRmDir d.i
  end
  call SysRmDir dir
  return

::resource strings.en
set.agent = The agent the box asks
set.timeout = Seconds an ask may take (0: no limit)
set.cornermanFirst = Ask Cornerman Code-Assist first (1) or not (0)
set.keep = Keep each run's folder (1) or only the last (0)
set.program = The %1 program (empty: found on PATH)
set.model = The %1 model (empty: its own default)
set.budget = Most dollars one Claude Code ask may spend
set.cornermanHome = Cornerman Code-Assist's folder (oorexx_cornerman_code_assist)
err.noAgent = No such agent: %1.
err.notFound = %1 was not found: install it, or give its path in the settings (%2).
err.signIn = %1 is not signed in: run %2 once in a terminal and sign in, then ask again.
err.exit = %1 stopped (code %2): %3
err.noAnswer = The agent gave no answer.
err.broken = The run failed inside the designer: %1 %2
err.budget = %1 stopped at its budget ($%2): raise it in the settings, or ask for less.
err.failed = %1 failed: %2
err.noHome = Give Cornerman Code-Assist's folder in the settings (cornerman.home).
err.page = The agent box runs agents as programs on this computer: it works in the native designer, not in a browser.
log.start = Asking %1.
log.answered = Answered (%1) in %2 s.
log.stopped = Stopped after %1 s.
log.timeout = Stopped at the time limit, after %1 s.
log.model = %1, model %2.
log.reads = Reads %1
log.runs = Runs %1
log.uses = Uses %1
log.thinks = %1
log.writes = Wants to change files; it is read-only here: refused.
log.cost = Cost %1.
log.scan = Cornerman: indexing the program.
log.lookup = Cornerman: where %1 is defined.
log.impact = Cornerman: what uses %1.
cm.defined = Cornerman: %1 is defined in %2, lines %3-%4.
cm.notDefined = Cornerman: no definition of %1 in the program (Code-Assist indexes ooRexx only).
cm.callers = Cornerman: %1 place(s) use %2 (%3 proven, %4 unresolved): %5.
cm.noCallers = Cornerman: nothing in the program uses %1, as far as the index shows (dynamic dispatch is not covered).
cm.review = Cornerman: not proven safe to change; review those before applying.
cm.caller = %1 line %2
man.busy = The box is answering already: Stop it first, or wait.
man.noTask = Say what you want.
man.kind = The box asks for code, a comment, a documentation page, or an answer.
man.nothing = There is no proposal.
man.notDone = The ask has not finished.
man.refused = This proposal did not pass the checks: it can be read, not applied.
man.stale = The code changed since you asked: ask again.
chk.noBlock = There is no ```rexx block in the answer: nothing to apply.
chk.directive = A line starts with :: (a directive): a method body has none.
chk.compile = It does not compile: %1
chk.pitfall = Boston Crab: %1 on line %2.
chk.doc.empty = The answer is empty: no comment.
chk.doc.notDoc = It is not an ooRexxDoc comment: one /** ... */ block, or lines that all start with ---.
chk.doc.dashes = A line does not start with ---: a --- comment has every line so.
chk.doc.one = It is more than one comment: a */ before the end.
prompt.files = The folder you are in holds this task as TASK.md, the code as code.rexx and the whole program the design writes as program.rex: read program.rex only when the task needs more than the code.  Change no file.
prompt.body = You are a coding agent in a box inside the ooDialog Designer, helping with ooRexx 5 code: the body of one method of an ooDialog program.\nYou propose; the person decides.  You cannot change files here, and must not try.\nAnswer with at most three short lines saying what you changed and why, then the complete new method body in one ```rexx block, and nothing after it.\nWrite no :: directives.  Use only the names in the context; a control is self~name.\nJoin a string and a value with ||: never put a string right before ( or before x or b.\nNever use a loop variable with the name of a "use arg" argument.  Names differing only in case are one name.\nexpose, when used, is the first instruction and lists every variable the method assigns.  & does not short-circuit: nest the IFs.\nKeep the existing lines unless the task says otherwise.\nIf what Cornerman found says something else uses this code, keep what they rely on, or say in your notes what they need.\nIf the task is unclear, or needs what the context does not have, answer with the code as it is and a -- comment saying what is missing.
prompt.doc = You are a coding agent in a box inside the ooDialog Designer, writing ooRexxDoc comments for ooRexx 5 code.\nYou cannot change files here, and must not try.\nAnswer with one ooRexxDoc comment only, in one ```rexx block: a /** ... */ block, its lines after the first starting with " * ".\nThe first sentence is a summary of what the member does, ending with a full stop; a blank comment line, then any detail.\nThen one @param name  text line for each "use arg" argument, in order, and an @return text line when it answers a value.\nSay only what the code shows; do not invent behaviour.  Keep what the comment now says when it is still right.
prompt.ask = You are a coding agent in a box inside the ooDialog Designer, answering a question about ooRexx 5 code: one method of an ooDialog program.\nYou cannot change files here, and must not try.\nAnswer in at most eight short lines of plain text.  Give code only if the question asks for it.\nSay only what the code, the program and the evidence show; say when you are not sure.
prompt.page = You are a writing assistant in a box inside the ooDialog Designer, writing the documentation page of an ooDialog form for the people who will use it and keep it.\nYou propose; the person decides.  You cannot change files here, and must not try.\nAnswer with at most three short lines saying what you wrote or changed, then the complete page in Markdown in one block opened by a line ````markdown and closed by a line ```` (four back quotes, so the page's own ``` examples stay inside it), and nothing after it.\nSay only what the form, its program and the page show: what the form is for, what each control does, what its events do, what it reads and writes and where that data goes.  Do not invent behaviour; where the program does not show something, say that it does not.\nKeep what the page now says when it is still right, and its headings.  Plain words, short sentences.
prompt.pageask = You are a writing assistant in a box inside the ooDialog Designer, answering a question about a documentation page of an ooDialog form, and the form it documents.\nYou cannot change files here, and must not try.\nAnswer in at most eight short lines of plain text.\nSay only what the page, the form and its program show; say when you are not sure.
prompt.pageNoTask = Write the page from the form and its program: what the form is for, its controls and what they do, its events, and the data it reads and writes.  Keep what the page now says that is still right.
prompt.filesPage = The folder you are in holds this task as TASK.md, the page as page.md and the whole program of the form as program.rex: read program.rex for what the form does.  Change no file.
chk.noPage = There is no ````markdown block in the answer: nothing to apply.
chk.page.empty = The page is empty.
prompt.german = The person writes in German: write your notes in German; comments in code may be German.
::END

::resource strings.de
-- Deutsch: übersetzt von Claude (Opus 5.5); bitte von einem Muttersprachler prüfen
set.agent = Der Agent, den der Kasten fragt
set.timeout = Sekunden, die eine Frage dauern darf (0: ohne Grenze)
set.cornermanFirst = Zuerst Cornerman Code-Assist fragen (1) oder nicht (0)
set.keep = Den Ordner jedes Laufs behalten (1) oder nur den letzten (0)
set.program = Das Programm %1 (leer: auf dem PATH gesucht)
set.model = Das Modell von %1 (leer: seine Voreinstellung)
set.budget = Höchstens so viele Dollar für eine Frage an Claude Code
set.cornermanHome = Der Ordner von Cornerman Code-Assist (oorexx_cornerman_code_assist)
err.noAgent = Kein solcher Agent: %1.
err.notFound = %1 wurde nicht gefunden: installieren oder den Pfad in den Einstellungen angeben (%2).
err.signIn = %1 ist nicht angemeldet: %2 einmal in einem Terminal starten und anmelden, dann erneut fragen.
err.exit = %1 hat aufgehört (Code %2): %3
err.noAnswer = Der Agent hat nicht geantwortet.
err.broken = Der Lauf ist im Designer gescheitert: %1 %2
err.budget = %1 hat an seinem Budget aufgehört ($%2): es in den Einstellungen erhöhen oder weniger fragen.
err.failed = %1 ist gescheitert: %2
err.noHome = Den Ordner von Cornerman Code-Assist in den Einstellungen angeben (cornerman.home).
err.page = Der Agentenkasten startet Agenten als Programme auf diesem Rechner: er arbeitet im nativen Designer, nicht im Browser.
log.start = Frage an %1.
log.answered = Beantwortet (%1) in %2 s.
log.stopped = Nach %1 s angehalten.
log.timeout = An der Zeitgrenze angehalten, nach %1 s.
log.model = %1, Modell %2.
log.reads = Liest %1
log.runs = Führt aus: %1
log.uses = Benutzt %1
log.thinks = %1
log.writes = Will Dateien ändern; hier nur lesend: abgelehnt.
log.cost = Kosten %1.
log.scan = Cornerman: das Programm wird indiziert.
log.lookup = Cornerman: wo %1 definiert ist.
log.impact = Cornerman: was %1 benutzt.
cm.defined = Cornerman: %1 ist in %2 definiert, Zeilen %3-%4.
cm.notDefined = Cornerman: keine Definition von %1 im Programm (Code-Assist indiziert nur ooRexx).
cm.callers = Cornerman: %1 Stelle(n) benutzen %2 (%3 bewiesen, %4 ungeklärt): %5.
cm.noCallers = Cornerman: nichts im Programm benutzt %1, soweit der Index zeigt (dynamischer Aufruf ist nicht erfasst).
cm.review = Cornerman: nicht als sicher zu ändern bewiesen; diese Stellen vor dem Übernehmen prüfen.
cm.caller = %1 Zeile %2
man.busy = Der Kasten antwortet schon: erst anhalten oder warten.
man.noTask = Sagen, was gewünscht ist.
man.kind = Der Kasten fragt nach Code, einem Kommentar, einer Dokumentationsseite oder einer Antwort.
man.nothing = Es gibt keinen Vorschlag.
man.notDone = Die Frage ist noch nicht fertig.
man.refused = Dieser Vorschlag hat die Prüfungen nicht bestanden: er kann gelesen, nicht übernommen werden.
man.stale = Der Code hat sich seit der Frage geändert: erneut fragen.
chk.noBlock = Die Antwort hat keinen ```rexx-Block: nichts zu übernehmen.
chk.directive = Eine Zeile beginnt mit :: (eine Direktive): ein Methodenrumpf hat keine.
chk.compile = Es lässt sich nicht übersetzen: %1
chk.pitfall = Boston Crab: %1 in Zeile %2.
chk.doc.empty = Die Antwort ist leer: kein Kommentar.
chk.doc.notDoc = Es ist kein ooRexxDoc-Kommentar: ein Block /** ... */ oder Zeilen, die alle mit --- beginnen.
chk.doc.dashes = Eine Zeile beginnt nicht mit ---: in einem ---Kommentar beginnt jede Zeile so.
chk.doc.one = Es ist mehr als ein Kommentar: ein */ vor dem Ende.
prompt.files = The folder you are in holds this task as TASK.md, the code as code.rexx and the whole program the design writes as program.rex: read program.rex only when the task needs more than the code.  Change no file.
prompt.body = You are a coding agent in a box inside the ooDialog Designer, helping with ooRexx 5 code: the body of one method of an ooDialog program.\nYou propose; the person decides.  You cannot change files here, and must not try.\nAnswer with at most three short lines saying what you changed and why, then the complete new method body in one ```rexx block, and nothing after it.\nWrite no :: directives.  Use only the names in the context; a control is self~name.\nJoin a string and a value with ||: never put a string right before ( or before x or b.\nNever use a loop variable with the name of a "use arg" argument.  Names differing only in case are one name.\nexpose, when used, is the first instruction and lists every variable the method assigns.  & does not short-circuit: nest the IFs.\nKeep the existing lines unless the task says otherwise.\nIf what Cornerman found says something else uses this code, keep what they rely on, or say in your notes what they need.\nIf the task is unclear, or needs what the context does not have, answer with the code as it is and a -- comment saying what is missing.
prompt.doc = You are a coding agent in a box inside the ooDialog Designer, writing ooRexxDoc comments for ooRexx 5 code.\nYou cannot change files here, and must not try.\nAnswer with one ooRexxDoc comment only, in one ```rexx block: a /** ... */ block, its lines after the first starting with " * ".\nThe first sentence is a summary of what the member does, ending with a full stop; a blank comment line, then any detail.\nThen one @param name  text line for each "use arg" argument, in order, and an @return text line when it answers a value.\nSay only what the code shows; do not invent behaviour.  Keep what the comment now says when it is still right.
prompt.ask = You are a coding agent in a box inside the ooDialog Designer, answering a question about ooRexx 5 code: one method of an ooDialog program.\nYou cannot change files here, and must not try.\nAnswer in at most eight short lines of plain text.  Give code only if the question asks for it.\nSay only what the code, the program and the evidence show; say when you are not sure.
prompt.page = You are a writing assistant in a box inside the ooDialog Designer, writing the documentation page of an ooDialog form for the people who will use it and keep it.\nYou propose; the person decides.  You cannot change files here, and must not try.\nAnswer with at most three short lines saying what you wrote or changed, then the complete page in Markdown in one block opened by a line ````markdown and closed by a line ```` (four back quotes, so the page's own ``` examples stay inside it), and nothing after it.\nSay only what the form, its program and the page show: what the form is for, what each control does, what its events do, what it reads and writes and where that data goes.  Do not invent behaviour; where the program does not show something, say that it does not.\nKeep what the page now says when it is still right, and its headings.  Plain words, short sentences.
prompt.pageask = You are a writing assistant in a box inside the ooDialog Designer, answering a question about a documentation page of an ooDialog form, and the form it documents.\nYou cannot change files here, and must not try.\nAnswer in at most eight short lines of plain text.\nSay only what the page, the form and its program show; say when you are not sure.
prompt.pageNoTask = Write the page from the form and its program: what the form is for, its controls and what they do, its events, and the data it reads and writes.  Keep what the page now says that is still right.
prompt.filesPage = The folder you are in holds this task as TASK.md, the page as page.md and the whole program of the form as program.rex: read program.rex for what the form does.  Change no file.
chk.noPage = Die Antwort hat keinen ````markdown-Block: nichts zu übernehmen.
chk.page.empty = Die Seite ist leer.
prompt.german = The person writes in German: write your notes in German; comments in code may be German.
::END
