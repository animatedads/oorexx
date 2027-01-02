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

/* t76_charsets.rex -- (v0.110) OodTextSet.cls: texts read into UTF-8 and written back byte for byte;
   then the editor's desk, finding, and the comparison with them.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.local~t.n = 0; .local~t.bad = 0
T = "Größe € 😀" || "0a"x || "x"
call ok "names", known(), 1
call ok "found out", found("abc") "|" found("Größe") "|" found("Gr" || "f6df"x || "e") "|" found("EFBBBF"x || "ä") "|" found("FFFE"x || "a"~center(1)"00"x) "|" found("FEFF0061"x), -
  "UTF-8 | UTF-8 | Windows-1252 | UTF-8 with mark | UTF-16 little end first | UTF-16 big end first"
call ok "no text", "[" || found("ab" || "0001"x || "f6"x) || found("%PDF-1.4 " || "e2e3"x) || found("FFFE0100"x) || "]", "[]"
call ok "Windows-1252", dec("Windows-1252", "80e4f8ff"x), "€äøÿ"
call ok "ISO 8859-1", dec("ISO 8859-1", "a4e4"x), "¤ä"
call ok "UTF-16", dec("UTF-16 little end first", "FFFE"x || "41003DD800DE"x) dec("UTF-16 big end first", "0041D83DDE00"x), "A😀 A😀"
call ok "EBCDIC 1047", dec("EBCDIC 1047", "C88593939615E6964BAD"x), "Hello" || "0a"x || "Wo.["
call ok "EBCDIC 037, line end 25", dec("EBCDIC 037", "C825C8BA"x), "H" || "0a"x || "H["
b = "C1"x || "40"x~copies(79) || "C2C3"x || "40"x~copies(78)
s = .OodTextSet~of("EBCDIC 1047, lines of 80"); d = s~decode(b)
call ok "lines of 80", d~changeStr("0a"x, "|") (s~encode(d) == b) (s~encode("A" || "0a"x || "BC") == b), "A|BC| 1 1"
call ok "  too long: said", s~encode("x"~copies(81)) == .nil (s~why \== ""), 0
call ok "not in the set: said, with its line", (.OodTextSet~of("Windows-1252")~encode("a" || "0a"x || "日") == .nil) why("Windows-1252", "a" || "0a"x || "日"), "1" .OodUi~text("ts.notIn", "日", 2, "Windows-1252")
-- every byte there and back
all = xrange("00"x, "ff"x); bad = ""
do n over .array~of("Windows-1252", "ISO 8859-1", "EBCDIC 1047", "EBCDIC 037", "UTF-8", "")
  do x over .array~of(all, all~reverse, "15"x || all, "")
    s = .OodTextSet~of(n); if s~encode(s~decode(x)) \== x then bad = bad n
  end
end
do n over .array~of("UTF-16 little end first", "UTF-16 big end first")
  do x over .array~of("FFFE4100"x, "FEFF0041"x, "41003DD8"x, "D83D0041"x, "")
    s = .OodTextSet~of(n); if s~encode(s~decode(x)) \== x then bad = bad n x~c2x
  end
end
call ok "byte for byte as it was", bad, ""
call ok "a text there and back", (.OodTextSet~of("UTF-16 big end first")~~decode("")~decode(.OodTextSet~of("UTF-16 big end first")~encode(T)) == T), 1

-- a file: read, changed, saved; found in, replaced; another set
d = "t76-"time("S")"-"random(1000, 9999); call SysMkDir d
call put d"/a.txt", "Gr" || "f6df"x || "e" || "0d0a"x || "zwei" || "0d0a"x
p = .OodFilePlace~new(d"/a.txt"); call ok "a place reads it", p~text~changeStr("0d0a"x, "|") p~textSet~name, "Größe|zwei| Windows-1252"
ed = .OodEditor~new(.nil); desk = .OodEditDesk~new(ed); t = desk~open(.OodFilePlace~new(d"/a.txt"))
call ok "in the editor", ed~buffer~line(1) t~textSet~short t~crlf, "Größe Windows-1252 1"
ed~moveTo(1); ed~run("insertText", "ü")
call ok "saved as it was", desk~save(1) get(d"/a.txt")~c2x, " " || ("fc"x || "Gr" || "f6df"x || "e" || "0d0a"x || "zwei" || "0d0a"x)~c2x
ed~run("insertText", "日"); call ok "cannot be saved: the file stays", (desk~save(1) \== "") get(d"/a.txt")~left(1)~c2x, "1 FC"
t~place~writeSet = .OodTextSet~of("UTF-16 little end first")
call ok "nobody else has changed it", desk~changedOutside(t), 0
call ok "another set", desk~save(1) || get(d"/a.txt")~left(6)~c2x t~textSet~short, "FFFEFC00E565 UTF-16 LE"
call ok "  and read so again", .OodFilePlace~new(d"/a.txt")~text~left(5), "ü日"
why = desk~saveAs(1, d"/b.txt"); call ok "saved as: the set stays", why || get(d"/b.txt")~left(2)~c2x, "FFFE"
call put d"/b.txt", "Gr" || "f6df"x || "e zwei " || "f6"x
r = .OodFilePlace~new(d"/b.txt"); x = r~text; call ok "replaced in it", r~put(x~changeStr("ö", "ä")) || get(d"/b.txt")~c2x, ("Gr" || "e4df"x || "e zwei " || "e4"x)~c2x
do f over .File~new(d)~listFiles; call SysFileDelete f~absolutePath; end; call SysRmDir d
say "t76_charsets:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
::routine found
  return .OodTextSet~detect(arg(1))~name
::routine dec
  use strict arg n, b
  return .OodTextSet~of(n)~decode(b)
::routine why
  use strict arg n, t
  s = .OodTextSet~of(n); x = s~encode(t); return s~why
::routine known
  do n over .OodTextSet~names; if .OodTextSet~of(n)~encode("a") == .nil then return 0; end
  return 1
::routine put
  use strict arg f, t
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(t); s~close
::routine get
  return oodReadFile(arg(1))
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::requires "OodEditDesk.cls"
