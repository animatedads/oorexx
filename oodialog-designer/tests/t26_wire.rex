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

/* t26_wire.rex -- Wire Direct Linux in the designer, with no dialog: the
   definition read from both forms and written back; loaded into a renderer
   exactly as the C loader loads it into GTK (a recording renderer stands in
   for OodWireRenderer here); and the composition with Wire's own ooRexx
   runtime from the estate package wire_direct_linux: a selection reaches
   the behaviour bound as the Builder binds, the behaviour's change reaches
   the renderer through the model's projection, and RangeRequested is
   answered by the window authority at the declared resident count.
   Architecture: Tom Dyer.  Wire Direct Linux: ChatGPT.  This test: Claude
   (Opus 5.5).

   usage: rexx t26_wire.rex PLUGINS   (REXX_PATH: src, tests, the laid-out
            plugins/wire and its estate path, examples/wire/mailreader)          */
checks = 0; fails = 0
nl = "0a"x
here = filespec("location", .context~package~name)
mr = here"../examples/wire/mailreader/"
x = .OodWireDefinition~fromFile(mr"mailreader.xml")
w = .OodWireDefinition~fromFile(mr"mailreader.wire")
call check "both forms: 15 elements, the same tree", x~nodes~items = 15 & x~toWire == w~toWire & x~toXml == w~toXml
call check "the root, an id, a property", x~root["KIND"] == "Window" & x~byId("messages")["KIND"] == "VirtualList" & x~prop(x~byId("messages"), "count") == "100"
call check "written back and read again: the same", .OodWireDefinition~fromText(x~toWire)~toXml == x~toXml & .OodWireDefinition~fromText(x~toXml)~toWire == x~toWire
call check "the .wire form keeps the C loader's syntax", x~toWire~pos("  Split main orientation=horizontal position=260") > 0
call refuses "an unknown kind refused", ".OodWireDefinition~fromText('Window w' || '0a'x || '  Widget z')", "WIRE_KIND_UNKNOWN"
call refuses "a duplicate id refused", ".OodWireDefinition~fromText('Window w' || '0a'x || '  Label a' || '0a'x || '  Label a')", "WIRE_ELEMENT_DUPLICATE"

-- the C loader's walk, through a recording renderer
r = .Recorder~new
sources = .directory~new
sources["folders"] = .OodWireSyntheticRows~new(12, "folder")
sources["messages"] = .OodWireSyntheticRows~new(200000, "message")
app = .OodWireApp~new(x, sources, r)
app~behaviour("mail", .MailReaderBehaviour~new)
root = app~load
call check "handles 1..15 in document order, parents as written", root = 1 & r~created~items = 15 & r~created[2] == "2 Split 1" & r~created[6] == "6 VirtualList 5" & r~created[15] == "15 Document 14"
call check "id first, then the properties but source/start/count", firstProp(r~props, 2) == "2 id main" & firstProp(r~props, 1) == "1 id mailreader" & r~props~hasItem("6 id folders") & \r~props~hasItem("6 count 12")
call check "a virtual list: bound, then its declared window shown", r~lists~hasItem("bind 6") & r~lists~hasItem("show 6 0 12") & r~lists~hasItem("show 11 0 100")
call check "the model holds every element with an id", app~model~element("message") \== .nil & app~model~elementProperty("message", "value") == "Select a message"
-- a message chosen: Wire's own WireMailReaderBehaviour (ChatGPT's), unchanged
target = .WireElementTarget~new(app~model~ui, "message")
selection = .WireSelectionProjection~new(.MailReaderDemoResolver~new, target, "value")
app~behaviour("mailreader", .WireMailReaderBehaviour~new(.WireEventSubjectProjection~new("identity"), selection))
app~bind("show-message", "messages", "SelectionChanged", "mailreader", "selectionChanged")
res = app~wireEvent("messages", "SelectionChanged", "identity", "message:199999")
call check "SelectionChanged reaches Wire's MailReader behaviour, bound as the Builder binds", res~items = 1 & res[1]~isA(.WireSubjectRef) & res[1]~value == "message:199999"
call check "  the behaviour's change: in the model, and projected to the renderer", app~model~elementProperty("message", "value")~pos("message:199999") > 0 & r~props[r~props~items]~word(2) == "value" & r~props[r~props~items]~word(1) = 15
r~lists~empty
app~wireEvent("messages", "RangeRequested", "start", 105)
call check "RangeRequested: the window authority shows 100 from 105", r~lists~hasItem("show 11 105 100") & app~ranges[1] == "messages 105 100"
call check "an event with no binding does nothing", app~wireEvent("folders", "SelectionChanged", "identity", "folder:3")~items = 0
call check "an invalid selection detail is refused by Wire's port", app~wireEvent("messages", "SelectionChanged", "identity", "")~items = 0
call check "the session kept the Builder's symbolic spec", app~session~bindingSpecs[1]~source == "messages" & app~session~bindingSpecs[1]~method == "selectionChanged"
s = .OodWireSyntheticRows~new(200000, "message")~range(199998, 5)
call check "the synthetic source: bounded at the end, stable identities", s~items = 2 & s[2]["STABLE"] == "message:199999"

-- the wire plugin, as the designer's plugin host makes it
wp = .WirePlugin~new("wire")
call check "the wire plugin provides wire", wp~provides == "wire"
ps = wp~previewSources(wp~definition(mr"mailreader.wire"))
call check "  a preview: every list's source, on synthetic rows", ps~items = 2 & ps["messages"]~count = 1000 & ps["folders"]~range(0, 1)[1]["STABLE"] == "folders:0"
gp = wp~application(here"../examples/wire/greeter/greeter.wire", .directory~new, .Recorder~new)
call check "  an application, loaded: the Greeter's elements in the model", gp~model~element("greet") \== .nil & gp~model~elementProperty("answer", "text") == "Nobody greeted yet"

say "t26_wire:" checks - fails "of" checks "checks passed"
return fails <> 0

firstProp:
  use arg list, h
  do p over list
    if p~word(1) = h then return p
  end
  return ""

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do; say "  FAIL" label; fails += 1; end
  return
refuses:
  use arg label, code, want
  checks += 1
  signal on syntax name refused
  interpret "probe =" code
  say "  FAIL" label "(not refused)"; fails += 1
  return
refused:
  m = condition("O")~at("ADDITIONAL")
  got = ""
  if m \== .nil then got = m~makeString("L", " ")
  if got~pos(want) > 0 then say "  ok  " label
  else do; say "  FAIL" label "(" got ")"; fails += 1; end
  return

/* A renderer that records what it is told (the C TestRenderer's part). */
::class Recorder
::attribute created
::attribute props
::attribute lists
::method init
  self~created = .array~new; self~props = .array~new; self~lists = .array~new
::method create
  use arg h, kind, parent
  self~created~append(h kind parent)
  return ""
::method setProperty
  use arg h, key, value
  self~props~append(h key value)
  return ""
::method setDispatch
  return ""
::method bindList
  use arg h, src
  self~lists~append("bind" h)
::method showListRange
  use arg h, start, count
  self~lists~append("show" h start count)

::requires "OodWireApp.cls"
::requires "MailReaderBehaviour.cls"
::requires "WireMailReaderBehaviour.cls"
::requires "WireSelectionProjection.cls"
::requires "WireEventSubjectProjection.cls"
::requires "WireElementTarget.cls"
::requires "WireSubjectRef.cls"
::requires "WirePlugin.cls"
