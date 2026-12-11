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

/* t13_assist.rex -- OodRichEdit's pluggable completion and hover, without a
   dialog: the ooRexx provider (classes after a dot, members after a tilde,
   by what the receiver is), hover providers, and the triggers that open the
   list while typing.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t13_assist.rex          (REXX_PATH: src)                     */
checks = 0
fails = 0
nl = "0a"x
rexx = .OodRexxLanguage~new
broker = .OodAssistBroker~new
broker~add(.OodRexxCompletion~new)

-- 1. after a dot: classes
b = .OodTextBuffer~new("This = .stri")
p = broker~propose(broker~request(b, b~length + 1, rexx))
call check ".stri: String and StringTable, built-in", texts(p) == "String StringTable" & p[1]~detail == "built-in class" & p[1]~kind == "CLASS"
call check "  the list shows the dot, the text replaces only 'stri'", p[1]~label == ".String" & b~substr(p[1]~replaceStart, p[1]~replaceEnd) == "stri"
broker~accept(b, p[1])
call check "  accepted: This = .String", b~text == "This = .String"
-- 2. after a tilde: what the receiver understands
b~replace(b~length + 1, b~length + 1, "~n")
p = broker~propose(broker~request(b, b~length + 1, rexx))
call check ".String~n: new, from the class object's own methods", texts(p)~wordPos("new") > 0 & p[1]~kind == "METHOD"
broker~accept(b, p[texts(p)~wordPos("new")])
call check "  accepted: This = .String~new", b~text == "This = .String~new"
b = .OodTextBuffer~new("x = .Array~new" || nl || "x~app")
p = broker~propose(broker~request(b, b~length + 1, rexx))
call check "x~app, x = .Array~new above: append and appendAll, with a signature", texts(p) == "append appendAll" & p[1]~detail == "append(item)"
b = .OodTextBuffer~new("say 'abc'~le")
p = broker~propose(broker~request(b, b~length + 1, rexx))
call check "'abc'~le: left, length", texts(p) == "left length" & p[1]~detail == "left(length [, pad])" & p[2]~detail == "length()"
b = .OodTextBuffer~new("n = 'a b c'~words~ri")
p = broker~propose(broker~request(b, b~length + 1, rexx))
call check "'a b c'~words~ri: words answers a number, a String: right", texts(p) == "right"
b = .OodTextBuffer~new("y = unknownThing~")
call check "an unknown receiver: nothing (no guessing)", broker~propose(broker~request(b, b~length + 1, rexx))~items = 0
b = .OodTextBuffer~new("total = 1.")
call check "a dot after a number: no classes", broker~propose(broker~request(b, b~length + 1, rexx))~items = 0
-- 3. classes and methods written in the text
src = "f = .Fred~new" || nl || "f~b" || nl || "::class Fred subclass Object" || nl || -
      "::method bark" || nl || "  use strict arg times = 1" || nl || "  return 'woof'" || nl || -
      "::method sit class" || nl || "  return 0" || nl || "::method wag" || nl || "  self~"
b = .OodTextBuffer~new(src)
p = broker~propose(broker~request(b, b~offsetOf(2, 4), rexx))
call check "f~b, f = .Fred~new, Fred in the text: bark(times = 1)", texts(p) == "bark" & p[1]~detail == "bark(times = 1)"
p = broker~propose(broker~request(b, b~length + 1, rexx))
call check "self~ in Fred's method: bark and wag, and Object's methods", texts(p)~wordPos("bark") > 0 & texts(p)~wordPos("wag") > 0 & texts(p)~wordPos("class") > 0 & texts(p)~wordPos("sit") = 0
b2 = .OodTextBuffer~new(src || nl || "::method x" || nl || "  .Fred~")
p = broker~propose(broker~request(b2, b2~length + 1, rexx))
call check ".Fred~: its class method sit, and new from Class", texts(p)~wordPos("sit") > 0 & texts(p)~wordPos("new") > 0 & texts(p)~wordPos("bark") = 0
b3 = .OodTextBuffer~new(src || nl || "::method y" || nl || "  z = .Fr")
p = broker~propose(broker~request(b3, b3~length + 1, rexx))
call check ".Fr: Fred, a class in this text", texts(p)~word(1) == "Fred" & p[1]~detail == "class in this text"
-- 4. classes the host adds
sc = .OodRexxScope~new
sc~addClass(.Gadget)
br = .OodAssistBroker~new; br~add(.OodRexxCompletion~new(sc))
b = .OodTextBuffer~new("g = .Gad")
p = br~propose(br~request(b, b~length + 1, rexx))
call check "a class the host added: .Gad -> its id (GADGET: a ::class name is upper case), from its package", texts(p) == "GADGET" & p[1]~detail~pos("t13_assist") > 0
b = .OodTextBuffer~new("g = .Gadget~new" || nl || "g~sp")
p = br~propose(br~request(b, b~length + 1, rexx))
call check "  its methods, the signature from its source", texts(p) == "spin" & p[1]~detail == "spin(turns, speed = 2)"
-- 5. triggers: typing opens the list only where the provider says
req = broker~request(.OodTextBuffer~new("x = ."), 6, rexx, .false, ".")
call check "typing '.' opens it (a trigger)", .OodRexxCompletion~new~autoFor(req)
req = broker~request(.OodTextBuffer~new("x = ab"), 7, rexx, .false, "b")
call check "  typing a letter does not", \.OodRexxCompletion~new~autoFor(req) & \.OodWordProvider~new~autoFor(req)
call check "  Ctrl+Space always asks", .OodWordProvider~new~autoFor(broker~request(.OodTextBuffer~new("x = ab"), 7, rexx, .true))
-- 6. hover
hv = .OodHoverBroker~new
hv~add(.OodRexxHover~new)
hv~add(.OodFindingHover~new)
b = .OodTextBuffer~new("s = .String~new" || nl || "say 'abc'~left(2)" || nl || "say s")
h = hv~hover(hv~request(b, 6, rexx))
call check "hover on .String: a built-in class and its methods", h~text~pos("class String (built-in)") = 1 & h~text~pos("instance methods") > 0
h = hv~hover(hv~request(b, b~offsetOf(2, 12), rexx))
call check "  on ~left: its signature", h~text == "String~left(length [, pad])"
h = hv~hover(hv~request(b, b~offsetOf(3, 5), rexx))
call check "  on the variable s: an instance of String", h~text == "variable s: an instance of String"
b = .OodTextBuffer~new(src)
h = hv~hover(hv~request(b, 6, rexx))
call check "  on .Fred: in this text, its line, its methods", h~text == "class Fred (in this text, line 3), subclass of Object" || nl || "methods: bark wag"
call check "  on a plain word: nothing", hv~hover(hv~request(.OodTextBuffer~new("hello there"), 3, rexx)) == .nil
f = .OodFinding~new(1, 5, "BLOCK", "TERM", "not to be written")
h = hv~hover(hv~request(.OodTextBuffer~new("hello there"), 3, .OodPlainLanguage~new, .array~of(f)))
call check "  on a finding: its message", h~text == "BLOCK: not to be written"
hv~add(.FailingHover~new)
call check "  a provider that fails says nothing, the others still do", hv~hover(hv~request(b, 6, rexx))~text~pos("class Fred") = 1

-- 7. the editor: the list opens itself, follows the typing, Enter takes it
sf = .StandInSurface~new
px = .StandInProxy~new
ed = .OodEditor~new(sf, px)
call oodUseRexx ed
ed~setText("")
call typeIn ed, px, "This = ."
call check "editor: typing '.' opens the list of classes", ed~proposal \== .nil & ed~proposal~kind == "CLASS"
call check "  the list is drawn: its items' names", sf~texts~hasItem(".Alarm") | sf~texts~hasItem(".Array")
call typeIn ed, px, "stri"
call check "  typing 'stri' narrows it to String, StringTable", texts(ed~proposals) == "String StringTable" & ed~proposalAt = 1
call check "  Down moves to StringTable; Up back", ed~key(40) & ed~proposal~text == "StringTable" & ed~key(38) & ed~proposal~text == "String"
call typeIn ed, px, "0d0a"x
call check "  Enter takes String: This = .String, the list closed", ed~text == "This = .String" & ed~proposal == .nil
call typeIn ed, px, "~"
call check "  '~' opens what the class object understands", ed~proposal \== .nil & ed~proposal~kind == "METHOD"
call typeIn ed, px, "n"
call check "  'n' narrows it to new, nl, null (String's own class methods, from ooRexx itself)", texts(ed~proposals) == "new nl null"
call typeIn ed, px, "09"x
call check "  Tab takes it: This = .String~new (Tom's example)", ed~text == "This = .String~new" & ed~proposal == .nil
call check "  its origin is the provider", ed~buffer~originAt(ed~buffer~length) == "ASSIST:rexx"
call typeIn ed, px, "0d0a"x || "say This~le"
call check "  This~le: This = .String~new above: left, length", texts(ed~proposals) == "left length"
call typeIn ed, px, " "
call check "  a blank closes the list", ed~proposal == .nil
ed~run("backspace")
ed~key(32, .false, .true)
call check "  Ctrl+Space opens it again where it was", texts(ed~proposals) == "left length"
ed~key(27)
call check "  Esc closes it", ed~proposal == .nil
-- typing that outruns the events: one change with several characters
e2 = .OodEditor~new(.StandInSurface~new, .StandInProxy~new)
call oodUseRexx e2
e2~setText("")
e2~proxy~type("y = .stri"); e2~proxyChanged(e2~proxy~text)
call check "one change 'y = .stri': the list opens all the same", texts(e2~proposals) == "String StringTable"
e2~proxy~type("ngT"); e2~proxyChanged(e2~proxy~text)
call check "  'ngT' in one change: it follows, StringTable", texts(e2~proposals) == "StringTable"
e2~proxy~type(" x"); e2~proxyChanged(e2~proxy~text)
call check "  ' x': it closes", e2~proposal == .nil
-- signature help and tooltips
call typeIn ed, px, "ft("
call check "'(' after a method: its signature as a tooltip", ed~tip \== .nil & ed~tip~text == "String~left(length [, pad])"
call check "  drawn: the tooltip's words", sf~texts~hasItem("String~left(length")
call typeIn ed, px, "2)"
call check "  ')' hides it", ed~tip == .nil
ed~moveTo(10)
ed~key(112)
call check "F1 at .String: what the class is", ed~tip~text~pos("class String (built-in)") = 1
ed~moveTo(1)
ed~key(112)
call check "F1 at the very start, on This: the variable, set on its own line", ed~tip \== .nil & ed~tip~text == "variable This: an instance of String"
call check "  and drawn", sf~texts~hasItem("This:")
ed~key(9)
ed~proxy~type("09"x); ed~proxyChanged(ed~proxy~text)
call check "Tab as a key indents once, the proxy's own tab after it let go", ed~buffer~line(1)~left(6) == "  This"
ed~key(90, .false, .true)
xy = ed~view~pointOf(ed~buffer~offsetOf(2, 6))
ed~mouseHover(xy[1] + 2, xy[2] + 2)
call check "the pointer resting on This: the variable's type", ed~tip~text == "variable This: an instance of String"
ed~mouseHover(xy[1] + 2, xy[2] + 200)
call check "  off the text: the tooltip goes", ed~tip == .nil
-- the list by the mouse, and the list in a plain editor
ed~setText("")
call typeIn ed, px, "x = .Arr"
row = ed~view~popupRect
call check "a click on the list's first row takes it", row \== .nil
ed~mouseDown(row[1] + 10, row[2] + 3)
call check "  x = .Array", ed~text == "x = .Array"
plain = .OodEditor~new(.StandInSurface~new, .StandInProxy~new)
p2 = plain~proxy
plain~setText("customer called; ")
plain~run("docEnd")
call typeIn plain, p2, "cus"
call check "a plain editor: typing does not open the word list", plain~proposal == .nil
plain~key(32, .false, .true)
call check "  Ctrl+Space does: customer", texts(plain~proposals) == "customer"

say "t13_assist:" checks - fails "of" checks "checks passed"
return fails <> 0

typeIn: procedure                       -- typing, one character at a time, as the platform delivers it
  use arg ed, px, text
  do i = 1 to text~length
    c = text~substr(i, 1)
    if c == "0d"x then iterate
    if c == "0a"x then c = "0d0a"x
    px~type(c)
    ed~proxyChanged(px~text)
  end
  return

texts: procedure                        -- the proposals' texts, blank-separated
  use arg list
  out = ""
  do p over list
    out = out p~text
  end
  return out~strip

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do
    say "  FAIL" label
    fails += 1
  end
  return

::requires "OodEditModel.cls"
::requires "OodEditLang.cls"
::requires "OodEditAssist.cls"
::requires "OodEditRexx.cls"
::requires "OodRichEdit.cls"
::requires "OodTestStandIns.cls"

-- a class the host knows of, loaded: its method's source gives the signature
::class Gadget public
::method spin
  use strict arg turns, speed = 2
  return turns * speed

::class FailingHover subclass OodHoverProvider
::method hover
  raise syntax 93.900 array("broken")
