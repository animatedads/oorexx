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

/* t59_designcompare.rex -- (v0.102) two designs compared control by control
   (OodDesignCompare.cls).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x
a = .OodDesign~new("F"); b1 = a~addControl("PUSHBUTTON", 10, 10); t1 = a~addControl("EDIT", 10, 40); c1 = a~addControl("CHECKBOX", 10, 60)
a~setEventCode(b1, "CLICKED", "say 1"); a~setMethod("m", "return 1"); a~setVar("v", "0")
b = copied(a)
c = .OodDesignCompare~new(a, b)
call ok "a copy: the same", c~same c~marks(1)~items, "1 0"
call change "a property", "b~setProp(t1, 'text', 'Ann')", "CONTROL txt1 text: -> Ann"
call change "moved", "b~setGeometry(t1, 12, 40, b~control(t1)~w, b~control(t1)~h)", "PLACE txt1 PLACE: 10 40 -> 12 40"
call change "a name", "b~setProp(b1, 'name', 'btnGo')", "CONTROL btn1 -> btnGo NAME: btn1 -> btnGo; EVENTNAME"
call change "gone", "b~removeControl(c1)", "CONTROL chk1 THERE: CHECKBOX -> -"
call change "new", "x = b~addControl('LISTBOX', 90, 10)", "CONTROL lst1 THERE: - -> LISTBOX"
call change "another in its place is no renamed one", "b~removeControl(c1); x = b~addControl('LISTBOX', 10, 60)", "CONTROL chk1 THERE: CHECKBOX -> -; CONTROL lst1 THERE: - -> LISTBOX"
call change "an event's code", "b~setEventCode(b1, 'CLICKED', 'say 2')", "EVENT btn1.CLICKED CODE"
call change "a method's, one gone, one new", "b~setMethod('m', ''); b~setMethod('k', 'return 2')", "METHOD m THERE; METHOD k THERE"
call change "the form", "b~setProp('form', 'title', 'X')", "FORM form title: My Dialog -> X"
call change "a variable, a library", "b~setVar('v', '1'); b~addRequire('x.cls')", "VARIABLE v VALUE: 0 -> 1; REQUIRES form REQUIRES: -> x.cls"
call change "a language", "b~setLanguages('en de')", "TEXTS"
b = copied(a); b~removeControl(c1); b~setGeometry(t1, 12, 40, 80, 12); b~setEventCode(b1, "CLICKED", "say 2"); x = b~addControl("LISTBOX", 90, 10)
c = .OodDesignCompare~new(a, b)
call ok "the frames on the two forms", marks(c, 1) "|" marks(c, 2), "BTN1 CHANGED CHK1 LEFT TXT1 MOVED | BTN1 CHANGED LST1 RIGHT TXT1 MOVED"

/* at random: a changed design is never called the same, and its copy always */
bad = 0; missed = 0
kinds = "PUSHBUTTON EDIT CHECKBOX LISTBOX COMBOBOX STATIC TAB TIMER MENUITEM"
do round = 1 to 120
  a = .OodDesign~new("R")
  do random(2, 6); a~addControl(kinds~word(random(1, 9)), random(0, 90), random(0, 90)); end
  b = copied(a)
  if \.OodDesignCompare~new(a, b)~same then bad += 1
  n = b~controls[random(1, b~controls~items)]
  select case random(1, 7)
    when 1 then b~removeControl(n~name)
    when 2 then b~addControl("EDIT", 5, 5)
    when 3 then b~setProp(n~name, "name", "zz")
    when 4 then b~setMethod("zap", "return" round)
    when 5 then b~setProp("form", "w", 333)
    when 6 then b~setEventCode("form", "INIT", "say" round)
    otherwise b~setVar("vv", round)
  end
  c = .OodDesignCompare~new(a, b)
  if c~same then missed += 1
  do e over c~entries; if e~kind == "OTHER" then missed += 1; end
end
call ok "120 designs: a copy is the same", bad, 0
call ok "  a change is found, and named", missed, 0
say "t59_designcompare:" (.t.n - .t.bad) "of" .t.n "checks passed"
return .t.bad > 0
change:
  parse arg what, how, want
  b = copied(a)
  interpret how
  c = .OodDesignCompare~new(a, b)
  s = ""
  do e over c~entries
    if e~kind == "EVENT" & e~what \== "CODE" & e~what \== "THERE" then iterate
    if e~kind == "TEXTS" then s = s"; TEXTS"
    else s = s";" e~string
  end
  if want~pos("; EVENTNAME") > 0 then want = want~changeStr("; EVENTNAME", "")
  call ok what, s~substr(3)~space, want~space
  return
::routine copied
  use strict arg d
  return .OodDesign~fromSource(d~generate)
::routine marks
  use strict arg c, side
  m = c~marks(side); s = ""
  do k over m~allIndexes~sort; s = s k m[k]; end
  return s~strip
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad = .t.bad + 1
  say "  FAIL" what; say "       got: " got; say "       want:" want
::requires "OodDesignCompare.cls"
