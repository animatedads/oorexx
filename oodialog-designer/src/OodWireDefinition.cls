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

/* OodWireDefinition.cls -- a Wire Direct UI definition (WIRE-DIRECT/0.1) in
   ooRexx: read from its two forms, .wire and XML, written back to either,
   and loaded into a renderer exactly as Wire Direct Linux's C loader
   (src/wire_ui_loader.c, dev45) loads it into the GTK renderer.  No dialog
   here: the ooDialog renderer is OodWireRenderer.cls.
   Architecture: Tom Dyer.  Wire Direct Linux (the format, the loader this
   follows, the renderer contract): ChatGPT.  This port: Claude (Opus 5.5).

   The kinds: Window Stack Split Label Button TextInput Scroll VirtualList
   Document.  A node: KIND, ID ("" if none), PROPS (an .array of
   .array(key, value) in the order written), CHILDREN.
     .OodWireDefinition~fromText(text, form)  form "wire" or "xml" ("" : by
                                the text: XML starts with "<")
     .OodWireDefinition~fromFile(path)        the form by its type (.xml)
     ~root  ~nodes (all, in document order)  ~byId(id)  ~prop(node, key)
     ~toWire  ~toXml                          the text in either form
     ~load(renderer, sources, listener)       the C loader's walk: for each
           node, renderer~create(h, kind, parentH); setProperty(h, "id", id);
           the other properties but source, start and count (a renderer may
           answer "ENOTSUP", skipped); for a VirtualList bindList(h, source)
           and showListRange(h, start, count) (count 100 if not given).  The
           listener, if any, hears elementLoaded(id, h, kind) and
           virtualListLoaded(id, h, sourceName, start, count).  Handles are
           1, 2, 3 ... in document order.  Answers the root's handle.
   Errors are raised as syntax 88.900 with a WIRE_ code, as Wire's own
   classes raise them.                                                       */

::class OodWireDefinition public
::attribute root get
::attribute nodes get
::method kinds class
  return "Window Stack Split Label Button TextInput Scroll VirtualList Document"
::method fromFile class
  use strict arg path
  s = .stream~new(path)
  if s~query("exists") == "" then raise syntax 88.900 array("WIRE_DEFINITION_MISSING", path)
  text = s~charIn(1, s~chars)
  s~close
  form = "wire"
  if path~right(4)~caselessEquals(".xml") then form = "xml"
  return self~fromText(text, form)
::method fromText class
  use strict arg text, form = ""
  text = text~changeStr("0d0a"x, "0a"x)
  if form == "" then do
    form = "wire"
    if text~strip("L")~left(1) == "<" then form = "xml"
  end
  d = self~new
  if form == "xml" then d~readXml(text)
  else d~readWire(text)
  return d
::method init
  expose root nodes ids
  root = .nil
  nodes = .array~new
  ids = .directory~new
::method newNode private
  expose root nodes ids
  use strict arg kind, attrs, parent
  if .OodWireDefinition~kinds~wordPos(kind) = 0 then raise syntax 88.900 array("WIRE_KIND_UNKNOWN", kind)
  n = .directory~new
  n["KIND"] = kind; n["ID"] = ""; n["PROPS"] = .array~new; n["CHILDREN"] = .array~new; n["PARENT"] = parent
  do a over attrs
    if a[1] == "id" then n["ID"] = a[2]
    else n["PROPS"]~append(a)
  end
  if n["ID"] \== "" then do
    if ids~hasIndex(n["ID"]) then raise syntax 88.900 array("WIRE_ELEMENT_DUPLICATE", n["ID"])
    ids[n["ID"]] = n
  end
  if parent == .nil then do
    if root \== .nil then raise syntax 88.900 array("WIRE_ROOT_SECOND", kind)
    root = n
  end
  else parent["CHILDREN"]~append(n)
  nodes~append(n)
  return n
::method byId
  expose ids
  use strict arg id
  return ids[id]
::method prop
  use strict arg node, key, default = .nil
  do p over node["PROPS"]
    if p[1] == key then return p[2]
  end
  return default
::method setProp
  use strict arg node, key, value
  do p over node["PROPS"]
    if p[1] == key then do; p[2] = value; return value; end
  end
  node["PROPS"]~append(.array~of(key, value))
  return value
/* key=value pairs as the C loader reads them: blanks and / between them,
   a value quoted with " or ' or running to a blank or > */
::method attrs private
  use strict arg s
  out = .array~new
  i = 1; n = s~length
  do forever
    do while i <= n
      if (" " || "09"x || "/")~pos(s~subchar(i)) = 0 then leave
      i += 1
    end
    if i > n then leave
    if s~subchar(i) == ">" then leave
    k = i
    do while i <= n
      c = s~subchar(i)
      if (" " || "09"x || "=>")~pos(c) > 0 then leave
      i += 1
    end
    key = s~substr(k, i - k)
    do while i <= n & (" " || "09"x)~pos(s~subchar(i)) > 0; i += 1; end
    if s~subchar(i) == "=" then i += 1
    do while i <= n & (" " || "09"x)~pos(s~subchar(i)) > 0; i += 1; end
    q = ""
    if s~subchar(i) == '"' | s~subchar(i) == "'" then do; q = s~subchar(i); i += 1; end
    v = i
    if q \== "" then do
      do while i <= n & s~subchar(i) \== q; i += 1; end
      value = s~substr(v, i - v)
      if i <= n then i += 1
    end
    else do
      do while i <= n & (" " || "09"x || ">")~pos(s~subchar(i)) = 0; i += 1; end
      value = s~substr(v, i - v)
    end
    out~append(.array~of(key, value))
  end
  return out
::method readWire private                 -- two blanks an indent; "Kind id key=value ..."; # a comment
  use strict arg text
  stack = .array~new                       -- .array(depth, node)
  do line over text~makeArray("0a"x)
    p = line~verify(" ")
    if p = 0 then iterate
    rest = line~substr(p)
    if rest~left(1) == "#" then iterate
    depth = (p - 1) % 2
    parse var rest kind rest
    id = ""
    if rest~strip \== "" then do
      first = rest~strip("L")~word(1)
      if first~pos("=") = 0 then do
        id = first
        rest = rest~strip("L")~substr(first~length + 1)
      end
    end
    attrs = self~attrs(rest)
    if id \== "" then attrs~insert(.array~of("id", id), .nil)
    do while stack~items > 0
      if stack[stack~items][1] < depth then leave
      stack~delete(stack~items)
    end
    parent = .nil
    if stack~items > 0 then parent = stack[stack~items][2]
    n = self~newNode(kind, attrs, parent)
    stack~append(.array~of(depth, n))
  end
  if self~root == .nil then raise syntax 88.900 array("WIRE_DEFINITION_EMPTY")
::method readXml private                  -- the C loader's reading: tags, <wire> the wrapper, <? and <! skipped
  use strict arg text
  stack = .array~new
  i = 1
  do forever
    lt = text~pos("<", i)
    if lt = 0 then leave
    gt = text~pos(">", lt)
    if gt = 0 then leave
    tag = text~substr(lt + 1, gt - lt - 1)
    i = gt + 1
    if tag~left(1) == "?" | tag~left(1) == "!" then iterate
    if tag~left(1) == "/" then do
      if stack~items > 0 then stack~delete(stack~items)
      iterate
    end
    selfClosed = tag~right(1) == "/"
    t = tag~strip("L")
    kind = t~word(1)
    if kind~right(1) == "/" then kind = kind~left(kind~length - 1)
    if kind == "wire" then do
      if \selfClosed then stack~append(.nil)
      iterate
    end
    rest = t~substr(t~wordIndex(1) + t~word(1)~length)
    parent = .nil
    if stack~items > 0 then parent = stack[stack~items]
    n = self~newNode(kind, self~attrs(rest), parent)
    if \selfClosed then stack~append(n)
  end
  if self~root == .nil then raise syntax 88.900 array("WIRE_DEFINITION_EMPTY")
::method quoted private                   -- a value written back: quoted if it needs it
  use strict arg v, xml = .false
  if \xml & v \== "" & v~verify(" " || "09"x || "'""=>", "MATCH") = 0 then return v
  if v~pos('"') = 0 then return '"'v'"'
  return "'"v"'"
::method toWire
  expose root
  out = .array~of("# WIRE-DIRECT/0.1 declarative model.")
  self~wireLines(root, 0, out)
  return out~makeString("L", "0a"x) || "0a"x
::method wireLines private
  use strict arg n, depth, out
  line = copies("  ", depth) || n["KIND"]
  if n["ID"] \== "" then line = line n["ID"]
  do p over n["PROPS"]
    line = line p[1]"="self~quoted(p[2])
  end
  out~append(line)
  do c over n["CHILDREN"]
    self~wireLines(c, depth + 1, out)
  end
::method toXml
  expose root
  out = .array~of('<?xml version="1.0"?>', "<wire>")
  self~xmlLines(root, 1, out)
  out~append("</wire>")
  return out~makeString("L", "0a"x) || "0a"x
::method xmlLines private
  use strict arg n, depth, out
  line = copies("  ", depth) || "<" || n["KIND"]
  if n["ID"] \== "" then line = line 'id="'n["ID"]'"'
  do p over n["PROPS"]
    line = line p[1]"="self~quoted(p[2], .true)
  end
  if n["CHILDREN"]~items = 0 then do; out~append(line"/>"); return; end
  out~append(line">")
  do c over n["CHILDREN"]
    self~xmlLines(c, depth + 1, out)
  end
  out~append(copies("  ", depth) || "</" || n["KIND"] || ">")
::method load
  expose root
  use strict arg renderer, sources, listener = .nil
  next = .array~of(1)
  return self~loadNode(root, 0, renderer, sources, listener, next)
::method loadNode private
  use strict arg n, parentH, renderer, sources, listener, next
  h = next[1]; next[1] = h + 1
  renderer~create(h, n["KIND"], parentH)
  if n["ID"] \== "" then do
    renderer~setProperty(h, "id", n["ID"])
    if listener \== .nil then listener~elementLoaded(n["ID"], h, n["KIND"])
  end
  do p over n["PROPS"]
    if "source start count"~wordPos(p[1]) > 0 then iterate
    r = renderer~setProperty(h, p[1], p[2])
    if r == "ENOTSUP" then iterate
  end
  if n["KIND"] == "VirtualList" then do
    sn = self~prop(n, "source", "")
    src = .nil
    if sn \== "" then src = sources[sn]
    if src == .nil then raise syntax 88.900 array("WIRE_LIST_SOURCE_UNKNOWN", sn)
    renderer~bindList(h, src)
    st = self~prop(n, "start", 0)
    ct = self~prop(n, "count", 100)
    if ct = 0 then raise syntax 88.900 array("WIRE_LIST_COUNT_ZERO", n["ID"])
    if listener \== .nil then listener~virtualListLoaded(n["ID"], h, sn, st, ct)
    renderer~showListRange(h, st, ct)
  end
  do c over n["CHILDREN"]
    self~loadNode(c, h, renderer, sources, listener, next)
  end
  return h
