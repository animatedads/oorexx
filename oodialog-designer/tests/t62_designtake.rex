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

/* t62_designtake.rex -- (v0.103) a difference between two designs taken over from one
   to the other (OodDesignTake.cls).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
.OodUi~use("")
a = made()
call one "a property", "b~setProp('btn1', 'text', 'Go')", "b~getProp('btn1', 'text')", "OK"
call one "moved", "b~setGeometry('txt1', 50, 41, 60, 12)", "b~control('txt1')~x b~control('txt1')~y", "10 40"
call one "a control that is gone comes back, with its event, its page and its place in the tab order", "b~removeControl('btn1')", "b~controlNames '|' b~getEventCode('btn1', 'CLICKED') '|' b~control('btn1')~id b~getEventThread('btn1', 'CLICKED')", a~controlNames "| say 1 |" a~control("btn1")~id "background"
call one "a new one goes", "x = b~addControl('LISTBOX', 90, 10)", "b~controlNames", a~controlNames
call one "a name, and what says it", "b~renameControl(b~control('btn1'), 'btnGo'); b~setMethod('m', 'self~btnGo~setText(1)')", "b~hasControl('btn1') b~getEventCode('btn1', 'CLICKED')", "1 say 1", "CONTROL"
call one "an event's code", "b~setEventCode('btn1', 'CLICKED', 'say 2')", "b~getEventCode('btn1', 'CLICKED')", "say 1"
call one "an event that is not there", "b~setEventCode('chk1', 'CLICKED', 'say 2')", "b~getEventCode('chk1', 'CLICKED')", ""
call one "its thread", "b~setEventThread('btn1', 'CLICKED', 'ui')", "b~getEventThread('btn1', 'CLICKED')", "background"
call one "a method", "b~setMethod('m', '')", "b~getMethod('m')", "return 1"
call one "a variable", "b~setVar('v', '7')", "b~varNames", "v" || "09"x || "0"
call one "a library", "b~addRequire('x.cls')", "b~requireNames", ""
call one "the form's title", "b~setProp('form', 'title', 'X')", "b~getProp('form', 'title')", "Shop"
call one "the tab order", "c = b~controls; x = c[1]; c~delete(1); c~append(x)", "b~controlNames", a~controlNames
call one "languages and their texts", "b~setLanguages('en de'); b~setString('de', 'btn1.text', 'Los')", "b~languages~items", "0"

b = copied(a); b~setLanguages("en de"); b~setString("de", "btn1.text", "Los"); b~addString("hi", "Hello"); b~setString("de", "hi", "Hallo")
t = .OodDesignTake~new(b, a)
call ok "the languages the other way", t~takeAll("LEFT")[1] t~compared~same a~stringIn("de", "btn1.text") a~stringIn("de", "hi"), "1 1 Los Hallo"
t~undo; call ok "  taken back", a~languages~items, 0

b = copied(a); b~setProp("txt1", "text", "x"); b~setMethod("k", "return 3"); b~removeControl("chk1")
t = .OodDesignTake~new(a, b)
n = t~compared~entries~items
why = t~take(entry(t, "METHOD", "k"), "RIGHT")
call ok "to the left: only the left has changed", why a~getMethod("k") t~changed(1) t~changed(2) (n - t~compared~entries~items), " return 3 1 0 1"
t~kept(1); call ok "  kept", t~changed(1), 0
call ok "  taken back: which side; and it is a change again", t~undo a~getMethod("k") t~changed(1) t~canUndo, "LEFT  1 0"

b = copied(a); b~removeControl("txt1"); x = b~addControl("LISTBOX", 10, 40); b~setProp(x, "name", "txt1")      -- another kind under its name
t = .OodDesignTake~new(a, b)
why = t~take(entry(t, "CONTROL", "txt1", "LEFT"), "LEFT")
call ok "a name that is taken is refused, and nothing is half done", (why \== "") b~controlNames, "1" b~controlNames
r = t~takeAll("LEFT")
call ok "  all of it, in the order it can go", r[2]~items t~compared~same b~control("txt1")~type, "0 1 EDIT"

/* at random: two designs; every difference one at a time, in any order, then all at once: the same design */
bad = 0; notSame = 0; undone = 0
do round = 1 to 60
  call random 1, 2, round
  a = some(); b = changed(copied(a)); c = copied(b)
  t = .OodDesignTake~new(a, b); tries = 0
  do while \t~compared~same & tries < 60
    e = t~compared~entries[random(1, t~compared~entries~items)]; tries += 1
    t~take(e, "LEFT")
  end
  if \t~compared~same then do; bad += 1; say "   " round t~compared~report~makeString("L", "; "); do e over t~compared~entries; say "      " t~take(e, "LEFT"); end; end
  do while t~canUndo; t~undo; end
  if \.OodDesignCompare~new(b, c)~same then undone += 1
  r = t~takeAll("RIGHT")
  if \t~compared~same | \.OodDesignCompare~new(a, c)~same then do; notSame += 1; say "   all" round t~compared~report~makeString("L", "; ") r[2]~makeString("L", "; "); end
end
call ok "at random, one at a time", bad, 0
call ok "  all taken back", undone, 0
call ok "  all at once, the other way", notSame, 0
say "t62_designtake:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0

one: procedure expose a
  use strict arg what, change, look, want, kind = ""
  b = copied(a)
  interpret change
  t = .OodDesignTake~new(a, b)
  if t~compared~entries~items = 0 then do; call ok what": nothing differs", 1, 0; return; end
  why = ""
  if kind \== "" then why = t~take(entry(t, kind, ""), "LEFT")
  else do e over t~compared~entries; why = why || t~take(e, "LEFT"); end
  interpret "got =" look
  call ok what, why || got || t~compared~same + (kind \== ""), want"1"
  return

::routine entry
  use strict arg t, kind, name, only = ""
  do e over t~compared~entries
    if e~kind \== kind then iterate
    if name \== "" & \e~name~caselessEquals(name) then iterate
    if only == "LEFT" & e~right \== .nil then iterate
    return e
  end
  return .nil
::routine made
  d = .OodDesign~new("Shop"); d~setProp("form", "title", "Shop")
  x = d~addControl("TAB", 5, 5)
  b = d~addControl("PUSHBUTTON", 10, 20); d~setProp(b, "text", "OK"); d~setProp(b, "page", x":1"); d~setEventCode(b, "CLICKED", "say 1"); d~setEventThread(b, "CLICKED", "background")
  d~addControl("EDIT", 10, 40); d~addControl("CHECKBOX", 10, 60)
  d~setMethod("m", "return 1"); d~setVar("v", "0")
  return copied(d)
::routine some
  d = .OodDesign~new("R")
  do random(2, 7); d~addControl("PUSHBUTTON EDIT CHECKBOX LISTBOX COMBOBOX STATIC TAB TIMER MENUITEM"~word(random(1, 9)), random(0, 150), random(0, 90)); end
  do random(0, 3); call change d; end
  return copied(d)
::routine changed
  use strict arg d
  do random(1, 6); call change d; end
  return copied(d)
::routine change
  use strict arg d
  signal on syntax name not
  n = d~controls~items
  c = .nil; if n > 0 then c = d~controls~allItems[random(1, n)]
  k = random(1, 14)
  select
    when k = 1 then d~addControl("PUSHBUTTON EDIT CHECKBOX LISTBOX STATIC TAB MENUITEM"~word(random(1, 7)), random(0, 150), random(0, 90))
    when c == .nil then nop
    when k = 2 then d~removeControl(c~name)
    when k = 3 then d~setProp(c~name, "text", "T"random(1, 99))
    when k = 4 then d~setGeometry(c~name, random(0, 99), random(0, 90), random(10, 90), random(10, 30))
    when k = 5 then d~renameControl(c, "n"random(1, 999))
    when k = 6 then d~setEventCode(c~name, d~eventNames(c~name)~word(1), "say" random(1, 99))
    when k = 7 then d~setEventCode(c~name, d~eventNames(c~name)~word(1), "")
    when k = 8 then d~setMethod("m"random(1, 3), "return" random(1, 99))
    when k = 9 then d~setMethod("m"random(1, 3), "")
    when k = 10 then d~setVar("v"random(1, 3), random(1, 99))
    when k = 11 then do; x = d~controls~allItems; d~controls~empty; d~controls~appendAll(x~section(2))~append(x[1]); end
    when k = 12 then d~setLanguages("en de"~subWord(1, random(0, 2)))
    when k = 13 then d~setString("de", c~name".text", "D"random(1, 9))
    otherwise do; t = .nil; do x over d~controls; if x~type == "TAB" then t = x; end; if t \== .nil & t \== c then d~setProp(c~name, "page", t~name":1"); end
  end
not:
  return 0
::routine copied
  use strict arg d
  return .OodDesign~fromSource(d~generate)
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad = .t.bad + 1
  say "  FAIL" what; say "       got: " got; say "       want:" want
::requires "OodDesignTake.cls"
