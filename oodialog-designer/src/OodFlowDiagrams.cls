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

/* OodFlowDiagrams.cls -- Mermaid's erDiagram and classDiagram, read into an
   OodFlowGraph of nodes with rows, and written back (v0.4).

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   Nothing in this file needs ooDialog.  OodFlowMermaid~read sends text that
   starts erDiagram or classDiagram here.

   erDiagram (https://mermaid.js.org/syntax/entityRelationshipDiagram.html):
     CUSTOMER ||--o{ ORDER : places        an ER edge; its ends kept as written
     CUSTOMER { string name PK "comment" } a TABLE node; a row a column, its
                                           keys (PK FK UK) as marks
     CUSTOMER["Customer"]                  an alias: the text in the box
   Not in Mermaid, so in our comments (a trigger and what it does):
     %% ood: trigger ID ON TABLE "text"    a TRIGGER node, FIRES from TABLE
     %% ood: fires TABLE ID label          %% ood: link ID TABLE WRITES
   A trigger's body is kept only in JSON.

   classDiagram (https://mermaid.js.org/syntax/classDiagram.html):
     class Duck { +String beakColor  +swim() +quack() bool }
     Duck : +int age                       a member outside a block
     <<interface>> Shape                   (or inside the block)
     Animal <|-- Duck    Duck --|> Animal   INHERITS, from Duck to Animal
     A ..|> B  B <|.. A                     REALIZES, from A to B
     A *-- B  A o-- B  B --* A              HAS, from A to B
     A --> B  A ..> B  B <-- A  A -- B      USES, from A to B
     "1" "*" (cardinalities) are passed over; ": label" is the edge's label
   A member with ( is a METHOD (name up to the ")", its type after it), else
   an ATTR ("type name" or "name : type").  + - # ~ give PUBLIC PRIVATE
   PROTECTED PACKAGE; a trailing $ is CLASS, * ABSTRACT.
*/

::class OodFlowMermaidER public
::method parse
  expose graph
  use strict arg lines
  graph = .OodFlowGraph~new
  graph~diagram = "ER"
  inside = .nil                        -- the entity whose { block is open
  do line over lines
    t = line~strip
    if t == "" then iterate
    if t~left(6)~lower == "%% ood" then do
      self~oodLine(t~substr(7)~strip("L", ":")~strip)
      iterate
    end
    if t~left(2) == "%%" then iterate
    if t~word(1)~lower == "erdiagram" then iterate
    if t~word(1)~lower == "direction" then do
      if t~word(2)~upper == "LR" then graph~direction = "LR"
      iterate
    end
    if inside \== .nil then do
      if t~left(1) == "}" then do
        inside = .nil
        iterate
      end
      self~attribute(inside, t)
      iterate
    end
    if t~right(1) == "{" then do       -- ENTITY {   or   ENTITY["alias"] {
      inside = self~entity(t~left(t~length - 1)~strip)
      iterate
    end
    if t~words >= 3 & self~isRel(t~word(2)) then do
      parse var t a rel b rest
      label = ""
      if rest~strip~left(1) == ":" then label = rest~strip~substr(2)~strip~strip("B", '"')
      else if b~pos(":") > 0 then do
        parse var b b ":" label
        label = (label rest)~strip~strip("B", '"')
      end
      e = graph~addEdge(self~entity(a), self~entity(b), label)
      e~relation = "ER"
      e~ends = rel
      iterate
    end
    self~entity(t)
  end
  return graph

::method isRel                        -- ||--o{  }|..|{  and the like
  use strict arg w
  if w~length < 6 then return .false
  mid = w~substr(3, 2)
  if mid \== "--" & mid \== ".." then return .false
  return "|o}"~pos(w~subchar(1)) > 0 & "|o"~pos(w~subchar(2)) > 0 & "|o"~pos(w~subchar(5)) > 0 & "|o{"~pos(w~subchar(6)) > 0

::method entity                       -- the node of ID or ID["alias"]
  expose graph
  use strict arg t
  text = .nil
  if t~pos("[") > 0 then do
    parse var t id "[" text "]"
    text = text~strip~strip("B", '"')
  end
  else id = t
  id = id~strip~strip("B", '"')
  n = graph~addNode(id, "TABLE", text)
  return n

::method attribute                    -- type name [PK, FK] ["comment"]
  use strict arg node, t
  comment = ""
  q = t~pos('"')
  if q > 0 then do
    comment = t~substr(q + 1)~strip("T", '"')
    t = t~left(q - 1)
  end
  t = t~changeStr(",", " ")
  type = t~word(1)
  name = t~word(2)
  if name == "" then do
    name = type
    type = ""
  end
  marks = ""
  do i = 3 to t~words
    if wordPos(t~word(i)~upper, "PK FK UK") > 0 then marks = marks t~word(i)~upper
  end
  r = node~addRow(name, type, "COLUMN", marks)
  if comment \== "" then r~data = comment
  return r

::method oodLine                      -- trigger, fires and link, then the common ones
  expose graph
  use strict arg t
  verb = t~word(1)~lower
  select
    when verb == "trigger" then do      -- trigger ID ON TABLE "text"
      parse var t . id . table rest
      text = rest~strip~strip("B", '"')~changeStr("\n", "0a"x)
      if text == "" then text = id
      graph~addNode(id, "TRIGGER", text)      -- (its FIRES edge is a fires line of its own)
    end
    when verb == "fires" then do        -- fires TABLE ID label
      parse var t . table id label
      e = graph~addEdge(table, id, label~strip)
      e~relation = "FIRES"
    end
    when verb == "link" then do         -- link FROM TO RELATION label
      parse var t . from to rel label
      e = graph~addEdge(from, to, label~strip)
      e~relation = rel
    end
    otherwise .OodFlowOod~apply(graph, t)
  end

::method emit
  use strict arg graph
  out = .array~new
  out~append("erDiagram")
  if graph~direction == "LR" then out~append("    direction LR")
  do n over graph~nodes
    if n~kind == "TRIGGER" then iterate
    head = "    " || self~safeId(n~id)
    if n~text \== n~id then head = head || '["' || n~text~changeStr('"', "'")~changeStr("0a"x, " ") || '"]'
    if n~rows~items == 0 then do
      out~append(head)
      iterate
    end
    out~append(head "{")
    do r over n~rows
      type = r~type~space(0)
      if type == "" then type = "col"
      keys = ""
      do w over .array~of("PK", "FK", "UK")
        if r~has(w) then keys = keys w
      end
      line = "        " || type r~name
      if keys \== "" then line = line keys~strip~changeStr(" ", ", ")
      if r~data~isA(.String) then line = line '"' || r~data~changeStr('"', "'") || '"'
      out~append(line)
    end
    out~append("    }")
  end
  do e over graph~edges
    select
      when e~relation == "ER" then out~append("    " || self~safeId(e~from~id) e~ends self~safeId(e~to~id) ":" self~label(e~label))
      when e~relation == "FK" then do   -- child.col -> parent.key: one parent, many children
        label = e~label
        if label == "" & e~fromRow \== .nil then label = e~fromRow~name
        out~append("    " || self~safeId(e~to~id) "||--o{" self~safeId(e~from~id) ":" self~label(label))
      end
      when e~relation == "FIRES" then nop
      otherwise nop
    end
  end
  do n over graph~nodes                 -- triggers, and their links
    if n~kind \== "TRIGGER" then iterate
    table = ""
    do e over graph~into(n)
      if e~relation == "FIRES" then table = e~from~id
    end
    out~append("%% ood: trigger" n~id "ON" table '"' || n~text~changeStr('"', "'")~changeStr("0a"x, "\n") || '"')
  end
  do e over graph~edges
    if e~relation == "FIRES" then out~append("%% ood: fires" e~from~id e~to~id e~label)
    else if e~relation \== "ER" & e~relation \== "FK" then out~append("%% ood: link" e~from~id e~to~id e~relation e~label)
  end
  .OodFlowOod~lines(graph, out)
  return out

::method safeId private
  use strict arg id
  if id~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-") > 0 then return '"' || id || '"'
  return id
::method label private
  use strict arg l
  if l == "" then return '""'
  if l~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-") > 0 then return '"' || l~changeStr('"', "'") || '"'
  return l

::class OodFlowMermaidClass public
::method parse
  expose graph
  use strict arg lines
  graph = .OodFlowGraph~new
  graph~diagram = "CLASS"
  inside = .nil
  do line over lines
    t = line~strip
    if t == "" then iterate
    if t~left(6)~lower == "%% ood" then do
      .OodFlowOod~apply(graph, t~substr(7)~strip("L", ":")~strip)
      iterate
    end
    if t~left(2) == "%%" then iterate
    w1 = t~word(1)~lower
    if w1 == "classdiagram" | w1 == "classdiagram-v2" then iterate
    if w1 == "direction" then do
      if t~word(2)~upper == "LR" then graph~direction = "LR"
      iterate
    end
    if inside \== .nil then do
      if t~left(1) == "}" then do
        inside = .nil
        iterate
      end
      if t~left(2) == "<<" then self~annotate(inside, t)
      else self~member(inside, t)
      iterate
    end
    if t~left(2) == "<<" then do          -- <<interface>> Shape
      parse var t "<<" ann ">>" id
      self~annotate(self~classNode(id~strip), "<<" || ann || ">>")
      iterate
    end
    if w1 == "class" then do               -- class Duck {   class Duck   class Duck["label"]   class Duck { +swim() }
      rest = t~subWord(2)
      body = ""
      if rest~pos("{") > 0 then do
        parse var rest rest "{" body
        n = self~classNode(rest~strip)
        body = body~strip
        if body~right(1) == "}" then do    -- all on one line
          body = body~left(body~length - 1)
          do m over body~makeArray(";")
            if m~strip \== "" then self~member(n, m~strip)
          end
        end
        else do
          inside = n
          if body \== "" then self~member(n, body)
        end
      end
      else self~classNode(rest~strip)
      iterate
    end
    if self~relation(t) then iterate
    if t~pos(":") > 0 then do               -- Duck : +int age
      parse var t id ":" m
      self~member(self~classNode(id~strip), m~strip)
      iterate
    end
    self~classNode(t)
  end
  return graph

::method classNode                    -- the CLASS node of Name, Name~T~, Name["label"]
  expose graph
  use strict arg t
  text = .nil
  if t~pos("[") > 0 then do
    parse var t t "[" text "]"
    text = text~strip~strip("B", '"')
  end
  t = t~strip
  if t~pos("~") > 0 then do              -- a generic: Shape~T~ is shown Shape<T>
    parse var t id "~" g "~"
    if text == .nil then text = id || "<" || g || ">"
    t = id
  end
  n = graph~node(t)
  if n == .nil then n = graph~addNode(t, "CLASS", text)
  else if text \== .nil then n~text = text
  return n

::method annotate                     -- <<interface>>: a first line «interface» above the name
  use strict arg n, t
  parse var t "<<" ann ">>"
  if n~text~pos("0a"x) == 0 then n~text = "«" || ann~strip || "»" || "0a"x || n~text

::method member                       -- +String name   +name : String   +quack(x) bool   -secret$
  use strict arg n, t
  t = t~strip
  if t == "" then return .nil
  marks = ""
  v = t~left(1)
  if "+-#~"~pos(v) > 0 then do
    marks = word("PUBLIC PRIVATE PROTECTED PACKAGE", "+-#~"~pos(v))
    t = t~substr(2)~strip
  end
  if t~pos("(") > 0 then do
    close = t~lastPos(")")
    name = t~left(close)~strip
    type = t~substr(close + 1)~strip
    if type~right(1) == "$" then do; marks = marks "CLASS"; type = type~left(type~length - 1)~strip; end
    if type~right(1) == "*" then do; marks = marks "ABSTRACT"; type = type~left(type~length - 1)~strip; end
    if type~left(1) == ":" then type = type~substr(2)~strip
    return n~addRow(name, type, "METHOD", marks)
  end
  if t~right(1) == "$" then do; marks = marks "CLASS"; t = t~left(t~length - 1)~strip; end
  if t~pos(":") > 0 then do
    parse var t name ":" type
    return n~addRow(name~strip, type~strip, "ATTR", marks)
  end
  if t~words >= 2 then return n~addRow(t~word(t~words), t~subWord(1, t~words - 1), "ATTR", marks)
  return n~addRow(t, "", "ATTR", marks)

/* A relation line: A <|-- B : label, with "1" "*" passed over.  .false
   when the line holds no relation. */
::method relation
  expose graph
  use strict arg t
  label = ""
  if t~pos(" : ") > 0 | t~right(1) \== ":" & t~pos(":") > 0 then do
    c = t~lastPos(":")
    label = t~substr(c + 1)~strip~strip("B", '"')
    t = t~left(c - 1)
  end
  words = .array~new
  do w over t~space~makeArray(" ")
    if w~left(1) == '"' & w~right(1) == '"' then iterate   -- a cardinality
    words~append(w)
  end
  if words~items \== 3 then return .false
  a = words[1]; op = words[2]; b = words[3]
  -- relation, and which side it goes from
  table = .array~of("<|-- INHERITS R", "--|> INHERITS L", "<|.. REALIZES R", "..|> REALIZES L",,
          "*-- HAS L", "--* HAS R", "o-- HAS L", "--o HAS R",,
          "--> USES L", "<-- USES R", "..> USES L", "<.. USES R", "-- USES L", ".. USES L")
  rel = ""
  do item over table
    if item~word(1) == op then do
      rel = item~word(2)
      side = item~word(3)
      leave
    end
  end
  if rel == "" then return .false
  na = self~classNode(a); nb = self~classNode(b)
  if side == "L" then e = graph~addEdge(na, nb, label)
  else e = graph~addEdge(nb, na, label)
  e~relation = rel
  e~ends = op
  return .true

::method emit
  use strict arg graph
  out = .array~new
  out~append("classDiagram")
  if graph~direction == "LR" then out~append("    direction LR")
  do n over graph~nodes
    text = n~text
    ann = ""
    if text~left(1) == "«" & text~pos("0a"x) > 0 then do
      parse var text "«" ann "»" "0a"x text
    end
    head = "    class" n~id
    if text \== n~id & text \== "" then head = head || '["' || text~changeStr('"', "'")~changeStr("0a"x, " ") || '"]'
    if n~rows~items == 0 & ann == "" then do
      out~append(head)
      iterate
    end
    out~append(head "{")
    if ann \== "" then out~append("        <<" || ann || ">>")
    do r over n~rows
      v = "+"
      if r~has("PRIVATE") then v = "-"
      if r~has("PROTECTED") then v = "#"
      if r~has("PACKAGE") then v = "~"
      tail = ""
      if r~has("CLASS") then tail = "$"
      if r~has("ABSTRACT") then tail = tail || "*"
      if r~kind == "METHOD" then do
        name = r~name
        if name~pos("(") == 0 then name = name || "()"
        out~append(("        " || v || name r~type)~strip("T") || tail)
      end
      else out~append(("        " || v || (r~type r~name)~strip) || tail)
    end
    out~append("    }")
  end
  do e over graph~edges
    l = ""
    if e~label \== "" then l = " :" e~label
    select
      when e~relation == "INHERITS" then out~append("    " || e~to~id "<|--" e~from~id || l)
      when e~relation == "REALIZES" then out~append("    " || e~from~id "..|>" e~to~id || l)
      when e~relation == "HAS" then do
        op = "*--"
        if e~ends == "o--" | e~ends == "--o" then op = "o--"
        out~append("    " || e~from~id op e~to~id || l)
      end
      when e~relation == "CALLS" then out~append("    " || e~from~id "..>" e~to~id || l)
      otherwise out~append("    " || e~from~id "-->" e~to~id || l)
    end
  end
  .OodFlowOod~lines(graph, out)
  return out

/* OodFlowOod: our own %% ood: lines, which every Mermaid form shares:
   breakpoint, state, at, reads, writes. */
::class OodFlowOod public
::method apply class
  use strict arg graph, t
  verb = t~word(1)~lower
  if verb == "breakpoint" then do i = 2 to t~words
    n = graph~node(t~word(i))
    if n \== .nil then n~breakpoint = .true
  end
  if verb == "state" then do
    n = graph~node(t~word(2))
    if n \== .nil then n~state = t~word(3)~upper
  end
  if verb == "reads" | verb == "writes" then do        -- (v0.4) reads A t.c t.d
    n = graph~node(t~word(2))
    if n \== .nil then do i = 3 to t~words
      n~addTouch(verb~upper, t~word(i))
    end
  end
  if verb == "at" then do
    n = graph~node(t~word(2))
    if n \== .nil & datatype(t~word(3), "N") & datatype(t~word(4), "N") then n~pinAt(t~word(3), t~word(4))
  end

::method lines class
  use strict arg graph, out
  bp = ""
  do n over graph~nodes
    if n~breakpoint then bp = bp n~id
  end
  if bp \== "" then out~append("%% ood: breakpoint" || bp)
  do n over graph~nodes
    if n~state \== "" then out~append("%% ood: state" n~id n~state)
  end
  do n over graph~nodes
    if n~pinned then out~append("%% ood: at" n~id self~place(n~pinX) self~place(n~pinY))
  end
  do n over graph~nodes                 -- (v0.4)
    do t over n~touches
      out~append("%% ood:" t~word(1)~lower n~id t~word(2))
    end
  end
  return out
::method place class                 -- a place to one decimal, without a trailing .0
  use strict arg v
  v = v~format(, 1)
  if v~right(2) == ".0" then v = v~left(v~length - 2)
  return v

::requires "OodFlowModel.cls"
