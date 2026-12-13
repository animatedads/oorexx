#!/usr/bin/env rexx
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

/* fakeagent.rex -- a stand-in for Claude Code, Codex and Gemini CLI, for
   tests/t27_agentbox.rex.  Copied as claude, codex or gemini, it speaks that
   agent's stream format (as checked against Claude Code 2.1.346, codex-cli
   0.177.3 and Gemini CLI 0.73.0: see the adapters' headers), chosen by its
   own file name.  What it does is chosen by FAKEAGENT:
     ok        reads program.rex, then answers notes and a ```rexx block
     bad       answers a block with a :: line and a line that does not compile
     pitfall   answers a block Boston Crab refuses (a string before "(")
     nocode    answers notes only
     budget    stops at its budget (Claude Code's error_max_budget_usd)
     signin    is not signed in, as the real one says it
     slow      starts, then waits 60 s (for Stop and the time limit)
     ask       answers a question (plain text)
     page      answers a documentation page: notes and a ````markdown block
               with a ``` example inside it (v0.60)
   A task holding [slow] is slow whatever FAKEAGENT says, and one holding
   [page] answers a page.
   It writes its arguments to args.txt and what it read to stdin.txt, in the
   folder it runs in.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5). */
parse source . . me
dialect = filespec("name", me)~lower
mode = value("FAKEAGENT", , "ENVIRONMENT")
if mode == "" then mode = "ok"
parse arg argline
call record "args.txt", argline
input = ""
do while lines() > 0
  input = input || linein() || "0a"x
end
call record "stdin.txt", input
if input~pos("[slow]") > 0 then mode = "slow"            -- a test's steps cannot set FAKEAGENT: the task can
if input~pos("[page]") > 0 then mode = "page"
nl = "0a"x
answer = "Made it say fixed." || nl || "```rexx" || nl || "say 'fixed'" || nl || "return 0" || nl || "```"
if mode == "bad" then answer = "Here." || nl || "```rexx" || nl || "::method nope" || nl || "say 'x" || nl || "```"
if mode == "pitfall" then answer = "Here." || nl || "```rexx" || nl || "x = 'a'(1)" || nl || "return x" || nl || "```"
if mode == "nocode" then answer = "I would rather not change this code."
if mode == "ask" then answer = "It says fixed and returns 0."
if mode == "page" then answer = "Wrote the page from the program." || nl || "````markdown" || nl || "# Log on" || nl || nl || "Run it:" || nl || "```" || nl || "rexx Logon.rex" || nl || "```" || nl || "````"
select
  when dialect~left(6) == "claude" then call claude mode, answer
  when dialect~left(5) == "codex" then call codex mode, answer
  otherwise call gemini mode, answer
end
return result

claude: procedure
  use arg mode, answer
  call emit .directory~of(("type", "system"), ("subtype", "init"), ("model", "claude-fake-1"), ("cwd", directory()))
  if mode == "signin" then do
    said = "Not logged in · Please run /login"
    call emit textMessage(said)
    call emit .directory~of(("type", "result"), ("subtype", "success"), ("is_error", .JsonBoolean~true), ("result", said), ("total_cost_usd", 0))
    return 1
  end
  if mode == "slow" then do
    call SysSleep 60
    return 0
  end
  input = .directory~of(("file_path", directory() || "/program.rex"))
  use = .directory~of(("type", "tool_use"), ("name", "Read"), ("input", input))
  message = .directory~of(("content", .array~of(use)))
  call emit .directory~of(("type", "assistant"), ("message", message))
  if mode == "budget" then do
    call emit .directory~of(("type", "result"), ("subtype", "error_max_budget_usd"), ("is_error", .JsonBoolean~true), ("total_cost_usd", "0.5012"))
    return 1
  end
  call emit textMessage(answer)
  call emit .directory~of(("type", "result"), ("subtype", "success"), ("is_error", .JsonBoolean~false), ("result", answer), ("total_cost_usd", "0.0123"), ("num_turns", 2))
  return 0

textMessage: procedure
  use arg text
  part = .directory~of(("type", "text"), ("text", text))
  message = .directory~of(("content", .array~of(part)))
  return .directory~of(("type", "assistant"), ("message", message))

codex: procedure
  use arg mode, answer
  if mode == "signin" then do
    .error~lineout("Error: Not logged in. Run `codex login` or set CODEX_API_KEY.")
    return 1
  end
  call emit .directory~of(("type", "thread.started"), ("thread_id", "fake-thread"))
  call emit .directory~of(("type", "turn.started"))
  if mode == "slow" then do
    call SysSleep 60
    return 0
  end
  call emit .directory~of(("type", "item.completed"), ("item", .directory~of(("id", "item_0"), ("type", "reasoning"), ("text", "**Reading the program**"))))
  call emit .directory~of(("type", "item.started"), ("item", .directory~of(("id", "item_1"), ("type", "command_execution"), ("command", "bash -lc 'cat program.rex'"), ("status", "in_progress"))))
  call emit .directory~of(("type", "item.completed"), ("item", .directory~of(("id", "item_2"), ("type", "agent_message"), ("text", answer))))
  call emit .directory~of(("type", "turn.completed"), ("usage", .directory~of(("input_tokens", 1200), ("cached_input_tokens", 0), ("output_tokens", 80))))
  return 0

gemini: procedure
  use arg mode, answer
  if mode == "signin" then do
    .error~lineout("Please set an Auth method in your settings.json or specify one of the following environment variables before running: GEMINI_API_KEY, GOOGLE_GENAI_USE_VERTEXAI, GOOGLE_GENAI_USE_GCA")
    return 41
  end
  call emit .directory~of(("type", "init"), ("session_id", "fake"), ("model", "gemini-fake-1"))
  if mode == "slow" then do
    call SysSleep 60
    return 0
  end
  call emit .directory~of(("type", "tool_use"), ("tool_name", "read_file"), ("tool_id", "t1"), ("parameters", .directory~of(("file_path", "program.rex"))))
  call emit .directory~of(("type", "tool_result"), ("tool_id", "t1"), ("status", "success"), ("output", "..."))
  half = answer~length % 2
  call emit .directory~of(("type", "message"), ("role", "assistant"), ("content", answer~left(half)), ("delta", .JsonBoolean~true))
  call emit .directory~of(("type", "message"), ("role", "assistant"), ("content", answer~substr(half + 1)), ("delta", .JsonBoolean~true))
  call emit .directory~of(("type", "result"), ("status", "success"), ("stats", .directory~of(("input_tokens", 900), ("output_tokens", 60))))
  return 0

emit: procedure
  use arg d
  say .json~new~toJSON(d)~changeStr("0d0a"x, "")~changeStr("0a"x, "")
  return

record: procedure
  use arg name, text
  s = .stream~new(name)
  s~open("write replace")
  s~charOut(text)
  s~close
  return

::requires "json.cls"
