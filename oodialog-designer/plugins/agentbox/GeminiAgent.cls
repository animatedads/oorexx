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

/* GeminiAgent.cls -- the agent box's adapter for Gemini CLI (Google's
   gemini command).  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   Started as:
     gemini -p "Answer the task above." --output-format stream-json
            --approval-mode plan --skip-trust [-m M]
   with the task on standard input (-p is appended to it), in the run's
   folder.  plan is its read-only mode; --skip-trust trusts the run's own
   folder for this session only.  Checked against Gemini CLI 0.73.0's --help
   and its stream formatter (JsonStreamEventType).

   Its stream: one JSON event a line: init (session_id, model); message
   (role assistant, content, delta: the answer in pieces); tool_use
   (tool_name, parameters); tool_result; error (severity warning or error,
   message); result (status success or error, error, stats with
   input_tokens and output_tokens). */

::requires "AgentCore.cls"

::class GeminiAgent public subclass AgentAdapter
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
  return out || "0a"x || "gemini.model" || "09"x || "text" || "09"x || self~plugin~nls("set.model", self~title)

::method commands
  use strict arg job, folder, prompt
  w = .array~of(self~programPath, "-p", "Answer the task above.", "--output-format", "stream-json")
  w~appendAll(.array~of("--approval-mode", "plan", "--skip-trust"))
  model = self~plugin~setting("gemini.model", "")~strip
  if model \== "" then w~appendAll(.array~of("-m", model))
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
    when type == "init" then do
      run~model = self~text(d["model"])
      run~logLine(p~nls("log.model", self~title, run~model))
    end
    when type == "message" then do
      if self~text(d["role"]) == "assistant" then run~answerText = run~answerText || self~text(d["content"])
    end
    when type == "tool_use" then do
      name = self~text(d["tool_name"])
      par = d["parameters"]
      what = ""
      if par~isA(.Directory) then do
        if par~hasIndex("file_path") then what = filespec("name", self~text(par["file_path"]))
        else if par~hasIndex("pattern") then what = self~text(par["pattern"])~left(60)
      end
      if name == "read_file" then run~logLine(p~nls("log.reads", what))
      else run~logLine(p~nls("log.uses", (name what)~strip))
    end
    when type == "error" then do
      if self~text(d["severity"]) == "error" then run~logLine(self~text(d["message"])~left(200))
    end
    when type == "result" then do
      st = d["stats"]
      if st~isA(.Directory) then do
        run~cost = self~text(st["input_tokens"]) "tokens in," self~text(st["output_tokens"]) "out"
        run~logLine(p~nls("log.cost", run~cost))
      end
      if self~text(d["status"]) == "error" then run~failWith(self, self~text(self~dig(d, "error message")))
    end
    otherwise nop
  end
  return
