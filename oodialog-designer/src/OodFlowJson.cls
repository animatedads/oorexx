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

/* OodFlowJson.cls -- flow charts from and to JSON, keeping what Mermaid's
   text cannot: each node's and edge's data, places set by hand, weights and
   tiers.  Uses ooRexx's own json.cls.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   The form ("ood-flow/1"):
   {
     "format": "ood-flow/1",
     "title": "Orders", "direction": "TD",
     "nodes": [ { "id": "S", "kind": "START", "text": "Start",
                  "state": "", "breakpoint": false, "fill": "#ffcc00",
                  "at": [120, 40],                 (only when placed by hand)
                  "group": "checks",               (v0.3: the innermost group)
                  "data": { ... } } ],             (only when the data is JSON's kind)
     "groups": [ { "id": "checks", "title": "Checks", "parent": "..." } ],
     "edges": [ { "from": "S", "to": "R", "label": "",
                  "weight": 0.83, "tier": "TESTED", "state": "",
                  "data": { ... } } ]
   }
   v0.4: "diagram": "ER"; a node's "rows": [ { "name", "type", "kind",
   "marks", "state", "body": { a graph, in this same form } } ], its
   "body" and its "touches": [ "READS orders.total" ]; an edge's
   "relation", "fromRow", "toRow" and "ends".
   Only id is needed for a node, and from and to for an edge.  data may be
   any JSON value: a directory, an array, a string or a number; a SLAM's
   output with its concept references, say.  Data of another kind (an object
   of the program's) is not written.
*/

::class OodFlowJson public

::method read class                  -- a graph from JSON text
  use strict arg text
  if text~isA(.Array) then text = text~makeString("L", " ")
  d = .json~new~fromJSON(text)
  return self~new~fromDirectory(d)

::method readFile class
  use strict arg path
  s = .stream~new(path)
  if s~open("READ") \== "READY:" then raise syntax 98.900 array("OodFlowJson: cannot read" path)
  text = s~charIn(1, s~chars)
  s~close
  return self~read(text)

::method write class                 -- a graph as JSON text
  use strict arg graph
  return .json~new~toJSON(self~new~toDirectory(graph))

::method writeFile class
  use strict arg graph, path
  s = .stream~new(path)
  if s~open("WRITE REPLACE") \== "READY:" then raise syntax 98.900 array("OodFlowJson: cannot write" path)
  s~charOut(self~write(graph))
  s~close

::method fromDirectory
  use strict arg d
  g = .OodFlowGraph~new
  if d~hasIndex("diagram") then if d["diagram"] \== .nil then g~diagram = d["diagram"]~upper
  if d~hasIndex("title") then g~title = d["title"]
  if d~hasIndex("direction") then if d["direction"]~upper == "LR" then g~direction = "LR"
  if d~hasIndex("groups") then do gd over d["groups"]          -- (v0.3) outer groups first
    parent = .nil
    if gd~hasIndex("parent") then if gd["parent"] \== .nil then parent = g~group(gd["parent"])
    title = gd["id"]
    if gd~hasIndex("title") then title = gd["title"]
    g~addGroup(gd["id"], title, parent)
  end
  if d~hasIndex("nodes") then do nd over d["nodes"]
    kind = "STEP"
    if nd~hasIndex("kind") then kind = nd["kind"]
    text = nd["id"]
    if nd~hasIndex("text") then text = nd["text"]
    n = g~addNode(nd["id"], kind, text)
    if nd~hasIndex("state") then if nd["state"] \== .nil then n~state = nd["state"]
    if nd~hasIndex("breakpoint") then n~breakpoint = self~truth(nd["breakpoint"])
    if nd~hasIndex("fill") then if nd["fill"] \== .nil then n~fill = .OodFlowMermaid~colourRef(nd["fill"])
    if nd~hasIndex("at") then if nd["at"]~isA(.Array) then n~pinAt(nd["at"][1], nd["at"][2])
    if nd~hasIndex("data") then n~data = nd["data"]
    if nd~hasIndex("group") then if nd["group"] \== .nil then n~group = g~group(nd["group"])
    if nd~hasIndex("rows") then do rd over nd["rows"]           -- (v0.4)
      r = n~addRow(rd["name"], self~field(rd, "type"), self~field(rd, "kind", "COLUMN"), self~field(rd, "marks"))
      r~state = self~field(rd, "state")
      if rd~hasIndex("body") then if rd["body"]~isA(.Directory) | rd["body"]~isA(.StringTable) then r~body = self~fromDirectory(rd["body"])
      if rd~hasIndex("data") then r~data = rd["data"]
    end
    if nd~hasIndex("body") then if nd["body"] \== .nil then n~body = self~fromDirectory(nd["body"])
    if nd~hasIndex("touches") then do t over nd["touches"]
      n~addTouch(t~word(1), t~word(2))
    end
  end
  if d~hasIndex("edges") then do ed over d["edges"]
    label = ""
    if ed~hasIndex("label") then if ed["label"] \== .nil then label = ed["label"]
    e = g~addEdge(ed["from"], ed["to"], label)
    if ed~hasIndex("weight") then if ed["weight"] \== .nil then e~weight = ed["weight"] + 0
    if ed~hasIndex("tier") then if ed["tier"] \== .nil then e~tier = ed["tier"]~upper
    if ed~hasIndex("state") then if ed["state"] \== .nil then e~state = ed["state"]
    if ed~hasIndex("data") then e~data = ed["data"]
    e~relation = self~field(ed, "relation")                     -- (v0.4)
    e~ends = self~field(ed, "ends")
    if self~field(ed, "fromRow") \== "" then e~fromRow = e~from~addRow(ed["fromRow"])
    if self~field(ed, "toRow") \== "" then e~toRow = e~to~addRow(ed["toRow"])
  end
  return g

::method field private               -- a string field, or the default when it is missing or null
  use strict arg d, name, default = ""
  if \d~hasIndex(name) then return default
  if d[name] == .nil then return default
  return d[name]

::method toDirectory
  use strict arg g
  d = .directory~new
  d["format"] = "ood-flow/1"
  if g~diagram \== "FLOW" then d["diagram"] = g~diagram
  d["title"] = g~title
  d["direction"] = g~direction
  if g~groups~items > 0 then do
    groups = .array~new
    do x over g~groups
      gd = .directory~new
      gd["id"] = x~id
      gd["title"] = x~title
      if x~parent \== .nil then gd["parent"] = x~parent~id
      groups~append(gd)
    end
    d["groups"] = groups
  end
  nodes = .array~new
  do n over g~nodes
    nd = .directory~new
    nd["id"] = n~id
    nd["kind"] = n~kind
    nd["text"] = n~text
    if n~state \== "" then nd["state"] = n~state
    if n~breakpoint then nd["breakpoint"] = .true
    if n~fill \== .nil then nd["fill"] = "#" || .OodFlowMermaid~new~hex(n~fill)
    if n~pinned then nd["at"] = .array~of(.OodFlowMermaid~place(n~pinX), .OodFlowMermaid~place(n~pinY))
    if self~jsonable(n~data) then nd["data"] = n~data
    if n~group \== .nil then nd["group"] = n~group~id
    if n~rows~items > 0 then do                                -- (v0.4)
      rows = .array~new
      do r over n~rows
        rd = .directory~new
        rd["name"] = r~name
        if r~type \== "" then rd["type"] = r~type
        rd["kind"] = r~kind
        if r~marks \== "" then rd["marks"] = r~marks
        if r~state \== "" then rd["state"] = r~state
        if r~body \== .nil then rd["body"] = self~toDirectory(r~body)
        if self~jsonable(r~data) then rd["data"] = r~data
        rows~append(rd)
      end
      nd["rows"] = rows
    end
    if n~body \== .nil then nd["body"] = self~toDirectory(n~body)
    if n~touches~items > 0 then nd["touches"] = n~touches~copy
    nodes~append(nd)
  end
  d["nodes"] = nodes
  edges = .array~new
  do e over g~edges
    ed = .directory~new
    ed["from"] = e~from~id
    ed["to"] = e~to~id
    if e~label \== "" then ed["label"] = e~label
    if e~weight \== .nil then ed["weight"] = e~weight + 0
    if e~tier \== "" then ed["tier"] = e~tier
    if e~state \== "" then ed["state"] = e~state
    if self~jsonable(e~data) then ed["data"] = e~data
    if e~relation \== "" then ed["relation"] = e~relation
    if e~ends \== "" then ed["ends"] = e~ends
    if e~fromRow \== .nil then ed["fromRow"] = e~fromRow~name
    if e~toRow \== .nil then ed["toRow"] = e~toRow~name
    edges~append(ed)
  end
  d["edges"] = edges
  return d

::method jsonable private            -- can json.cls write it?
  use strict arg v
  if v == .nil then return .false
  return v~isA(.String) | v~isA(.Directory) | v~isA(.StringTable) | v~isA(.Array)

::method truth private
  use strict arg v
  if v == .nil then return .false
  return v == 1 | v~lower == "true"

::requires "json.cls"
::requires "OodFlowModel.cls"
::requires "OodFlowMermaid.cls"
