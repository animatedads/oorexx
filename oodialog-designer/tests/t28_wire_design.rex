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

/* t28_wire_design.rex -- the Wire studio's design, with no dialog: the
   Greeter's structure, events and properties; behaviour drafted from
   Wire's own scaffold, refused by Wire's own draft checks when its entry
   point changes or it holds another directive, refused when it does not
   compile, committed; saved as a .wire file and a behaviour class file and
   read back; then run through Wire's runtime on a recording renderer: a
   Click reaches the committed method, its change reaches the renderer.
   Architecture: Tom Dyer.  Wire's Builder: ChatGPT.  This test: Claude
   (Opus 5.5).

   usage: rexx t28_wire_design.rex PLUGINS   (REXX_PATH as t26)            */
checks = 0; fails = 0
nl = "0a"x
here = filespec("location", .context~package~name)
src = here"../examples/wire/greeter/greeter.wire"
d = .OodWireDesign~fromFile(src)
el = d~elements
call check "the Greeter's elements, in document order, with depths", el~items = 8 & el[1]["LABEL"] == "Window greeter" & el[5]["LABEL"] == "Button greet" & el[5]["DEPTH"] = 2
call check "each kind's events", d~eventsOf("greet") == "Click" & d~eventsOf("name") == "Changed" & d~eventsOf("body") == ""
p = d~propertiesOf("answer")
call check "a Label's properties, the definition's values", p[1][1] == "text" & p[1][2] == "Nobody greeted yet" & p~items = 6
call check "a property set", d~setProperty("greet", "text", "Say hello") == "" & d~propertiesOf("greet")[1][2] == "Say hello" & d~dirty
call check "  refused: a width that is not a number", d~setProperty("greet", "width", "wide")~pos("whole number") > 0
call check "  refused: orientation", d~setProperty("greeter", "width", "500") == "" & d~setProperty("body", "expand", "maybe")~pos("true or false") > 0
dr = d~draft("greet", "Click")
call check "the draft is Wire's scaffold, named for the binding", dr~left(24) == "::method on_greet_Click" || nl & dr~pos("use strict arg event") > 0
call check "  refused by Wire: the entry point changed", d~commit("greet", "Click", "::method other" || nl || "  return 1" || nl) == "WIRE_DRAFT_METHOD_MISMATCH"
call check "  refused by Wire: another directive", d~commit("greet", "Click", "::method on_greet_Click" || nl || "  return 1" || nl || "::class Sneaky" || nl) == "WIRE_DRAFT_EXTRA_DIRECTIVE"
call check "  refused: it does not compile", d~commit("greet", "Click", "::method on_greet_Click" || nl || "  if then" || nl) \== ""
call check "  refused: an event the element does not have", d~commit("answer", "Click", "::method on_answer_Click" || nl) \== "" & \d~bound("answer", "Click")
body = "::method on_greet_Click" || nl || "  use strict arg event" || nl || "  n = event~ui~byId(""name"")~value" || nl || "  if n == .nil then n = """"" || nl || -
  "  event~ui~byId(""answer"")~text = ""Hi"" n~strip" || nl || "  return n" || nl
call check "committed", d~commit("greet", "Click", body) == "" & d~bound("greet", "Click") & d~draft("greet", "Click") == body
call check "  the session holds it as Wire's spec; the design keeps its source", d~session~bindingSpecs[1]~method == "on_greet_Click" & d~session~bindingSpecs[1]~source == "greet" & d~source("greet", "Click") == body
-- Wire's commitBehaviourDraft: reported, not counted (see OodWireDesign.cls)
signal on syntax name commitBroken
ws = .WireBuilderSession~new; ws~selectElement("greet")~selectEvent("Click")
wd = ws~newBehaviourDraft("X", "on_greet_Click"); ws~acceptEditorSource(wd, body); ws~commitBehaviourDraft("probe", wd)
say "  note: Wire's commitBehaviourDraft works now: OodWireDesign can use it"
signal commitDone
commitBroken:
say "  note: Wire's commitBehaviourDraft still fails:" condition("O")~at("MESSAGE")
commitDone:
signal off syntax
call check "  a second commit replaces it", d~commit("greet", "Click", body~changeStr("Hi", "Hello")) == "" & d~bindings~items = 1
-- saved and read back
tmp = here"t27_tmp"
call SysMkDir tmp
out = d~save(tmp"/greeter.wire")
call check "saved: the .wire file and the behaviour class beside it", .stream~new(tmp"/greeter.wire")~query("exists") \== "" & .stream~new(tmp"/greeter_behaviour.cls")~query("exists") \== ""
b = d~behaviourSource
call check "  the class file: a wire.bind line, the class, the method", b~pos("-- wire.bind greet.Click greet Click on_greet_Click") > 0 & b~pos("::class GreeterWireBehaviour public") > 0 & b~pos("Hello") > 0
e = .OodWireDesign~fromFile(tmp"/greeter.wire")
call check "  read back: the property, the binding, the source", e~propertiesOf("greet")[1][2] == "Say hello" & e~bound("greet", "Click") & e~draft("greet", "Click")~pos("Hello") > 0 & \e~dirty
-- run on a recording renderer
r = .Recorder~new
app = e~application(r)
s = app~model~element("name")
s~setProperty("value", "Tom")
res = app~wireEvent("greet", "Click")
call check "a Click runs the committed method", res~items = 1 & res[1] == "Tom"
call check "  its change reaches the model and the renderer", app~model~elementProperty("answer", "text") == "Hello Tom" & r~props[r~props~items]~subword(2) == "text Hello Tom"
call check "a preview's list sources are synthetic", .OodWireDesign~fromFile(here"../examples/wire/mailreader/mailreader.xml")~previewSources~items = 2
call SysFileDelete tmp"/greeter.wire"; call SysFileDelete tmp"/greeter_behaviour.cls"; call SysRmDir tmp

say "t28_wire_design:" checks - fails "of" checks "checks passed"
return fails <> 0

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do; say "  FAIL" label; fails += 1; end
  return

::class Recorder
::attribute props
::method init
  self~props = .array~new
::method create
  return ""
::method setProperty
  use arg h, key, value
  self~props~append(h key value)
  return ""
::method setDispatch
  return ""
::method bindList
  return ""
::method showListRange
  return ""

::requires "OodWireDesign.cls"
::requires "WireBuilderSession.cls"
