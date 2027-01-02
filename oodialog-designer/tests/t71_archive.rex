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

/* t71_archive.rex -- (v0.108) OodArchive.cls: the text of documents, the sheets of workbooks, what
   differs in two archives, and the command line's ways to them.  tests/fixtures/office: plan1/2
   written by LibreOffice 24, prices1/2.xlsx by openpyxl, prices2.ods by LibreOffice.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
parse source . . me
here = filespec("location", me); fx = here"fixtures/office/"
.local~t.n = 0; .local~t.bad = 0; .local~fx = fx
signal on syntax name noEstate
call of "plan1.docx"
signal off syntax
plan = "# Größe & ""scope""|The plan has two parts.|A line of its own.|- first point|- second point|## Figures|| a | b ||| 1 | 2 |"
call ok "a Word document", words1("plan1.docx"), plan
call ok "the same as OpenDocument", words1("plan1.odt"), plan
two = plan~changeStr("two parts", "three parts")~changeStr("second point", "second point, longer")~changeStr("| 1 | 2 |", "| 1 | 2.5 |")"|Put in at the end."
call ok "the other one", (words1("plan2.docx") == two) (words1("plan2.odt") == two), "1 1"
x = of("prices2.xlsx"); o = of("prices2.ods")
call ok "a workbook's sheets", x~kind x~sheetNames~makeString("L", ";") "/" o~sheetNames~makeString("L", ";"), "SHEETS Prices;Second one;New / Prices;Second one;New"
call ok "  a sheet", x~sheet("Prices")~changeStr("0a"x, "|"), 'id,name,price,,|1,"Ann, ""A""",2.5,,far <&>|2,Bob,3.25,,|3,Çy,TRUE,,|4,Di,5,,|'
call ok "  empty rows and cells, a cell of two lines", x~sheet("Second one")~changeStr("0a"x, "|"), ',|,|,"x|y"|'
call ok "  the same as OpenDocument", (x~sheet("Prices") == o~sheet("Prices")) (x~sheet("Second one") == o~sheet("Second one")) (x~sheet("New") == o~sheet("New")), "1 1 1"
c = .OodArchiveCompare~new(of("prices1.xlsx"), of("prices2.xlsx"))
call ok "two workbooks: the sheets first", c~entries[1][1] c~entries[1][2]"," c~entries[2][1] c~entries[2][2]"," c~entries[3][1] c~entries[3][2], "New.csv RIGHT, Prices.csv DIFFERENT, Second one.csv SAME"
c = .OodArchiveCompare~new(of("plan1.docx"), of("plan1.docx"))
call ok "the same twice", (c~count("SAME") = c~entries~items) c~entries[1][1], "1 text.txt"

-- made here with the estate's own writer: a presentation, odd XML, what is refused
zw = oodZipPackage("ZipWriter.cls")~findClass("ZipWriter")
s = '<p:sld><a:p><a:r><a:t>T&#228;&#xE4; &amp;lt; &lt;b&gt;</a:t></a:r><a:br/><a:r><a:t>next</a:t></a:r></a:p><!-- <a:p><a:t>no</a:t></a:p> --><a:tbl><a:tr><a:tc><a:p><a:t>l</a:t></a:p></a:tc><a:tc><a:p><a:t>r</a:t></a:p></a:tc></a:tr></a:tbl><a:p><a:fld type="slidenum"><a:t>7</a:t></a:fld></a:p></p:sld>'
p = pack(zw, .array~of(.array~of("ppt/presentation.xml", "<p/>"), .array~of("ppt/slides/slide2.xml", "<a:p><a:t>second</a:t></a:p>"), .array~of("ppt/slides/slide1.xml", s), .array~of("ppt/notesSlides/notesSlide2.xml", "<a:p><a:t>say it</a:t></a:p>")))
call ok "a presentation", .OodArchive~new(p)~text~changeStr("0a"x, "|"), "--- slide 1 ---|Tää &lt; <b>|next|| l | r ||||--- slide 2 ---|second|--- notes to slide 2 ---|say it|"
w = '<w:document><w:p><w:r><w:t>a</w:t></w:r><w:del><w:r><w:delText>gone</w:delText></w:r></w:del><w:ins><w:r><w:t xml:space="preserve"> b</w:t></w:r></w:ins><w:r><w:instrText>PAGE</w:instrText></w:r><w:r><w:footnoteReference w:id="2"/></w:r></w:p>' || -
    '<w:p><w:pPr><w:tabs><w:tab w:val="left" w:pos="720"/></w:tabs></w:pPr><w:r><w:t>x</w:t><w:tab/><w:t>y</w:t></w:r><mc:AlternateContent><mc:Choice><w:txbxContent><w:p><w:r><w:t>box</w:t></w:r></w:p></w:txbxContent></mc:Choice><mc:Fallback><w:p><w:r><w:t>box</w:t></w:r></w:p></mc:Fallback></mc:AlternateContent><w:r><w:t>z</w:t></w:r></w:p>' || -
    '<w:tbl><w:tr><w:tc><w:p><w:r><w:t>1</w:t></w:r></w:p><w:tbl><w:tr><w:tc><w:p><w:r><w:t>in</w:t></w:r></w:p></w:tc></w:tr></w:tbl><w:p/></w:tc><w:tc><w:p/></w:tc></w:tr></w:tbl></w:document>'
p = pack(zw, .array~of(.array~of("word/document.xml", w), .array~of("word/footnotes.xml", '<w:footnotes><w:footnote w:id="2"><w:p><w:r><w:t>the note</w:t></w:r></w:p></w:footnote></w:footnotes>')))
call ok "Word: what is taken out is not read, what is put in is; a box, a note, a table in a table", .OodArchive~new(p)~text~changeStr("0a"x, "|")~changeStr("09"x, "~"), "a b[^2]|x~yz|box|| 1 / | in | /  |  |||--- footnotes ---|[^2]|the note|"
p = pack(zw, .array~of(.array~of("a.xml", "<r>" || "<e>1</e>"~copies(100) || "</r>"), .array~of("b.txt", "t"))); a = .OodArchive~new(p)
call ok "XML of one line is broken at its tags", a~kind a~content(a~parts[1])~countStr("0a"x) a~content(a~parts[2]), "ZIP 101 t"
call ok "no archive: said", (whyNot("504B0304"x || "garbage") \== "") (whyNot(p~left(p~length % 2)) \== ""), "1 1"
k = p~pos("a.xml") + 12; bad = p~overlay(p~substr(k, 1)~bitXor("FF"x), k, 1)   -- (in its packed bytes)
b = ""; do; signal on syntax name damaged; b = .OodArchive~new(bad)~read("a.xml")~length; end
after:
signal off syntax
call ok "a damaged part is refused", b, "refused"

-- the command line
address system "rexx -v" with output stem o. error stem e.
if rc = 0 & o.0 > 0 then do
  call ok "-text", run("-text" fx"plan1.docx") (.t.out == plan"||"), "0 1"
  call ok "-patch of two documents", run("-patch" fx"plan1.docx" fx"plan2.docx") (.t.out~pos("-The plan has two") > 0) (.t.out~pos("+| 1 | 2.5 |") > 0), "1 1 1"
  call ok "  of two kinds: the text is the same", run("-patch" fx"plan1.docx" fx"plan1.odt") (.t.out~pos("their text does not") > 0), "1 1"
  call ok "-list", run("-list" fx"plan1.docx" fx"plan2.docx") (.t.out~pos("DIFFERENT text.txt") > 0), "1 1"
  call ok "-table of workbooks", run("-table" fx"prices1.xlsx" fx"prices2.ods") (.t.out~pos('price: "3" -> "3.25"') > 0) (.t.out~pos("+ [New]") > 0), "1 1 1"
end
say "t71_archive:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
damaged:
  b = "refused"; signal after
noEstate:
  say "t71_archive: left out:" condition("O")~message
  exit condition("O")~message~pos("ESTATE_PACKAGES") = 0   -- (anything else is a fault)
::routine of
  use strict arg name
  return .OodArchive~new(oodReadFile(.fx || name))
::routine words1
  use strict arg name
  return of(name)~text~strip("T", "0a"x)~changeStr("0a"x, "|")
::routine pack
  use strict arg zw, parts
  z = zw~new; do p over parts; z~addBytes(p[1], p[2], 8); end
  return z~bytes
::routine whyNot
  use strict arg b
  signal on syntax
  call (.OodArchive~new(b))
  return ""
syntax:
  return condition("O")~message
::routine run
  use strict arg args
  parse source . . me
  address system 'rexx "'filespec("location", me)'../src/oodcompare.rex"' args with output stem o. error stem e.
  c = rc; out = ""; do i = 1 to o.0; out = out || o.i || "|"; end
  do i = 1 to e.0; out = out || "!" || e.i || "|"; end
  .local~t.out = out
  return c
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::requires "OodArchive.cls"
::requires "OodCompare.cls"
