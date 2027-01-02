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

/* OodEditDesk.cls -- what an editor window works on, without the window: the
   texts that are open, one of them in the editor; bookmarks, names, macros,
   templates and copied pieces over all of them; what is kept for the next time.
     desk = .OodEditDesk~new(editor)
     desk~open(.OodFilePlace~new("a.rex"))   -- shown; one that is open already is only shown
     desk~save(desk~at)                      -- "" or why not
     desk~rows("NAMES", "")                  -- what a side pane lists
   Design: docs/EDITOR.md.  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

/* A text that is open.  It is a place too (OodFindFiles.cls), so that finding
   looks at what the person sees, saved or not, and a replace can be undone. */
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodOpenText public subclass OodPlace
::constant module_version "0.2.0"
::constant module_lastChanged "2027-01-01"
::attribute place get                     -- where it comes from and is saved to; .nil: nowhere yet
::attribute parts                         -- its things while another text is in the editor (OodEditor~detach)
::attribute saved                         -- the text as it was read or saved last
::attribute crlf                          -- its line ends in the file
::method textSet                          -- (v0.110) its character set there (OodTextSet.cls); .nil: none, or all of it is not read
  expose place
  if place == .nil then return .nil
  if \place~isA(.OodFilePlace) | self~isBytes | self~isLarge then return .nil
  if place~writeSet \== .nil then return place~writeSet
  return place~textSet
::attribute lang get
::attribute desk get
::method init
  expose place desk parts saved crlf lang
  use strict arg desk, place, name, lang = ""
  parts = .nil; crlf = .false; saved = ""
  if lang == "" then do
    lang = .OodLanguages~forFile(name)
    if place \== .nil then do
      if place~kind == "DOC" then lang = "markdown"
      else if place~isRexx then lang = "rexx"
    end
  end
  self~init:super(name, "OPEN", "", lang == "rexx")
::method "PLACE="
  expose place
  use strict arg place
::method "LANG="
  expose lang
  use strict arg lang
  self~isRexx = (lang == "rexx")
::method code
  expose place
  if place == .nil then return .nil
  return place~code
::method codeKind
  expose lang
  use strict arg text = ""
  if oodSourceKinds()~hasItem(lang) then return lang
  if self~place \== .nil then return self~place~codeKind(text)
  return oodSourceKind(self~label, text)
::method buffer                           -- its OodTextBuffer
  expose desk parts
  if parts == .nil then return desk~editor~buffer
  return parts["BUFFER"]
::method isLarge                          -- (v0.106) an OodLargeBuffer: no one asks for all of it
  return self~buffer~isLarge
::method text                             -- as it is now; of a large one: nothing
  expose desk parts
  if self~isLarge then return ""
  if parts == .nil then return desk~editor~text
  return parts["BUFFER"]~text
::method lineCount
  expose desk parts
  if parts == .nil then return desk~editor~buffer~lineCount
  return parts["BUFFER"]~lineCount
::method line
  expose desk parts
  use strict arg n
  if parts == .nil then return desk~editor~buffer~line(n)
  return parts["BUFFER"]~line(n)
::method isBytes
  return .false
::method bookmarks
  expose desk parts
  if parts == .nil then return desk~editor~bookmarks
  return parts["MARKS"]
::method put                              -- another text for it, as one edit that can be undone
  expose desk
  use strict arg new
  if self~isLarge then return .OodUi~text("ew.tooLarge")
  return desk~edited(self, new)
::method isChanged
  expose saved
  if self~isLarge then return self~buffer~isChanged
  return self~text \== saved
::method title
  t = self~label
  if self~label~pos(":") = 0 then t = filespec("name", self~label~translate("/", "\"))
  if t == "" then t = self~label
  if self~isChanged then t = "*"t
  return t

/* (v0.105) A file that is open as bytes, in the hex view (OodHexView.cls).  The
   editor has an empty text while this one is shown. */
::class OodOpenBytes public subclass OodOpenText
::attribute doc get                       -- an OodHexDoc: the bytes, the caret, the bookmarks
::method init
  expose doc
  use strict arg desk, place, name
  self~init:super(desk, place, name, "bytes")
  doc = .OodHexDoc~new(.OodBytes~ofFile(place~path))
::method again                            -- as it is in the file now
  expose doc
  at = doc~caret
  doc~bytes~close
  doc = .OodHexDoc~new(.OodBytes~ofFile(self~place~path))
  doc~caret = min(at, doc~bytes~length + 1); doc~anchor = doc~caret
::method isBytes;   return .true
::method isLarge;   return .false
::method isChanged; return self~doc~bytes~isChanged
::method text;      return ""             -- (no text: nothing in it is found or replaced)
::method lineCount; return 1
::method line;      use strict arg n; return ""
::method bookmarks; return .array~new     -- (lines; its own are places: doc~marks)
::method codeKind;  use strict arg text = ""; return ""
::method put;       use strict arg new; return .OodUi~text("ew.notBytes")

::class OodEditDesk public
::attribute largeFrom class               -- of a text in a file larger than this only what is shown is read (OodLargeText.cls)
::method init class
  expose largeFrom
  self~init:super
  largeFrom = 20971520
::attribute editor get
::attribute texts get
::attribute at get                        -- the number of the text in the editor; 0: none
::attribute places                        -- the project's or folder's places (an array), to open from; not opened yet
::attribute clips get                     -- what was copied, the last first
::attribute macros get                    -- name -> OodEditMacro
::attribute templates get
::attribute recent get                    -- files closed or saved, the last first
::attribute hits                          -- the last search's
::attribute folder                        -- of what is kept; "": nothing is
::method init
  expose editor texts at places clips macros templates recent hits news folder
  use strict arg editor, folder = ""
  texts = .array~new; at = 0; places = .array~new; clips = .array~new; hits = .array~new; recent = .array~new
  macros = .directory~new; templates = .OodTemplates~new; news = 0
  editor~templates = templates
  if folder \== "" then self~readKept
::method current
  expose texts at
  if at = 0 then return .nil
  return texts[at]
/* ---- opening, showing, closing ---- */
::method keyOf                            -- what makes two places the same one
  use strict arg p
  if p~isA(.OodOpenText) then do
    if p~place == .nil then return "NEW" p~identityHash
    return self~keyOf(p~place)
  end
  if p~isA(.OodFilePlace) then return "FILE" .File~new(p~path)~absolutePath
  if p~isA(.OodCodePlace) then return "CODE" p~form~identityHash p~target~makeString("L", " ")~upper
  if p~isA(.OodDocPlace) then return "DOC" p~doc~identityHash
  return "PLACE" p~identityHash
::method opened                           -- the open text of a place, or .nil
  expose texts
  use strict arg p
  if p~isA(.OodOpenText) then return p
  k = self~keyOf(p)
  do t over texts; if self~keyOf(t) == k then return t; end
  return .nil
::method open                             -- answers the open text; refuses what cannot be read.  (v0.105) a file that is no text, or large: as bytes
  expose texts editor
  use strict arg p, asBytes = .false
  t = self~opened(p)
  if t \== .nil then do; self~show(texts~index(t)); return t; end
  file = p~isA(.OodFilePlace)
  large = .nil
  if file & \asBytes then if self~isLarge(p~path) then do
    b = .OodBytes~ofFile(p~path)
    if \oodIsBinary(b~read(1, 8000)) then large = .OodLargeBuffer~new(b)
    if large \== .nil then if large~longStretch then large = .nil   -- (lines without an end: no text)
    if large == .nil then do; b~close; asBytes = .true; end
  end
  if \asBytes & large == .nil then do
    bytes = p~text
    if bytes == .nil then bytes = ""
    if oodIsBinary(bytes) then do
      if \file then raise syntax 93.900 array("no text:" p~label)
      asBytes = .true
    end
  end
  spare = self~current                    -- (an empty text that nobody has used makes room)
  if asBytes then do
    t = .OodOpenBytes~new(self, p, p~label)
    self~fill(t, "")
  end
  else if large \== .nil then do
    t = .OodOpenText~new(self, p, p~label)
    t~crlf = large~crlf
    self~fill(t, "")
    editor~takeBuffer(large)
    editor~after(.false)
  end
  else do
    t = .OodOpenText~new(self, p, p~label)
    t~crlf = bytes~pos("0d0a"x) > 0       -- (the text of a file is read into UTF-8 by its place)
    self~fill(t, bytes)
  end
  if spare \== .nil then if spare~place == .nil then if spare~lineCount = 1 & spare~line(1) == "" & \spare~parts["UNDO"]~canUndo then self~close(texts~index(spare))
  return t
::method isLarge
  use strict arg path
  f = .File~new(path)
  return f~exists & f~length > .OodEditDesk~largeFrom
::method turn                             -- a saved file's text as bytes, or its bytes as text, in the same place; "" or why not
  expose texts at editor
  use strict arg i
  t = texts[i]; p = t~place
  if p == .nil then return .OodUi~text("ew.noName")
  if \p~isA(.OodFilePlace) then return .OodUi~text("hex.onlyFiles")
  if t~isChanged then return .OodUi~text("hex.saveFirst")
  if t~isBytes then do
    if oodIsBinary(t~doc~bytes~read(1, 8000)) then return .OodUi~text("hex.noText")
    place = t~doc~caret
    if \self~isLarge(p~path) then do
      found = p~text                      -- (its set is found out)
      before = .OodTextSet~of(p~textSet~name)~decode(t~doc~bytes~read(1, place - 1))
      place = before~length + 1 - before~countStr("0d0a"x)
    end
  end
  else do
    self~show(i)
    place = editor~sel~caret
    if t~isLarge then place = editor~buffer~byteOf(place)
    else do
      before = t~text~left(place - 1); if t~crlf then before = before~changeStr("0a"x, "0d0a"x)
      b = p~textSet~encode(before); if b \== .nil then place = b~length + 1
    end
  end
  was = t~isBytes
  self~close(i)
  new = self~open(p, \was)
  if was & new~isBytes then place = place
  else if was & new~isLarge then editor~moveTo(editor~buffer~offsetOfByte(place))
  else if was then editor~moveTo(min(place, editor~buffer~length + 1))
  else do; new~doc~caret = min(place, new~doc~bytes~length + 1); new~doc~anchor = new~doc~caret; new~doc~top = max(1, place - 128 - (place - 1) // 16); end
  j = texts~items                         -- (it is the last now: back to where it was)
  if i < j then do
    texts~delete(j)
    k = i - 1; if k = 0 then k = .nil     -- (.nil: before the first)
    texts~insert(new, k)
    at = i
  end
  return ""
::method newText
  expose news
  use strict arg text = "", name = ""
  news += 1
  if name == "" then name = .OodUi~text("ew.untitled", news)
  t = .OodOpenText~new(self, .nil, name)
  if name~pos(".") = 0 then t~lang = "rexx"
  self~fill(t, "")
  if text \== "" then self~editor~edit(1, 1, text)
  return t
::method fill private
  expose texts editor at
  use strict arg t, bytes
  if at > 0 then texts[at]~parts = editor~detach
  texts~append(t); at = texts~items
  .OodLanguages~use(editor, t~lang)
  editor~setText(bytes)
  t~saved = editor~text
::method show                             -- a text by number into the editor
  expose texts at editor
  use strict arg i
  if i < 1 | i > texts~items | i = at then return
  if at > 0 then texts[at]~parts = editor~detach
  at = i
  parts = texts[i]~parts; texts[i]~parts = .nil
  editor~attach(parts)
::method close                            -- a text put away, saved or not
  expose texts at editor recent
  use strict arg i
  t = texts[i]
  if t~place \== .nil then if t~place~isA(.OodFilePlace) then self~remember(.File~new(t~place~path)~absolutePath)
  if t~isBytes then t~doc~bytes~close
  if t~isLarge then t~buffer~close
  if i = at then do
    t~parts = editor~detach
    texts~delete(i); at = 0
    if texts~items > 0 then self~show(min(i, texts~items))
  end
  else do
    texts~delete(i)
    if i < at then at -= 1
  end
::method remember private
  expose recent
  use strict arg path
  do i = 1 to recent~items; if recent[i] == path then do; recent~delete(i); leave; end; end
  recent~insert(path, .nil)
  do while recent~items > 20; recent~delete(recent~items); end
::method edited                           -- (OodOpenText~put) only what differs is changed, one undo step
  expose texts at editor
  use strict arg t, new
  new = new~changeStr("0d0a"x, "0a"x)~changeStr("0d"x, "0a"x)
  back = at
  self~show(texts~index(t))
  old = editor~text
  if old \== new then do
    n = min(old~length, new~length)
    a = old~compare(new) - 1              -- the same at the start
    if a < 0 then a = n
    b = 0
    do while b < n - a
      if old~substr(old~length - b, 1) \== new~substr(new~length - b, 1) then leave
      b += 1
    end
    caret = editor~sel~caret
    editor~edit(a + 1, old~length - b + 1, new~substr(a + 1, new~length - a - b))
    editor~moveTo(min(caret, new~length + 1))
    editor~after
  end
  self~show(back)
  return ""
/* ---- saving ---- */
::method changedOutside                   -- has somebody else written the file since it was read?
  use strict arg t
  if t~isBytes then return t~doc~bytes~changedOutside
  if t~isLarge then return t~buffer~bytes~changedOutside
  if t~place == .nil then return .false
  if \t~place~isA(.OodFilePlace) then return .false
  if \SysFileExists(t~place~path) then return .false
  signal on syntax name unread
  now = t~place~text~changeStr("0d0a"x, "0a"x)~changeStr("0d"x, "0a"x)
  return now \== t~saved
unread:
  return .false
::method save                             -- "" or why not
  expose texts
  use strict arg i
  t = texts[i]
  if t~place == .nil then return .OodUi~text("ew.noName")
  if t~isBytes then do
    why = t~doc~bytes~save
    if why == "" then self~remember(.File~new(t~place~path)~absolutePath)
    return why
  end
  if t~isLarge then do
    why = self~saveLarge(t)
    if why == "" then self~remember(.File~new(t~place~path)~absolutePath)
    return why
  end
  text = t~text
  bytes = text
  if t~crlf then bytes = text~changeStr("0a"x, "0d0a"x)
  why = t~place~put(bytes)
  if why \== "" then return why
  t~saved = text
  if t~place~isA(.OodFilePlace) then self~remember(.File~new(t~place~path)~absolutePath)
  else do                                 -- (a design tidies its code: shown as it is kept)
    now = t~place~text~changeStr("0d0a"x, "0a"x)
    if now \== text then do; self~edited(t, now); t~saved = now; end
  end
  if self~ownFile(t) == "templates" then self~readTemplates(text)
  if self~ownFile(t) == "macros" then self~readMacros(text)
  return ""
::method saveLarge private
  expose editor
  use strict arg t, path = ""
  r = t~buffer~save(path)
  if r[1] == "" & \r[2] then do          -- (what its undo steps need is not kept: more than 32 MB)
    u = editor~undoStack; if t~parts \== .nil then u = t~parts["UNDO"]
    u~init
  end
  return r[1]
::method saveAs                           -- under another name
  expose texts at editor
  use strict arg i, path
  t = texts[i]
  was = t~place; name = t~label; lang = t~lang
  if t~isBytes then do
    why = t~doc~bytes~saveAs(path)
    if why == "" then do; t~place = .OodFilePlace~new(path); t~label = path; self~remember(.File~new(path)~absolutePath); end
    return why
  end
  if t~isLarge then do
    why = self~saveLarge(t, path)
    if why == "" then do; t~place = .OodFilePlace~new(path); t~label = path; self~remember(.File~new(path)~absolutePath); end
    return why
  end
  set = t~textSet
  t~place = .OodFilePlace~new(path); t~label = path
  if set \== .nil then t~place~textSet = set   -- (v0.110)
  why = self~save(i)
  if why \== "" then do; t~place = was; t~label = name; return why; end
  new = .OodLanguages~forFile(path)
  if new \== lang & new \== "plain" then self~setLang(i, new)
  return ""
::method setLang                          -- read and coloured as another language
  expose texts editor at
  use strict arg i, name
  back = at
  self~show(i)
  texts[i]~lang = name
  d = editor~detach                       -- (completion and the rest belong to a language: fresh ones, the text's own things kept)
  .OodLanguages~use(editor, name)
  do k over .array~of("LANG", "STATES", "BROKER", "HOVERS", "DROPS", "GUARDS", "FIELD", "SEARCHER")
    if k == "LANG" then d[k] = editor~lang
    else if k == "STATES" then d[k] = .OodLineStates~new(editor~lang)
  end
  f = editor~detach
  do k over .array~of("BROKER", "HOVERS", "DROPS", "GUARDS", "FIELD"); d[k] = f[k]; end
  editor~attach(d)
  if texts[i]~isLarge then editor~plainHelp
  self~show(back)
::method reload                           -- as it is in its file (or design) now; can be undone
  expose texts
  use strict arg i
  t = texts[i]
  if t~place == .nil then return
  if t~isBytes then return t~again
  if t~isLarge then do                    -- (not as an edit: a new buffer)
    back = self~current
    self~show(i)
    line = self~editor~buffer~posOf(self~editor~sel~caret)[1]
    t~buffer~close
    self~editor~takeBuffer(.OodLargeBuffer~new(.OodBytes~ofFile(t~place~path)))
    self~editor~moveTo(self~editor~buffer~offsetOf(line, 1)); self~editor~after(.false)
    self~show(texts~index(back))
    return
  end
  bytes = t~place~text
  t~crlf = bytes~pos("0d0a"x) > 0
  self~edited(t, bytes)
  t~saved = t~text
  return
::method unsaved                          -- the texts that are changed
  expose texts
  out = .array~new
  do t over texts; if t~isChanged then out~append(t); end
  return out
/* ---- finding: what is open stands for what is saved ---- */
::method live                             -- places, those that are open as they are now
  use strict arg given
  out = .array~new
  do p over given
    t = self~opened(p)
    if t == .nil then out~append(p)
    else out~append(t)
  end
  return out
::method searchPlaces                     -- everything open and everything of the project
  expose texts places
  out = texts~copy
  do p over places; if self~opened(p) == .nil then out~append(p); end
  return out
::method namePlaces                       -- (v0.103) where a name of the text here may come from or go to, in its language; .nil: it is Rexx, or a language whose names are not read
  t = self~current
  k = .OodNameIndex~kindOf(t)
  if k == "" then return .nil
  out = self~searchPlaces
  if t~place \== .nil then if t~place~isA(.OodFilePlace) then do p over self~live(oodNamePlacesBeside(t~place~path, k, t~text))
    mine = self~keyOf(p); twice = .false
    do o over out; if self~keyOf(o) == mine then do; twice = .true; leave; end; end
    if \twice then out~append(p)
  end
  return out
/* ---- what the side pane lists: .array~of(text, detail, what to do) ----
   what to do: .array~of("OPEN", place), ("GOTO", open text or place, line,
   column, length), ("INSERT", text), ("PLAY", name), ("TEMPLATE", name),
   ("FILE", path) */
::method panes class
  return .array~of("FILES", "NAMES", "MARKS", "FOUND", "CLIPS", "MACROS", "TEMPLATES", "RECENT", "VALUES", "FIELDS")
::method rows
  expose texts places clips macros templates recent hits
  use strict arg pane, filter = "", most = 500, set = (.OodCharSet~of(1)), little = .false
  out = .array~new
  select case pane
    when "FILES" then do
      do t over texts; out~append(.array~of(t~title, .OodUi~text("ew.open"), .array~of("OPEN", t))); end
      do p over places
        if self~opened(p) \== .nil then iterate
        out~append(.array~of(p~label, .OodUi~text("ew.kind."p~kind), .array~of("OPEN", p)))
      end
    end
    when "NAMES" then if self~current \== .nil then do n over self~names(self~current)
      out~append(.array~of(copies("  ", n[4]) || n[1], n[2]~lower, .array~of("GOTO", self~current, n[3], 1, 0)))
    end
    when "VALUES" then if self~current \== .nil then if self~current~isBytes then do
      d = self~current~doc; b = d~bytes~read(min(d~caret, d~anchor), 16)
      do k over .OodByteValues~kinds
        v = .OodByteValues~read(k, b)
        out~append(.array~of(.OodUi~text("hex.k."k~word(1)) || self~sizeText(k), v, .array~of("VALUE", k)))
      end
    end
    when "FIELDS" then if self~current \== .nil then if self~current~isBytes then if self~current~doc~layout \== .nil then do
      d = self~current~doc; most = d~layout~fields~items
      at = d~recordAt(min(d~caret, d~anchor)); b = d~bytes~read(at, d~layout~length)
      do f over d~layout~fields
        v = ""; if f~at < b~length then v = f~read(b~substr(f~at + 1), set, little)
        out~append(.array~of(copies("  ", f~depth) || f~name, v, .array~of("FIELD", f, at + f~at)))
      end
    end
    when "MARKS" then do t over texts
      if t~isBytes then do
        do m over t~doc~marks; out~append(.array~of(t~doc~bytes~read(m, 8)~c2x, t~title~strip("L", "*") oodOffset(m), .array~of("BYTE", t, m))); end
        iterate
      end
      do l over t~bookmarks; out~append(.array~of(t~line(min(l, t~lineCount))~strip, t~title~strip("L", "*") l, .array~of("GOTO", t, l, 1, 0))); end
    end
    when "FOUND" then do h over hits; out~append(.array~of(h~lineText~strip, filespec("name", h~place~label) h~line, .array~of("GOTO", h~place, h~line, h~column, h~length))); end
    when "CLIPS" then do c over clips; out~append(.array~of(c~changeStr("0a"x, " / ")~strip, c~length, .array~of("INSERT", c))); end
    when "MACROS" then do n over macros~allIndexes~sort; out~append(.array~of(n~substr(2), macros[n]~steps~items, .array~of("PLAY", n~substr(2)))); end
    when "TEMPLATES" then do
      lang = "rexx"; if self~current \== .nil then lang = self~current~lang
      do t over templates~for(lang); out~append(.array~of(t~name, t~about, .array~of("TEMPLATE", t~name))); end
    end
    otherwise do f over recent; out~append(.array~of(filespec("name", f), f, .array~of("FILE", f))); end
  end
  if filter == "" & out~items <= most then return out
  few = .array~new
  do r over out
    if filter \== "" then if \r[1]~caselessContains(filter) & \r[2]~string~caselessContains(filter) then iterate
    few~append(r)
    if few~items >= most then leave
  end
  return few
::method sizeText private
  use strict arg k
  n = k~word(2)
  if n = 0 then return ""
  t = " "n * 8
  if n > 1 then t = t" " || .OodUi~text("hex.order."k~word(3))
  return t
::method names                            -- a text's outline: .array~of(name, kind, line, depth)
  use strict arg t
  out = .array~new
  if t~isBytes | t~isLarge then return out
  if t~isRexx then do s over .OodSymbolIndex~new(.array~of(t))~symbols
    out~append(.array~of(s~name, s~kind, s~hit~line, s~owner \== "" & s~kind \== "CLASS"))
  end
  else if .OodNameIndex~kindOf(t) \== "" then do s over .OodNameIndex~new(.array~of(t))~symbols(t)
    out~append(.array~of(s[1], s[2], s[3], s[4]))
  end
  else if t~lang == "markdown" then do
    fence = .false
    do i = 1 to t~lineCount
      l = t~line(i)
      if l~strip~left(3) == "```" then fence = \fence
      if fence | l~left(1) \== "#" then iterate
      n = l~verify("#") - 1
      if n < 1 | n > 6 then iterate
      out~append(.array~of(l~substr(n + 1)~strip, "h"n, i, n - 1))
    end
  end
  else do
    e = self~editor~lang
    if t \== self~current then e = t~parts["LANG"]
    if e~hasMethod("NAMED") then do i = 1 to t~lineCount
      n = e~named(t~line(i))
      if n \== .nil then out~append(.array~of(n[1], n[2], i, 0))
    end
  end
  return out
/* ---- copies, macros ---- */
::method keepClip
  expose clips
  use strict arg text
  if text == "" | text~length > 100000 then return
  do i = 1 to clips~items; if clips[i] == text then do; clips~delete(i); leave; end; end
  clips~insert(text, .nil)
  do while clips~items > 30; clips~delete(clips~items); end
::method keepMacro
  expose macros
  use strict arg name, macro
  macros["n"name] = macro
::method macroNamed
  expose macros
  use strict arg name
  return macros["n"name]
::method dropMacro
  expose macros
  use strict arg name
  macros~remove("n"name)
::method macrosText
  expose macros
  out = .mutableBuffer~new
  do n over macros~allIndexes~sort; out~append("== ", n~substr(2), "0a"x, macros[n]~string, "0a"x); end
  return out~string
::method readMacros
  expose macros
  use strict arg text
  macros = .directory~new
  name = ""; body = ""
  do l over text~changeStr("0d"x, "")~makeArray("0a"x)~~append("== ")
    if l~left(3) == "== " then do
      if name \== "" then self~keepMacro(name, .OodEditMacro~new(body))
      name = l~substr(4)~strip; body = ""
    end
    else body = body || l || "0a"x
  end
::method readTemplates
  expose templates editor
  use strict arg text
  templates = .OodTemplates~new
  templates~read(text)
  editor~templates = templates
/* ---- what is kept: a folder of texts, that a person may edit too ---- */
::method keptFolder class
  h = value("HOME", , "ENVIRONMENT")
  if h == "" then h = value("USERPROFILE", , "ENVIRONMENT")
  if h == "" then return ""
  return h || .File~separator || ".ood-editor"
::method ownFile private                  -- is an open text one of the kept ones?
  expose folder
  use strict arg t
  if folder == "" | t~place == .nil then return ""
  if \t~place~isA(.OodFilePlace) then return ""
  do n over .array~of("templates", "macros"); if .File~new(t~place~path)~absolutePath == .File~new(self~keptPath(n))~absolutePath then return n; end
  return ""
::method spelling                         -- (v0.104) the words of the person's own, and the dictionary they chose
  expose folder spelling
  if \var("SPELLING") then do
    p = ""; if folder \== "" then p = self~keptPath("words")
    spelling = .OodSpellKept~new(p)
  end
  return spelling
::method keptPath
  expose folder
  use strict arg name
  return folder || .File~separator || name".txt"
::method readKept private
  t = self~keptText("templates"); if t \== "" then self~readTemplates(t)
  t = self~keptText("macros"); if t \== "" then self~readMacros(t)
::method keptText
  use strict arg name
  if self~folder == "" then return ""
  signal on syntax name none
  if \SysIsFile(self~keptPath(name)) then return ""
  return oodReadFile(self~keptPath(name))
none:
  return ""
::method keepText                         -- .true if it was written
  expose folder
  use strict arg name, text
  if folder == "" then return .false
  signal on syntax name none
  signal on notready name none
  if \SysIsFileDirectory(folder) then .File~new(folder)~makeDirs
  s = .stream~new(self~keptPath(name))
  if s~open("WRITE REPLACE")~left(5) \== "READY" then return .false
  s~charOut(text); s~close
  return .true
none:
  return .false
::method keepMacros
  return self~keepText("macros", self~macrosText)
/* The session: which files were open and where; options as "name value". */
::method sessionText
  expose texts at recent editor
  use strict arg options = (.array~new)
  out = .array~new
  do o over options; out~append("option" o); end
  do i = 1 to texts~items
    t = texts[i]
    if t~place == .nil then iterate
    if \t~place~isA(.OodFilePlace) then iterate
    if self~ownFile(t) \== "" then iterate
    if t~isBytes then do
      now = "bytes"; if i = at then now = now "shown"
      out~append("open" t~doc~caret t~doc~top "["t~doc~marks~makeString("L", " ")"]" now || "09"x || .File~new(t~place~path)~absolutePath)
      iterate
    end
    if i = at then do; caret = editor~sel~caret; top = 1; if editor~view \== .nil then top = editor~view~topRow; end
    else do; caret = t~parts["SEL"]~caret; top = t~parts["TOP"]; end
    now = ""; if i = at then now = "shown"
    out~append("open" caret top "["t~bookmarks~makeString("L", " ")"]" now || "09"x || .File~new(t~place~path)~absolutePath)
  end
  do r over recent; out~append("recent" r); end
  return out~makeString("L", "0a"x) || "0a"x
::method restore                          -- a session's files opened again (withFiles) and its recent ones; answers the options
  expose texts at recent editor
  use strict arg text, withFiles = .true
  options = .array~new; shown = .nil
  do l over text~makeArray("0a"x)
    parse var l what rest
    select case what
      when "option" then options~append(rest)
      when "recent" then if \recent~hasItem(rest) then recent~append(rest)
      when "open" then do
        if \withFiles then iterate
        parse var rest caret top "[" marks "]" now "09"x path
        if \SysIsFile(path) then iterate
        if \self~openQuietly(path, now~wordPos("bytes") > 0) then iterate
        if now~wordPos("shown") > 0 then shown = texts[at]
        if texts[at]~isBytes then do
          d = texts[at]~doc; n = d~bytes~length
          if caret~dataType("W") & top~dataType("W") then do; d~caret = max(1, min(caret, n + 1)); d~anchor = d~caret; d~top = max(1, min(top, n + 1)); end
          do m over marks~space~makeArray(" "); if m~dataType("W") then if m >= 1 & m <= n then d~marks~append(m); end
          iterate
        end
        else if now~wordPos("bytes") > 0 then iterate
        editor~moveTo(min(caret, editor~buffer~length + 1))
        do m over marks~space~makeArray(" "); if m~dataType("W") then if m <= editor~buffer~lineCount then editor~toggleBookmark(m); end
        editor~holdView
        if editor~view \== .nil then editor~view~setTop(top, 1)
      end
      otherwise nop
    end
  end
  if shown \== .nil then self~show(texts~index(shown))
  return options
::method openQuietly private
  use strict arg path, asBytes = .false
  signal on syntax name not
  self~open(.OodFilePlace~new(path), asBytes)
  return .true
not:
  return .false

::requires "OodUi.cls"
::requires "OodRichEdit.cls"
::requires "OodTemplates.cls"
::requires "OodFindFiles.cls"
::requires "OodNameIndex.cls"
::requires "OodSpell.cls"
::requires "OodLanguages.cls"
::requires "OodHexView.cls"
