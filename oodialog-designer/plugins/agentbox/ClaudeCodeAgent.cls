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

/* ClaudeCodeAgent.cls -- the agent box's adapter for Claude Code
   (Anthropic's claude command).  Architecture: Tom Dyer.  Code: Claude
   (Opus 5.5).

   Started as:
     claude -p --output-format stream-json --verbose
            --permission-mode dontAsk --tools Read,Grep,Glob
            --no-session-persistence --max-budget-usd B [--model M]
   with the prompt on standard input, in the run's folder.  dontAsk with
   only Read, Grep and Glob: it can read the folder and nothing else, and
   nothing waits for a yes.  Checked against Claude Code 2.1.346's --help.

   Its stream: one JSON object a line.  system/init names the model; an
   assistant message's tool_use parts are shown one a line ("Reads
   program.rex"); result carries the answer (result), the cost
   (total_cost_usd) and is_error with its subtype (error_max_budget_usd,
   error_max_turns, error_during_execution). */

::requires "AgentCore.cls"

::class ClaudeCodeAgent public subclass AgentAdapter
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"

::method settingLines
  p = self~plugin
  out = self~settingLines:super
  out = out || "0a"x || "claude-code.model" || "09"x || "text" || "09"x || p~nls("set.model", self~title)
  out = out || "0a"x || "claude-code.budget" || "09"x || "text" || "09"x || p~nls("set.budget")
  return out

::method budget
  b = self~plugin~setting("claude-code.budget", "0.50")~strip
  if \datatype(b, "N") then b = "0.50"
  return b

::method commands
  use strict arg job, folder, prompt
  w = .array~of(self~programPath, "-p", "--output-format", "stream-json", "--verbose")
  w~appendAll(.array~of("--permission-mode", "dontAsk", "--tools", "Read,Grep,Glob"))
  w~appendAll(.array~of("--no-session-persistence", "--max-budget-usd", self~budget))
  model = self~plugin~setting("claude-code.model", "")~strip
  if model \== "" then w~appendAll(.array~of("--model", model))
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
    when type == "system" then do
      if self~text(d["subtype"]) == "init" then do
        run~model = self~text(d["model"])
        run~logLine(p~nls("log.model", self~title, run~model))
      end
    end
    when type == "assistant" then do
      content = self~dig(d, "message content")
      if content~isA(.Array) then do part over content
        if \part~isA(.Directory) then iterate
        if self~text(part["type"]) == "tool_use" then run~logLine(self~toolLine(part))
      end
    end
    when type == "result" then self~resultEvent(run, d)
    otherwise nop
  end
  return

::method resultEvent private
  use strict arg run, d
  p = self~plugin
  run~answerText = self~text(d["result"])
  c = d["total_cost_usd"]
  if c \== .nil then if datatype(c, "N") then do
    run~cost = "$" || format(c, , 4)
    run~logLine(p~nls("log.cost", run~cost))
  end
  bad = d["is_error"]
  if bad == .nil then return
  if \bad then return
  sub = self~text(d["subtype"])
  if sub == "error_max_budget_usd" then run~fail(p~nls("err.budget", self~title, self~budget))
  else do
    why = run~answerText
    if why == "" then why = sub
    run~failWith(self, why)
  end
  return

-- one tool call, in a few words: Reads program.rex
::method toolLine private
  use strict arg part
  p = self~plugin
  name = self~text(part["name"])
  input = part["input"]
  if \input~isA(.Directory) then return p~nls("log.uses", name)
  select
    when name == "Read" then return p~nls("log.reads", filespec("name", self~text(input["file_path"])))
    when name == "Grep" | name == "Glob" then return p~nls("log.uses", name self~text(input["pattern"])~left(60))
    otherwise return p~nls("log.uses", name)
  end
