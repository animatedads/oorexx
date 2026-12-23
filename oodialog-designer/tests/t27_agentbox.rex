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

/* t27_agentbox.rex -- the agent box with no dialog (plugins/agentbox): its
   agents and settings, the command line, the checks a proposal must pass,
   the manners, and whole asks run against stand-ins for Claude Code, Codex
   and Gemini CLI (tests/fakeagent.rex, copied as claude, codex and gemini,
   speaking each one's stream format): the answer, its notes, model and
   cost, the progress log through oorexx_logging, the read-only flags, the
   files given, Stop, the time limit, the budget, signed out.  Then the real
   programs where they are installed, signed out (an empty home), and the
   real Cornerman Code-Assist where the estate has it: what it finds, and
   that the agent after it is given what it found.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t27_agentbox.rex PLUGINS_DIR
     REXX_PATH: src, tests, and the agent box's paths (plugins/index.txt:
     agentbox common estate/oorexx_logging_v0.7/src).  POSIX only (the
     stand-ins are ooRexx programs started by name; Stop reads /proc).
     ESTATE_PACKAGES (the estate's packages/) for the Cornerman checks. */
parse arg plugins
plugins = plugins~strip~strip("B", '"')
checks = 0; fails = 0; skips = 0
nl = "0a"x; tab = "09"x
.OodUi~use("")
parse source . . me
here = filespec("location", me)
tmp = SysTempFileName("/tmp/t27-agentbox-?????")
call SysMkDir tmp
bin = tmp"/bin"
call SysMkDir bin
call stage "claude"; call stage "codex"; call stage "gemini"
oldPath = value("PATH", , "ENVIRONMENT")
call value "PATH", bin":"oldPath, "ENVIRONMENT"
call value "FAKEAGENT", "ok", "ENVIRONMENT"

say "the plugin"
p = .AgentboxPlugin~new("agentbox")
p~language("en")
call check "provides assist and agent", p~provides == "assist agent"
call check "its agents, in agents.txt's order", p~agentIds == "claude-code codex gemini cornerman"
s = p~settingLines
call check "settings: the agent to ask, as a choice of them", s~pos("agent" || tab || "choice:claude-code|codex|gemini|cornerman" || tab) > 0
call check "settings: each agent's own (program, model, budget, Cornerman's folder)", s~pos("claude-code.program") > 0 & s~pos("codex.model") > 0 & s~pos("gemini.model") > 0 & s~pos("claude-code.budget") > 0 & s~pos("cornerman.home") > 0
lines = p~agentLines~makeArray(nl)
call check "agentLines: id, title, can run, reason", lines~items = 4 & lines[1]~word(1) == "claude-code" & lines[1]~countStr(tab) = 3
call check "a stand-in on PATH can run", lines[1]~pos(tab"1"tab) > 0 & lines[2]~pos(tab"1"tab) > 0 & lines[3]~pos(tab"1"tab) > 0
p~setSetting("codex.program", tmp"/nowhere/codex")
call check "a program that is not there cannot, and says where to set it", p~adapter("codex")~unavailable~pos("codex.program") > 0
p~setSetting("codex.program", "")
call check "module_version and module_lastChanged on every class", versioned()

j = p~newJob("fix it", "x = 'a'(1)", "ctx", "BODY", "Shop.total", "say 1", "Shop.rex")
call check "newJob: the job, with Boston Crab's findings for the code", j~member == "Shop.total" & j~program == "say 1" & j~programName == "Shop.rex" & j~findings~left(2) == "P1"

say "the command line"
c = .AgentCommand~new(.array~of("/x/claude", "-p", "it's"), "/tmp/a b")
c~environment~append("K=v w")
call checkEq "in its folder, under the marker, exec'd, each argument quoted", c~line("R1"), "cd '/tmp/a b' && OODAGENT_RUN=R1 K='v w' exec '/x/claude' '-p' 'it'\''s'"

say "what a proposal must pass"
job = .AgentJob~new("do it", "say 1")
r = .AgentProposal~check(p, job, "Changed it." || nl || "```rexx" || nl || "say 2" || nl || "```")
call check "a good body: ok, its code and its notes", r["STATUS"] == "ok" & r["CODE"] == "say 2" & r["SAID"]~items = 1 & r["SAID"][1] == "Changed it."
r = .AgentProposal~check(p, job, "```rexx" || nl || "::method x" || nl || "```")
call check "a :: line: refused", r["STATUS"] == "refused" & r["NOTES"]~makeString("L", " ")~pos("::") > 0
r = .AgentProposal~check(p, job, "```rexx" || nl || "do i = 1 to" || nl || "```")
call check "code that does not compile: refused, with the error", r["STATUS"] == "refused" & r["NOTES"][1]~pos("does not compile") > 0
r = .AgentProposal~check(p, job, "```rexx" || nl || "x = 'a'(1)" || nl || "```")
call check "Boston Crab's pitfall: refused, with the rule", r["STATUS"] == "refused" & r["NOTES"][1]~pos("Boston Crab: P1") > 0
r = .AgentProposal~check(p, job, "No, I would rather not.")
call check "no code block: refused, nothing to apply", r["STATUS"] == "refused" & r["CODE"] == ""
r = .AgentProposal~check(p, .AgentJob~new("", "", "", "DOC"), "```rexx" || nl || "/** Says one. */" || nl || "```")
call check "a comment: ok when it is one ooRexxDoc comment", r["STATUS"] == "ok"
r = .AgentProposal~check(p, .AgentJob~new("", "", "", "DOC"), "```rexx" || nl || "say 1" || nl || "```")
call check "a comment that is code: refused", r["STATUS"] == "refused"
r = .AgentProposal~check(p, .AgentJob~new("why?", "say 1", "", "ASK"), "Because.")
call check "a question: an answer, nothing to apply", r["STATUS"] == "answer" & r["CODE"] == ""
r = .AgentProposal~check(p, .AgentJob~new("", "# Old", "", "PAGE"), "Wrote it." || nl || "````markdown" || nl || "# Log on" || nl || "```" || nl || "rexx Logon.rex" || nl || "```" || nl || "````")
call check "a page (v0.60): ok, its own ``` example kept inside it", r["STATUS"] == "ok" & r["CODE"] == "# Log on" || nl || "```" || nl || "rexx Logon.rex" || nl || "```"
call check "  its notes: the lines before the page", r["SAID"]~items == 1 & r["SAID"][1] == "Wrote it."
r = .AgentProposal~check(p, .AgentJob~new("", "# Old", "", "PAGE"), "```rexx" || nl || "say 1" || nl || "```")
call check "  no ````markdown block: refused, nothing to apply", r["STATUS"] == "refused" & r["CODE"] == "" & r["NOTES"][1]~pos("markdown") > 0
r = .AgentProposal~check(p, .AgentJob~new("", "# Old", "", "PAGE"), "````markdown" || nl || "  " || nl || "````")
call check "  an empty page: refused", r["STATUS"] == "refused"
r = .AgentProposal~check(p, .AgentJob~new("", "# Old", "", "PAGE"), "````markdown" || nl || "# Cut off")
call check "  a page never closed: refused", r["STATUS"] == "refused"
r = .AgentProposal~check(p, .AgentJob~new("what is it for?", "# Old", "", "PAGEASK"), "Logging on.")
call check "  a question about a page: an answer", r["STATUS"] == "answer"

say "manners"
call checkEq "no task: refused", .AgentManners~mayStart(.nil, .AgentJob~new(" ", "say 1"), p~adapter("claude-code")), "man.noTask"
call checkEq "a comment may be asked for with no task", .AgentManners~mayStart(.nil, .AgentJob~new("", "say 1", "", "DOC"), p~adapter("claude-code")), ""
call checkEq "an unknown kind: refused", .AgentManners~mayStart(.nil, .AgentJob~new("x", "say 1", "", "MAGIC"), p~adapter("claude-code")), "man.kind"
call checkEq "a page may be asked for with no task (from the form)", .AgentManners~mayStart(.nil, .AgentJob~new("", "# Old", "", "PAGE"), p~adapter("claude-code")), ""
call checkEq "a question about a page needs one", .AgentManners~mayStart(.nil, .AgentJob~new("", "# Old", "", "PAGEASK"), p~adapter("claude-code")), "man.noTask"
call checkEq "nothing to apply before an ask", .AgentManners~mayApply(.nil, "say 1"), "man.nothing"
call check "notes shown: three lines", .AgentManners~noteLines = 3

say "an ask, each agent (stand-ins)"
do agent over .array~of("claude-code", "codex", "gemini")
  job = .AgentJob~new("Make it say fixed", "say 'broken'" || nl, "Form Shop, method onOk")
  job~program = "say 'the program'"
  listener = .Listener~new
  run = p~ask(job, agent, listener)
  call check agent": it starts", run~state == "RUNNING" | run~state == "DONE"
  call check agent": it ends", run~waitEnd(30) & run~state == "DONE"
  r = run~outcome
  call check agent": the proposal, checked: ok, its code, its notes", r["STATUS"] == "ok" & r["CODE"] == "say 'fixed'" || nl || "return 0" & r["SAID"][1] == "Made it say fixed."
  call check agent": model and cost", r["MODEL"] \== "" & r["COST"] \== ""
  ls = run~lines~makeString("L", nl)
  call check agent": a line as it reads the program", ls~pos("program.rex") > 0
  call check agent": the log is the logging framework's (the memory target's events)", p~progressTarget~count = run~lines~items & run~lines~items >= 4
  call check agent": the box was told each line and the end", listener~lines~items = run~lines~items & listener~ended == run
  task = readFile(run~folder"/TASK.md")
  call check agent": the folder holds the task, the code and the program", task~pos("Make it say fixed") > 0 & readFile(run~folder"/code.rexx") == "say 'broken'" || nl & readFile(run~folder"/program.rex") == "say 'the program'"
  call check agent": the prompt it read is the task", readFile(run~folder"/stdin.txt")~pos("## Task") > 0
  args = readFile(run~folder"/args.txt")
  select
    when agent == "claude-code" then call check agent": read-only, no prompts, no session, a budget", args~pos("--permission-mode dontAsk --tools Read,Grep,Glob --no-session-persistence --max-budget-usd 0.50") > 0 & args~pos("--output-format stream-json") > 0
    when agent == "codex" then call check agent": the read-only sandbox, no session", args~pos("exec --json --sandbox read-only --skip-git-repo-check --ephemeral") > 0
    otherwise call check agent": plan mode (read-only)", args~pos("--output-format stream-json --approval-mode plan") > 0
  end
  call checkEq agent": its proposal may be applied to the code as it was", p~mayApply("say 'broken'"), ""
  call check agent": not once the code has changed", p~mayApply("say 'other'")~pos("changed since you asked") > 0
end

say "a documentation page (v0.60)"
call value "FAKEAGENT", "page", "ENVIRONMENT"
job = p~newJob("", "# Log on" || nl, "An ooDialog UserDialog Logon." || nl || "The page: Logon (Logon.md).", "PAGE", "", "say 'the program'", "Logon.rex")
run = p~ask(job, "claude-code")
call check "a page asked for with no task: it ends with a page", run~waitEnd(30) & run~state == "DONE" & run~outcome["STATUS"] == "ok" & run~outcome["CODE"]~pos("rexx Logon.rex") > 0
task = readFile(run~folder"/TASK.md")
call check "  the folder holds the page, not code; the prompt is a page's", readFile(run~folder"/page.md") == "# Log on" || nl & \SysFileExists(run~folder"/code.rexx") & task~pos("## The page now") > 0 & task~pos("documentation page") > 0
call check "  with no task, the task is to write it from the form", task~pos("Write the page from the form") > 0
call check "  no Boston Crab findings for a page", job~findings == ""
call checkEq "  it may be applied to the page as it was", p~mayApply("# Log on" || nl), ""
call value "FAKEAGENT", "ok", "ENVIRONMENT"

say "failures, said once with the remedy"
call value "FAKEAGENT", "budget", "ENVIRONMENT"
run = p~ask(.AgentJob~new("x", "say 1"), "claude-code")
call check "Claude Code at its budget: failed, and says to raise it", run~waitEnd(30) & run~state == "FAILED" & run~outcome["NOTES"][1]~pos("budget ($0.50)") > 0
call value "FAKEAGENT", "signin", "ENVIRONMENT"
do agent over .array~of("claude-code", "codex", "gemini")
  run = p~ask(.AgentJob~new("x", "say 1"), agent)
  call check agent" signed out: says to sign in", run~waitEnd(30) & run~state == "FAILED" & run~outcome["NOTES"][1]~pos("not signed in") > 0
end
call value "FAKEAGENT", "bad", "ENVIRONMENT"
run = p~ask(.AgentJob~new("x", "say 1"), "gemini")
call check "a proposal that fails its checks: done, refused, not to be applied", run~waitEnd(30) & run~state == "DONE" & run~outcome["STATUS"] == "refused" & p~mayApply("say 1")~pos("did not pass") > 0

say "Stop and the time limit"
call value "FAKEAGENT", "slow", "ENVIRONMENT"
run = p~ask(.AgentJob~new("x", "say 1"), "codex")
call SysSleep 1.5
call check "a running agent's processes are found by its marker", .AgentProcesses~find(run~id)~items > 0
call check "a second ask while one runs: refused", refusal(p, .AgentJob~new("y", "say 1"), "codex")~pos("answering already") > 0
call check "Stop", p~stop
call check "  it ends, stopped, within seconds", run~waitEnd(10) & run~state == "STOPPED" & run~seconds < 10
call check "  and its processes are gone", .AgentProcesses~find(run~id)~items = 0
call check "  and it says so", run~lines~lastItem~pos("Stopped after") > 0
p~setSetting("timeout", "2")
run = p~ask(.AgentJob~new("z", "say 1"), "gemini")
call check "the time limit stops it", run~waitEnd(15) & run~state == "TIMEOUT" & run~lines~lastItem~pos("time limit") > 0
p~setSetting("timeout", "300")

say "the host's assist (OodPluginHost~assist calls propose)"
call value "FAKEAGENT", "ok", "ENVIRONMENT"
r = p~propose("Make it say fixed", "say 'broken'", "Form Shop")
call check "propose: waited for, ok, with code and notes", r["STATUS"] == "ok" & r["CODE"]~pos("fixed") > 0 & r["NOTES"][1] == "Made it say fixed."

say "the real programs, signed out (an empty home)"
call value "PATH", oldPath, "ENVIRONMENT"
home = tmp"/home"
call SysMkDir home
call SysMkDir home"/.codex"
oldHome = value("HOME", , "ENVIRONMENT")
call value "HOME", home, "ENVIRONMENT"
call value "CODEX_HOME", home"/.codex", "ENVIRONMENT"
real = .AgentboxPlugin~new("agentbox")
real~language("en")
real~setSetting("timeout", "90")
do agent over .array~of("claude-code", "codex", "gemini")
  a = real~adapter(agent)
  if a~unavailable \== "" then do
    say "  skip" agent "(" || a~program "is not installed)"
    skips += 1
    iterate
  end
  run = real~ask(.AgentJob~new("say hi", "say 1"), agent)
  call check agent "("a~programPath"): ends, failed, saying to sign in", run~waitEnd(120) & run~state == "FAILED" & run~outcome["NOTES"][1]~pos("not signed in") > 0
end
call value "HOME", oldHome, "ENVIRONMENT"
call value "PATH", bin":"oldPath, "ENVIRONMENT"

say "Cornerman Code-Assist (the estate's)"
cm = p~adapter("cornerman")
if cm~unavailable \== "" then do
  say "  skip Cornerman (" || cm~unavailable || ")"
  skips += 1
end
else do
  d = .OodDesign~new("Till")
  b = d~addControl("PUSHBUTTON", 20, 20)
  d~setEventCode(b, "CLICKED", "self~ring" || nl || "return 0")
  d~setMethod("ring", "say 'rang'")
  job = .AgentJob~new("what uses ring?", "say 'rang'", "Form Till, method ring", "ASK")
  job~program = d~generate
  job~programName = "Till.rex"
  job~member = "Till.ring"
  run = p~ask(job, "cornerman")
  call check "alone: it ends with evidence, not a proposal", run~waitEnd(120) & run~state == "DONE" & run~outcome["STATUS"] == "evidence"
  ev = run~evidenceLines~makeString("L", nl)
  call check "  where the method is defined", ev~pos("Till.ring is defined in Till.rex") > 0
  call check "  what uses it: the event that calls it, with its line", ev~pos("1 place(s) use Till.ring") > 0 & ev~pos("Till.on_btn1_clicked line") > 0
  call check "  never certified safe: review", ev~pos("not proven safe to change") > 0
  call value "FAKEAGENT", "ok", "ENVIRONMENT"
  job = .AgentJob~new("make ring say ding", "say 'rang'", "Form Till, method ring")
  job~program = d~generate
  job~member = "Till.ring"
  run = p~ask(job, "claude-code")
  call check "first, then the agent: both run, Cornerman first", run~waitEnd(120) & run~state == "DONE" & run~agents~items = 2 & run~agents[1]~id == "cornerman"
  call check "  the agent is given what it found", readFile(run~folder"/stdin.txt")~pos("1 place(s) use Till.ring") > 0
  p~setSetting("cornerman.first", "0")
  run = p~ask(job, "claude-code")
  call check "  not when the setting says not", run~waitEnd(30) & run~agents~items = 1
  p~setSetting("cornerman.first", "1")
  job~member = ""
  run = p~ask(job, "claude-code")
  call check "  not with no open method (it would have nothing to say)", run~waitEnd(30) & run~agents~items = 1
end

say "t27_agentbox:" checks - fails "of" checks "checks passed" || copies(";" skips "skipped", skips > 0)
call removeTree tmp
return fails > 0

-- the reason an ask is refused (93.900), or "" when it is not
refusal: procedure
  use arg rp, rjob, ragent
  signal on syntax name refused
  rp~ask(rjob, ragent)
  return ""
refused:
  return condition("O")["ADDITIONAL"][1]

stage: procedure expose here bin
  use arg name
  call copyFile here"fakeagent.rex", bin"/"name
  call SysChmod bin"/"name, "rwxr-xr-x"
  return

check:
  use arg label, ok
  checks += 1
  if ok == 1 then say "  ok  " label
  else do
    say "  FAIL" label
    fails += 1
  end
  return

checkEq:
  use arg ceLabel, ceGot, ceWant
  checks += 1
  if ceGot == ceWant then say "  ok  " ceLabel
  else do
    say "  FAIL" ceLabel
    say "       got: " ceGot
    say "       want:" ceWant
    fails += 1
  end
  return

versioned: procedure
  do c over .array~of(.AgentboxPlugin, .AgentJob, .AgentCommand, .AgentAdapter, .AgentRun, .AgentProcesses, .AgentProposal, .AgentManners)
    if c~module_version \== "0.1.0" | c~module_lastChanged == "" then return .false
  end
  p = .AgentboxPlugin~new("v")
  do id over p~agentIds~makeArray(" ")
    a = p~adapter(id)
    if a~module_version \== "0.1.0" | a~class~module_lastChanged == "" then return .false
  end
  return .true

readFile: procedure
  use arg path
  s = .stream~new(path)
  if s~query("exists") == "" then return ""
  s~open("read")
  t = s~charIn(1, s~chars)
  s~close
  return t

copyFile: procedure
  use arg from, to
  t = readFile(from)
  s = .stream~new(to)
  s~open("write replace")
  s~charOut(t)
  s~close
  return

removeTree: procedure
  use arg dir
  if dir~pos("/tmp/t27-agentbox-") \== 1 then return
  call SysFileTree dir"/*", "f.", "FSO"
  do i = 1 to f.0
    call SysFileDelete f.i
  end
  call SysFileTree dir"/*", "d.", "DSO"
  do i = d.0 to 1 by -1
    call SysRmDir d.i
  end
  call SysRmDir dir
  return

::requires "OodDesigner.cls"
::requires "AgentboxPlugin.cls"
::requires "rxunixsys" LIBRARY

::class Listener
::attribute lines get
::attribute ended get
::method init
  expose lines ended
  lines = .array~new
  ended = .nil
::method agentLine unguarded
  expose lines
  use arg run, text
  lines~append(text)
::method agentEnded unguarded
  expose ended
  use arg run
  ended = run
