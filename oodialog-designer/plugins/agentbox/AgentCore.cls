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

/* AgentCore.cls -- the agent box's parts with no dialog: what is asked of a
   coding agent (AgentJob), one coding agent's command line (AgentAdapter,
   subclassed once per agent in a file of its own), one ask running on a
   thread of its own (AgentRun), and the rules that keep the box from being
   a nuisance (AgentManners).
   Architecture: Tom Dyer.  Design and code: Claude (Opus 5.5).

   An agent is a program the person already has and is signed in to (Claude
   Code, Codex, Gemini CLI), or the estate's own Cornerman Code-Assist.  The
   box runs it as a command, outside a browser (ADDRESS SYSTEM), in a scratch
   folder that holds only what the job says: the task, the code, the program
   and the findings.  The agent's own events (stream JSON) are read line by
   line as they come, and each becomes one line of the run's progress log,
   kept by the estate's logging framework (oorexx_logging: a LogService with
   a memory target the box reads).  The agent is started read-only (Claude
   Code: plan mode with Read, Grep and Glob; Codex: the read-only sandbox;
   Gemini: plan mode), with no session kept.

   What it answers is a proposal.  The person applies it, or not; it is
   applied only when it compiles as a method body, has no :: line, passes
   Boston Crab, and the code is still what it was when the person asked. */

::requires "OodPlugins.cls"
::requires "PitfallChecker.cls"
::requires "LoggingCore.cls"

/* What is asked: never more than this goes to an agent. */
::class AgentJob public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::attribute task                    -- what the person asked, in their words
::attribute code                    -- the method body (or comment) now: the base a proposal replaces
::attribute context                 -- the design and the method, as text
::attribute kind                    -- BODY (new code), DOC (an ooRexxDoc comment), ASK (an answer only); PAGE (a documentation page, Markdown), PAGEASK (an answer about one), v0.60
::attribute member                  -- Class.method of the open code, for Cornerman ("" none)
::attribute program                 -- the whole program the design writes ("" none)
::attribute programName             -- its file name
::attribute findings                -- Boston Crab's findings for the code, as text ("" none)
::attribute evidence                -- what Cornerman found, added before the agent runs
::attribute language                -- the designer's language: en, de
::method isPage                     -- about a documentation page, not code (v0.60)
  expose kind
  return kind == "PAGE" | kind == "PAGEASK"
::method init
  expose task code context kind member program programName findings evidence language
  use strict arg task, code = "", context = "", kind = "BODY"
  kind = kind~upper
  member = ""
  program = ""
  programName = "program.rex"
  findings = ""
  evidence = ""
  language = "en"


/* One step of a run: a program and its arguments, the lines it reads, the
   folder it runs in. */
::class AgentCommand public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::attribute words                   -- the program, then each argument: an array
::attribute input                   -- the lines it reads on standard input: an array (empty: none)
::attribute dir                     -- the folder it runs in
::attribute label                   -- what the log says it is doing
::attribute environment             -- name=value pairs it gets besides ours: an array
::method init
  expose words input dir label environment
  use strict arg words, dir, label = ""
  input = .array~new
  environment = .array~new

-- the command line for ADDRESS SYSTEM: in its folder, under a marker every
-- process it starts inherits (Stop finds them by it)
::method line
  expose words dir environment
  use strict arg marker
  onWindows = .RexxInfo~platform~caselessPos("WINDOWS") > 0
  out = ""
  do w over words
    out = out quoteArg(w, onWindows)
  end
  out = out~strip
  if onWindows then do
    env = ""
    do e over environment
      env = env || 'set "' || e || '" && '
    end
    return 'cd /d "' || dir || '" && set "OODAGENT_RUN=' || marker || '" && ' || env || out
  end
  env = ""
  do e over environment
    parse var e name "=" value
    env = env || name || "=" || quoteArg(value, .false) || " "
  end
  return "cd " || quoteArg(dir, .false) || " && OODAGENT_RUN=" || marker || " " || env || "exec " || out


/* One coding agent.  A subclass, in a file of its own named in
   agents.txt, says how to start it and how to read what it writes. */
::class AgentAdapter public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::attribute plugin                  -- the AgentboxPlugin: settings and texts
::attribute entry                   -- its lines in agents.txt: a directory
::method init
  expose plugin entry
  use strict arg plugin, entry

::method id
  expose entry
  return entry["ID"]

::method title
  expose plugin entry
  t = entry["TITLE." || plugin~lang~left(2)~upper]
  if t == .nil then t = entry["TITLE.EN"]
  if t == .nil then t = self~id
  return t

-- the program: its setting, else agents.txt's
::method program
  expose plugin entry
  p = plugin~setting(self~id || ".program", "")~strip
  if p == "" then p = entry["PROGRAM"]
  if p == .nil then p = ""
  return p

-- where the program is: its full name, or "" when it cannot be found
::method programPath
  p = self~program
  if p == "" then return ""
  if p~pos("/") > 0 | p~pos("\") > 0 then do
    if SysIsFile(p) then return p
    return ""
  end
  return SysSearchPath("PATH", p)

-- "" when it can run here, else the reason, in the designer's language
::method unavailable
  if self~plugin~onPage then return self~plugin~nls("err.page")
  if self~programPath == "" then return self~plugin~nls("err.notFound", self~program, self~id || ".program")
  return ""

-- .true when it answers code the person may apply; .false for evidence only
::method proposes
  return .true

-- its settings: key TAB kind TAB label lines, as OodPlugin~settingLines
::method settingLines
  return self~id || ".program" || "09"x || "text" || "09"x || self~plugin~nls("set.program", self~title)

-- the steps of one ask: an array of AgentCommand
::method commands
  use strict arg job, folder, prompt
  return .array~new

-- a command of its own is about to run
::method begin
  use strict arg run, command
  return

-- one line the agent wrote on standard output, as it comes
::method readLine
  use strict arg run, line
  return

-- after the steps: the agent's answer (text), or "" when it gave none
::method finish
  use strict arg run
  return run~answerText

-- a JSON line as a directory, or .nil when it is not one (ooRexx's own
-- json.cls, loaded when first needed: the page need not have it)
::method json
  use strict arg line
  line = line~strip
  if line~left(1) \== "{" then return .nil
  if \.local~hasIndex("AGENTBOX.JSON") then do
    .context~package~loadPackage("json.cls")
    .local["AGENTBOX.JSON"] = .true
  end
  signal on syntax name notJson
  d = .context~package~findClass("JSON")~new~fromJSON(line)
  if \d~isA(.Directory) then return .nil
  return d
notJson:
  return .nil

-- a value from nested directories ("message", "content"), or "" when absent
::method dig
  use strict arg d, keys
  v = d
  do k over keys~makeArray(" ")
    if \v~isA(.Directory) then return ""
    v = v[k]
    if v == .nil then return ""
  end
  return v

-- a JSON value as text ("" for null); json.cls answers \uXXXX as UTF-8
::method text
  use strict arg v
  if v == .nil then return ""
  return v~string


/* One ask, run on a thread of its own: the steps of its agents, one after
   another, each command's output read line by line as it comes. */
::class AgentRun public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::attribute id get
::attribute job get
::attribute agents get              -- the adapters, in order: Cornerman first when asked, then the agent
::attribute state get               -- READY RUNNING DONE FAILED STOPPED TIMEOUT
::attribute folder get              -- the scratch folder
::attribute outcome get             -- a directory: STATUS CODE NOTES MODEL COST BASE (when ended)
::attribute model unguarded         -- set by an adapter as it learns it
::attribute cost unguarded
::attribute answerText unguarded    -- what the agent answered so far (adapters build it)
::attribute evidenceLines get       -- Cornerman's lines
::attribute lastError get           -- the last line the agent wrote on standard error
::attribute exitCode get
::attribute listener                -- told agentLine(run, text) and agentEnded(run): the box
::attribute timeout                 -- seconds (0: none)

::method init
  expose id job agents state folder outcome model cost answerText evidenceLines lastError exitCode listener timeout plugin log started stopAsked current errLines
  use strict arg plugin, job, agents, listener = .nil
  id = "R" || date("S") || time("S") || "-" || random(1000, 9999)
  state = "READY"
  folder = ""
  outcome = .nil
  model = ""
  cost = ""
  answerText = ""
  evidenceLines = .array~new
  lastError = ""
  exitCode = 0
  timeout = plugin~setting("timeout", 300)
  if \datatype(timeout, "W") then timeout = 300
  started = 0
  stopAsked = ""
  current = .nil
  errLines = .array~new
  log = plugin~progress~loggerFor(self, "RUN", .array~of(job), .Log~INTERNAL)

-- the run's progress log, as the box shows it: its lines in the logging
-- framework's memory target
::method lines unguarded
  expose id plugin
  return plugin~progressLines(id)

-- one line of the progress log: kept by the logging framework, told to the box
::method logLine unguarded
  expose log listener
  use strict arg text
  log~log(.Log~INFO, .array~of(self~id, time() text))
  if listener \== .nil then listener~agentLine(self, text)
  return

::method seconds unguarded
  expose started
  if started == 0 then return 0
  return trunc((.DateTime~new - started)~totalSeconds)

-- launch: the scratch folder written, then the steps on a thread of their own
::method launch unguarded
  expose state folder job plugin started
  if state \== "READY" then return self
  folder = plugin~scratchFolder
  self~writeFiles
  state = "RUNNING"
  started = .DateTime~new
  self~logLine(plugin~nls("log.start", self~agentTitles))
  self~start("watch")
  self~start("steps")
  return self

::method agentTitles unguarded
  expose agents
  t = ""
  do a over agents
    t = t || ", " || a~title
  end
  return t~substr(3)

-- what the agent is given: TASK.md (also its prompt), code.rexx, program.rex, findings.txt
::method writeFiles unguarded
  expose folder job
  if job~isPage then call writeText folder"/page.md", job~code      -- (a documentation page, v0.60)
  else call writeText folder"/code.rexx", job~code
  if job~program \== "" then call writeText folder"/program.rex", job~program
  if job~findings \== "" then call writeText folder"/findings.txt", job~findings
  call writeText folder"/TASK.md", self~prompt
  return

-- the prompt: the rules for the kind, the context, the code, the task, the
-- evidence (Cornerman's, when it ran first)
::method prompt unguarded
  expose job plugin
  nl = "0a"x
  rules = plugin~nls("prompt." || job~kind~lower)~changeStr("\n", nl)
  t = rules || nl || nl || "## Context" || nl || job~context
  if job~program \== "" then do
    if job~isPage then t = t || nl || nl || plugin~nls("prompt.filesPage")
    else t = t || nl || nl || plugin~nls("prompt.files")
  end
  if job~isPage then t = t || nl || nl || "## The page now (empty: none yet)" || nl || "````markdown" || nl || job~code || nl || "````"
  else if job~kind == "DOC" then t = t || nl || nl || "## The ooRexxDoc comment now (empty: none)" || nl || "```rexx" || nl || job~code || nl || "```"
  else t = t || nl || nl || "## The code now" || nl || "```rexx" || nl || job~code || nl || "```"
  if job~findings \== "" then t = t || nl || nl || "## Boston Crab's findings for it" || nl || job~findings
  if job~evidence \== "" then t = t || nl || nl || "## What the estate's Cornerman Code-Assist found (evidence, not a guess)" || nl || job~evidence
  task = job~task
  if task == "", job~kind == "PAGE" then task = plugin~nls("prompt.pageNoTask")
  t = t || nl || nl || "## Task" || nl || task
  if job~language~left(2)~caselessEquals("de") then t = t || nl || nl || plugin~nls("prompt.german")
  return t

-- on its own thread: each agent's steps in turn.  Cornerman's failing is
-- said and passed over: the agent after it still runs
::method steps unguarded
  expose agents state job exitCode folder
  signal on syntax name broken
  do a over agents
    if state \== "RUNNING" then leave
    if a~proposes then do
      job~evidence = self~evidenceLines~makeString("L", "0a"x)
      call writeText folder"/TASK.md", self~prompt
    end
    prompt = self~prompt
    ok = .true
    do c over a~commands(job, folder, prompt)
      if state \== "RUNNING" then leave
      self~runCommand(a, c)
      if state \== "RUNNING" then leave
      if exitCode \= 0 then do
        ok = .false
        leave
      end
    end
    if state \== "RUNNING" then leave
    if \ok then do
      if a == agents~lastItem then leave
      self~logLine(self~exitReason(a))
      exitCode = 0
      iterate
    end
    text = a~finish(self)
    if \a~proposes then self~evidence(a, text)
    else self~answered(a, text)
  end
  self~ended
  return
broken:
  c = condition("O")
  say "AgentRun~steps: rc" c["RC"] "sigl" c["POSITION"] condition("C") condition("D")
  self~fail(self~plugin~nls("err.broken", c["CODE"], c["MESSAGE"]))
  self~ended
  return

::method plugin unguarded
  expose plugin
  return plugin

-- one command: its output read line by line by its adapter, its errors kept
::method runCommand unguarded
  expose id exitCode errLines lastError current
  use strict arg adapter, command
  if command~label \== "" then self~logLine(command~label)
  adapter~begin(self, command)
  current = adapter
  out = .AgentSink~new(self, adapter, "OUT")
  err = .AgentSink~new(self, adapter, "ERR")
  line = command~line(id)
  lines = command~input
  address system line with input using (lines) output using (out) error using (err)
  exitCode = rc
  current = .nil
  return

-- a line from a command (its sink calls this)
::method gotLine unguarded
  expose state errLines lastError
  use strict arg adapter, stream, line
  if state \== "RUNNING" then return
  if stream == "ERR" then do
    if line~strip == "" then return
    errLines~append(line)
    if errLines~items > 20 then errLines~delete(1)
    lastError = line~strip
    return
  end
  adapter~readLine(self, line)
  return

-- Cornerman's lines: shown, and given to the agent that follows
::method evidence unguarded
  expose evidenceLines
  use strict arg adapter, text
  do l over text~makeArray("0a"x)
    if l~strip == "" then iterate
    evidenceLines~append(l)
    self~logLine(l)
  end
  return

-- an agent's answer: the proposal, checked
::method answered unguarded
  expose outcome job model cost
  use strict arg adapter, text
  r = .AgentProposal~check(self~plugin, job, text)
  r["MODEL"] = model
  r["COST"] = cost
  r["AGENT"] = adapter~id
  outcome = r
  self~logLine(self~plugin~nls("log.answered", r["STATUS"], self~seconds))
  return

-- a failure, said once, with the remedy where one is known
::method fail unguarded
  expose outcome state job
  use strict arg reason
  if outcome == .nil then do
    outcome = .directory~new
    outcome["STATUS"] = "failed"; outcome["CODE"] = ""; outcome["NOTES"] = .array~new; outcome["MODEL"] = ""; outcome["COST"] = ""
    outcome["BASE"] = job~code; outcome["AGENT"] = ""; outcome["ANSWER"] = ""
  end
  outcome["NOTES"]~append(reason)
  if state == "RUNNING" then state = "FAILED"
  self~logLine(reason)
  return

-- the run is over: its state, its folder kept or removed, the box told
::method ended unguarded
  expose state exitCode outcome stopAsked current listener errLines lastError job
  if stopAsked \== "" then state = stopAsked
  if state == "RUNNING" then do
    if exitCode \= 0 & outcome == .nil then self~fail(self~exitReason(self~agents~lastItem))
    else if outcome == .nil, self~agents~lastItem~proposes then self~fail(self~plugin~nls("err.noAnswer"))
    else if outcome == .nil then do              -- Cornerman alone: its evidence is the answer
      outcome = .directory~new
      outcome["STATUS"] = "evidence"; outcome["CODE"] = ""; outcome["NOTES"] = self~evidenceLines~copy
      outcome["MODEL"] = ""; outcome["COST"] = ""; outcome["BASE"] = job~code; outcome["AGENT"] = "cornerman"; outcome["ANSWER"] = ""
    end
  end
  if state == "RUNNING" then state = "DONE"
  if state == "STOPPED" then self~logLine(self~plugin~nls("log.stopped", self~seconds))
  if state == "TIMEOUT" then self~logLine(self~plugin~nls("log.timeout", self~seconds))
  self~plugin~runEnded(self)
  if listener \== .nil then listener~agentEnded(self)
  return

-- why a command failed: signed out, not found, or its own last words
::method exitReason unguarded
  expose exitCode lastError
  use strict arg a
  if exitCode = 127 then return self~plugin~nls("err.notFound", a~program, a~id || ".program")
  last = lastError
  if last == "" then last = "-"
  if self~signedOut(last) then return self~plugin~nls("err.signIn", a~title, a~program)
  return self~plugin~nls("err.exit", a~title, exitCode, last~left(200))

-- an agent's own failure (its stream said so): sign-in named as such
::method failWith unguarded
  use strict arg a, text
  if self~signedOut(text) then self~fail(self~plugin~nls("err.signIn", a~title, a~program))
  else self~fail(self~plugin~nls("err.failed", a~title, text~left(200)))
  return

-- .true when the words say the agent is not signed in
::method signedOut unguarded
  use strict arg text
  e = text~lower
  hints = "not logged in|log in|login|sign in|signed in|api key|api_key|auth method|unauthorized|unauthorised|401|credentials"
  do h over hints~makeArray("|")
    if e~pos(h) > 0 then return .true
  end
  return .false

-- Stop: every process started under this run's marker is ended (Linux:
-- found by its environment in /proc); the run says it was stopped
::method stop unguarded
  expose state stopAsked id
  use strict arg why = "STOPPED"
  if state \== "RUNNING" then return .false
  stopAsked = why
  state = why
  .AgentProcesses~kill(id)
  return .true

-- on its own thread: the time limit
::method watch unguarded
  expose state timeout
  do while state == "RUNNING"
    call SysSleep 0.5
    if timeout > 0, self~seconds > timeout then do
      self~stop("TIMEOUT")
      leave
    end
  end
  return

-- wait (for tests and the synchronous propose): .true when it ended in time
::method waitEnd unguarded
  expose state
  use strict arg limit = 600
  t0 = time("E")
  do while wordpos(state, "READY RUNNING") > 0
    if time("E") - t0 > limit then return .false
    call SysSleep 0.1
  end
  -- ended is told after the state changes: let it finish
  call SysSleep 0.1
  return .true


/* Where a command's output goes: each line to the run as it comes. */
::class AgentSink subclass OutputStream
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::method init
  expose run adapter stream
  use strict arg run, adapter, stream
::method lineout unguarded
  expose run adapter stream
  use arg line = ""
  run~gotLine(adapter, stream, line)
  return 0
::method charout unguarded
  expose run adapter stream
  use arg text = ""
  do l over text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
    run~gotLine(adapter, stream, l)
  end
  return 0


/* The processes a run started, found by the marker in their environment. */
::class AgentProcesses public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"

-- the process ids carrying OODAGENT_RUN=marker (Linux /proc; elsewhere none)
::method find class
  use strict arg marker
  out = .array~new
  if \SysIsFileDirectory("/proc/self") then return out
  want = "OODAGENT_RUN=" || marker || "00"x
  call SysFileTree "/proc/*", "p.", "DO"
  do i = 1 to p.0
    pid = filespec("name", p.i)
    if \datatype(pid, "W") then iterate
    s = .stream~new(p.i"/environ")
    if s~open("read") \== "READY:" then iterate
    env = s~charIn(, 65536)            -- no position: /proc files cannot be sought
    s~close
    if (env || "00"x)~pos(want) > 0 then out~append(pid)
  end
  return out

-- end them: TERM first, then KILL for any left
::method kill class
  use strict arg marker
  pids = self~find(marker)
  if pids~items = 0 then return 0
  do pid over pids
    self~signal(pid, 15)
  end
  call SysSleep 1
  do pid over self~find(marker)
    self~signal(pid, 9)
  end
  return pids~items

-- one signal to one process: SysKill, or the system's kill where SysKill is
-- not there or does nothing (ooRexx in WebAssembly under Node answers -1: before
-- v0.80 Stop said it had stopped, and the agent went on)
::method signal class private
  use strict arg pid, n
  if self~signals then if SysKill(pid, n) = 0 then return .true
  o. = ""; e. = ""
  address system "kill -"n pid with output stem o. error stem e.
  return rc = 0

-- rxunixsys (SysKill) loaded once; .false where it does not exist
::method signals class
  expose loaded
  if var("LOADED") then return loaded
  loaded = .false
  signal on syntax name noLibrary
  loaded = .context~package~loadLibrary("rxunixsys")
  return loaded
noLibrary:
  return .false


/* A proposal from an agent's answer, checked as the code assistance
   plugin checks its own (AssistPlugin): its notes (the lines outside the
   code), its code (the first ```rexx block), and the reasons it may not be
   applied. */
::class AgentProposal public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"

::method check class
  use strict arg plugin, job, answer
  r = .directory~new
  r["STATUS"] = "failed"; r["CODE"] = ""; r["NOTES"] = .array~new; r["MODEL"] = ""; r["COST"] = ""
  r["BASE"] = job~code
  r["ANSWER"] = answer
  r["SAID"] = .AgentProposal~saidOf(answer)
  if answer~strip == "" then do
    r["NOTES"]~append(plugin~nls("err.noAnswer"))
    return r
  end
  if job~kind == "ASK" | job~kind == "PAGEASK" then do
    r["STATUS"] = "answer"
    return r
  end
  if job~kind == "PAGE" then return .AgentProposal~checkPage(plugin, r, answer)   -- (v0.60)
  code = .AgentProposal~codeOf(answer)
  r["CODE"] = code
  if code == .nil then do
    r["CODE"] = ""
    r["NOTES"]~append(plugin~nls("chk.noBlock"))
    r["STATUS"] = "refused"
    return r
  end
  lines = code~makeArray("0a"x)
  if job~kind == "DOC" then do
    err = .AgentProposal~docCommentError(lines)
    if err \== "" then r["NOTES"]~append(plugin~nls(err))
  end
  else do
    do l over lines
      if l~strip~left(2) == "::" then do
        r["NOTES"]~append(plugin~nls("chk.directive"))
        leave
      end
    end
    err = .AgentProposal~compileError(lines)
    if err \== "" then r["NOTES"]~append(plugin~nls("chk.compile", err))
    do p over .RexxPitfallChecker~new~check(lines)
      r["NOTES"]~append(plugin~nls("chk.pitfall", p~rule, p~line))
    end
  end
  if r["NOTES"]~items = 0 then r["STATUS"] = "ok"
  else r["STATUS"] = "refused"
  return r

-- a documentation page (v0.60): the one ````markdown block (four back quotes,
-- so the page's own ``` examples stay inside it); refused when there is none,
-- or it is empty
::method checkPage class
  use strict arg plugin, r, answer
  page = .AgentProposal~pageOf(answer)
  if page == .nil then do
    r["NOTES"]~append(plugin~nls("chk.noPage"))
    r["STATUS"] = "refused"
    return r
  end
  r["CODE"] = page
  said = .array~new                        -- its notes: the lines before the page (the page's own ``` lines are not notes)
  do l over answer~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
    if l~strip~left(4) == "````" then leave
    if l~strip \== "" then said~append(l)
  end
  r["SAID"] = said
  if page~strip == "" then r["NOTES"]~append(plugin~nls("chk.page.empty"))
  if r["NOTES"]~items = 0 then r["STATUS"] = "ok"
  else r["STATUS"] = "refused"
  return r
::method pageOf class                     -- the text between a line ````markdown (or ````md, ````) and the next line ````; .nil when none
  use strict arg text
  lines = text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
  at = 0
  do i = 1 to lines~items
    l = lines[i]~strip
    if l~left(4) == "````", wordPos(l~substr(5)~strip~lower, "markdown md") > 0 | l == "````" then do; at = i; leave; end
  end
  if at = 0 then return .nil
  out = .array~new
  do i = at + 1 to lines~items
    if lines[i]~strip == "````" then return out~makeString("L", "0a"x)
    out~append(lines[i])
  end
  return .nil                             -- (never closed: cut off)

-- the code of the first ```rexx (or ```) block, or .nil when there is none
::method codeOf class
  use strict arg text
  text = text~changeStr("0d0a"x, "0a"x)
  p = text~pos("```")
  if p = 0 then return .nil
  q = text~pos("0a"x, p)
  if q = 0 then return .nil
  e = text~pos("```", q)
  if e = 0 then e = text~length + 1
  return text~substr(q + 1, e - q - 1)~strip("T", "0a"x)

-- what it said outside the code block: its notes, blank lines dropped
::method saidOf class
  use strict arg text
  text = text~changeStr("0d0a"x, "0a"x)
  p = text~pos("```")
  if p > 0 then do
    q = text~pos("```", p + 3)
    rest = ""
    if q > 0 then rest = text~substr(q + 3)
    text = text~left(p - 1) || "0a"x || rest
  end
  out = .array~new
  do l over text~makeArray("0a"x)
    if l~strip \== "" then out~append(l~strip)
  end
  return out

-- "" when the lines are one ooRexxDoc comment, else the key of the reason
-- (AssistPlugin's docCommentError, the same rules)
::method docCommentError class
  use strict arg lines
  ls = .array~new
  do l over lines
    ls~append(l~strip("T"))
  end
  do while ls~items > 0
    if ls[1]~strip \== "" then leave
    ls~delete(1)
  end
  do while ls~items > 0
    if ls~lastItem~strip \== "" then leave
    ls~delete(ls~last)
  end
  if ls~items = 0 then return "chk.doc.empty"
  if ls[1]~strip~left(3) == "---" then do
    do l over ls
      if l~strip~left(3) \== "---" then return "chk.doc.dashes"
    end
    return ""
  end
  whole = ls~makeString("L", "0a"x)~strip
  if whole~left(3) \== "/**" | whole~left(4) == "/**/" then return "chk.doc.notDoc"
  if whole~right(2) \== "*/" | whole~length < 5 then return "chk.doc.notDoc"
  if whole~substr(4, whole~length - 5)~pos("*/") > 0 then return "chk.doc.one"
  return ""

-- "" when the lines compile as a method body, else the error
::method compileError class
  use strict arg lines
  signal on syntax name bad
  m = .Method~new("proposal", lines)
  return ""
bad:
  c = condition("O")
  msg = c~at("ERRORTEXT")
  if c~at("ADDITIONAL") \== .nil, c~at("ADDITIONAL")~items > 0 then msg = c~at("MESSAGE")
  return "line" c~at("POSITION")":" msg


/* The box's manners: when it may start, what it may show, when a proposal
   may be applied.  Each answers "" when it may, else the reason's key. */
::class AgentManners public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"

-- it starts only when the person asks: one run at a time, a task given
-- (a comment may be asked for with no task), an agent that can run here
::method mayStart class
  use strict arg running, job, adapter
  if running \== .nil then if running~state == "RUNNING" then return "man.busy"
  if job~task~strip == "", wordPos(job~kind, "DOC PAGE") = 0 then return "man.noTask"
  if wordpos(job~kind, "BODY DOC ASK PAGE PAGEASK") = 0 then return "man.kind"
  if adapter~unavailable \== "" then return "man.unavailable"
  return ""

-- applied only by the person, only a checked proposal, and only onto the
-- code it was asked about
::method mayApply class
  use strict arg run, codeNow
  if run == .nil then return "man.nothing"
  if run~state \== "DONE" then return "man.notDone"
  r = run~outcome
  if r == .nil then return "man.nothing"
  if r["STATUS"] \== "ok" then return "man.refused"
  if normalise(r["BASE"]) \== normalise(codeNow) then return "man.stale"
  return ""

-- what the box shows of its notes: at most this many lines (the rest is
-- in the run's log and its folder)
::method noteLines class
  return 3


/* The routines. */

-- a string as one argument for the command line
::routine quoteArg
  use strict arg s, onWindows
  if onWindows then return '"' || s~changeStr('"', '\"') || '"'
  return "'" || s~changeStr("'", "'\''") || "'"

-- text written to a file, replacing it
::routine writeText public
  use strict arg path, text
  s = .stream~new(path)
  s~open("write replace")
  s~charOut(text)
  s~close
  return

-- code compared as code: line ends and trailing blanks do not count
::routine normalise
  use strict arg text
  out = .array~new
  do l over text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
    out~append(l~strip("T"))
  end
  do while out~items > 0
    if out~lastItem \== "" then leave
    out~delete(out~last)
  end
  return out~makeString("L", "0a"x)
