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

/* t72_pdf.rex -- (v0.109) OodPdf.cls: the text of PDF files.  tests/fixtures/office: plan1/2.pdf
   written by LibreOffice 24, small*.pdf by reportlab and pikepdf.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
parse source . . me
.local~fx = filespec("location", me)"fixtures/office/"; .local~t.n = 0; .local~t.bad = 0
signal on syntax name noEstate
call oodZipPackage "Compress.cls"
signal off syntax
plan = "--- page 1 ---|Größe & ""scope""|The plan has two parts.|A line of its own.|• first point|• second point|Figures|a b|1 2|"
p = of("plan1.pdf")
call ok "a document", asOne(p~text), plan
call ok "  the other", asOne(of("plan2.pdf")~text), plan~changeStr("two parts", "three parts")~changeStr("second point", "second point, longer")~changeStr("1 2|", "1 2.5|Put in at the end.|")
small = "--- page 1 ---|Plain (with parens) Größe é|Second line  far off|Turned text here|--- page 2 ---|Page two|"
call ok "two pages, two fonts, a turned line", asOne(of("small.pdf")~text), small
call ok "objects in streams", asOne(of("small_packed.pdf")~text), small
call ok "encrypted: said", whyNot("small_locked.pdf"), .OodUi~text("pdf.encrypted")
b = oodReadFile(.fx"small.pdf")
call ok "the table is cut off", asOne(.OodPdf~new(b~left(b~lastPos("xref") - 10))~text), small
call ok "every place is wrong", asOne(.OodPdf~new("junk" || "0a"x || b)~text), small
b = oodReadFile(.fx"small_packed.pdf")
call ok "objects in streams, the table is cut off", asOne(.OodPdf~new(b~left(b~lastPos("startxref") - 1))~text), small
i = .nil; do x over p~parts; if x~name == "info.txt" then i = p~content(x); end
call ok "what it says of itself", i~pos("1 pages") > 0 & i~pos("Producer: LibreOffice") > 0, 1

-- written here: places, maps, names, forms
c = "BT /F1 10 Tf 1 0 0 1 50 700 Tm [(W) 80 (ord) -300 (two) -2000 (far)] TJ 0 -12 Td (a\(b\)\\\101\~c) Tj T* (same) Tj ET q 2 0 0 2 0 0 cm /X1 Do Q BT /F2 10 Tf 50 300 Td <01020003> Tj /F3 10 Tf 0 -20 Td <4142> Tj ET BI /W 1 ID EI xx EI BT 50 200 Td (end) Tj ET % (no)"
c = c~changeStr("~", "0a"x)
objs = .array~of("<</Type/Catalog/Pages 2 0 R>>", "<</Type/Pages/Kids[3 0 R]/Count 1/Resources<</Font<</F1 5 0 R/F2 6 0 R/F3 8 0 R>>/XObject<</X1 9 0 R>>>>>>", "<</Type/Page/Parent 2 0 R/Contents[4 0 R]>>", -
  "<</Length 11 0 R>>stream" || "0a"x || c || "0a"x || "endstream", "<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>", -
  "<</Type/Font/Subtype/Type0/DescendantFonts[<</DW 1000>>]/ToUnicode 7 0 R>>", "<</Length 9999>>stream" || "0a"x || "1 beginbfchar <0102> <00480069> endbfchar 1 beginbfrange <0003> <0005> [<D83DDE00>] endbfrange" || "0a"x || "endstream", -
  "<</Type/Font/Subtype/Type1/Encoding<</Differences[65/Adieresis/uni0142]>>>>", "<</Type/XObject/Subtype/Form/Filter/ASCIIHexDecode/Length 0>>stream" || "0a"x || "BT /F1 10 Tf 25 200 Td (in a form) Tj ET"~c2x || ">" || "0a"x || "endstream")
call ok "places, maps, names, forms", asOne(.OodPdf~new(pdf(objs, c~length))~text), "--- page 1 ---|Word two  far|a(b)\Ac|same|in a form|Hi😀|Äł|end|"
c2 = .OodArchiveCompare~new(p, of("plan2.pdf"))
call ok "the text is first", c2~entries[1][1] c2~entries[1][2]"," c2~entries[2][1], "text.txt DIFFERENT, info.txt"
call ok "no PDF file in it", left(whyBytes("%PDF-1.4" || "0a"x || "nothing"), 3) \== "", 1

-- the command line
address system "rexx -v" with output stem o. error stem e.
if rc = 0 & o.0 > 0 then do
  address system 'rexx "'filespec("location", me)'../src/oodcompare.rex" -patch "'.fx'plan1.pdf" "'.fx'plan2.pdf"' with output stem o. error stem e.
  hit = 0; do i = 1 to o.0; if o.i == "+Put in at the end." then hit = 1; end
  call ok "-patch", rc hit, "1 1"
end
say "t72_pdf:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
noEstate:
  say "t72_pdf: left out:" condition("O")~message
  exit condition("O")~message~pos("ESTATE_PACKAGES") = 0
::routine of
  use strict arg name
  return .OodPdf~new(oodReadFile(.fx || name))
::routine asOne
  return arg(1)~changeStr("0a"x, "|")
::routine whyNot
  use strict arg name
  return whyBytes(oodReadFile(.fx || name))
::routine whyBytes
  use strict arg b
  signal on syntax
  call (.OodPdf~new(b))
  return ""
syntax:
  return condition("O")~additional[1]
::routine pdf                             -- a file of these objects, its table right
  use strict arg objs, length
  out = "%PDF-1.4" || "0a"x; at = .array~new
  objs = objs~copy; objs[11] = length
  do i over objs~allIndexes; at[i] = out~length; out = out || i "0 obj" objs[i] "endobj" || "0a"x; end
  x = out~length; out = out || "xref" || "0a"x || "0 12" || "0a"x || "0000000000 65535 f " || "0a"x
  do i = 1 to 11; o = at[i]; if o == .nil then out = out || "0000000000 65535 f " || "0a"x; else out = out || o~right(10, 0) "00000 n " || "0a"x; end
  return out || "trailer <</Size 12/Root 1 0 R>>" || "0a"x || "startxref" || "0a"x || x || "0a"x || "%%EOF"
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::requires "OodPdf.cls"
::requires "OodCompare.cls"
