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

/* t52_editor.rex -- the editor of the window for many texts (v0.93): one text's
   things out and another's in, typing over, templates and their places, the
   word at the caret, letters' size; then the window's texts without a dialog.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x
p = .StandInProxy~new; ed = .OodEditor~new(.nil, p)

/* one editor, two texts */
ed~setText("one" || nl || "  two" || nl || "three"); ed~lang = .OodRexxLanguage~new
ed~moveTo(4); ed~run("insertText", "X"); ed~run("toggleBookmark"); ed~moveTo(6); ed~run("foldAll")
a = ed~detach
call ok "detached: the editor is empty", ed~text"|"ed~bookmarks~items"|"ed~undoStack~canUndo"|"ed~lang~name, "|0|0|plain"
ed~setText("other"); ed~moveTo(6); ed~run("insertText", "!")
b = ed~detach
ed~attach(a)
call ok "the first again: text, mark, language", ed~text~left(5)"|"ed~bookmarks[1]"|"ed~lang~name, "oneX" || nl"|1|rexx"
ed~undoStep
call ok "  its own undo", ed~text~left(4), "one" || nl
x = ed~detach; ed~attach(b)
call ok "the second, and its undo", ed~text, "other!"
ed~undoStep; call ok "  back", ed~text, "other"
ed~setText("fresh"); call ok "a listener is told of the text shown", ed~buffer~lineCount, 1

/* typing over */
ed~setText("abcdef" || nl || "x"); ed~moveTo(2)
ed~run("toggleOverwrite"); call type ed, p, "XY"
call ok "over", ed~text~makeArray(nl)[1], "aXYdef"
ed~moveTo(6); ed~after; call type ed, p, "1234"
call ok "  not past the line's end", ed~text, "aXYde1234" || nl || "x"
ed~run("toggleOverwrite"); ed~moveTo(1); ed~after; call type ed, p, "-"
call ok "  off again", ed~text~left(4), "-aXY"

/* templates */
t = .OodTemplates~new
call ok "a template's text", t~named("do", "rexx")~filled("  ")[1], "do i = 1 to n" || nl || "    " || nl || "  end"
call ok "  not for another language", t~named("do", "json") == .nil, 1
ed~templates = t; ed~lang = .OodRexxLanguage~new
ed~setText("  do"); ed~moveTo(5); ed~run("tab")
call ok "its name and Tab", ed~text, "  do i = 1 to n" || nl || "    " || nl || "  end"
call ok "  the first place selected", ed~selectedText, "i"
ed~run("insertText", "row"); ed~run("tab")
call ok "  filled, the next", ed~selectedText, "n"
ed~run("untab"); call ok "  back", ed~selectedText, "row"
ed~run("tab"); ed~run("insertText", "9"); ed~run("tab"); ed~run("insertText", "say row")
call ok "  all of it", ed~text, "  do row = 1 to 9" || nl || "    say row" || nl || "  end"
call ok "  no place is left", ed~places~items, 0
ed~run("tab"); call ok "  Tab is Tab again", ed~text~contains("say row ") | ed~text~contains("say row  "), 1
ed~setText("class"); ed~moveTo(6); ed~run("tab"); ed~run("insertText", "Shop"); ed~run("tab"); ed~run("insertText", "name"); ed~run("tab")
call ok "the same number, the same words", ed~text~makeArray(nl)~section(1, 5)~makeString("L", "/"), -
  "::class Shop public/::attribute name get/::method init/  expose name/  use strict arg name"
ed~undoStep
ed~setText("say if"); ed~moveTo(7); ed~run("tab"); call ok "not in the middle of a line", ed~text~left(6) ed~buffer~lineCount ed~places~items, "say if 1 0"
ed~setText("sel"); ed~moveTo(4); ed~run("assist")
k = ""; do q over ed~proposals; k = k q~kind":"q~text; end
call ok "in the list", k~contains("TEMPLATE:select"), 1
t~read("== do [rexx] : mine" || nl || "do forever" || nl || "  ${0}" || nl || "end")
call ok "a person's own replaces ours", t~named("do", "rexx")~about, "mine"
ed~setText("do"); ed~moveTo(3); ed~run("tab"); ed~moveTo(1)
call ok "the caret gone from it: done", ed~places~items, 0

/* a tab typed ahead: its character comes before its key; once is enough */
ed~setText(""); ed~lang = .OodPlainLanguage~new; ed~after
p~type("09"x); ed~proxyChanged(p~getText); x = ed~key(9)
call ok "a tab before its key is one tab", ed~text~length x, "2 1"
p~type("ab" || "09"x); ed~proxyChanged(p~getText); x = ed~key(9)
call ok "  letters and a tab in one change", ed~text, "  ab  "
ed~setText("  ")
x = ed~key(9); call ok "  the next key is another", ed~text~length, 4

/* letters typed while a template is put in go to its first place */
ed~lang = .OodRexxLanguage~new; ed~setText(""); ed~after
p~type("while"); ed~proxyChanged(p~getText)
q = .Slow~new(p, "x > 1"); ed~proxy = q
x = ed~key(9)
call ok "typed ahead of the screen", ed~text~makeArray(nl)[1], "do while x > 1"
q~type("0"); ed~proxyChanged(q~getText)
call ok "  and on", ed~text~makeArray(nl)[1], "do while x > 10"
ed~proxy = p; ed~setText(""); ed~after(.true)

/* typed straight after a key that moves the caret (v0.110: it was wiped) */
do late over .array~of("x", "xy", "日", "a"nl"b")
  ed~setText("one"nl"two"); ed~moveTo(1); ed~after
  p~type("ä"); ed~proxyChanged(p~getText)
  p~type(late)                            -- in the field already, its CHANGE not yet handled
  ed~run("docend"); ed~proxyChanged(p~getText)
  call ok "typed right after Ctrl+End:" late~changeStr(nl, "|"), ed~text~changeStr("0d0a"x, nl), "äone"nl"two"late
  p~type("z"); ed~proxyChanged(p~getText)
  call ok "  and on", ed~text~changeStr("0d0a"x, nl), "äone"nl"two"late"z"
end
ed~setText("one two"); ed~moveTo(1); ed~after
p~type("x"); ed~proxyChanged(p~getText)
p~type("y")
ed~run("selectwordright"); ed~proxyChanged(p~getText)
call ok "typed right after a key that selects: in its place", ed~text, "xytwo"
ed~lang = .OodRexxLanguage~new; ed~setText(""); ed~after(.true)

/* the word at the caret */
ed~markSame = .true
ed~setText("total = total + x.total"); ed~moveTo(3); ed~after(.false)
call ok "the word marked", ed~sameWord, "total"
ed~moveTo(17); ed~run("right"); call ok "  one letter is no word", ed~sameWord~length \= 1, 1
l = .Told~new; ed~listener = l
ed~run("left"); call ok "the host hears of the caret", l~what~contains("CARET"), 1
ed~select(1, 6); ed~key(67, .false, .true)
call ok "  and of a copy", l~what~contains("COPY"), 1

/* the desk: many texts, no window */
d = .File~new(.File~temporaryPath~string || "/t52" || random(1, 999999))~absolutePath
.File~new(d)~makeDirs
call put d"/a.rex", "::routine one" || nl || "  return two(1)" || nl
call put d"/b.rex", "::routine two" || "0d0a"x || "  use arg x" || "0d0a"x || "  return x"
call put d"/c.md", "# Top" || nl || "```" || nl || "# no" || nl || "```" || nl || "## Under"
call put d"/d.py", "class A:" || nl || "    def f(self):" || nl || "        return 1"
ed = .OodEditor~new(.nil, .StandInProxy~new)
k = .OodEditDesk~new(ed, d"/kept")
ta = k~open(.OodFilePlace~new(d"/a.rex")); tb = k~open(.OodFilePlace~new(d"/b.rex"))
call ok "two open, the second shown", k~texts~items k~at ed~lang~name tb~crlf ta~crlf, "2 2 rexx 1 0"
x = k~open(.OodFilePlace~new(d"/../"filespec("name", d)"/a.rex"))
call ok "opened again by another name: the same", x == ta & k~texts~items = 2 & k~at = 1, 1
ed~moveTo(1); ed~run("insertText", "-- new" || nl)
call ok "changed, and its tab says so", ta~title k~unsaved~items, "*a.rex 1"
k~show(2); call ok "the other is not", tb~title ed~text~left(13), "b.rex ::routine two"
call ok "a text behind is as it is now", ta~text~left(6), "-- new"
f = .OodFindFiles~new(k~searchPlaces, .OodSearchOptions~new("two", "deux"))
call ok "found in what is open, saved or not", f~hits~items, 2
r = f~replace
call ok "replaced in both, in no file yet", r[1] ta~text~contains("deux(1)") tb~text~contains("routine deux") oodReadFile(d"/a.rex")~contains("deux"), "2 1 1 0"
call ok "  the text shown is still shown", k~at, 2
k~show(1); ed~undoStep; call ok "  one undo in each", ta~text~contains("two(1)") tb~text~contains("deux"), "1 1"
call ok "saved with its own line ends", k~save(2)"|"oodReadFile(d"/b.rex")~contains("routine deux" || "0d0a"x), "|1"
call ok "  not changed any more", tb~isChanged, 0
call put d"/b.rex", "somebody else"
call ok "written by somebody else: seen", k~changedOutside(tb), 1
k~reload(2); call ok "  read again", tb~text tb~isChanged, "somebody else 0"
call ok "names of a Rexx text", rowsOf(k, "NAMES"), "one:routine"
k~open(.OodFilePlace~new(d"/c.md")); call ok "  of a Markdown text", rowsOf(k, "NAMES"), "Top:h1   Under:h2"
k~open(.OodFilePlace~new(d"/d.py")); call ok "  of a Python text", ed~lang~name rowsOf(k, "NAMES"), "python A:class   f:method"
ed~toggleBookmark(2); k~show(1); ed~toggleBookmark(1)
call ok "bookmarks of all texts", rowsOf(k, "MARKS"), "-- new:a.rex 1 def f(self)::d.py 2"
k~keepClip("one"); k~keepClip("two"); k~keepClip("one")
call ok "copied, the last first, once each", rowsOf(k, "CLIPS"), "one:3 two:3"
k~keepMacro("m", .OodEditMacro~new("down" || nl || "type 41"))
call ok "macros kept", k~keepMacros k~macrosText~makeArray(nl)[1], "1 == m"
s = k~sessionText(.array~of("size 12"))
k2 = .OodEditDesk~new(.OodEditor~new(.nil, .StandInProxy~new), d"/kept")
o = k2~restore(s)
call ok "the session again", o[1] k2~texts~items k2~current~label~right(5) k2~editor~bookmarks[1] k2~macroNamed("m")~steps~items, "size 12 4 a.rex 1 2"
k~show(4); k~close(4); call ok "closed: the next one shown", k~texts~items k~at k~recent~items, "3 3 2"
k~close(1); call ok "  one before it closed", k~at k~current~label~right(4), "2 c.md"
n = k~newText("x"); call ok "a new one", n~title (k~save(k~at) \== ""), "*"n~label 1
call ok "  saved as", k~saveAs(k~at, d"/new.sql") ed~lang~name n~title ed~text, " sql new.sql x"
call ok "    undo is still there", ed~undoStack~canUndo, 1
call put d"/e.bin", "00"x; n = k~open(.OodFilePlace~new(d"/e.bin")); call ok "a file that is no text is open as bytes (v0.105)", n~isBytes k~texts~items, "1 4"
k~close(k~at)
do f over .array~of("/a.rex", "/b.rex", "/c.md", "/d.py", "/e.bin", "/new.sql", "/kept/macros.txt"); call SysFileDelete d || f; end
call SysRmDir d"/kept"; call SysRmDir d

say "t52_editor:" .t.n - .t.bad "of" .t.n "checks passed"
exit .t.bad > 0
::routine put
  use strict arg f, t
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(t); s~close
::routine rowsOf
  use strict arg k, pane
  out = ""
  do r over k~rows(pane); out = out r[1]":"r[2]; end
  return out~strip
::routine type                            -- as the proxy brings it: letter by letter
  use strict arg ed, p, text
  do i = 1 to text~length
    p~type(text~substr(i, 1))
    ed~proxyChanged(p~getText)
  end
::routine ok
  use strict arg what, got, want
  .local~t.n += 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad += 1
  say "  FAIL" what; say "       got: " got; say "       want:" want
::class Slow                              -- a proxy into which somebody types while a command runs
::method init; expose p more; use arg p, more
::method getText; expose p more; t = p~getText; if more \== "" then do; p~type(more); more = ""; t = p~getText; end; return t
::method unknown; expose p; use arg name, args; forward to (p) message (name) arguments (args)
::method setText; expose p; use arg t; p~setText(t)
::method selectAll; expose p; p~selectAll
::method type; expose p; use arg t; p~type(t)
::method focus; return 0
::class Told
::attribute what
::method init; self~what = ""
::method editorNote
  use arg ed, w
  self~what = self~what w
::requires "OodRichEdit.cls"
::requires "OodEditDesk.cls"
::requires "OodTestStandIns.cls"
