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

/* OodFlowMermaid.cls -- flow charts from and to text in Mermaid's flowchart
   form (https://mermaid.js.org/syntax/flowchart.html), the form most tools
   and LLMs already write.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   What is read:
     flowchart TD | graph LR (TB, BT and RL are taken as TD, TD and LR)
     A[step]  A(step)  A{decision}  A[/in or out/]  A[\in or out\]  A[[sub]]
     A([start or end])  A((start or end))  A>note]
       a stadium or a circle is START when nothing goes into it, END when
       nothing comes out of it, otherwise a STEP
     "quoted text", <br> for a new line
     links: -->  ---  -.->  ==>  --x  --o, longer ones too; a label as
       -->|yes|  or  -- yes -->  or  -. yes .->  or  == yes ==>
     chains (A --> B --> C) and A & B --> C
     style A fill:#ffcc00   (the node's fill)
     %% comments; lines ending in ;
     subgraph ID [Title] ... end (v0.3): a group, drawn as a box round its
       nodes; groups may be inside groups.  A node goes in the subgraph
       where it is first written: one written before the subgraph and
       used inside it stays where it was.
   What is passed over: classDef, class, click, linkStyle, direction.
   Our own, in a Mermaid comment so other tools pass it over:
     %% ood: breakpoint A B      %% ood: state A CURRENT      %% ood: at A 120 40
   (at: a place set by hand, in chart units; the layout keeps the node there)
   v0.4: A{{text}} (Mermaid's hexagon) is a TRIGGER.
     %% ood: reads A orders.total    %% ood: writes A orders   what step A
     reads and writes: an OodFlowMap lights those rows of a database chart.
   Text that starts erDiagram or classDiagram is read by OodFlowMermaidER
   or OodFlowMermaidClass (OodFlowDiagrams.cls), and a graph whose diagram
   is ER or CLASS is written back that way.
*/

::class OodFlowMermaid public

::method read class                  -- a graph from text: a string with line ends, or an array of lines
  use strict arg text
  return self~new~parse(text)

::method readFile class
  use strict arg path
  s = .stream~new(path)
  if s~open("READ") \== "READY:" then raise syntax 98.900 array("OodFlowMermaid: cannot read" path)
  lines = s~arrayIn
  s~close
  return self~new~parse(lines)

::method write class                 -- a graph as Mermaid text (an array of lines)
  use strict arg graph
  if graph~diagram == "ER" then return .OodFlowMermaidER~new~emit(graph)
  if graph~diagram == "CLASS" then return .OodFlowMermaidClass~new~emit(graph)
  return self~new~emit(graph)

::method kindOf class                -- (v0.4) FLOW, ER or CLASS: the first word of the text that is not a comment
  use strict arg lines
  do line over lines
    t = line~strip
    if t == "" | t~left(2) == "%%" | t~left(3) == "---" then iterate
    w = t~word(1)~lower
    if w == "erdiagram" then return "ER"
    if w == "classdiagram" | w == "classdiagram-v2" then return "CLASS"
    return "FLOW"
  end
  return "FLOW"

::method parse
  expose graph shapes stack
  use strict arg text
  if text~isA(.String) then lines = text~changeStr("0d"x, "")~makeArray("0a"x)
  else lines = text
  k = self~class~kindOf(lines)
  if k == "ER" then return .OodFlowMermaidER~new~parse(lines)
  if k == "CLASS" then return .OodFlowMermaidClass~new~parse(lines)
  graph = .OodFlowGraph~new
  shapes = .directory~new             -- id -> the Mermaid shape it was given
  stack = .array~new                  -- the subgraphs open at this line, outermost first
  do line over lines
    t = line~strip
    if t~left(6)~lower == "%% ood" then do
      self~oodLine(t~substr(7)~strip("L", ":")~strip)
      iterate
    end
    if t~left(2) == "%%" then iterate
    do stmt over self~statements(t)
      self~statement(stmt)
    end
  end
  self~inferEnds
  return graph

::method statements                  -- a line split at ; outside quotes and brackets
  use strict arg t
  out = .array~new
  depth = 0
  inQ = .false
  start = 1
  do i = 1 to t~length
    c = t~subchar(i)
    select
      when c == '"' then inQ = \inQ
      when inQ then nop
      when "[({"~pos(c) > 0 then depth = depth + 1
      when "])}"~pos(c) > 0 then depth = max(0, depth - 1)
      when c == ";" & depth == 0 then do
        out~append(t~substr(start, i - start)~strip)
        start = i + 1
      end
      otherwise nop
    end
  end
  out~append(t~substr(start)~strip)
  return out

::method statement
  expose graph
  use strict arg s
  if s == "" then return
  first = s~word(1)~lower
  select
    when first == "flowchart" | first == "graph" then do
      d = s~word(2)~upper
      if d == "LR" | d == "RL" then graph~direction = "LR"
      else graph~direction = "TD"
      return
    end
    when first == "subgraph" then do
      self~openGroup(s~subword(2))
      return
    end
    when first == "end" then do
      self~closeGroup
      return
    end
    when first == "direction" then return
    when first == "classdef" | first == "class" | first == "click" | first == "linkstyle" then return
    when first == "style" then do
      self~styleLine(s~subword(2))
      return
    end
    otherwise nop
  end
  -- a chain: group (link group)*, a group being one or more nodes joined by &
  pos = 1
  prev = .nil
  label = ""
  do forever
    group = .array~new
    do forever
      pos = self~skip(s, pos)
      parse value self~nodeRef(s, pos) with ok (" ") pos (" ") id
      if \ok then return               -- not a statement this reader knows
      group~append(id)
      pos = self~skip(s, pos)
      if s~subchar(pos) \== "&" then leave
      pos = pos + 1
    end
    if prev \== .nil then do
      do a over prev
        do b over group
          graph~addEdge(a, b, label)
        end
      end
    end
    pos = self~skip(s, pos)
    if pos > s~length then leave
    parse value self~link(s, pos) with ok (" ") pos (" ") label
    if \ok then leave
    prev = group
  end

::method skip                        -- the position of the next character that is not a blank
  use strict arg s, pos
  do while pos <= s~length & (s~subchar(pos) == " " | s~subchar(pos) == "09"x)
    pos = pos + 1
  end
  return pos

/* A node reference at pos: "1 newPos id", or "0 pos" when there is none.  A
   shape and text, when given, set the node's kind and text. */
::method nodeRef
  expose graph shapes
  use strict arg s, pos
  idChars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"
  e = pos
  do while e <= s~length
    c = s~subchar(e)
    if idChars~pos(c) == 0 & c~c2d < 128 then leave
    e = e + 1
  end
  if e == pos then return "0" pos
  id = s~substr(pos, e - pos)
  -- (a link's own letters: "x" and "o" after -- belong to the link, not here)
  opens  = .array~of("([", "((", "[[", "[/", "[\", "[", "(", "{{", "{", ">")
  closes = .array~of("])", "))", "]]", "/]", "\]", "]", ")", "}}", "}", "]")
  kinds  = .array~of("ROUND", "ROUND", "SUB", "IO", "IO", "STEP", "STEP", "TRIGGER", "DECISION", "NOTE")
  do i = 1 to opens~items
    o = opens[i]
    if s~substr(e, o~length) \== o then iterate
    t = e + o~length
    if s~subchar(t) == '"' then do       -- quoted text: to the next quote
      q = s~pos('"', t + 1)
      if q == 0 then return "0" pos
      text = s~substr(t + 1, q - t - 1)
      c = closes[i]
      if i == 4 | i == 5 then c = "]"    -- (in or out: the slant before ] may be either way)
      endAt = s~pos(c, q + 1)
      if endAt == 0 then return "0" pos
      after = endAt + c~length
      if i == 4 | i == 5 then text = text~strip("B", "/")~strip("B", "\")
    end
    else do
      c = closes[i]
      if i == 4 | i == 5 then do          -- [/text/] or [/text\] or [\text/] or [\text\]
        endAt = s~pos("]", t)
        if endAt == 0 then return "0" pos
        text = s~substr(t, endAt - t)
        if "/\"~pos(text~right(1)) > 0 then text = text~left(text~length - 1)
        after = endAt + 1
      end
      else do
        endAt = s~pos(c, t)
        if endAt == 0 then return "0" pos
        text = s~substr(t, endAt - t)
        after = endAt + c~length
      end
    end
    text = text~strip~changeStr("<br>", "0a"x)~changeStr("<br/>", "0a"x)~changeStr("<br />", "0a"x)
    kind = kinds[i]
    if kind == "ROUND" then do
      if o == "(" then kind = "STEP"      -- a rounded box is a step
      else do
        shapes[id] = "ROUND"
        kind = "STEP"                    -- START or END, decided when all is read
      end
    end
    isNew = (graph~node(id) == .nil)
    n = graph~addNode(id, kind, text)
    if isNew then self~placed(n)
    return "1" after id
  end
  if graph~node(id) == .nil then self~placed(graph~addNode(id))
  return "1" e id

::method openGroup                    -- subgraph ID [Title], subgraph ID, subgraph "Title"
  expose graph stack
  use strict arg rest
  rest = rest~strip
  b = rest~pos("[")
  if b > 0 then do
    id = rest~left(b - 1)~strip
    title = rest~substr(b + 1)
    title = title~left(max(0, title~lastPos("]") - 1))~strip~strip("B", '"')
    if id == "" then id = title~space(0)
  end
  else do
    title = rest~strip("B", '"')
    id = title~space(1)~translate("_", " ")
  end
  parent = .nil
  if stack~items > 0 then parent = stack[stack~items]
  stack~append(graph~addGroup(id, title~changeStr("<br>", "0a"x), parent))
::method closeGroup
  expose stack
  if stack~items > 0 then stack~delete(stack~items)
::method placed private              -- a node first written inside a subgraph goes in it
  expose stack
  use strict arg n
  if stack~items > 0 & n~group == .nil then n~group = stack[stack~items]

/* A link at pos: "1 newPos label", or "0 pos" when there is none. */
::method link
  use strict arg s, pos
  c = s~subchar(pos)
  if "-=."~pos(c) == 0 then return "0" pos
  e = pos
  do while e <= s~length & "-=."~pos(s~subchar(e)) > 0
    e = e + 1
  end
  run = s~substr(pos, e - pos)
  term = s~subchar(e)
  label = ""
  if term == ">" then e = e + 1
  else if (term == "x" | term == "o") & (e + 1 > s~length | s~subchar(e + 1) == " " | s~subchar(e + 1) == "|") then e = e + 1
  else if run~length <= 2 then do       -- "-- text -->", "-. text .->", "== text ==>"
    if run == "--" then ends = .array~of("-->", "---")
    else if run == "-." then ends = .array~of(".->", ".-")
    else if run == "==" then ends = .array~of("==>", "===")
    else return "0" pos
    best = 0
    do x over ends
      p = s~pos(x, e)
      if p > 0 then if best == 0 | p < best then do
        best = p
        endLen = x~length
      end
    end
    if best == 0 then return "0" pos
    label = s~substr(e, best - e)~strip
    e = best + endLen
    do while e <= s~length & "-=.>"~pos(s~subchar(e)) > 0
      e = e + 1
    end
  end
  e = self~skip(s, e)
  if s~subchar(e) == "|" then do          -- -->|label|
    q = s~pos("|", e + 1)
    if q > 0 then do
      label = s~substr(e + 1, q - e - 1)~strip
      e = q + 1
    end
  end
  if label~left(1) == '"' & label~right(1) == '"' then label = label~substr(2, label~length - 2)
  return "1" e label

::method styleLine                   -- style A fill:#rgb or #rrggbb, stroke:...
  expose graph
  use strict arg rest
  id = rest~word(1)
  n = graph~node(id)
  if n == .nil then return
  do part over rest~subword(2)~makeArray(",")
    parse var part key ":" value
    if key~strip~lower \== "fill" then iterate
    ref = self~colourRef(value~strip)
    if ref \== .nil then n~fill = ref
  end

::method place class                 -- a place to one decimal, without a trailing .0
  use strict arg v
  v = v~format(, 1)
  if v~right(2) == ".0" then v = v~left(v~length - 2)
  return v
::method colourRef class              -- #rgb or #rrggbb as a COLORREF; .nil if it is neither
  use strict arg v
  v = v~strip("L", "#")
  if v~length == 3 then v = v~subchar(1)~copies(2) || v~subchar(2)~copies(2) || v~subchar(3)~copies(2)
  if v~length \== 6 | \v~datatype("X") then return .nil
  return v~substr(1, 2)~x2d + v~substr(3, 2)~x2d * 256 + v~substr(5, 2)~x2d * 65536
::method colourRef
  forward to (self~class)

::method oodLine                      -- %% ood: breakpoint A B  |  state A CURRENT
  expose graph
  use strict arg t
  self~class~applyOod(graph, t)
::method applyOod class               -- (v0.4) shared with the ER and class readers: OodFlowOod
  use strict arg graph, t
  .OodFlowOod~apply(graph, t)

::method inferEnds                    -- a stadium or a circle: START, END or a STEP
  expose graph shapes
  do id over shapes~allIndexes
    n = graph~node(id)
    if graph~into(n)~items == 0 then n~kind = "START"
    else if graph~outOf(n)~items == 0 then n~kind = "END"
  end

/* ---- writing ---- */
::method emit
  use strict arg graph
  out = .array~new
  out~append("flowchart" graph~direction)
  do n over graph~nodes
    if n~group == .nil then out~append("    " || n~id || self~shaped(n))
  end
  do g over graph~groups
    if g~parent == .nil then self~emitGroup(graph, g, out, "    ")
  end
  do e over graph~edges
    link = "-->"
    if e~label \== "" then link = "-->|" || self~quoted(e~label, "|") || "|"
    out~append("    " || e~from~id link e~to~id)
  end
  do n over graph~nodes
    if n~fill \== .nil then out~append("    style" n~id "fill:#" || self~hex(n~fill))
  end
  self~class~oodLines(graph, out)
  return out
::method oodLines class               -- (v0.4) shared: OodFlowOod
  use strict arg graph, out
  return .OodFlowOod~lines(graph, out)
::method emitGroup private            -- subgraph ID [Title], its nodes, the groups inside it, end
  use strict arg graph, g, out, pad
  out~append(pad || "subgraph" g~id "[" || self~quoted(g~title~changeStr("0a"x, "<br>"), "[]") || "]")
  do n over graph~nodes
    if n~group == g then out~append(pad || "    " || n~id || self~shaped(n))
  end
  do inner over graph~groups
    if inner~parent == g then self~emitGroup(graph, inner, out, pad || "    ")
  end
  out~append(pad || "end")
::method shaped
  use strict arg n
  t = self~quoted(n~text~changeStr("0a"x, "<br>"), "[](){}")
  select
    when n~kind == "DECISION" then return "{" || t || "}"
    when n~kind == "IO" then return "[/" || t || "/]"
    when n~kind == "SUB" then return "[[" || t || "]]"
    when n~kind == "START" | n~kind == "END" then return "([" || t || "])"
    when n~kind == "NOTE" then return ">" || t || "]"
    when n~kind == "TRIGGER" then return "{{" || t || "}}"
    otherwise return "[" || t || "]"
  end
::method quoted                       -- the text in quotes when it holds one of the characters
  use strict arg t, chars
  if t~verify(chars || '";', "M") > 0 then return '"' || t~changeStr('"', "'") || '"'
  return t
::method hex
  use strict arg ref
  return (ref // 256)~d2x(2) || ((ref % 256) // 256)~d2x(2) || ((ref % 65536) // 256)~d2x(2)

::requires "OodFlowModel.cls"
::requires "OodFlowDiagrams.cls"
