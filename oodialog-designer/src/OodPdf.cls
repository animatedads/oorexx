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

/* OodPdf.cls -- (v0.109) the text of a PDF file, its pictures and what it says of itself.  For the
   comparison; nothing is written, nothing is drawn.
     if .OodPdf~is(bytes) then p = .OodPdf~new(bytes)
     p~pages~items;  p~pageText(1);  p~text  -- lines, in the order the page writes them
     p~parts;  p~content(part);  p~why      -- as OodArchive has them: the text first, then info.txt and the pictures
   Read: cross-reference tables and streams, object streams, files that are only added to, a damaged table (the objects
   are looked for then); FlateDecode (the estate's oorexx_compress), ASCIIHex, ASCII85; fonts with a
   ToUnicode map, WinAnsi, MacRoman, Differences.  Refused: encrypted files.  A scanned page has no text.
   Design: docs/COMPARE.md ("Archives and documents").
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
::options digits 18

::class OodPdf public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-02"
::constant TEXTNAME "text.txt"
::constant MOST 20000000                  -- bytes of one stream unpacked
::method is class
  use strict arg bytes
  return bytes~left(1024)~pos("%PDF-") > 0
::method utf8 class
  use strict arg n
  return oodUtf8(n)
::attribute kind get
::attribute pages get                     -- the pages' dictionaries
::attribute why get
::method init
  expose bytes where kept trailer pages kind why made fonts
  use strict arg bytes
  kind = "TEXT"; why = ""; made = .directory~new; fonts = .identityTable~new
  where = .directory~new; kept = .directory~new; trailer = .directory~new
  if \self~readTable then self~search
  if trailer~hasIndex("Encrypt") then do; t = .OodUi~text("pdf.encrypted"); raise syntax 93.900 array(t); end
  pages = .array~new
  root = self~value(trailer["Root"])
  if \root~isA(.Directory) | self~pagesOf(root) = .false then do
    self~search; root = self~value(trailer["Root"])
    if \root~isA(.Directory) | self~pagesOf(root) = .false then do; t = .OodUi~text("pdf.noPages"); raise syntax 93.900 array(t); end
  end
::method pagesOf private
  expose pages
  use strict arg root
  pages = .array~new; seen = .set~new
  self~gather(root["Pages"], .nil, seen)
  return pages~items > 0
::method gather private                   -- a branch of the pages' tree; resources come down from above
  expose pages
  use strict arg ref, above, seen
  if ref~isA(.PdfRef) then do; if seen~hasIndex(ref~number) then return; seen~put(ref~number); end
  n = self~value(ref); if \n~isA(.Directory) then return
  r = n["Resources"]; if r == .nil then r = above
  kids = self~value(n["Kids"])
  if kids~isA(.array) then do k over kids; self~gather(k, r, seen); end
  else do; n = n~copy; n["Resources"] = r; pages~append(n); end

/* ---- objects ---- */
::method readTable private                -- .false: it cannot be relied on
  expose bytes where trailer
  signal on syntax
  a = bytes~lastPos("startxref"); if a = 0 then return .false
  at = bytes~substr(a + 9, 40)~translate(" ", "0a0d09"x)~word(1); seen = .set~new
  more = .queue~of(at)
  do while more~items > 0
    at = more~pull
    if \isW(at) then return .false
    if seen~hasIndex(at) then iterate
    seen~put(at)
    if at < 0 | at >= bytes~length then return .false
    r = .PdfReader~new(bytes, at + 1)
    if bytes~substr(r~skip, 4) == "xref" then do
      r~at = r~at + 4
      do while bytes~substr(r~skip, 1)~dataType("W")
        first = r~next; n = r~next; p = r~skip
        do i = 0 to n - 1
          l = bytes~substr(p + 20 * i, 20); parse var l off 11 . 18 use 19
          if \isW(off) then return .false
          k = first + i; if use == "n" then if \where~hasIndex(k) then where[k] = "P" off + 0
          if use == "f" then if \where~hasIndex(k) then where[k] = "F"
        end
        r~at = p + 20 * n
      end
      if r~next~string \== "trailer" then return .false
      d = r~next
      if d["XRefStm"] \== .nil then more~push(d["XRefStm"])   -- (before the older tables)
    end
    else do
      o = self~objectAt(at, .nil); if o == .nil then return .false
      d = o~dict; s = self~streamOf(o); w = d["W"]
      index = d["Index"]; if index == .nil then index = .array~of(0, d["Size"])
      size = w[1] + w[2] + w[3]; p = 1
      do j = 1 to index~items by 2
        do k = index[j] to index[j] + index[j + 1] - 1
          e = s~substr(p, size); p += size
          t = 1; if w[1] > 0 then t = e~left(w[1])~c2d
          x = e~substr(w[1] + 1, w[2])~c2d; y = 0; if w[3] > 0 then y = e~right(w[3])~c2d
          if where~hasIndex(k) then iterate
          if t = 1 then where[k] = "P" x; else if t = 2 then where[k] = "S" x y; else where[k] = "F"
        end
      end
    end
    do k over d~allIndexes; if \trailer~hasIndex(k) then trailer[k] = d[k]; end
    if d["Prev"] \== .nil then more~queue(d["Prev"])
  end
  return trailer~hasIndex("Root")
syntax: return .false
::method search private                   -- no table: every "7 0 obj", the last one of a number counts
  expose bytes where trailer kept
  where = .directory~new; kept = .directory~new; a = 1; streams = .array~new
  do forever
    a = bytes~pos(" obj", a); if a = 0 then leave
    b = bytes~substr(max(1, a - 24), a - max(1, a - 24))~translate(" ", "0a0d09"x)
    n = b~word(b~words - 1); g = b~word(b~words); a += 4
    if \isW(n) | \isW(g) then iterate
    from = a - 4 - (b~length - b~wordIndex(b~words - 1) + 1)
    where[n + 0] = "P" (from - 1); streams~append(n + 0)
  end
  a = 1
  do forever
    a = bytes~pos("trailer", a); if a = 0 then leave
    a += 7; d = self~quietly(a); if d~isA(.Directory) then do k over d~allIndexes; trailer[k] = d[k]; end
  end
  do n over streams
    o = self~value(.PdfRef~new(n))
    if o~isA(.Directory) then if o["Type"] == "/Catalog" then trailer["Root"] = .PdfRef~new(n)
    if \o~isA(.PdfStream) then iterate
    if o~dict["Type"] == "/ObjStm" then do i = 1 to self~value(o~dict["N"])
      h = self~packed(n); k = h[1][i * 2 - 1]; if \where~hasIndex(k) then where[k] = "S" n (i - 1)
      if trailer["Root"] == .nil then do; c = self~value(.PdfRef~new(k)); if c~isA(.Directory) then if c["Type"] == "/Catalog" then trailer["Root"] = .PdfRef~new(k); end
    end
    if o~dict["Type"] == "/XRef" then do k over .array~of("Root", "Encrypt", "Info"); if o~dict[k] \== .nil then trailer[k] = o~dict[k]; end
  end
::method quietly private
  expose bytes
  signal on syntax
  use strict arg a
  return .PdfReader~new(bytes, a)~next
syntax: return .nil
::method value                            -- what it is, or what it points to
  expose where kept
  use strict arg x
  do 50 while x~isA(.PdfRef)
    n = x~number
    if kept~hasIndex(n) then do; x = kept[n]; iterate; end
    w = where[n]; if w == .nil then return .nil
    parse var w how a b
    select case how
      when "P" then x = self~objectAt(a, n)
      when "S" then x = self~inStream(a, b, n)
      otherwise return .nil
    end
    kept[n] = x
  end
  return x
::method objectAt private                 -- "7 0 obj ... endobj": its value; a PdfStream if it is one
  expose bytes
  use strict arg off, number
  r = .PdfReader~new(bytes, off + 1)
  n = r~next; g = r~next; if \isW(n) | \isW(g) | r~next~string \== "obj" then return .nil
  if number \== .nil then if n \= number then return .nil
  v = r~next
  p = r~skip
  if \v~isA(.Directory) | bytes~substr(p, 6) \== "stream" then return v
  p += 6; if bytes~substr(p, 1) == "0d"x then p += 1
  if bytes~substr(p, 1) == "0a"x then p += 1
  len = self~value(v["Length"])
  if \isW(len) then len = -1
  if len < 0 | bytes~substr(max(1, p + len), 20)~pos("endstream") = 0 then do   -- (its length is wrong)
    e = bytes~pos("endstream", p); if e = 0 then return v
    len = e - p
    if bytes~substr(p + len - 1, 1) == "0a"x then len -= 1
    if bytes~substr(p + len - 1, 1) == "0d"x then len -= 1
  end
  return .PdfStream~new(v, bytes~substr(p, max(0, len)))
::method packed private                   -- an object stream: its numbers and places, its text
  expose unpacked
  use strict arg n
  if \var("UNPACKED") then unpacked = .directory~new
  if \unpacked~hasIndex(n) then do
    o = self~value(.PdfRef~new(n)); s = self~streamOf(o); f = self~value(o~dict["First"])
    l = s~left(f)~translate(" ", "0a0d09"x)~space~makeArray(" ")
    unpacked[n] = .array~of(l, s~substr(f + 1))
  end
  return unpacked[n]
::method inStream private
  use strict arg n, i, number
  h = self~packed(n); l = h[1]
  if l[i * 2 + 1] \= number then do; i = -1; do k = 1 to l~items by 2; if l[k] = number then i = k % 2; end; if i < 0 then return .nil; end
  return .PdfReader~new(h[2], l[i * 2 + 2] + 1)~next
::method streamOf                         -- unpacked
  use strict arg o
  f = self~value(o~dict["Filter"]); if f == .nil then return o~data
  if \f~isA(.array) then f = .array~of(f)
  p = self~value(o~dict["DecodeParms"]); if \p~isA(.array) then p = .array~of(p)
  d = o~data
  do i = 1 to f~items
    select case self~value(f[i])~substr(2)
      when "FlateDecode", "Fl" then d = unpredicted(self, oodInflate(d, self~MOST), self~value(p[i]))
      when "ASCIIHexDecode", "AHx" then d = hexText(d)
      when "ASCII85Decode", "A85" then d = ascii85(d)
      otherwise do; t = .OodUi~text("pdf.filter", self~value(f[i])~substr(2)); raise syntax 93.900 array(t); end
    end
  end
  return d

/* ---- text ---- */
::method text
  expose pages words
  if var("WORDS") then return words
  out = .mutableBuffer~new(, 65536)
  do i = 1 to pages~items; out~append("--- " || .OodUi~text("pdf.page", i) || " ---", "0a"x, self~pageText(i)); end
  words = out~string
  return words
::method asText
  return self~text
::method pageText
  expose pages
  use strict arg i
  p = pages[i]; c = self~value(p["Contents"])
  if \c~isA(.array) then c = .array~of(c)
  s = .mutableBuffer~new(, 65536)
  do x over c; x = self~value(x); if x~isA(.PdfStream) then s~append(self~streamOf(x), "0a"x); end
  pen = .PdfPen~new
  self~show(s~string, self~value(p["Resources"]), pen, 0)
  return pen~result
::method show private                     -- what a content writes, to the pen
  use strict arg s, res, pen, deep
  r = .PdfReader~new(s, 1); args = .array~new; fontsHere = .nil; states = .queue~new
  if res~isA(.Directory) then fontsHere = self~value(res["Font"])
  do forever
    x = r~next; if x == .nil then if r~ended then leave; else do; args~append(x); iterate; end
    if \x~isA(.PdfWord) then do; args~append(x); iterate; end
    n = args~items
    select case x~string
      when "Tj" then if n > 0 then pen~write(args[n])
      when "TJ" then if n > 0 then if args[n]~isA(.array) then do e over args[n]
        if e~isA(.PdfString) then pen~write(e); else if isN(e) then pen~shift(e)
      end
      when "Td" then if n > 1 then pen~move(args[n - 1], args[n])
      when "TD" then if n > 1 then do; pen~leading = -args[n]; pen~move(args[n - 1], args[n]); end
      when "Tm" then if n > 5 then pen~place(args~section(n - 5))
      when "T*" then pen~nextLine
      when "'" then do; pen~nextLine; if n > 0 then pen~write(args[n]); end
      when '"' then do; if n > 2 then do; pen~wordGap = args[n - 2]; pen~charGap = args[n - 1]; end; pen~nextLine; if n > 0 then pen~write(args[n]); end
      when "BT" then pen~begin
      when "Tf" then if n > 1 then do
        f = .nil; if fontsHere~isA(.Directory) then if args[n - 1]~isA(.string) then f = fontsHere[args[n - 1]~substr(2)]
        pen~font = self~fontOf(f); pen~size = args[n]
      end
      when "TL" then if n > 0 then pen~leading = args[n]
      when "Tc" then if n > 0 then pen~charGap = args[n]
      when "Tw" then if n > 0 then pen~wordGap = args[n]
      when "Tz" then if n > 0 then pen~stretch = args[n] / 100
      when "cm" then if n > 5 then pen~turn(args~section(n - 5))
      when "q" then states~push(pen~state)
      when "Q" then if states~items > 0 then pen~state = states~pull
      when "Do" then if n > 0 & deep < 12 & res~isA(.Directory) then do
        o = self~value(res["XObject"]); if o~isA(.Directory) then o = self~value(o[args[n]~substr(2)])
        if o~isA(.PdfStream) then if self~value(o~dict["Subtype"]) == "/Form" then do
          was = pen~state; m = self~value(o~dict["Matrix"]); if m~isA(.array) then pen~turn(m)
          own = self~value(o~dict["Resources"]); if own == .nil then own = res
          self~show(self~streamOf(o), own, pen, deep + 1); pen~state = was
        end
      end
      when "BI" then r~at = pastPicture(s, r~at)
      otherwise nop
    end
    if n > 0 then args = .array~new
  end
::method fontOf private
  expose fonts
  use strict arg ref
  key = ref; if ref~isA(.PdfRef) then key = ref~number; if key == .nil then key = "none"
  if \fonts~hasIndex(key) then do; fonts[key] = .PdfFont~new(self, self~value(ref)); end
  return fonts[key]

/* ---- as OodArchive has it ---- */
::method parts
  expose made where trailer pages why
  out = .array~new; why = ""
  signal on syntax name unmade
  t = self~text; made[self~TEXTNAME] = t
  out~append(.OodArchivePart~new(self~TEXTNAME, t~length, t, .true))
others:
  signal off syntax
  i = self~value(trailer["Info"]); t = .OodUi~text("pdf.pages", pages~items) || "0a"x
  if i~isA(.Directory) then do k over i~allIndexes~sort; v = self~value(i[k]); if v~isA(.PdfString) then t = t || k":" textString(v~bytes) || "0a"x; end
  made["info.txt"] = t; out~append(.OodArchivePart~new("info.txt", t~length, t, .true))
  seen = .set~new; no = 0
  do p over pages
    r = self~value(p["Resources"]); if \r~isA(.Directory) then iterate
    x = self~value(r["XObject"]); if \x~isA(.Directory) then iterate
    do k over x~allIndexes~sort
      o = self~value(x[k]); if \o~isA(.PdfStream) then iterate
      if self~value(o~dict["Subtype"]) \== "/Image" | seen~hasIndex(o~identityHash) then iterate
      seen~put(o~identityHash); no += 1; n = "picture" no~right(3, 0) self~value(o~dict["Width"])"x"self~value(o~dict["Height"])
      made[n] = o~data; out~append(.OodArchivePart~new(n, o~data~length, o~data, .true))
    end
  end
  return out
unmade:
  c = condition("O"); why = c~message; if c~additional \== .nil then if c~additional~items > 0 then why = c~additional[1]
  signal others
::method content
  expose made
  use strict arg part
  return made[part~name]

::class PdfRef
::attribute number get
::method init
  expose number
  use strict arg number
::class PdfString
::attribute bytes get
::method init
  expose bytes
  use strict arg bytes
::class PdfStream
::attribute dict get
::attribute data get
::method init
  expose dict data
  use strict arg dict, data
::class PdfWord subclass string           -- a bare word: an operator, obj, endobj

/* ---- the file's own notation ---- */
::class PdfReader
::attribute at
::attribute ended get
::constant ENDS ("20090a0d0c00"x || "()<>[]{}/%")
::constant BLANK "20090a0d0c00"x
::method init
  expose s at ended n
  use strict arg s, at
  ended = .false; n = s~length
::method skip                             -- to what comes next, and where that is
  expose s at n
  do forever
    k = s~verify(self~BLANK, , at); if k = 0 then do; at = n + 1; return at; end
    at = k
    if s~subchar(at) \== "%" then return at
    k = s~verify("0a0d"x, "M", at); if k = 0 then do; at = n + 1; return at; end
    at = k
  end
::method next                             -- .nil at the end (ended is .true then) or for null
  expose s at ended n
  self~skip
  if at > n then do; ended = .true; return .nil; end
  c = s~subchar(at)
  select case c
    when "/" then do
      e = s~verify(self~ENDS, "M", at + 1); if e = 0 then e = n + 1
      t = s~substr(at, e - at); at = e
      if t~pos("#") > 0 then do; k = t~pos("#")
        do while k > 0; h = t~substr(k + 1, 2); if h~dataType("X") & h~length = 2 then t = t~left(k - 1) || h~x2c || t~substr(k + 3); k = t~pos("#", k + 1); end
      end
      return t
    end
    when "(" then return self~letters
    when "<" then do
      if s~substr(at + 1, 1) == "<" then do; at += 2; return self~pairs; end
      e = s~pos(">", at); if e = 0 then e = n + 1
      h = s~substr(at + 1, e - at - 1); at = e + 1
      return .PdfString~new(hexText(h))
    end
    when "[" then do
      at += 1; a = .array~new
      do forever
        self~skip; if at > n then return a
        if s~subchar(at) == "]" then do; at += 1; return a; end
        x = self~next
        if x~isA(.PdfWord) then if x~string == "R" & a~items > 1 then do; r = .PdfRef~new(a[a~items - 1]); a~delete(a~items); a[a~items] = r; iterate; end
        a~append(x)
      end
    end
    when "]", ")", "}", "{", ">" then do; at += 1; return .PdfWord~new(c); end
    otherwise nop
  end
  e = s~verify(self~ENDS, "M", at); if e = 0 then e = n + 1
  t = s~substr(at, e - at); at = e
  if isN(t) then return t
  if t == "null" then return .nil
  return .PdfWord~new(t)
::method pairs private                    -- << /Key value ... >>
  expose s at n
  d = .directory~new; last = .array~new; key = .nil
  do forever
    self~skip; if at > n then return d
    if s~substr(at, 2) == ">>" then do; at += 2; return d; end
    x = self~next
    if key == .nil then do; if x~isA(.string) then key = x~substr(2); iterate; end
    -- "7 0 R" is one value
    if isW(x) then do
      was = at; g = self~next
      if g~isA(.string) then if isW(g) then do; r = self~next; if r~isA(.PdfWord) then if r~string == "R" then do; d[key] = .PdfRef~new(x + 0); key = .nil; iterate; end; end
      at = was
    end
    if x \== .nil then d[key] = x
    key = .nil
  end
::method letters private
  expose s at n
  at += 1; deep = 1; out = .mutableBuffer~new
  do while at <= n
    k = s~verify("()\" || "0d"x, "M", at); if k = 0 then do; out~append(s~substr(at)); at = n + 1; leave; end
    out~append(s~substr(at, k - at)); c = s~subchar(k); at = k + 1
    select case c
      when "(" then do; deep += 1; out~append(c); end
      when ")" then do; deep -= 1; if deep = 0 then leave; out~append(c); end
      when "0d"x then do; out~append("0a"x); if s~substr(at, 1) == "0a"x then at += 1; end
      otherwise do
        e = s~substr(at, 1); at += 1
        select
          when e~verify("01234567") = 0 then do
            do 2 while s~substr(at, 1)~verify("01234567") = 0 & at <= n; e = e || s~subchar(at); at += 1; end
            v = 0; do i = 1 to e~length; v = v * 8 + e~subchar(i); end
            out~append((v // 256)~d2c)
          end
          when e == "0d"x then if s~substr(at, 1) == "0a"x then at += 1
          when e == "0a"x then nop
          otherwise out~append(e~translate("0a0d09080c"x, "nrtbf"))
        end
      end
    end
  end
  return .PdfString~new(out~string)

/* ---- a font: which character a code is, and how wide ---- */
::class PdfFont
::attribute wide get                      -- two bytes a code
::method init
  expose wide map widths standard first
  use strict arg pdf, d
  wide = .false; map = .directory~new; widths = .directory~new; standard = 500; first = 0
  if \d~isA(.Directory) then return
  if pdf~value(d["Subtype"]) == "/Type0" then do
    wide = .true; standard = 1000
    k = pdf~value(d["DescendantFonts"]); if k~isA(.array) then k = pdf~value(k[1])
    if k~isA(.Directory) then do
      v = pdf~value(k["DW"]); if v~isA(.string) then standard = v
      w = pdf~value(k["W"])
      if w~isA(.array) then do; i = 1
        do while i < w~items
          a = pdf~value(w[i]); b = pdf~value(w[i + 1])
          if b~isA(.array) then do; do j = 1 to b~items; widths[a + j - 1] = pdf~value(b[j]); end; i += 2; end
          else do; v = pdf~value(w[i + 2]); if b - a < 70000 then do j = a to b; widths[j] = v; end; i += 3; end
        end
      end
    end
  end
  else do
    f = pdf~value(d["FirstChar"]); w = pdf~value(d["Widths"])
    if w~isA(.array) & f~isA(.string) then do j = 1 to w~items; v = pdf~value(w[j]); if v~isA(.string) then widths[f + j - 1] = v; end
    if pdf~value(d["Subtype"]) == "/Type3" then do; m = pdf~value(d["FontMatrix"]); if m~isA(.array) then do j over widths~allIndexes; widths[j] = widths[j] * m[1] * 1000; end; end
    self~byName(pdf, pdf~value(d["Encoding"]))
  end
  u = pdf~value(d["ToUnicode"]); if u~isA(.PdfStream) then self~readMap(pdf~streamOf(u))
::method byName private
  expose map
  use strict arg pdf, e
  base = e; if e~isA(.Directory) then base = pdf~value(e["BaseEncoding"])
  do i = 32 to 126; map[i] = i~d2c; end
  if base == "/MacRomanEncoding" then high = macRoman(); else high = winAnsi()
  do i = 128 to 255; v = high~word(i - 127); if v > 0 then map[i] = .OodPdf~utf8(v); end
  if \e~isA(.Directory) then return
  l = pdf~value(e["Differences"]); if \l~isA(.array) then return
  i = 0
  do x over l
    if isW(x) then do; i = x; iterate; end
    n = x~substr(2); v = glyph(n); if v > 0 then map[i] = .OodPdf~utf8(v)
    i += 1
  end
::method readMap private                  -- beginbfchar <01> <0041> ..., beginbfrange <01> <05> <0041> or [<0041> ...]
  expose map
  use strict arg s
  a = 1
  do forever
    c = s~pos("beginbfchar", a); r = s~pos("beginbfrange", a)
    if c = 0 & r = 0 then leave
    if r = 0 | (c > 0 & c < r) then do; p = .PdfReader~new(s, c + 11); k = 2; end
    else do; p = .PdfReader~new(s, r + 12); k = 3; end
    do forever
      x = p~next; if \x~isA(.PdfString) then leave
      if k = 2 then do; y = p~next; if y~isA(.PdfString) then map[x~bytes~c2d] = utf16(y~bytes); iterate; end
      y = p~next; z = p~next; if \y~isA(.PdfString) then leave
      f = x~bytes~c2d; t = y~bytes~c2d; if t - f > 70000 then iterate
      if z~isA(.array) then do i = 1 to z~items; if z[i]~isA(.PdfString) then map[f + i - 1] = utf16(z[i]~bytes); end
      else if z~isA(.PdfString) then do i = 0 to t - f
        b = z~bytes; l = b~length; if l < 2 then b = b~right(2, "00"x)
        map[f + i] = utf16(b~left(b~length - 2) || ((b~right(2)~c2d + i) // 65536)~d2c(2))
      end
    end
    a = p~at
  end
::method codes                            -- .array~of(text, width) for each code; 32: a blank
  expose wide map widths standard
  use strict arg b
  out = .array~new
  if wide then do i = 1 to b~length by 2
    c = b~substr(i, 2)~c2d; t = map[c]; if t == .nil then t = ""
    w = widths[c]; if w == .nil then w = standard
    out~append(t); out~append(w); out~append(0)
  end
  else do i = 1 to b~length
    c = b~subchar(i)~c2d; t = map[c]; if t == .nil then t = ""
    w = widths[c]; if w == .nil then w = standard
    out~append(t); out~append(w); out~append(c = 32)
  end
  return out

/* ---- where the text stands: lines and blanks are found by the places ---- */
::class PdfPen
::attribute font
::attribute size
::attribute leading
::attribute charGap
::attribute wordGap
::attribute stretch
::method init
  expose font size leading charGap wordGap stretch page tm lm out lastX lastY lastSize any
  font = .nil; size = 1; leading = 0; charGap = 0; wordGap = 0; stretch = 1
  page = .array~of(1, 0, 0, 1, 0, 0); tm = page; lm = page; out = .mutableBuffer~new(, 8192); any = .false
::method state
  expose font size leading charGap wordGap stretch page
  return .array~of(font, size, leading, charGap, wordGap, stretch, page)
::method "state="
  expose font size leading charGap wordGap stretch page
  use strict arg a
  font = a[1]; size = a[2]; leading = a[3]; charGap = a[4]; wordGap = a[5]; stretch = a[6]; page = a[7]
::method begin
  expose tm lm
  tm = .array~of(1, 0, 0, 1, 0, 0); lm = tm
::method turn
  expose page
  use strict arg m
  page = times(m, page)
::method place
  expose tm lm
  use strict arg m
  tm = m; lm = m
::method move
  expose tm lm
  use strict arg x, y
  lm = .array~of(lm[1], lm[2], lm[3], lm[4], x * lm[1] + y * lm[3] + lm[5], x * lm[2] + y * lm[4] + lm[6]); tm = lm
::method nextLine
  expose leading
  self~move(0, -leading)
::method shift                            -- thousandths, to the left
  expose tm size stretch
  use strict arg k
  w = -k / 1000 * size * stretch
  tm = .array~of(tm[1], tm[2], tm[3], tm[4], w * tm[1] + tm[5], w * tm[2] + tm[6])
::method write
  expose font size charGap wordGap stretch page tm out lastX lastY lastSize any dirX dirY
  use strict arg s
  if \s~isA(.PdfString) | font == .nil then return
  t = ""; w = 0; c = font~codes(s~bytes)
  do i = 1 to c~items by 3
    t = t || c[i]; w += c[i + 1] / 1000 * size + charGap; if c[i + 2] then w += wordGap
  end
  w = w * stretch
  numeric digits 9
  m = times(tm, page); x = m[5]; y = m[6]; h = max(abs(m[4]), abs(m[2]), abs(m[3])) * abs(size)
  ux = m[1]; uy = m[2]; u = max(abs(ux), abs(uy)); if u = 0 then u = 1
  tm = .array~of(tm[1], tm[2], tm[3], tm[4], w * tm[1] + tm[5], w * tm[2] + tm[6])
  if any then do                          -- along: on the way the text runs; off: to its side
    along = ((x - lastX) * dirX + (y - lastY) * dirY); off = abs((x - lastX) * dirY - (y - lastY) * dirX)
    g = max(h, lastSize, 0.1)
    if off > g * 0.5 | along < -g * 1.5 then out~append("0a"x)
    else if along > g * 1.5 then do; if \ends(out) then out~append("  "); end
    else if along > g * 0.18 then if \ends(out) & t~left(1) \== " " then out~append(" ")
  end
  out~append(t)
  r = abs(ux) + abs(uy); if r = 0 then r = 1
  k = 1 / sqrt2(ux * ux + uy * uy); dirX = ux * k; dirY = uy * k
  lastX = x + w * ux; lastY = y + w * uy; lastSize = h; any = .true
::method result                           -- its lines, no blanks at their ends, no empty ones
  expose out
  r = .mutableBuffer~new
  do l over out~string~makeArray("0a"x); l = l~strip("T"); if l \== "" then r~append(l, "0a"x); end
  return r~string

::routine oodHolds public                 -- is it a file that holds others, or a text: a zip file, a document, a PDF file?
  use strict arg bytes
  return .OodArchive~is(bytes) | .OodPdf~is(bytes)
::routine oodHolder public
  use strict arg bytes
  if .OodArchive~is(bytes) then return .OodArchive~new(bytes)
  return .OodPdf~new(bytes)

::routine ends
  use strict arg b
  l = b~length; if l = 0 then return .true
  return b~substr(l, 1)~verify(" " || "0a"x) = 0
::routine sqrt2
  numeric digits 9
  use strict arg v
  if v <= 0 then return 1
  r = v; if r < 1 then r = 1
  do 60; n = (r + v / r) / 2; if abs(n - r) < r * 1e-7 then leave; r = n; end
  return n
::routine times
  numeric digits 9
  use strict arg a, b
  return .array~of(a[1] * b[1] + a[2] * b[3], a[1] * b[2] + a[2] * b[4], a[3] * b[1] + a[4] * b[3], a[3] * b[2] + a[4] * b[4], -
                   a[5] * b[1] + a[6] * b[3] + b[5], a[5] * b[2] + a[6] * b[4] + b[6])
::routine pastPicture                     -- BI ... ID bytes EI
  use strict arg s, at
  a = s~pos("ID", at); if a = 0 then return s~length + 1
  do forever
    a = s~pos("EI", a + 2); if a = 0 then return s~length + 1
    if s~substr(a - 1, 1)~verify("20090a0d"x) = 0 & s~substr(a + 2, 1)~verify("20090a0d"x) = 0 then return a + 2
  end
::routine isW                             -- of anything the file may hold
  use strict arg x
  if x~isA(.string) then return x~dataType("W")
  return .false
::routine isN
  use strict arg x
  if x~isA(.string) then return x~dataType("N")
  return .false
::routine hexText
  use strict arg h
  h = h~changeStr(" ", "")~changeStr("0a"x, "")~changeStr("0d"x, "")~changeStr("09"x, ""); e = h~pos(">"); if e > 0 then h = h~left(e - 1)
  if h~length // 2 = 1 then h = h"0"
  if \h~dataType("X") then return ""
  return h~x2c
::routine ascii85
  use strict arg d
  out = .mutableBuffer~new; e = d~pos("~>"); if e > 0 then d = d~left(e - 1)
  d = d~changeStr("0a"x, "")~changeStr("0d"x, "")~changeStr(" ", "")~changeStr("z", "!!!!!"); n = d~length
  do i = 1 to n by 5
    p = d~substr(i, 5, "u"); v = 0; do j = 1 to 5; v = v * 85 + p~subchar(j)~c2d - 33; end
    b = (v // 4294967296)~d2c(4); k = min(5, n - i + 1) - 1; out~append(b~left(k))
  end
  return out~string
::routine unpredicted                     -- PNG's filters, line by line
  use strict arg pdf, d, p
  if \p~isA(.Directory) then return d
  k = pdf~value(p["Predictor"]); if k == .nil then return d
  if k < 10 then return d
  c = pdf~value(p["Columns"]); if c == .nil then c = 1
  n = pdf~value(p["Colors"]); if n == .nil then n = 1
  b = pdf~value(p["BitsPerComponent"]); if b == .nil then b = 8
  bpp = max(1, n * b % 8); w = (c * n * b + 7) % 8
  out = .mutableBuffer~new; up = "00"x~copies(w)
  do a = 1 to d~length by w + 1
    f = d~subchar(a)~c2d; l = d~substr(a + 1, min(w, d~length - a)); if l~length < w then leave
    if f > 0 then do
      r = .mutableBuffer~new(, w)
      do i = 1 to w
        x = 0; y = up~subchar(i)~c2d; z = 0
        if i > bpp then do; x = r~subchar(i - bpp)~c2d; z = up~subchar(i - bpp)~c2d; end
        select case f
          when 1 then v = x
          when 2 then v = y
          when 3 then v = (x + y) % 2
          otherwise do; q = x + y - z; pa = abs(q - x); pb = abs(q - y); pc = abs(q - z)
            if pa <= pb & pa <= pc then v = x; else if pb <= pc then v = y; else v = z
          end
        end
        r~append(((l~subchar(i)~c2d + v) // 256)~d2c)
      end
      l = r~string
    end
    out~append(l); up = l
  end
  return out~string
::routine textString                      -- a string of the file's own words: UTF-16, or much like Latin 1
  use strict arg b
  if b~left(2) == "FEFF"x then return utf16(b~substr(3))
  if b~left(3) == "EFBBBF"x then return b~substr(4)
  if b~verify(xrange("20"x, "7e"x)) = 0 then return b
  out = ""; high = winAnsi()
  do i = 1 to b~length; c = b~subchar(i)~c2d; if c > 127 then out = out || .OodPdf~utf8(high~word(c - 127)); else out = out || c~d2c; end
  return out
::routine utf16
  use strict arg b
  out = ""; i = 1
  do while i < b~length
    c = b~substr(i, 2)~c2d; i += 2
    if c >= 55296 & c < 56320 & i < b~length then do; c = 65536 + (c - 55296) * 1024 + b~substr(i, 2)~c2d - 56320; i += 2; end
    if c = 61623 then c = 8226; if c = 61607 then c = 9642   -- (Word's and Symbol's points of a list)
    if c >= 64256 & c <= 64260 then out = out || word("ff fi fl ffi ffl", c - 64255)   -- (fi as one sign is f and i)
    else if c > 0 then out = out || .OodPdf~utf8(c)
  end
  return out
::routine glyph                           -- a sign's name -> its number
  use strict arg n
  if n~length = 1 then return n~c2d
  if \.local~hasEntry("OOD.GLYPHS") then do
    d = .directory~new; do p over ("AE=198 Aacute=193 Acaron=461 Acircumflex=194 Adieresis=196 Agrave=192 Aring=197 Atilde=195 Cacute=262 " || -
    "Ccaron=268 Ccedilla=199 Ccircumflex=264 Dcaron=270 Dcedilla=7696 Eacute=201 Ecaron=282 Ecedilla=552 " || -
    "Ecircumflex=202 Edieresis=203 Egrave=200 Eth=208 Etilde=7868 Euro=8364 Gacute=500 Gcaron=486 Gcedilla=290 " || -
    "Gcircumflex=284 Iacute=205 Icaron=463 Icircumflex=206 Idieresis=207 Igrave=204 Itilde=296 Lacute=313 " || -
    "Lcaron=317 Lcedilla=315 Lslash=321 Nacute=323 Ncaron=327 Ncedilla=325 Ngrave=504 Ntilde=209 OE=338 Oacute=211 " || -
    "Ocaron=465 Ocircumflex=212 Odieresis=214 Ograve=210 Oslash=216 Otilde=213 Racute=340 Rcaron=344 Rcedilla=342 " || -
    "Sacute=346 Scaron=352 Scedilla=350 Scircumflex=348 Tcaron=356 Tcedilla=354 Thorn=222 Uacute=218 Ucaron=467 " || -
    "Ucircumflex=219 Udieresis=220 Ugrave=217 Uring=366 Utilde=360 Yacute=221 Ycircumflex=374 Ydieresis=376 " || -
    "Ygrave=7922 Ytilde=7928 Zacute=377 Zcaron=381 Zcircumflex=7824 aacute=225 acaron=462 acircumflex=226 acute=180 " || -
    "adieresis=228 ae=230 agrave=224 ampersand=38 aring=229 asciicircum=94 asciitilde=126 asterisk=42 at=64 " || -
    "atilde=227 backslash=92 bar=124 braceleft=123 braceright=125 bracketleft=91 bracketright=93 brokenbar=166 " || -
    "bullet=8226 cacute=263 ccaron=269 ccedilla=231 ccircumflex=265 cedilla=184 cent=162 colon=58 comma=44 " || -
    "copyright=169 currency=164 dagger=8224 daggerdbl=8225 dcaron=271 dcedilla=7697 degree=176 dieresis=168 " || -
    "divide=247 dollar=36 dotlessi=305 eacute=233 ecaron=283 ecedilla=553 ecircumflex=234 edieresis=235 egrave=232 " || -
    "eight=56 ellipsis=8230 emdash=8212 endash=8211 equal=61 eth=240 etilde=7869 exclam=33 exclamdown=161 ff=64256 " || -
    "ffi=64259 ffl=64260 fi=64257 five=53 fl=64258 florin=402 four=52 fraction=8260 gacute=501 gcaron=487 " || -
    "gcedilla=291 gcircumflex=285 germandbls=223 grave=96 greater=62 guillemotleft=171 guillemotright=187 " || -
    "guilsinglleft=8249 guilsinglright=8250 hyphen=45 iacute=237 icaron=464 icircumflex=238 idieresis=239 " || -
    "igrave=236 itilde=297 lacute=314 lcaron=318 lcedilla=316 less=60 logicalnot=172 lslash=322 macron=175 " || -
    "minus=8722 mu=181 multiply=215 nacute=324 ncaron=328 ncedilla=326 ngrave=505 nine=57 ntilde=241 numbersign=35 " || -
    "oacute=243 ocaron=466 ocircumflex=244 odieresis=246 oe=339 ograve=242 one=49 onehalf=189 onequarter=188 " || -
    "ordfeminine=170 ordmasculine=186 oslash=248 otilde=245 paragraph=182 parenleft=40 parenright=41 percent=37 " || -
    "period=46 periodcentered=183 perthousand=8240 plus=43 plusminus=177 question=63 questiondown=191 quotedbl=34 " || -
    "quotedblbase=8222 quotedblleft=8220 quotedblright=8221 quoteleft=8216 quoteright=8217 quotesinglbase=8218 " || -
    "quotesingle=39 racute=341 rcaron=345 rcedilla=343 registered=174 sacute=347 scaron=353 scedilla=351 " || -
    "scircumflex=349 section=167 semicolon=59 seven=55 six=54 slash=47 space=32 sterling=163 tcaron=357 " || -
    "tcedilla=355 tdieresis=7831 thorn=254 three=51 threequarters=190 trademark=8482 two=50 uacute=250 ucaron=468 " || -
    "ucircumflex=251 udieresis=252 ugrave=249 underscore=95 uring=367 utilde=361 yacute=253 ycircumflex=375 " || -
    "ydieresis=255 yen=165 ygrave=7923 yring=7833 ytilde=7929 zacute=378 zcaron=382 zcircumflex=7825 zero=48 ")~space~makeArray(" "); parse var p k "=" v; d[k] = v; end
    .local["OOD.GLYPHS"] = d
  end
  v = .local["OOD.GLYPHS"][n]; if v \== .nil then return v
  if n~left(3) == "uni" & n~substr(4)~dataType("X") & n~length = 7 then return n~substr(4)~x2d
  if n~left(1) == "u" & n~substr(2)~dataType("X") & n~length >= 5 & n~length <= 7 then return n~substr(2)~x2d
  return 0
::routine winAnsi                         -- 128 to 255
  return "8364 0 8218 402 8222 8230 8224 8225 710 8240 352 8249 338 0 381 0 0 8216 8217 8220 8221 8226 8211 8212 732 " || -
    "8482 353 8250 339 0 382 376 " || -
    "160 161 162 163 164 165 166 167 168 169 170 171 172 173 174 175 176 177 178 179 180 181 182 183 184 185 186 " || -
    "187 188 189 190 191 192 193 194 195 196 197 198 199 200 201 202 203 204 205 206 207 208 209 210 211 212 213 " || -
    "214 215 216 217 218 219 220 221 222 223 224 225 226 227 228 229 230 231 232 233 234 235 236 237 238 239 240 " || -
    "241 242 243 244 245 246 247 248 249 250 251 252 253 254 255 "
::routine macRoman
  return "196 197 199 201 209 214 220 225 224 226 228 227 229 231 233 232 234 235 237 236 238 239 241 243 242 244 246 " || -
    "245 250 249 251 252 8224 176 162 163 167 8226 182 223 174 169 8482 180 168 8800 198 216 8734 177 8804 8805 165 " || -
    "181 8706 8721 8719 960 8747 170 186 937 230 248 191 161 172 8730 402 8776 8710 171 187 8230 160 192 195 213 " || -
    "338 339 8211 8212 8220 8221 8216 8217 247 9674 255 376 8260 8364 8249 8250 64257 64258 8225 183 8218 8222 8240 " || -
    "194 202 193 203 200 205 206 207 204 211 212 63743 210 218 219 217 305 710 732 175 728 729 730 184 733 731 711 "
::routine oodInflate public               -- zlib's wrapping round the estate's inflate
  use strict arg d, most
  if \.local~hasEntry("OOD.INFLATE") then .local["OOD.INFLATE"] = oodZipPackage("Compress.cls")~findClass("Compress")~new
  signal on syntax name whole
  return .local["OOD.INFLATE"]~inflate(d~substr(3, d~length - 6), most)
whole:                                    -- (no check sum at the end, or something behind it)
  signal off syntax
  do k over .array~of(2, 3, 7, 8)         -- (what is cut off: the header, and less or more than the four bytes)
    r = tried(d~substr(3, max(0, d~length - k)), most); if r \== .nil then return r
  end
  t = .OodUi~text("pdf.damaged"); raise syntax 93.900 array(t)
::routine tried
  use strict arg d, most
  signal on syntax
  return .local["OOD.INFLATE"]~inflate(d, most)
syntax: return .nil

::requires "OodUi.cls"
::requires "OodArchive.cls"
