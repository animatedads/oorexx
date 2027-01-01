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

/* OodSpell.cls -- spelling: dictionaries in the form of Hunspell (a .dic and its .aff), and
   which words of a text are to be looked at.  No dialog, and no dictionary of its own.
     d = .OodDictionaries~all("")       -- .array of .array~of("en_GB", path of the .dic)
     s = .OodSpeller~new(path)          -- read
     s~known("houses")  s~suggest("huose", 8)
     oodSpellWords(lines, language)     -- OodSpellWord: word line column length
   In a program its comments and strings are read, in a document all but its code.  Left
   out: words with digits, signs or capitals inside, in capitals only, parts of paths and
   addresses, and names that the program itself has.
   Of Hunspell's rules: affixes (two deep), flags of any form, REP, TRY, ICONV.  Not: words
   put together of others (COMPOUND...), as German does.
   Design: docs/EDITOR.md ("Spelling").  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

/* where dictionaries are: the person's own first, then the system's */
::class OodDictionaries public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::method folders class
  use strict arg own = ""
  sep = .File~separator
  out = .array~new
  if own \== "" then out~append(own || sep"dictionaries")
  p = value("DICPATH", , "ENVIRONMENT"); if p \== "" then out~appendAll(p~makeArray(.File~pathSeparator))
  out~appendAll(.array~of("/usr/share/hunspell", "/usr/share/myspell", "/usr/share/myspell/dicts", "/Library/Spelling"))
  do base over .array~of("/usr/lib/libreoffice/share/extensions", "/opt/libreoffice/share/extensions", "C:\Program Files\LibreOffice\share\extensions")
    if \.File~new(base)~isDirectory then iterate
    do f over .File~new(base)~listFiles; if f~isDirectory & f~name~left(5) == "dict-" then out~append(f~absolutePath); end
  end
  return out
::method all class
  use strict arg own = ""
  out = .array~new; seen = .set~new
  do d over self~folders(own)
    if \.File~new(d)~isDirectory then iterate
    names = .array~new
    do f over .File~new(d)~listFiles
      n = f~name
      if n~right(4)~lower \== ".dic" | n~left(5) == "hyph_" then iterate
      if .File~new(d || .File~separator || n~left(n~length - 4)".aff")~exists then names~append(n~left(n~length - 4))
    end
    do n over names~sort
      if seen~hasIndex(n) then iterate
      seen~put(n); out~append(.array~of(n, d || .File~separator || n".dic"))
    end
  end
  return out
::method likeliest class                  -- by the language of the system; 0: there is none
  use strict arg all
  if all~items = 0 then return 0
  l = value("LC_ALL", , "ENVIRONMENT"); if l == "" then l = value("LANG", , "ENVIRONMENT")
  parse var l l "."
  do i = 1 to all~items; if all[i][1]~caselessEquals(l) then return i; end
  parse var l l "_"
  if l~length = 2 then do i = 1 to all~items; if all[i][1]~left(2)~caselessEquals(l) then return i; end
  return 1

::class OodSpeller public
::attribute words get                     -- word -> its flags
::method init
  expose words suffixes prefixes reps try mine latin flagForm forbidden needs noSuggest partOnly
  use strict arg path
  words = .directory~new; suffixes = .directory~new; prefixes = .directory~new; reps = .array~new; mine = .set~new
  try = "esianrtolcdugmfphbyvkwjqxz"; latin = .false; flagForm = "CHAR"; forbidden = ""; needs = ""; noSuggest = ""; partOnly = ""
  self~readAffixes(oodReadFile(path~left(path~length - 4)".aff"))
  self~readWords(oodReadFile(path))
::method add                              -- a word of the person's own
  expose mine
  use strict arg w
  mine~put(w)
::method readAffixes private
  expose suffixes prefixes reps try latin flagForm forbidden needs noSuggest partOnly
  use strict arg text
  do l over text~makeArray("0a"x)
    l = l~strip("T", "0d"x)
    if l~left(3) == "EFBBBF"x then l = l~substr(4)
    parse var l k a b c d e .
    select case k
      when "SET" then latin = (a~upper~left(8) == "ISO8859-" | a~upper~left(9) == "ISO-8859-" | a~upper == "MICROSOFT-CP1252")
      when "FLAG" then if a == "long" then flagForm = "LONG"; else if a == "num" then flagForm = "NUM"; else if a == "UTF-8" then flagForm = "UTF8"
      when "TRY" then try = self~utf(a)
      when "REP" then if b \== "" then reps~append(.array~of(self~utf(a), self~utf(b)~changeStr("_", " ")))
      when "FORBIDDENWORD" then forbidden = a
      when "NEEDAFFIX" then needs = needs a
      when "ONLYINCOMPOUND" then do; needs = needs a; partOnly = a; end
      when "NOSUGGEST" then noSuggest = a
      when "SFX", "PFX" then do
        if c == "" | (d == "" & c~dataType("W") & (b == "Y" | b == "N")) then do; cross.[k a] = (b == "Y"); iterate; end    -- its head
        parse var c add "/" more
        if add == "0" then add = ""
        if b == "0" then b = ""
        if d == "" then d = "."
        r = .OodAffix~new(a, self~utf(b), self~utf(add), self~utf(d), cross.[k a] == 1, more, k == "PFX")
        t = suffixes; if k == "PFX" then t = prefixes
        add = self~utf(add)
        if add == "" then key = ""; else if k == "PFX" then key = add~left(1); else key = add~right(1)
        key = "K"key
        if \t~hasIndex(key) then t[key] = .array~new
        t[key]~append(r)
      end
      otherwise nop
    end
  end
::method readWords private
  expose words
  use strict arg text
  first = .true
  do l over text~makeArray("0a"x)
    if first then do; first = .false; if l~strip("B", " " || "0d"x)~dataType("W") then iterate; end
    l = l~strip("T", "0d"x)
    p = l~pos("09"x); if p > 0 then l = l~left(p - 1)
    p = l~pos("/"); flags = ""
    do while p > 1 & l~substr(max(1, p - 1), 1) == "\"; l = l~delStr(p - 1, 1); p = l~pos("/", p); end
    if p > 0 then do; flags = l~substr(p + 1)~word(1); l = l~left(p - 1); end
    else do; q = l~wordPos("po:"); if l~pos(" po:") > 0 then l = l~left(l~pos(" po:") - 1); end
    if l == "" then iterate
    l = self~utf(l)
    if words~hasIndex(l) then words[l] = words[l]"09"x || flags; else words[l] = flags
  end
::method utf private                      -- an ISO 8859-1 dictionary's letters as the editor has them
  expose latin
  use strict arg t
  if \latin then return t
  if t~verify(xrange("00"x, "7F"x)) = 0 then return t
  out = ""
  do i = 1 to t~length
    c = t~substr(i, 1); n = c~c2d
    if n < 128 then out = out || c
    else out = out || (192 + n % 64)~d2c || (128 + n // 64)~d2c
  end
  return out
::method has private                      -- a flag in some flags
  expose flagForm
  use strict arg flags, f
  if flags == "" | f == "" then return .false
  select case flagForm
    when "NUM" then return (","flags",")~pos(","f",") > 0
    when "LONG" then do
      do part over flags~makeArray(","); do i = 1 to part~length by 2; if part~substr(i, 2) == f then return .true; end; end
      return .false
    end
    otherwise return flags~pos(f) > 0
  end
::method stands private                   -- is this word, as it is, one in the dictionary that may stand alone?
  expose words forbidden
  use strict arg w
  if \words~hasIndex(w) then return .false
  do f over (words[w]"09"x)~makeArray("09"x)         -- (a word may be there more than once, each with flags of its own)
    if forbidden \== "" then if self~has(f, forbidden) then return .false
    if \self~unfinished(f) then return .true
  end
  return .false
::method known
  expose mine
  use strict arg w
  w = w~changeStr("E28099"x, "'")
  if self~stands(w) | mine~hasIndex(w) then return .true
  if w~right(2) == "'s" then if mine~hasIndex(w~left(w~length - 2)) | mine~hasIndex(oodLower(w~left(w~length - 2))) then return .true
  if self~derived(w) then return .true
  low = oodLower(w)
  if low \== w then do                    -- at the start of a sentence; or all of it in capitals
    c = oodLetters(w)
    if oodLower(c[1]) \== c[1] then do
      if mine~hasIndex(low) then return .true
      rest = w~substr(c[1]~length + 1)
      if rest == oodLower(rest) then return self~stands(low) | self~derived(low)
      if w == oodUpper(w) then do
        t = c[1]oodLower(rest)
        return self~stands(low) | self~derived(low) | self~stands(t) | self~derived(t)
      end
    end
  end
  return .false
::method derived private                  -- with its prefix or suffix, or both, taken off
  expose words suffixes prefixes forbidden
  use strict arg w
  do key over .array~of("K"w~right(1), "K")
    if \suffixes~hasIndex(key) then iterate
    do r over suffixes[key]
      if r~more \== "" then if self~unfinished(r~more) then iterate
      b = r~off(w); if b == .nil then iterate
      if self~flagged(b, r~flag) then return .true
      if r~cross then do pk over .array~of("K" || b~left(1), "K")           -- re-open-ed
        if \prefixes~hasIndex(pk) then iterate
        do p over prefixes[pk]
          if \p~cross then iterate
          if p~more \== "" then if self~unfinished(p~more) then iterate
          s = p~off(b); if s == .nil then iterate
          if self~flagged(s, r~flag) then if self~flagged(s, p~flag) then return .true
        end
      end
      do k2 over .array~of("K" || b~right(1), "K")                          -- a suffix on a suffix
        if \suffixes~hasIndex(k2) then iterate
        do r2 over suffixes[k2]
          if r2~more == "" then iterate
          if \self~has(r2~more, r~flag) then iterate
          s = r2~off(b); if s == .nil then iterate
          if self~flagged(s, r2~flag) then return .true
        end
      end
    end
  end
  do key over .array~of("K"w~left(1), "K")
    if \prefixes~hasIndex(key) then iterate
    do p over prefixes[key]
      if p~more \== "" then if self~unfinished(p~more) then iterate
      b = p~off(w); if b == .nil then iterate
      if self~flagged(b, p~flag) then return .true
    end
  end
  return .false
::method unfinished private               -- an affix after which the word may not end (a German joint)
  expose needs
  use strict arg flags
  do n over needs~makeArray(" "); if n \== "" then if self~has(flags, n) then return .true; end
  return .false
::method flagged private
  expose words forbidden partOnly
  use strict arg w, flag
  if \words~hasIndex(w) then return .false
  do f over (words[w]"09"x)~makeArray("09"x)
    if \self~has(f, flag) then iterate
    if partOnly \== "" then if self~has(f, partOnly) then iterate
    if forbidden \== "" then if self~has(f, forbidden) then iterate
    return .true
  end
  return .false
/* ---- suggestions: what people mistype, one letter wrong, two words run together; then the nearest ---- */
::method suggest
  expose words reps try noSuggest
  use strict arg w, most = 8
  w = w~changeStr("E28099"x, "'")
  out = .array~new; seen = .set~of(w)
  c = oodLetters(w); n = c~items
  capital = n > 0; if capital then capital = oodLower(c[1]) \== c[1]
  low = oodLower(w); c = oodLetters(low)
  tries = .array~new
  if \capital & n > 0 then do             -- a name: paris
    t = oodUpper(c[1]) || low~substr(c[1]~length + 1)
    if self~known(t) then do; out~append(t); seen~put(t); end
  end
  if low \== w then tries~append(w~changeStr("-", " "))
  do r over reps
    a = r[1]; b = r[2]
    if a~left(1) == "^" then do; a = a~substr(2); if low~left(a~length) == a then tries~append(b || low~substr(a~length + 1)); iterate; end
    if a~right(1) == "$" then do; a = a~left(a~length - 1); if low~right(a~length) == a then tries~append(low~left(low~length - a~length) || b); iterate; end
    p = low~pos(a)
    do while p > 0; tries~append(low~left(p - 1) || b || low~substr(p + a~length)); p = low~pos(a, p + 1); end
  end
  do i = 1 to n - 1; d = c~section(1); x = d[i]; d[i] = d[i + 1]; d[i + 1] = x; tries~append(d~makeString("L", "")); end          -- two changed round
  do i = 1 to n; d = c~section(1); d~delete(i); tries~append(d~makeString("L", "")); end                                          -- one too many
  letters = .array~new; do l over oodLetters(oodLower(try)); if \letters~hasItem(l) & l \== "-" & l \== "." then letters~append(l); end
  do l over letters                                                                                                               -- one missing, one wrong
    do i = 1 to n + 1; d = c~section(1); d~insert(l, before(i)); tries~append(d~makeString("L", "")); end
  end
  do l over letters
    do i = 1 to n; d = c~section(1); d[i] = l; tries~append(d~makeString("L", "")); end
  end
  do i = 2 to n                                                                                                                  -- alot
    a = c~section(1, i - 1)~makeString("L", ""); b = c~section(i)~makeString("L", "")
    if (a~length > 1 | a == "a") & b~length > 1 then tries~append(a b)
  end
  do t over tries
    if t == "" | seen~hasIndex(t) then iterate
    seen~put(t)
    good = .true; do part over t~makeArray(" "); if \self~known(part) then do; good = .false; leave; end; end
    if \good then iterate
    if self~refused(t) then iterate
    out~append(t)
    if out~items >= most then leave
  end
  if out~items = 0 & n > 3 then do        -- the nearest words that begin alike
    near = .array~new; first = c[1]
    do x over words~allIndexes
      if x~left(first~length) \== first | abs(x~length - low~length) > 2 then iterate
      k = distance(low, x, 2)
      if k <= 2 then near~append(k || x)
    end
    do x over near~sort
      if self~refused(x~substr(2)) then iterate
      out~append(x~substr(2)); if out~items >= most then leave
    end
  end
  if capital then do i = 1 to out~items; d = oodLetters(out[i]); out[i] = oodUpper(d[1]) || out[i]~substr(d[1]~length + 1); end
  return out
::method refused private
  expose words noSuggest
  use strict arg t
  if noSuggest == "" | \words~hasIndex(t) then return .false
  return self~has(words[t], noSuggest)

::class OodAffix                          -- one line of an affix
::attribute flag
::attribute cross
::attribute more                          -- the flags of what it makes
::method init
  expose flag strip add where cross more front size
  use strict arg flag, strip, add, where, cross, more, front
  where = pattern(where); size = where~items
::method off                              -- the word without it, or .nil
  expose strip add where front size
  use strict arg w
  if front then do
    if w~left(add~length) \== add | w~length <= add~length then return .nil
    b = strip || w~substr(add~length + 1)
  end
  else do
    if w~right(add~length) \== add | w~length <= add~length then return .nil
    b = w~left(w~length - add~length) || strip
  end
  if size = 0 then return b
  c = b; if b~verify(xrange("00"x, "7F"x)) > 0 then c = oodLetters(b)
  if c~isA(.Array) then n = c~items; else n = c~length
  if n < size then return .nil
  at = 0; if \front then at = n - size
  do i = 1 to size
    if c~isA(.Array) then x = c[at + i]; else x = c~substr(at + i, 1)
    p = where[i]
    if p[1] \= p[2]~hasItem(x) then return .nil
  end
  return b
/* ---- helpers ---- */
::routine pattern                         -- [^aeiou]y: .array of .array~of(is it one of them, which)
  use strict arg t
  out = .array~new
  if t == "." then return out
  c = oodLetters(t); i = 1
  do while i <= c~items
    select case c[i]
      when "." then out~append(.array~of(.false, .array~new))
      when "[" then do
        i += 1; is = .true; if c[i] == "^" then do; is = .false; i += 1; end
        set = .array~new
        do while i <= c~items; if c[i] == "]" then leave; set~append(c[i]); i += 1; end
        out~append(.array~of(is, set))
      end
      otherwise out~append(.array~of(.true, .array~of(c[i])))
    end
    i += 1
  end
  return out
::routine before                          -- Array~insert puts it after an index
  use strict arg i
  if i = 1 then return .nil
  return i - 1
::routine distance                        -- how many letters differ, most + 1 when more
  use strict arg a, b, most
  la = a~length; lb = b~length
  do j = 0 to lb; row.j = j; end
  do i = 1 to la
    last = row.0; row.0 = i; least = i; x = a~substr(i, 1)
    do j = 1 to lb
      k = j - 1; now = row.j
      if x == b~substr(j, 1) then v = last; else v = min(last, now, row.k) + 1
      row.j = v; last = now; if v < least then least = v
    end
    if least > most then return most + 1
  end
  return row.lb
::routine oodLetters public               -- a text's letters, UTF-8
  use strict arg t
  out = .array~new; i = 1
  do while i <= t~length
    n = t~substr(i, 1)~c2d; k = 1
    if n >= 240 then k = 4; else if n >= 224 then k = 3; else if n >= 192 then k = 2
    out~append(t~substr(i, min(k, t~length - i + 1))); i += k
  end
  return out
::routine oodLower public                 -- also the letters of western Europe
  use strict arg t
  t = t~lower
  if t~pos("C3"x) = 0 then return t
  do i = 128 to 158; if i \= 151 then t = t~changeStr("C3"x || i~d2c, "C3"x || (i + 32)~d2c); end
  return t
::routine oodUpper public
  use strict arg t
  t = t~upper
  if t~pos("C3"x) = 0 then return t
  do i = 160 to 190; if i \= 183 then t = t~changeStr("C3"x || i~d2c, "C3"x || (i - 32)~d2c); end
  return t

/* words of this trade that no dictionary has */
::routine oodTradeWords public
  return .resources["WORDS"]~makeString("L", " ")~makeArray(" ")
::resource WORDS
Rexx ooRexx ooDialog NetRexx Linux Windows macOS Unix Android COBOL JavaScript TypeScript Python Java Perl Ruby Markdown Unicode Qt GitHub Git
accessor accessors adapter adapters api apis arg args argparse ascii async autosave backend backends bitmap bitmaps boolean booleans callback callbacks caseless
charset charsets checkbox checkboxes checksum checksums classpath cmd codec codecs config configs css csv dataset datasets datatype datatypes debug debugger
deserialize dialog dialogs dir dirs endpoint endpoints enum enums env eof exe filename filenames filesystem formatter formatters frontend getter getters gzip hostname
html http https identifier identifiers iframe init inline inlined int iterator iterators javac jcl json kernel keyword keywords lexer localhost login lookup lookups
metadata middleware mutex namespace namespaces nullable offline online opcode opcodes param params parser parsers pathname pipeline pipelines pixel pixels pluggable
plugin plugins popup popups preprocessor proxy proxies readme refactor refactored refactoring regex regexes renderer renderers repo repos resizable runtime runtimes
scrollbar scrollbars serialize serialized serializer server's setter setters shader shaders spreadsheet sql src startup stderr stdin stdout stylesheet subclass
subclasses subclassed subdirectory subdirectories submenu submenus subprocess substring substrings subsystem symlink symlinks sync syntax sysadmin tab tcp timestamp
timestamps timeout timeouts tokenizer tokenize tokenized toolbar toolbars toolkit tooltip tooltips traceback tuple tuples udp unescaped unicode untyped uri url urls
username usernames utf variadic viewport wasm webhook webhooks whitespace wildcard wildcards workflow workflows workspace workspaces wrapper wrappers xml yaml zip
::END

/* ---- which words of a text ---- */
::class OodSpellWord public
::attribute word
::attribute line
::attribute column
::method init
  expose word line column
  use strict arg word, line, column
::routine oodSpellWords public            -- lang: an OodLanguage
  use strict arg lines, lang
  out = .array~new; state = ""; names = .set~new; fence = .false
  prose = wordPos(lang~name, "plain markdown") > 0
  n = 0
  do l over lines
    n += 1
    if prose then do
      if lang~name == "markdown" then do
        if l~strip~left(3) == "```" then do; fence = \fence; iterate; end
        if fence | l~left(4) == "    " then iterate
        do forever                        -- `code` is no prose, nor is where a link goes
          a = l~pos("`"); if a = 0 then leave
          b = l~pos("`", a + 1); if b = 0 then b = l~length
          l = l~overlay(copies(" ", b - a + 1), a)
        end
        a = l~pos("](")
        do while a > 0
          b = l~pos(")", a); if b = 0 then b = l~length
          l = l~overlay(copies(" ", b - a), a + 1); a = l~pos("](")
        end
      end
      call wordsIn out, l, n, 1, l~length
      iterate
    end
    r = lang~tokens(l, state); state = r[2]; at = 1
    do run over r[1]
      if run[3] == "comment" | run[3] == "string" then call wordsIn out, l, n, run[1], run[1] + run[2] - 1
      else call namesIn names, l~substr(run[1], run[2])
      if run[1] > at then call namesIn names, l~substr(at, run[1] - at)
      at = run[1] + run[2]
    end
    call namesIn names, l~substr(at)
  end
  if names~items = 0 then return out
  few = .array~new
  do w over out; if \names~hasIndex(w~word~lower) then few~append(w); end
  return few
::routine namesIn
  use strict arg names, t
  do w over t~translate(" ", xrange("00"x, "/")xrange(":", "@")xrange("[", "^")"`{|}~")~makeArray(" ")
    if w \== "" then names~put(w~lower)
  end
  return 0
::routine wordsIn                         -- the words in columns a to b of a line
  use strict arg out, l, n, a, b
  letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'" || xrange("80"x, "FF"x)
  signs = "~@\_=<>{}$#|+"
  i = a
  do while i <= b
    i = l~verify(" " || "09"x, "N", i)
    if i = 0 | i > b then leave
    e = l~verify(" " || "09"x, "M", i); if e = 0 | e > b then e = b + 1
    chunk = l~substr(i, e - i)            -- what stands between blanks: no word of it, when it is an address, a path, code
    core = chunk~strip("B", "'")~strip("T", ".")~strip("T", ",")
    skip = chunk~verify(signs, "M") > 0 | chunk~pos("::") > 0 | chunk~pos("/") > 0 & chunk~pos(".") > 0 | chunk~verify("0123456789", "M") > 0
    if \skip then do
      p = core~pos(".")
      if p > 0 & p < core~length then if letters~pos(core~substr(p + 1, 1)) > 0 then skip = .true
      p = chunk~pos("("); if p > 1 then if chunk~substr(p + 1, 1) \== "s" | chunk~pos(")") = 0 then if letters~pos(chunk~substr(p - 1, 1)) > 0 then skip = .true   -- a call; but: word(s)
    end
    if \skip then do
      j = i
      do while j < e
        j = l~verify(letters, "M", j); if j = 0 | j >= e then leave
        k = l~verify(letters, "N", j); if k = 0 | k > e then k = e
        w = l~substr(j, k - j); at = j
        do while w~left(1) == "'"; w = w~substr(2); at += 1; end
        do while w~right(1) == "'"; w = w~left(w~length - 1); end
        do while w~left(1)~c2d >= 128 & w~left(3)~c2d >= 14844032 & w~left(3)~c2d <= 14845951; w = w~substr(4); at += 3; end      -- a quote or dash of typography
        do while w~length > 3 & w~right(3)~c2d >= 14844032 & w~right(3)~c2d <= 14845951; w = w~left(w~length - 3); end
        if w~length > 2 then if \inside(w) then out~append(.OodSpellWord~new(w, n, at))
        j = k
      end
    end
    i = e
  end
  return 0
::routine inside                          -- capitals inside, or nothing but capitals: a name
  use strict arg w
  c = oodLetters(w)
  rest = w~substr(c[1]~length + 1)
  if rest == "" then return .true
  if rest~right(2) == "'s" then rest = rest~left(rest~length - 2)
  return oodLower(rest) \== rest

/* What is kept of a person: words of their own, and the dictionary chosen last. */
::class OodSpellKept public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::attribute words get
::attribute dictionary
::method init
  expose path words dictionary
  use strict arg path = ""                -- "": nothing is kept
  words = .array~new; dictionary = ""
  if path == "" then return
  if \.File~new(path)~exists then return
  signal on syntax name done
  do l over oodReadFile(path)~makeArray("0a"x)
    l = l~strip("T", "0d"x)~strip
    if l~left(12) == "#dictionary " then dictionary = l~substr(13)~strip
    else if l \== "" & l~left(1) \== "#" then words~append(l)
  end
done:
  return
::method add
  expose words
  use strict arg w
  if \words~hasItem(w) then words~append(w)
  return self~keep
::method keep                             -- "" or why not
  expose path words dictionary
  if path == "" then return ""
  signal on syntax name not
  signal on notready name not
  folder = .File~new(path)~parentFile
  if folder \== .nil then if \folder~exists then folder~makeDirs
  s = .stream~new(path)
  if s~open("WRITE REPLACE")~left(5) \== "READY" then return .OodUi~text("cmp.notWritten", path)
  s~charOut("#dictionary" dictionary || "0a"x)
  do w over words; s~charOut(w || "0a"x); end
  s~close
  return ""
not:
  return .OodUi~text("cmp.notWritten", path)

::routine oodSpellerOf public             -- read once
  use strict arg path
  kept = .context~package~local~oodSpellers
  if kept == .nil then do; kept = .directory~new; .context~package~local~oodSpellers = kept; end
  if \kept~hasIndex(path) then do
    s = .OodSpeller~new(path)
    do w over oodTradeWords(); s~add(w); end
    kept[path] = s
  end
  return kept[path]
::routine oodSpellChanged public          -- a text with other words at some places; .nil: it is not as it was
  use strict arg text, places, new
  starts = .array~of(1); p = text~pos("0a"x)
  do while p > 0; starts~append(p + 1); p = text~pos("0a"x, p + 1); end
  do i = places~items to 1 by -1          -- (from the end, so that the rest stays where it is)
    w = places[i]
    if w~line > starts~items then return .nil
    at = starts[w~line] + w~column - 1
    if text~substr(at, w~word~length) \== w~word then return .nil
    text = text~left(at - 1) || new || text~substr(at + w~word~length)
  end
  return text

::requires "OodFindFiles.cls"
::requires "OodUi.cls"
