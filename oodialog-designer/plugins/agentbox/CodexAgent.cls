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

/* CodexAgent.cls -- the agent box's adapter for Codex (OpenAI's codex
   command).  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   Started as:
     codex exec --json --sandbox read-only --skip-git-repo-check --ephemeral
                --color never -C FOLDER -o FOLDER/last.txt [-m M] -
   with the prompt on standard input ("-"), in the run's folder.  exec never
   asks for approval; read-only is its sandbox.  Checked against
   codex-cli 0.177.3's exec --help.

   Its stream (--json): one JSON event a line.  thread.started; item.started
   and item.completed carry an item whose type is command_execution (shown:
   "Runs cat program.rex"), reasoning (its first line shown), agent_message
   (the answer), file_change (refused here), mcp_tool_call; turn.completed
   carries usage (input_tokens, cached_input_tokens, output_tokens);
   turn.failed and error carry the failure.  -o writes the last message too,
   which is read when the stream gave none. */

::requires "AgentCore.cls"

::class CodexAgent public subclass AgentAdapter
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"

::method settingLines
  out = self~settingLines:super
  return out || "0a"x || "codex.model" || "09"x || "text" || "09"x || self~plugin~nls("set.model", self~title)

::method commands
  use strict arg job, folder, prompt
  w = .array~of(self~programPath, "exec", "--json", "--sandbox", "read-only", "--skip-git-repo-check", "--ephemeral")
  w~appendAll(.array~of("--color", "never", "-C", folder, "-o", folder || "/last.txt"))
  model = self~plugin~setting("codex.model", "")~strip
  if model \== "" then w~appendAll(.array~of("-m", model))
  w~append("-")
  c = .AgentCommand~new(w, folder)
  c~input = prompt~makeArray("0a"x)
  return .array~of(c)

::method readLine
  use strict arg run, line
  d = self~json(line)
  if d == .nil then return
  p = self~plugin
  type = self~text(d["type"])
  select
    when type == "thread.started" then run~logLine(p~nls("log.model", self~title, self~modelName(run)))
    when type == "item.started" | type == "item.completed" then self~item(run, type, d["item"])
    when type == "turn.completed" then do
      u = d["usage"]
      if u~isA(.Directory) then do
        run~cost = self~text(u["input_tokens"]) "tokens in," self~text(u["output_tokens"]) "out"
        run~logLine(p~nls("log.cost", run~cost))
      end
    end
    when type == "turn.failed" then run~failWith(self, self~text(self~dig(d, "error message")))
    when type == "error" then run~logLine(self~text(d["message"])~left(200))
    otherwise nop
  end
  return

::method modelName private
  use strict arg run
  m = self~plugin~setting("codex.model", "")~strip
  if m == "" then m = "(Codex's default)"
  run~model = m
  return m

::method item private
  use strict arg run, event, item
  if \item~isA(.Directory) then return
  p = self~plugin
  kind = self~text(item["type"])
  select
    when kind == "command_execution", event == "item.started" then run~logLine(p~nls("log.runs", self~text(item["command"])~left(80)))
    when kind == "reasoning", event == "item.completed" then do
      first = self~text(item["text"])~changeStr("*", "")~makeArray("0a"x)
      if first~items > 0 then run~logLine(p~nls("log.thinks", first[1]~strip~left(80)))
    end
    when kind == "agent_message", event == "item.completed" then run~answerText = self~text(item["text"])
    when kind == "file_change", event == "item.started" then run~logLine(p~nls("log.writes"))
    when kind == "mcp_tool_call", event == "item.started" then run~logLine(p~nls("log.uses", self~text(item["tool"])))
    otherwise nop
  end
  return

::method finish
  use strict arg run
  if run~answerText \== "" then return run~answerText
  f = run~folder || "/last.txt"
  s = .stream~new(f)
  if s~query("exists") == "" then return ""
  s~open("read")
  t = s~charIn(1, s~chars)
  s~close
  return t
