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

/* OodArchive.cls -- (v0.108) what is in a zip file, and the text of a document that is one: Word,
   PowerPoint, Excel, OpenDocument.  For the comparison; nothing is written.
     if .OodArchive~is(bytes) then a = .OodArchive~new(bytes)
     a~kind                                 -- ZIP, TEXT (.docx, .odt, .pptx, .odp) or SHEETS (.xlsx, .ods)
     a~parts                                -- OodArchivePart: name, size, mark, made; the text or the sheets first
     a~read(name)                           -- a part's bytes, "" if there is none
     a~text                                 -- TEXT: as lines; a heading has "#", a table's row is "| a | b |"
     a~sheetNames;  a~sheet(name)           -- SHEETS: one of them as CSV, values and not formulas
     c = .OodArchiveCompare~new(a, b)       -- entries, count, as OodFolderCompare has them
   The zip container and its DEFLATE are the estate's oorexx_archive and oorexx_compress, in pure
   ooRexx and unchanged: looked for in ESTATE_PACKAGES, beside this package, and in plugins/estate.
   What they refuse (encrypted, ZIP64, names that lead out of a folder, links) is refused here.
   Design: docs/COMPARE.md ("Archives and documents").
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
::options digits 18

::class OodArchivePart public
::attribute name get
::attribute size get
::attribute mark get                      -- the same in two archives: the same bytes (size and CRC-32), or the same text if made
::attribute made get                      -- .true: not in the file as such, but made of it (the text, a sheet)
::method init
  expose name size mark made
  use strict arg name, size, mark, made = .false

::class OodArchive public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-02"
::constant TEXTNAME "text.txt"
::method is class
  use strict arg bytes
  return bytes~left(4) == "504B0304"x | bytes~left(4) == "504B0506"x
::attribute kind get
::attribute zip get                       -- the estate's ZipArchive
::method init
  expose zip kind sizes madeText
  use strict arg bytes
  zip = oodZipPackage("ZipArchive.cls")~findClass("ZipArchive")~fromBytes(bytes)
  sizes = .directory~new
  do e over zip~entries; if \e~isDirectory then sizes[e~name] = e; end
  madeText = .directory~new
  kind = "ZIP"
  if sizes~hasIndex("word/document.xml") | sizes~hasIndex("ppt/presentation.xml") then kind = "TEXT"
  else if sizes~hasIndex("xl/workbook.xml") then kind = "SHEETS"
  else if sizes~hasIndex("mimetype") & sizes~hasIndex("content.xml") then do
    m = self~read("mimetype")
    if m~pos("opendocument.spreadsheet") > 0 then kind = "SHEETS"
    else if m~pos("opendocument.text") + m~pos("opendocument.presentation") > 0 then kind = "TEXT"
  end
::method has
  expose sizes
  use strict arg name
  return sizes~hasIndex(name)
::method names                            -- of the file's own parts
  expose sizes
  return sizes~allIndexes~sort
::method most class                       -- bytes of one part that are read (v0.109): oorexx_compress up to v0.1-dev5 needs about
  if \.local~hasEntry("OOD.ZIPFILES") then call oodZipPackage "ZipArchive.cls"   -- 30 s for 3 MB and four times that for twice as much; dev6 2 s and twice that
  if versionKey(.local["OOD.COMPRESS"]) << versionKey("oorexx_compress_v0.1-dev6") then return 3000000
  return 6000000                          -- (a sheet of 5.9 MB, 30,000 rows: 18 s in all)
::method read
  expose zip sizes
  use strict arg name
  if \sizes~hasIndex(name) then return ""
  if sizes[name]~uncompressedSize > .OodArchive~most then do; t = .OodUi~text("ar.tooLarge", name); raise syntax 93.900 array(t); end
  return zip~extractBytes(sizes[name])
::method parts
  expose sizes kind madeText why
  out = .array~new; why = ""
  signal on syntax name unmade            -- (the text cannot be made: what is in the file is told all the same)
  if kind == "TEXT" then do; madeText[self~TEXTNAME] = self~text; out~append(.OodArchivePart~new(self~TEXTNAME, self~text~length, self~text, .true)); end
  if kind == "SHEETS" then do n over self~sheetNames
    t = self~sheet(n); name = n~translate("___", "/\:")".csv"; madeText[name] = t
    out~append(.OodArchivePart~new(name, t~length, t, .true))
  end
  return own(self, sizes, out)
unmade:
  c = condition("O"); why = c~message; if c~additional \== .nil then if c~additional~items > 0 then why = c~additional[1]
  return own(self, sizes, out)
::attribute why get                       -- after parts: "", or why there is no text
::method content                          -- a part of parts as it is compared: XML that is one long line is broken at its tags
  expose madeText
  use strict arg part
  if part~made then return madeText[part~name]
  t = self~read(part~name)
  if wordPos(part~name~substr(part~name~lastPos(".") + 1)~lower, "xml rels svg") > 0 then if t~length > 400 & t~countStr("0a"x) < t~length % 400 then t = t~changeStr("><", ">" || "0a"x || "<")
  return t

/* ---- the text of a document ---- */
::method text
  expose words
  if var("WORDS") then return words
  out = .array~new
  if self~has("content.xml") then do
    out~appendAll(self~flow("content.xml", self~openHeadings, .true))
    if self~has("mimetype") then if self~read("mimetype")~pos("presentation") > 0 then l = .array~new   -- (a master's sample text is nobody's)
    if \var("L") then l = self~flow("styles.xml", .directory~new, .true); some = .false   -- (what is at the head and the foot of a page)
    do x over l; if x~strip \== "" & \x~startsWith("---") then some = .true; end
    if some then do; out~append(""); out~append("---" .OodUi~text("ar.page") "---"); out~appendAll(l); end
  end
  else if self~has("ppt/presentation.xml") then do
    do i = 1 to 100000
      n = "ppt/slides/slide"i".xml"; if \self~has(n) then do; if i > self~names~items then leave; iterate; end
      if out~items > 0 then out~append("")
      out~append("---" .OodUi~text("ar.slide", i) "---"); out~appendAll(self~flow(n))
      n = "ppt/notesSlides/notesSlide"i".xml"; if self~has(n) then do; out~append("---" .OodUi~text("ar.notes", i) "---"); out~appendAll(self~flow(n)); end
    end
  end
  else do
    heads = self~headings
    out~appendAll(self~flow("word/document.xml", heads))
    do n over self~names
      k = filespec("name", n)
      if n~left(5) \== "word/" | n~lastPos("/") > 5 then iterate
      if k~left(6) \== "header" & k~left(6) \== "footer" & wordPos(k, "footnotes.xml endnotes.xml comments.xml") = 0 then iterate
      l = self~flow(n, heads); some = .false; do x over l; if x~strip \== "" then some = .true; end
      if some then do; out~append(""); out~append("---" k~left(k~lastPos(".") - 1) "---"); out~appendAll(l); end
    end
  end
  words = out~makeString("L", "0a"x); if words \== "" then words = words || "0a"x
  return words
::method asText                           -- of any kind: the text, the sheets, or the list of what is in it
  expose kind sizes
  if kind == "TEXT" then return self~text
  out = .mutableBuffer~new
  if kind == "SHEETS" then do n over self~sheetNames; out~append("--- " || n || " ---", "0a"x, self~sheet(n)); end
  else do n over self~names; out~append(n || "  " || sizes[n]~uncompressedSize || "  " || sizes[n]~crc32Bytes~c2x, "0a"x); end
  return out~string
::method headings private                 -- Word: a style's id -> its level ("heading 1" is its name in every language)
  out = .directory~new; t = self~read("word/styles.xml"); at = 1
  do forever
    a = t~pos("<w:style ", at); if a = 0 then leave
    b = t~pos("</w:style>", a); if b = 0 then leave
    s = t~substr(a, b - a); at = b
    id = attribute(s, "w:styleId"); k = s~pos("<w:name "); if k = 0 then iterate
    name = attribute(s~substr(k), "w:val")~lower
    if name~left(8) == "heading " & name~word(2)~dataType("W") then out[id] = min(9, name~word(2))
    else if name == "title" then out[id] = 1
    else if name~left(11) == "list bullet" | name~left(11) == "list number" | s~pos("<w:numPr") > 0 then out[id] = 0   -- (a point of a list)
  end
  return out
::method openHeadings private             -- OpenDocument: a paragraph can be a heading by the style its own style comes from
  out = .directory~new; out["Title"] = 1
  do i = 1 to 9; out["Heading_20_"i] = i; end
  do s over pieces(self~read("content.xml"), "<style:style ")
    p = attribute(s, "style:parent-style-name"); if out~hasIndex(p) then out[attribute(s, "style:name")] = out[p]
  end
  return out
::method flow                             -- paragraphs and tables of one part, as lines
  use strict arg name, heads = (.directory~new), open = .false   -- open: OpenDocument, text stands in the paragraph itself
  t = self~read(name)
  sink = .array~new; sinks = .queue~new; paras = .queue~new; p = .nil; rows = .queue~new; row = .nil
  at = 1; say = .false; point = .false; skip = ""; n = t~length
  do forever
    a = t~pos("<", at); if a = 0 then leave
    if skip == "" & p \== .nil & a > at then if say | open then p~text = p~text || plain(t~substr(at, a - at), open)
    if t~substr(a, 4) == "<!--" then do; b = t~pos("-->", a); if b = 0 then leave; at = b + 3; iterate; end
    b = t~pos(">", a); if b = 0 then leave
    tag = t~substr(a + 1, b - a - 1); at = b + 1
    shut = tag~left(1) == "/"; if shut then tag = tag~substr(2)
    alone = tag~right(1) == "/"
    q = tag~verify(" /" || "0a0d09"x, "M"); if q = 0 then full = tag; else full = tag~left(q - 1)
    if skip \== "" then do; if shut & full == skip then skip = ""; iterate; end
    k = full~substr(full~pos(":") + 1)
    if \shut & \alone then if wordPos(full, "mc:Fallback text:tracked-changes office:forms a:fld text:page-number text:page-count w:instrText w:delText w:pPrChange w:rPrChange office:annotation") > 0 then do; skip = full; iterate; end
    select
      when k == "t" then say = \shut & \alone
      when k == "p" | (k == "h" & open) then do
        if \shut then do
          if p \== .nil then paras~push(p)
          p = .Paragraph~new; if point then p~bullet = .true
          point = .false
          if k == "h" then do; l = attribute(tag, "text:outline-level"); if l~dataType("W") then p~level = min(9, l); end
          else if open then do; v = attribute(tag, "text:style-name"); if heads~hasIndex(v) then p~level = heads[v]; end
        end
        if shut | alone then if p \== .nil then do
          outer = .nil; if paras~items > 0 then outer = paras~pull
          l = p~lines
          if outer == .nil then sink~appendAll(l); else outer~after~appendAll(l)   -- (a box or a note within a paragraph: behind it)
          p = outer
        end
      end
      when k == "pStyle" & p \== .nil then do; v = attribute(tag, "w:val"); if heads~hasIndex(v) then if heads[v] = 0 then p~bullet = .true; else p~level = heads[v]; end
      when k == "numPr" & \shut & p \== .nil then p~bullet = .true
      when k == "list-item" & open then point = \shut & \alone
      when k == "tab" & p \== .nil & \shut then do; if full \== "w:tab" | attribute(tag, "w:pos") == "" then p~text = p~text || "09"x; end   -- (one with a place is a tab stop)
      when wordPos(k, "br cr line-break") > 0 & p \== .nil & \shut then p~text = p~text || "0a"x
      when full == "text:s" & p \== .nil & \shut then do; c = attribute(tag, "text:c"); if \c~dataType("W") then c = 1; p~text = p~text || " "~copies(min(c, 1000)); end
      when k == "noBreakHyphen" & p \== .nil then p~text = p~text"-"
      when wordPos(k, "footnoteReference endnoteReference") > 0 & p \== .nil then p~text = p~text || "[^"attribute(tag, "w:id")"]"
      when wordPos(k, "footnote endnote") > 0 & \shut & \alone then sink~append("[^"attribute(tag, "w:id")"]")
      when k == "page" & full == "draw:page" & \shut then sink~append("---" attribute(tag, "draw:name") "---")
      when wordPos(k, "tr table-row") > 0 then do
        if \shut & \alone then do; rows~push(.array~of(row, sink, p)); row = .array~new; p = .nil; end
        else if shut & row \== .nil then do
          l = "|"; do c over row; l = l c "|"; end
          x = rows~pull; row = x[1]; sink = x[2]; p = x[3]
          if p == .nil then sink~append(l); else p~after~append(l)
        end
      end
      when wordPos(k, "tc table-cell covered-table-cell") > 0 & row \== .nil then do
        if alone then row~append("")
        else if \shut then do; sinks~push(sink); sink = .array~new; end
        else if sinks~items > 0 then do; row~append(sink~makeString("L", " / ")~changeStr("0a"x, " ")); sink = sinks~pull; end
      end
      otherwise nop
    end
  end
  return sink

/* ---- the sheets of a workbook ---- */
::method sheetNames
  expose sheets order
  if \var("SHEETS") then self~readBook
  return order
::method sheet
  expose sheets
  use strict arg name
  if \var("SHEETS") then self~readBook
  if \sheets~hasIndex(name) then return ""
  s = sheets[name]
  if s~isA(.array) then do; s = self~excelSheet(s[1]); sheets[name] = s; end
  return s
::method readBook private
  expose sheets order strings
  sheets = .directory~new; order = .array~new
  if self~has("content.xml") then do; self~openSheets; return; end
  strings = .array~new; t = self~read("xl/sharedStrings.xml"); at = 1
  do forever                              -- (<si/> is one too)
    a = t~pos("<si", at); if a = 0 then leave
    if t~substr(a + 3, 2) == "/>" then do; strings~append(""); at = a + 5; iterate; end
    b = t~pos("</si>", a); if b = 0 then leave
    strings~append(runs(t~substr(a, b - a))); at = b + 5
  end
  where = .directory~new; r = self~read("xl/_rels/workbook.xml.rels")
  do x over pieces(r, "<Relationship ")
    f = attribute(x, "Target"); if f~left(1) == "/" then f = f~substr(2); else f = "xl/"f
    where[attribute(x, "Id")] = f
  end
  do x over pieces(self~read("xl/workbook.xml"), "<sheet ")
    n = attribute(x, "name"); f = where[attribute(x, "r:id")]; if f == .nil then iterate
    if \self~has(f) then iterate
    order~append(n); sheets[n] = .array~of(f)
  end
::method excelSheet private
  expose strings
  use strict arg part
  t = self~read(part); rows = .array~new; last = 0; no = 0
  at = t~pos("<sheetData"); if at = 0 then return ""
  do forever
    a = t~pos("<row", at); if a = 0 then leave
    b = t~pos(">", a); head = t~substr(a, b - a + 1); at = b + 1
    r = attribute(head, "r"); if r~dataType("W") then no = r; else no += 1
    if head~right(2) == "/>" then iterate
    e = t~pos("</row>", b); if e = 0 then leave
    body = t~substr(b + 1, e - b - 1); at = e
    cells = .array~new; c = 1; col = 0
    do forever
      x = body~pos("<c", c); if x = 0 then leave
      y = body~pos(">", x); tag = body~substr(x, y - x + 1); c = y + 1
      ref = attribute(tag, "r"); if ref == "" then col += 1; else col = column(ref)
      if tag~right(2) == "/>" then iterate
      z = body~pos("</c>", y); if z = 0 then leave
      inner = body~substr(y + 1, z - y - 1); c = z + 4
      kind = attribute(tag, "t"); v = between(inner, "<v", "</v>")
      select case kind
        when "s" then do; i = v + 1; v = strings[i]; if v == .nil then v = ""; end
        when "inlineStr" then v = runs(inner)
        when "b" then v = word("FALSE TRUE", v + 1)
        otherwise v = unescape(v)
      end
      cells[col] = v
    end
    if cells~items > 0 then do; rows[no] = cells; last = no; end
  end
  return asCsv(rows, last)
::method openSheets private               -- OpenDocument
  expose sheets order
  t = self~read("content.xml"); at = 1
  do forever
    a = t~pos("<table:table ", at); if a = 0 then leave
    b = t~pos("</table:table>", a); if b = 0 then leave
    s = t~substr(a, b - a); at = b; name = attribute(s, "table:name")
    rows = .array~new; no = 0; last = 0; r = 1
    do forever
      x = s~pos("<table:table-row", r); if x = 0 then leave
      y = s~pos(">", x); tag = s~substr(x, y - x + 1); r = y + 1
      if substr(tag, 17, 1)~verify(" >/") > 0 then iterate      -- (table-rows, table-row-group)
      times = attribute(tag, "table:number-rows-repeated"); if \times~dataType("W") then times = 1
      if tag~right(2) == "/>" then do; no += times; iterate; end
      z = s~pos("</table:table-row>", y); if z = 0 then leave
      cells = openCells(s~substr(y + 1, z - y - 1)); r = z
      if cells~items > 0 then do i = 1 to min(times, 10000); rows[no + i] = cells; last = no + i; end
      no += times
    end
    order~append(name); sheets[name] = asCsv(rows, last)
  end

::class Paragraph
::attribute text
::attribute level
::attribute bullet
::attribute after
::method init
  expose text level bullet after
  text = ""; level = 0; bullet = .false; after = .array~new
::method lines
  expose text level bullet after
  t = text
  if level > 0 then t = "#"~copies(level) t
  else if bullet then t = "-" t
  out = t~makeArray("0a"x); if out~items = 0 then out~append("")
  out~appendAll(after)
  return out

::routine own                             -- the parts of the file itself
  use strict arg a, sizes, out
  do n over a~names; out~append(.OodArchivePart~new(n, sizes[n]~uncompressedSize, sizes[n]~uncompressedSize || ":" || sizes[n]~crc32Bytes~c2x)); end
  return out
::routine openCells
  use strict arg s
  cells = .array~new; col = 0; c = 1
  do forever
    x = s~pos("<table:", c); if x = 0 then leave
    y = s~pos(">", x); tag = s~substr(x, y - x + 1); c = y + 1
    parse var tag "<table:" what " "; what = what~strip("T", ">")~strip("T", "/")
    if what \== "table-cell" & what \== "covered-table-cell" then iterate
    times = attribute(tag, "table:number-columns-repeated"); if \times~dataType("W") then times = 1
    if tag~right(2) == "/>" then do; col += times; iterate; end
    z = s~pos("</table:"what">", y); if z = 0 then leave
    inner = s~substr(y + 1, z - y - 1); c = z
    v = attribute(tag, "office:value")    -- (a number as it is, not as it is shown)
    if v == "" then do
      l = .array~new
      do p over pieces(inner, "<text:p"); q = p~pos("</text:p>"); if q > 0 then l~append(unescape(bare(p~substr(p~pos(">") + 1, q - p~pos(">") - 1)))); end
      v = l~makeString("L", "0a"x)
    end
    if v \== "" then do i = 1 to min(times, 1000); cells[col + i] = v; end
    col += times
  end
  return cells
::routine asCsv
  use strict arg rows, last
  wide = 0; do r over rows~allItems; wide = max(wide, r~last); end
  out = .mutableBuffer~new(, 65536)
  do i = 1 to last
    l = ""; r = rows[i]
    do c = 1 to wide
      v = ""; if r \== .nil then if r[c] \== .nil then v = r[c]
      if v~pos('"') + v~pos(",") + v~pos("0a"x) > 0 then v = '"'v~changeStr('"', '""')'"'
      if c > 1 then l = l","v; else l = v
    end
    out~append(l, "0a"x)
  end
  return out~string
::routine column                          -- "AB12": 28
  use strict arg ref
  n = 0
  do i = 1 to ref~length
    c = ref~substr(i, 1)~c2d - 64; if c < 1 | c > 26 then leave
    n = n * 26 + c
  end
  return n
::routine runs                            -- the text of its <t>, without what is read aloud
  use strict arg s
  out = ""; at = 1
  do forever
    a = s~pos("<t", at); if a = 0 then leave
    b = s~pos(">", a); if b = 0 then leave
    at = b + 1
    if s~substr(a + 2, 1)~verify(" >/") > 0 | s~substr(b - 1, 1) == "/" then iterate
    c = s~pos("</t>", b); if c = 0 then leave
    k = s~left(a)~lastPos("<rPh"); if k > 0 then if s~left(a)~lastPos("</rPh>") < k then do; at = c; iterate; end
    out = out || unescape(s~substr(b + 1, c - b - 1)); at = c
  end
  return out
::routine pieces                          -- from each start to the next one
  use strict arg t, start
  out = .array~new; a = t~pos(start)
  do while a > 0
    b = t~pos(start, a + 1)
    if b = 0 then out~append(t~substr(a)); else out~append(t~substr(a, b - a))
    a = b
  end
  return out
::routine between
  use strict arg s, a, b
  x = s~pos(a); if x = 0 then return ""
  y = s~pos(">", x); z = s~pos(b, y); if z = 0 then return ""
  return s~substr(y + 1, z - y - 1)
::routine bare                            -- without its tags
  use strict arg s
  out = ""
  do while s \== ""; parse var s t "<" . ">" s; out = out || t; end
  return out
::routine attribute                       -- of the first tag in s
  use strict arg s, name
  e = s~pos(">"); if e = 0 then e = s~length + 1
  a = s~pos(name"=")
  do while a > 1 & a < e
    if s~substr(a - 1, 1)~verify(" " || "090a0d"x) = 0 then do
      q = s~substr(a + name~length + 1, 1); b = s~pos(q, a + name~length + 2)
      if b = 0 then return ""
      return unescape(s~substr(a + name~length + 2, b - a - name~length - 2))
    end
    a = s~pos(name"=", a + 1)
  end
  return ""
::routine plain
  use strict arg s, open
  if open then do; s = s~translate("   ", "0a0d09"x); if s~pos("  ") > 0 then do while s~pos("  ") > 0; s = s~changeStr("  ", " "); end; end
  return unescape(s)
::routine unescape
  use strict arg s
  if s~pos("&") = 0 then return s
  s = s~changeStr("&lt;", "<")~changeStr("&gt;", ">")~changeStr("&quot;", '"')~changeStr("&apos;", "'")
  at = 1
  do forever                              -- &#228; &#xE4;
    a = s~pos("&#", at); if a = 0 then leave
    b = s~pos(";", a); if b = 0 then leave
    v = s~substr(a + 2, b - a - 2); n = -1
    if v~left(1)~lower == "x" then do; if v~substr(2)~dataType("X") & v~length < 8 then n = v~substr(2)~x2d; end
    else if v~dataType("W") & v~length < 8 then n = v
    if n < 0 then do; at = b; iterate; end
    c = oodUtf8(n); s = s~left(a - 1) || c || s~substr(b + 1); at = a + c~length
  end
  return s~changeStr("&amp;", "&")
::routine oodUtf8 public
  use strict arg n
  if n < 128 then return n~d2c
  if n < 2048 then return (192 + n % 64)~d2c || (128 + n // 64)~d2c
  if n < 65536 then return (224 + n % 4096)~d2c || (128 + n % 64 // 64)~d2c || (128 + n // 64)~d2c
  return (240 + n % 262144)~d2c || (128 + n % 4096 // 64)~d2c || (128 + n % 64 // 64)~d2c || (128 + n // 64)~d2c

/* ---- two archives ---- */
::class OodArchiveCompare public
::attribute entries get                   -- .array~of(name, SAME|DIFFERENT|LEFT|RIGHT, size left, size right)
::attribute left get
::attribute right get
::method init
  expose left right entries of
  use strict arg left, right
  of = .array~of(.directory~new, .directory~new); order = .array~new; i = 0
  do a over .array~of(left, right)
    i += 1
    do p over a~parts; k = "2"p~name; if p~made then k = "1"p~name; if p~made & p~name == .OodArchive~TEXTNAME then k = "0"p~name; of[i][k] = p; end
  end
  seen = .set~new; do i = 1 to 2; do k over of[i]~allIndexes; seen~put(k); end; end
  entries = .array~new
  do k over seen~allItems~sort            -- (what is made of them first)
    a = of[1][k]; b = of[2][k]
    select
      when b == .nil then entries~append(.array~of(k~substr(2), "LEFT", a~size, "", k))
      when a == .nil then entries~append(.array~of(k~substr(2), "RIGHT", "", b~size, k))
      when a~mark == b~mark then entries~append(.array~of(k~substr(2), "SAME", a~size, b~size, k))
      otherwise entries~append(.array~of(k~substr(2), "DIFFERENT", a~size, b~size, k))
    end
  end
::method content                          -- of an entry, on side 1 or 2
  expose left right of
  use strict arg entry, side
  p = of[side][entry[5]]; if p == .nil then return ""
  if side = 1 then return left~content(p)
  return right~content(p)
::method count
  expose entries
  use strict arg status
  c = 0; do e over entries; if e[2] == status then c += 1; end
  return c

/* ---- the estate's reader ---- */
::routine oodZipPackage public            -- one of its files, as a package
  use strict arg name
  if \.local~hasEntry("OOD.ZIPFILES") then .local["OOD.ZIPFILES"] = zipFiles()
  files = .local["OOD.ZIPFILES"]
  if \files[name]~isA(.Package) then files[name] = loaded(name, files)
  return files[name]
::routine zipFiles                        -- name -> its lines
  sep = .File~separator
  parse source . . me
  here = .File~new(filespec("location", me) || ".." || sep || "..")~absolutePath
  files = .directory~new
  do w over .array~of("oorexx_compress", "oorexx_archive")
    found = ""
    do base over .array~of(value("ESTATE_PACKAGES", , "ENVIRONMENT"), filespec("location", me) || ".." || sep"plugins"sep"estate", -
                        filespec("location", me) || "plugins"sep"estate", here)   -- (the last: the packages are side by side)
      if base == "" then iterate
      call SysFileTree base || sep || w"_v*", "d.", "DO"
      do i = 1 to d.0; if SysFileExists(d.i || sep"src") then if versionKey(d.i) >> versionKey(found) then found = d.i; end
      if found \== "" then leave
    end
    if found == "" then do; t = .OodUi~text("view.err.noEstate", w); raise syntax 93.900 array(t); end
    .local["OOD."w~substr(8)~upper] = filespec("name", found)
    call SysFileTree found || sep"src"sep"*.cls", "f.", "FO"
    do i = 1 to f.0
      s = .stream~new(f.i); s~open("READ"); files[filespec("name", f.i)] = s~arrayIn; s~close
    end
  end
  return files
::routine versionKey                      -- dev10 is behind dev9
  use strict arg t
  out = ""
  do while t \== ""
    k = t~verify("0123456789"); n = t~verify("0123456789", "M")
    if n = 0 then return out || t
    if n > 1 then do; out = out || t~left(n - 1); t = t~substr(n); iterate; end
    if k = 0 then k = t~length + 1
    out = out || t~left(k - 1)~right(12, 0); t = t~substr(k)
  end
  return out
::routine loaded                          -- what a file requires is loaded first, under its name: then no search path is needed
  use strict arg name, files
  source = files[name]; files[name] = .nil   -- (on its way)
  do l over source
    if \l~left(10)~caselessEquals("::requires") then iterate
    parse value l~translate('"', "'") with '"' n '"'
    if files[n]~isA(.array) then call loaded n, files
  end
  files[name] = .context~package~loadPackage(name, source)
  return files[name]

::requires "OodUi.cls"
