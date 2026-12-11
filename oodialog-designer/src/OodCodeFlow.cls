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

/* OodCodeFlow.cls -- the native designer's phase 3, with no dialog in it:
   an event method's code as a flow chart (OodFlowChart's OodFlowGraph),
   and the trace run's sink, which keeps the steps a traced program sends
   and says where it must stop.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   .OodCodeFlow~new(code)       the code read by OodGraph (Josep Maria Blasco's
                                Rexx Parser); graph is an OodFlowGraph whose
                                node ids are OodGraph's block numbers, so a
                                trace step's block is a node: S is the start,
                                E the end.  error: "" or the parser's message.
     ~lineOf(id)                the line a block starts on
     ~blockAt(line)             the block in a body (where a probe goes)
                                whose own text is on a line, or 0
   How the code becomes the chart: blocks in a body follow one another; IF
   is a decision (yes: its THEN, no: its ELSE or what follows); SELECT goes
   to its first WHEN, each WHEN a decision (no: the next WHEN, the OTHERWISE
   or what follows); a DO with a repetitor and LOOP go to their body, whose
   end goes back to them ("again"), and out ("done") to what follows; a
   plain DO is its body; RETURN, EXIT and SIGNAL go to the end.

   .OodTraceSink~new            set in .local["OOD.TRACE"] for a trace run
                                in this interpreter: the generated program's
                                OodTraceProbe sends every step to step().
     ~step(where, node, thread, vars)   kept; at a breakpoint the listener's
                                tracePaused(sink, stepNumber) is called on the
                                program's own thread, which waits until it
                                answers (the studio's breakpoint dialog)
     ~steps                     .array of directories: WHERE NODE THREAD VARS
                                (VARS: an array of name=value strings)
     ~toggle(where, node)  ~isBreak(where, node)  ~breaksIn(where)  ~clearBreaks
     ~runToEnd                  .true: breakpoints are passed by
     ~limit                     the most steps kept (later ones are counted)
*/

::class OodCodeFlow public
::attribute graph get
::attribute error get
::attribute source get                     -- the OodGraph
::method init
  expose graph error source
  use strict arg code, title = ""
  source = .OodGraph~new(code)
  error = source~error
  graph = .OodFlowGraph~new
  graph~title = title
  graph~addNode("S", "START", title~changeStr("_", " ")~strip)
  if title == "" then graph~node("S")~text = "start"
  graph~addNode("E", "END", "end")
  if error \== "" then do
    graph~addNode("X", "NOTE", error~left(60))
    graph~addEdge("S", "X")
    graph~addEdge("X", "E")
    return
  end
  -- every block a node first, in source order (the layout keeps it)
  do id = 1 to source~nodes~items
    k = source~nodes[id]["KIND"]
    if wordpos(k, "when otherwise catch finally") > 0 & k \== "when" then iterate   -- not drawn: their bodies are
    graph~addNode(id, self~kindOf(id), self~label(id))
  end
  entry = self~seq(source~children(0, "body"), "E")
  graph~addEdge("S", entry)
::method kindOf private
  expose source
  use strict arg id
  k = source~nodes[id]["KIND"]
  select
    when k == "if" | k == "when" | k == "select" then return "DECISION"
    when k == "say" | k == "pull" | k == "parse" then return "IO"
    when k == "call" then return "SUB"
    when k == "return" | k == "exit" then return "STEP"
    otherwise return "STEP"
  end
::method label private                     -- the block's header, on one line, cut to 40 characters
  expose source
  use strict arg id
  t = source~headerText(id)~changeStr("0a"x, " ")~space
  k = source~nodes[id]["KIND"]
  if wordpos(k, "if when") > 0 then do       -- "if a = b then" -> "a = b ?"
    t = t~subword(2)
    if t~word(t~words)~caselessEquals("then") then t = t~subword(1, t~words - 1)
    t = t"?"
  end
  if t~length > 40 then t = t~left(37)"..."
  return t
::method isLoop private                    -- a DO with a repetitor or condition, or a LOOP
  expose source
  use strict arg id
  k = source~nodes[id]["KIND"]
  if k == "loop" then return .true
  if k \== "do" then return .false
  h = source~headerText(id)~strip
  if h~right(1) == ";" then h = h~left(h~length - 1)~strip
  return \h~caselessEquals("do")
::method seq private                       -- the blocks of a body, each to the next; answers the entry
  use strict arg ids, after
  next = after
  do i = ids~items to 1 by -1
    next = self~block(ids[i], next)
  end
  return next
::method block private                     -- one block wired; answers where it is entered
  expose graph source
  use strict arg id, next
  k = source~nodes[id]["KIND"]
  select
    when k == "if" then do
      graph~addEdge(id, self~seq(source~children(id, "then"), next), "yes")
      els = source~children(id, "else")
      if els~items > 0 then graph~addEdge(id, self~seq(els, next), "no")
      else graph~addEdge(id, next, "no")
    end
    when k == "select" then do
      whens = source~children(id, "when")
      oth = source~children(id, "otherwise")
      fall = next
      if oth~items > 0 then fall = self~seq(source~children(oth[1], "body"), next)
      do i = whens~items to 1 by -1
        w = whens[i]
        graph~addEdge(w, self~seq(source~children(w, "then"), next), "yes")
        graph~addEdge(w, fall, "no")
        fall = w
      end
      graph~addEdge(id, fall)
    end
    when k == "do" | k == "loop" then do
      body = source~children(id, "body")
      if self~isLoop(id) then do
        if body~items > 0 then graph~addEdge(id, self~seq(body, id), "again")
        graph~addEdge(id, next, "done")
      end
      else graph~addEdge(id, self~seq(body, next))
      self~sections(id, next)
    end
    when k == "return" | k == "exit" then graph~addEdge(id, "E")
    when k == "signal" & wordpos(source~headerText(id)~word(2)~upper, "ON OFF") = 0 then graph~addEdge(id, "E")
    otherwise graph~addEdge(id, next)
  end
  return id
::method sections private                  -- CATCH and FINALLY: their bodies hang off the block, labelled
  expose graph source
  use strict arg id, next
  do c over source~children(id, "catch")
    body = source~children(c, "body")
    if body~items = 0 then iterate
    graph~addEdge(id, self~seq(body, next), source~nodes[c]["KIND"])
  end
::method lineOf
  expose source
  use strict arg id
  if \datatype(id, "W") then return 0
  if id < 1 | id > source~nodes~items then return 0
  return source~nodes[id]["L1"]
::method blockAt                           -- the innermost block whose header covers a line
  expose source
  use strict arg line
  best = 0
  do id = 1 to source~nodes~items
    n = source~nodes[id]
    if \source~isBody(n["PARENT"], n["SLOT"]) then iterate   -- only a body's blocks have a probe
    if line >= n["L1"] & line <= n["HL"] then best = id
  end
  return best

/* The trace run's sink: the steps a traced program sends, and its breakpoints. */
::class OodTraceSink public
::attribute listener                       -- .nil, or an object with tracePaused(sink, n) and traceStep(sink, n)
::attribute runToEnd
::attribute limit
::attribute dropped get                    -- steps not kept (past the limit)
::method init
  expose steps breaks listener runToEnd limit dropped
  steps = .array~new
  breaks = .table~new
  listener = .nil
  runToEnd = .false
  limit = 5000
  dropped = 0
::method steps
  expose steps
  return steps
::method count
  expose steps
  return steps~items
::method restart                           -- a new run: the steps go, the breakpoints stay
  expose steps runToEnd dropped
  steps = .array~new
  runToEnd = .false
  dropped = 0
::method key private
  use strict arg where, node
  return where~upper"|"node
::method toggle                            -- answers .true if it is now a breakpoint
  expose breaks
  use strict arg where, node
  k = self~key(where, node)
  if breaks~hasIndex(k) then do
    breaks~remove(k)
    return .false
  end
  breaks[k] = .true
  return .true
::method isBreak
  expose breaks
  use strict arg where, node
  return breaks~hasIndex(self~key(where, node))
::method breaksIn                          -- the blocks with a breakpoint in a method, an array
  expose breaks
  use strict arg where
  out = .array~new
  w = where~upper"|"
  do k over breaks~allIndexes
    if k~left(w~length) == w then out~append(k~substr(w~length + 1))
  end
  return out
::method clearBreaks
  expose breaks
  breaks = .table~new
::method step unguarded                    -- from the program's probe, on its own thread
  use strict arg where, node, thread, text
  n = self~keep(where, node, thread, text)
  l = self~listener
  if l == .nil then return
  if n > 0 then do
    signal on syntax name told
    l~traceStep(self, n)
  end
  if self~runToEnd | n = 0 then return
  if \self~isBreak(where, node) then return
  signal on syntax name told
  l~tracePaused(self, n)                    -- the program waits here until it answers
told:
  return
::method keep private                      -- guarded: steps come from several threads
  expose steps limit dropped
  use strict arg where, node, thread, text
  if steps~items >= limit then do
    dropped = dropped + 1
    return 0
  end
  d = .directory~new
  d["WHERE"] = where
  d["NODE"] = node
  d["THREAD"] = thread
  vars = .array~new
  do v over text~makeArray("09"x)
    if v \== "" then vars~append(v)
  end
  d["VARS"] = vars
  steps~append(d)
  return steps~items
::method changedAt                          -- the names whose value differs from the step before in the same method
  expose steps
  use strict arg n
  out = .set~new
  if n < 2 | n > steps~items then return out
  a = steps[n - 1]
  b = steps[n]
  if \a["WHERE"]~caselessEquals(b["WHERE"]) then return out
  before = .directory~new
  do v over a["VARS"]
    parse var v name "=" val
    before[name] = val
  end
  do v over b["VARS"]
    parse var v name "=" val
    if \before~hasIndex(name) then out~put(name)
    else if before[name] \== val then out~put(name)
  end
  return out

::requires "OodGraph.cls"
::requires "OodFlowModel.cls"
