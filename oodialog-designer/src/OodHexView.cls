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

/* OodHexView.cls -- bytes shown and changed: their offsets, two digits for each, and their
   characters beside.  Digits are typed on the one side, characters on the other (Tab).
     view = .OodHexView~new(listener)       -- an OodSurfaceControl; OodHexDlg.cls binds it to a dialog
     view~show(.OodHexDoc~new(bytes))       -- an OodBytes with its caret, selection and bookmarks
     view~run("undo")                       -- a command by name
   The listener is told: hexNote(what), what: CARET, BYTES, MARKS, MODE, SAY (view~said), or a
   command that is not the view's (find, gotoLine, deskSave ...).
   Places count from 1; what is shown and typed as an offset counts from 0.
   Design: docs/HEX.md.  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
::options digits 20

/* One file's bytes and where one is in them. */
::class OodHexDoc public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::attribute bytes get
::attribute caret                         -- 1 to the length + 1
::attribute anchor                        -- the selection's other end; the caret: none
::attribute low                           -- the second digit of the byte is typed next
::attribute top                           -- the first byte shown
::attribute layout                        -- (v0.111) an OodCopyRecord: what the records are, or .nil
::attribute first                         -- where the first of them begins
::attribute marks get                       -- bookmarks, places in order
::method recordAt                         -- where the record begins that holds a place
  expose layout first
  use strict arg at
  if layout == .nil then return 0
  if at < first then return first
  return at - (at - first) // layout~length
::method init
  expose bytes caret anchor low top marks layout first
  use strict arg bytes
  layout = .nil; first = 1
  caret = 1; anchor = 1; low = .false; top = 1; marks = .array~new
  bytes~places = marks                    -- (they move with their bytes)

::class OodHexView public subclass OodSurfaceControl
::attribute doc get
::attribute side get                      -- HEX or TEXT: where what is typed goes
::attribute overwrite get
::attribute perRow get
::attribute charset get                   -- an OodCharSet
::attribute unit get                      -- (v0.111) bytes that are shown as one: 1, 2, 4, 8
::attribute little get                    -- and with the little end first: their digits stand the other way round, as the number is read
::attribute fontSize get
::attribute said get
::attribute pattern                       -- what was looked for last (OodBytePattern), or .nil
::attribute bar                           -- a scroll bar's setRange(0, n), setPos(p), or .nil
::method init unguarded
  expose listener doc side overwrite perRow charset fontSize cellW cellH said pattern bar barWas fontKey unit little
  unit = 1; little = .false
  use strict arg listener = .nil
  self~init:super
  doc = .nil; side = "HEX"; overwrite = .true; perRow = 16; charset = .OodCharSet~of(1); fontSize = 10
  cellW = 0; cellH = 0; said = ""; pattern = .nil; bar = .nil; barWas = ""; fontKey = ""
::method redraw unguarded                 -- (nothing to show: the control is hidden)
  expose doc
  if doc \== .nil then self~redraw:super
::method tell unguarded private
  expose listener
  use strict arg what
  if listener \== .nil then listener~hexNote(what)
::method sayFail unguarded private
  use strict arg t
  self~tellSaid(t)
  return 0
::method tell2 unguarded                  -- (the find window changed the bytes)
  use strict arg what
  self~tell(what)
::method tellSaid unguarded private
  expose said
  use strict arg said
  self~tell("SAY")
::method show unguarded
  expose doc dragging
  use strict arg doc
  dragging = .false
  self~redraw
::method "PERROW=" unguarded
  expose perRow doc
  use strict arg n
  perRow = max(4, min(64, n))
  if doc \== .nil then doc~top = doc~top - (doc~top - 1) // perRow
  self~redraw
::method "CHARSET=" unguarded
  expose charset
  use strict arg charset
  self~redraw
::method words unguarded                  -- 1; or 2, 4, 8 bytes as one, "L" or "B": the end that comes first
  expose unit little perRow doc
  use strict arg unit, order = "B"
  little = (unit > 1 & order == "L")
  if perRow // unit > 0 then self~perRow = perRow + unit - perRow // unit
  if doc \== .nil then doc~low = .false
  self~redraw
/* A row has slots for digits.  With the little end first a byte's slot is not its place in the
   row: in each word they are turned round (in the file's last word as many as there are). */
::method slotOf unguarded private         -- k: from 0; n: how many bytes the row has; it is its own reverse
  expose unit little
  use strict arg k, n
  if \little | k >= n then return k
  g = k - k // unit
  return g + min(unit, n - g) - 1 - (k - g)
::method inRow unguarded private          -- the bytes of the row that begins at a place
  expose doc perRow
  use strict arg at
  return max(0, min(perRow, doc~bytes~length - at + 1))
::method slotsOf unguarded private        -- bytes a up to b of a row: the slots they have, as .array~of(from, to)
  expose unit little
  use strict arg a, b, n
  out = .array~new
  if \little then return out~~append(.array~of(a, b))
  do while a < b
    g = a - a // unit
    if g = a & b - a >= unit then e = b - (b - a) // unit      -- (whole words)
    else e = min(b, g + unit)
    if g = a & b - a >= unit then out~append(.array~of(a, e))
    else out~append(.array~of(self~slotOf(e - 1, n), self~slotOf(a, n) + 1))
    a = e
  end
  return out
::method beside unguarded private         -- the byte whose digits stand left (-1) or right (1) of a place's
  expose doc perRow side little
  use strict arg at, way
  if \little | side == "TEXT" then return at + way
  n = doc~bytes~length; row = at - (at - 1) // perRow; slot = self~slotOf(at - row, self~inRow(row)) + way
  if slot < 0 then do; row -= perRow; if row < 1 then return 1; slot = perRow - 1; end
  if slot >= perRow then do; row += perRow; slot = 0; end
  if row + slot > n then return n + 1
  return row + self~slotOf(slot, self~inRow(row))
::method "FONTSIZE=" unguarded
  expose fontSize cellW
  use strict arg n
  fontSize = max(6, min(n, 32)); cellW = 0
  self~redraw
::method "OVERWRITE=" unguarded
  expose overwrite
  use strict arg overwrite
  self~redraw
::method "SIDE=" unguarded
  expose side doc
  use strict arg side
  if doc \== .nil then doc~low = .false
  self~redraw
/* ---- the selection ---- */
::method start unguarded                  -- the first byte selected, or the caret
  expose doc
  return min(doc~caret, doc~anchor)
::method selected unguarded               -- how many
  expose doc
  return abs(doc~caret - doc~anchor)
::method selectedBytes unguarded
  expose doc
  return doc~bytes~read(self~start, self~selected)
::method copyText unguarded               -- what Ctrl+C takes: digits, or characters
  expose side charset
  n = self~selected
  if n = 0 | n > 1000000 then return ""
  b = self~selectedBytes
  if side == "HEX" then return oodSpacedHex(b)
  return charset~shown(b)
::method moveTo unguarded
  expose doc
  use strict arg at, extend = .false
  doc~caret = max(1, min(at, doc~bytes~length + 1))
  if \extend then doc~anchor = doc~caret
  doc~low = .false
  doc~bytes~endTyping
  self~after
  return 0
::method select unguarded
  expose doc
  use strict arg from, n
  doc~anchor = max(1, min(from, doc~bytes~length + 1))
  doc~caret = max(1, min(from + n, doc~bytes~length + 1))
  doc~low = .false
  doc~bytes~endTyping
  self~after(from)
::method after unguarded private          -- in sight, painted, told
  expose doc perRow
  use strict arg at = (doc~caret), what = "CARET"
  rows = self~rowsShown
  row = (at - 1) % perRow; top = (doc~top - 1) % perRow
  if row < top | row >= top + rows then do
    if row < top & top - row < 3 then top = row
    else if row >= top + rows & row - top - rows < 3 then top = row - rows + 1
    else top = max(0, row - rows % 3)
  end
  doc~top = top * perRow + 1
  self~redraw
  self~tell(what)
/* ---- changing ---- */
::method put unguarded private            -- n bytes at a place replaced, the caret behind what is new
  expose doc
  use strict arg at, n, new, typed = .false
  doc~bytes~edit(at, n, new, typed)
  doc~caret = at + new~length; doc~anchor = doc~caret; doc~low = .false
  self~after(, "BYTES")
::method typed unguarded                  -- characters from the keys, or pasted
  use strict arg text
  self~once("typedIn", text)
::method typedIn unguarded
  expose doc side charset overwrite
  use strict arg text
  if doc == .nil then return 0
  if side == "HEX" then do
    t = oodHexTyped(text)
    if t == "" then return 0
    if \t~dataType("X") then return self~sayFail(.OodUi~text("hex.notHex", text~left(min(30, text~length))))
    if (t~length < 17 & text~space(0) == text) | doc~low then do; do i = 1 to t~length; self~digit(t~subchar(i)); end; return 0; end
    if t~length // 2 = 1 then return self~sayFail(.OodUi~text("hex.odd", t~length))
    b = t~x2c
  end
  else do
    b = charset~bytesOf(text)
    if b == .nil then return self~sayFail(.OodUi~text("hex.noChar", charset~name))
  end
  at = self~start; n = self~selected
  if overwrite then n = min(b~length, doc~bytes~length - at + 1)
  self~put(at, n, b, text~length < 5)
  return 0
::method digit unguarded private
  expose doc overwrite
  use strict arg h
  if \doc~low then do
    at = self~start; n = self~selected
    if overwrite then n = min(1, doc~bytes~length - at + 1)
    old = "00"x
    if n > 0 & overwrite then old = doc~bytes~read(at, 1)
    doc~bytes~edit(at, n, (h || old~c2x~right(1))~x2c, .true)
    doc~caret = at; doc~anchor = at; doc~low = .true
  end
  else do
    at = doc~caret
    doc~bytes~edit(at, 1, (doc~bytes~read(at, 1)~c2x~left(1) || h)~x2c, .true)
    next = at + 1; if overwrite then next = self~beside(at, 1)   -- (put in: byte after byte, as in the file)
    doc~caret = next; doc~anchor = next; doc~low = .false
  end
  self~after(, "BYTES")
::method erase unguarded private          -- the selection, or the byte at (way 0) or before (-1) the caret
  expose doc overwrite
  use strict arg way
  if overwrite then do                    -- (nothing moves up: the places of a binary file mean something)
    if way = -1 then do
      if self~selected = 0 then return self~moveTo(self~beside(self~start, -1))
      return self~moveTo(self~start)
    end
    return self~sayFail(.OodUi~text("hex.noErase"))
  end
  at = self~start; n = self~selected
  if doc~low then way = 0                 -- (the byte begun)
  if n = 0 then do; n = 1; at += way; end
  if at < 1 | at > doc~bytes~length then return
  self~put(at, n, "")
  return
::method cut unguarded                    -- (Ctrl+X has taken them already)
  if self~selected > 0 then self~erase(0)
::method setBytes unguarded               -- written over from a place (a value of the side pane)
  use strict arg at, b
  self~doc~bytes~edit(at, b~length, b)
  self~after(at, "BYTES")
::method fill unguarded                   -- the selection with bytes over and over
  use strict arg b
  n = self~selected; at = self~start
  if n = 0 then return self~sayFail(.OodUi~text("hex.selectFirst"))
  if n > 268435456 then return self~sayFail(.OodUi~text("hex.tooMany"))
  self~doc~bytes~edit(at, n, b~copies(n % b~length + 1)~left(n))
  self~select(at, n)
  self~tell("BYTES")
  return
::method insert unguarded                 -- so many bytes put in at the caret
  use strict arg n, b
  if n < 1 | n > 268435456 then return self~sayFail(.OodUi~text("hex.tooMany"))
  at = self~start
  self~doc~bytes~edit(at, 0, b~copies(n % b~length + 1)~left(n))
  self~select(at, n)
  self~tell("BYTES")
  return
::method turnWords unguarded              -- (v0.111) the selection's words of n bytes the other way round
  use strict arg n
  self~over("hex.notWhole", n, .OodWordTurner~new(n))
::method convert unguarded                -- its characters, from one set of 8 bits into another
  use strict arg from, to
  self~over("", 1, .OodCharSetPair~new(from, to))
::method over unguarded private           -- the selection written over by what maker~make(bytes) gives
  use strict arg whyNot, n, maker
  k = self~selected; at = self~start
  if k = 0 then return self~sayFail(.OodUi~text("hex.selectFirst"))
  if k // n > 0 then return self~sayFail(.OodUi~text(whyNot, n, k))
  if k > 67108864 then return self~sayFail(.OodUi~text("hex.tooManyHere"))
  self~doc~bytes~edit(at, k, maker~make(self~selectedBytes))
  self~select(at, k)
  self~tell("BYTES")
  return
/* ---- commands ---- */
::method run unguarded                    -- .true: done here
  expose doc perRow side overwrite pattern fontSize unit little
  use strict arg what
  if doc == .nil then return .false
  extend = (what~left(6) == "select" & what \== "selectAll")
  move = what; if extend then move = what~substr(7, 1)~lower || what~substr(8)
  c = doc~caret; n = doc~bytes~length
  step = 1; if little & side == "HEX" then do   -- (a word at a time, whole words)
    step = unit
    if extend & "left right"~wordPos(move) > 0 then c = self~wholeWords(c, move == "right")
  end
  select case move
    when "left" then if \extend & self~selected > 0 then self~moveTo(self~start)
      else if extend then self~moveTo(c - step, extend)
      else if doc~low then self~moveTo(c)
      else self~moveTo(self~beside(c, -1))
    when "right" then if \extend & self~selected > 0 then self~moveTo(self~start + self~selected)
      else if extend then self~moveTo(c + step, extend)
      else self~moveTo(self~beside(c, 1))
    when "up" then if c > perRow then self~moveTo(c - perRow, extend)
    when "down" then if (c - 1) % perRow < n % perRow then self~moveTo(c + perRow, extend)
    when "pageUp" then do; k = (self~rowsShown - 1) * perRow; doc~top = max(1, doc~top - k); if c > k then self~moveTo(c - k, extend); else self~moveTo((c - 1) // perRow + 1, extend); end
    when "pageDown" then do; k = (self~rowsShown - 1) * perRow; if doc~top + k <= n + 1 then doc~top = doc~top + k; self~moveTo(c + k, extend); end
    when "home" then self~moveTo(c - (c - 1) // perRow, extend)
    when "end" then self~moveTo(c - (c - 1) // perRow + perRow - 1, extend)
    when "docStart" then self~moveTo(1, extend)
    when "docEnd" then self~moveTo(n + 1, extend)
    when "wordLeft" then self~moveTo(c - 1 - (c + 2) // 4, extend)   -- four bytes: a word
    when "wordRight" then self~moveTo(c + 4 - (c - 1) // 4, extend)
    when "selectAll" then do; doc~anchor = 1; doc~caret = n + 1; doc~low = .false; self~after(doc~top); end
    when "scrollLineUp" then self~scrollRows(-1)
    when "scrollLineDown" then self~scrollRows(1)
    when "backspace" then self~erase(-1)
    when "delete" then self~erase(0)
    when "tabKey", "untab" then do; if side == "HEX" then self~side = "TEXT"; else self~side = "HEX"; self~tell("MODE"); end
    when "toggleOverwrite" then do; self~overwrite = \overwrite; self~tell("MODE"); end
    when "undo", "redo" then do
      if what == "undo" then r = doc~bytes~undo
      else r = doc~bytes~redo
      if r \== .nil then do; doc~caret = min(r[1] + r[2], doc~bytes~length + 1); doc~anchor = r[1]; doc~low = .false; self~after(r[1], "BYTES"); end
    end
    when "findNext", "findPrevious" then do
      if pattern == .nil then return .false   -- (the host asks for one)
      self~findFrom(what == "findPrevious")
    end
    when "toggleBookmark" then self~toggleMark
    when "nextBookmark" then self~gotoMark(1)
    when "previousBookmark" then self~gotoMark(-1)
    when "zoomIn" then do; self~fontSize = fontSize + 1; self~tell("ZOOM"); end
    when "zoomOut" then do; self~fontSize = fontSize - 1; self~tell("ZOOM"); end
    when "zoomNormal" then do; self~fontSize = 10; self~tell("ZOOM"); end
    otherwise return .false
  end
  return .true
::method wholeWords unguarded private     -- the selection's start put to a word's edge; where the caret is then
  expose doc unit
  use strict arg c, onward
  if self~selected > 0 then return c
  at = c - (c - 1) // unit; if \onward then at = min(at + unit, doc~bytes~length + 1)
  doc~anchor = at; doc~caret = at
  return at
::method findFrom unguarded               -- from the selection on; round the end
  expose doc pattern
  use strict arg backwards = .false
  if pattern == .nil then return .false
  at = self~start; if \backwards then if self~selected > 0 then at += 1
  m = doc~bytes~find(pattern, at, backwards); round = ""
  if m == .nil then do
    from = 1; if backwards then from = doc~bytes~length + 1
    m = doc~bytes~find(pattern, from, backwards); round = .OodUi~text("hex.round")
  end
  if m == .nil then do; self~tellSaid(.OodUi~text("hex.notFound")); return .false; end
  self~select(m[1], m[2])
  self~tellSaid(.OodUi~text("hex.foundAt", oodOffset(m[1]), m[1] - 1) round)
  return .true
::method toggleMark unguarded private
  expose doc
  at = self~start; l = doc~marks
  do i = 1 to l~items
    if l[i] = at then do; l~delete(i); self~redraw; self~tell("MARKS"); return; end
    if l[i] > at then leave
  end
  if i > l~items then l~append(at)
  else do; k = i - 1; if k = 0 then k = .nil; l~insert(at, k); end   -- (.nil: before the first)
  self~redraw; self~tell("MARKS")
::method gotoMark unguarded private
  expose doc
  use strict arg way
  l = doc~marks; c = doc~caret
  if l~items = 0 then return
  if way > 0 then do; do m over l; if m > c then return self~moveTo(m); end; self~moveTo(l[1]); end
  else do; do i = l~items to 1 by -1; if l[i] < c then return self~moveTo(l[i]); end; self~moveTo(l[l~items]); end
  return
/* ---- keys ---- */
::method key unguarded
  expose keys
  use strict arg code, shift, control, alt
  if \var("KEYS") then keys = .OodEditKeyMap~new
  if control & \alt & "67 86 88"~wordPos(code) > 0 then return .false   -- (copy, paste, cut: the key proxy's own)
  c = keys~commandFor(code, shift, control, alt)
  if c == .nil then return .false
  return self~command(c)
::method bindKeys unguarded               -- a key map of the host's
  expose keys
  use strict arg keys
::method command unguarded                -- here, or the host's
  use strict arg c
  if \self~once("run", c) then self~tell(c)   -- (outside of once: the host may open a window for it)
  return .true
::method once unguarded                   -- a message to this view, painted once when it is done
  use strict arg message, what
  .OodSurfaceLink~hold
  signal on syntax name failed
  if what == .nil then done = self~send(message)
  else done = self~send(message, what)
  .OodSurfaceLink~unhold
  return done
failed:
  .OodSurfaceLink~unhold
  raise propagate
/* ---- where things are ---- */
::method measure unguarded private
  expose cellW cellH fontKey fontSize
  if cellW > 0 then return
  use strict arg g
  fontKey = "HEX"fontSize
  g~cache~defineFont(fontKey, "Courier New", fontSize)
  z = g~textSize("MMMMMMMMMM", fontKey)
  cellW = z[1] / 10; cellH = z[2] + 2
  if cellW <= 0 then cellW = 8
  if cellH <= 2 then cellH = 16
::method offsetDigits unguarded private
  expose doc
  return max(8, (doc~bytes~length)~d2x~length)
::method hexX unguarded private           -- the left edge of a byte's digits: 0 is the row's first
  expose cellW unit
  use strict arg k
  return 6 + (self~offsetDigits + 2 + k * 2 + k % unit + k % 8) * cellW
::method textX unguarded private
  expose perRow cellW
  use strict arg k
  return self~hexX(perRow) + (k + 1) * cellW
::method rowsShown unguarded
  expose cellH
  if cellH = 0 | self~link == .nil then return 16
  return max(1, self~link~size[2] % cellH)
::method hit unguarded                    -- pixels -> .array~of(place, side, the second digit?)
  expose doc perRow cellW cellH
  use strict arg x, y
  row = max(0, y % max(1, cellH)); if y < 0 then row = -1
  side = "HEX"; low = .false
  if x >= self~textX(0) - cellW then do; side = "TEXT"; k = trunc((x - self~textX(0)) / cellW); end
  else do
    do k = perRow - 1 to 1 by -1 while x < self~hexX(k) - cellW / 2 * (self~unit = 1 | k // self~unit = 0); end
    low = (x >= self~hexX(k) + cellW & x < self~hexX(k) + 2 * cellW)
  end
  k = max(0, min(perRow - 1, k))
  if side == "HEX" then k = self~slotOf(k, self~inRow(doc~top + row * perRow))
  return .array~of(max(1, min(doc~bytes~length + 1, doc~top + row * perRow + k)), side, low)
::method pointOf unguarded                -- where a byte's digits (side HEX) or its character are: x, y; for tests
  expose doc perRow cellH
  use strict arg at, where
  k = at - doc~top
  if where == "HEX" then return .array~of(self~hexX(self~slotOf(k // perRow, self~inRow(at - k // perRow))), k % perRow * cellH)
  return .array~of(self~textX(k // perRow), k % perRow * cellH)
/* ---- the mouse ---- */
::attribute pressedAt private
::method mouseDown unguarded
  expose doc side dragging
  use strict arg x, y, keys
  if doc == .nil then return
  h = self~hit(x, y)
  if side \== h[2] then do; side = h[2]; self~tell("MODE"); end
  self~moveTo(h[1], keys~wordPos("SHIFT") > 0)
  self~pressedAt = h[1]
  dragging = .true
  if self~link \== .nil then self~link~capture
::method mouseMove unguarded
  expose doc dragging dragTo
  use strict arg x, y, keys, down = .false
  if doc == .nil | \var("DRAGGING") then return   -- (down is not asked: the mouse is captured, so that its release comes here)
  if \dragging then return
  a = doc~anchor
  h = self~hit(x, y)
  to = h[1]; if to >= a then to += 1      -- (the byte under the pointer is in)
  if to = a + 1 & doc~caret = a then return   -- (still on the byte pressed)
  if self~little & h[2] == "HEX" & self~side == "HEX" then do   -- (whole words)
    u = self~unit; p = self~pressedAt
    if h[1] >= p then do; a = p - (p - 1) // u; to = h[1] - (h[1] - 1) // u + u; end
    else do; a = p - (p - 1) // u + u; to = h[1] - (h[1] - 1) // u; end
    if h[1] = p & doc~anchor = doc~caret then return
    doc~anchor = min(a, doc~bytes~length + 1)
  end
  to = min(to, doc~bytes~length + 1)
  if to \= doc~caret then self~moveTo(to, .true)
::method mouseUp unguarded
  expose dragging
  use strict arg x, y, keys
  dragging = .false
::method doubleClick unguarded            -- four bytes: a word
  expose doc
  use strict arg x, y, keys
  if doc == .nil then return
  at = self~hit(x, y)[1]
  n = max(4, self~unit); self~select(at - (at - 1) // n, n)
::method wheel unguarded
  use strict arg delta, keys
  self~scrollRows(-delta * 3 % 120)
::method scrollRows unguarded
  expose doc perRow
  use strict arg n
  if doc == .nil then return
  self~scrollTo((doc~top - 1) % perRow + n)
::method scrollTo unguarded               -- a row, from 0
  expose doc perRow
  use strict arg row
  row = max(0, min(row, doc~bytes~length % perRow))
  if row * perRow + 1 = doc~top then return
  doc~top = row * perRow + 1
  self~redraw
/* The bar has a row for each step while there are no more than 10000; then it has 10000 steps. */
::method scrollEvent unguarded            -- Windows' SB_ code, the thumb
  expose doc perRow
  use strict arg code, pos
  if doc == .nil then return
  rows = doc~bytes~length % perRow
  select case code
    when 0 then self~scrollRows(-1)
    when 1 then self~scrollRows(1)
    when 2 then self~scrollRows(1 - self~rowsShown)
    when 3 then self~scrollRows(self~rowsShown - 1)
    when 4, 5 then if rows <= 10000 then self~scrollTo(pos)
      else self~scrollTo(pos * rows % 10000)
    when 6 then self~scrollTo(0)
    when 7 then self~scrollTo(rows)
    otherwise nop
  end
::method syncBar unguarded private
  expose doc perRow bar barWas
  if bar == .nil then return
  rows = doc~bytes~length % perRow; at = (doc~top - 1) % perRow
  if rows > 10000 then do; at = at * 10000 % rows; rows = 10000; end
  now = rows at
  if now == barWas then return
  if rows \== barWas~word(1) then bar~setRange(0, max(1, rows))
  bar~setPos(at)
  barWas = now
/* ---- painting ---- */
::method paint unguarded
  expose doc side perRow charset cellW cellH fontKey overwrite
  use strict arg g, w, h
  white = .OodGfx~rgb(255, 255, 255)
  if doc == .nil then do; g~fill(0, 0, w, h, white); return; end
  self~measure(g)
  grey = .OodGfx~rgb(128, 128, 128); ink = .OodGfx~rgb(0, 0, 0); red = .OodGfx~rgb(200, 0, 0)
  dim = .OodGfx~rgb(165, 165, 165)
  edge = self~hexX(0) - cellW
  g~fill(edge, 0, w - edge, h, white)
  g~fill(0, 0, edge, h, .OodGfx~rgb(240, 240, 240))
  rows = h % cellH + 1
  n = doc~bytes~length; top = doc~top; wide = self~offsetDigits
  signal on syntax name unread
  block = doc~bytes~read(top, rows * perRow)
  new = doc~bytes~newIn(top, block~length)
  signal off syntax
  from = self~start; to = from + self~selected          -- (to: behind the last)
  sel = .OodGfx~rgb(173, 206, 250); other = .OodGfx~rgb(222, 232, 244)
  hexBack = sel; textBack = other
  if side == "TEXT" then do; hexBack = other; textBack = sel; end
  do r = 0 to rows - 1
    at = top + r * perRow
    if at > n + 1 then leave
    y = r * cellH
    a = max(from, at); b = min(to, at + perRow)
    if b > a then do
      do s over self~slotsOf(a - at, b - at, self~inRow(at))
        g~fill(self~hexX(s[1]) - 1, y, self~hexX(s[2] - 1) + 2 * cellW - self~hexX(s[1]) + 2, cellH, hexBack)
      end
      g~fill(self~textX(a - at), y, (b - a) * cellW, cellH, textBack)
    end
    do m over doc~marks
      if m >= at & m < at + perRow then g~fill(self~hexX(self~slotOf(m - at, self~inRow(at))) - 1, y, 2 * cellW + 2, cellH, .OodGfx~rgb(150, 190, 255))
    end
    part = ""; if at <= n then part = block~substr(r * perRow + 1, min(perRow, n - at + 1))
    g~text(6, y + 1, (at - 1)~d2x(wide), grey, fontKey)
    if part == "" then iterate
    signs = .nil; if charset~wide then signs = charset~cells(part)
    k = 0                                 -- in runs: as in the file, and not (red)
    do m over new
      if m[1] >= at + perRow | m[1] + m[2] <= at then iterate
      a = max(0, m[1] - at); b = min(part~length, m[1] + m[2] - at)
      self~paintRun(g, y + 1, part, k, a, ink, signs)
      self~paintRun(g, y + 1, part, a, b, red, signs)
      k = b
    end
    self~paintRun(g, y + 1, part, k, part~length, ink, signs)
  end
  c = doc~caret - top                     -- the caret, on both sides; where nothing is typed: thin
  if c >= 0 & c < rows * perRow then do
    k = c // perRow; y = c % perRow * cellH
    dark = .OodGfx~rgb(0, 90, 200); if \self~focused then dark = dim
    x = self~hexX(self~slotOf(k, self~inRow(doc~caret - k))); if doc~low then x += cellW
    if side == "HEX" then do; self~caretAt(g, x, y, dark); g~fill(self~textX(k), y + cellH - 2, cellW, 1, dark); end
    else do; self~caretAt(g, self~textX(k), y, dark); g~fill(x, y + cellH - 2, 2 * cellW, 1, dark); end
  end
  self~syncBar
  return
unread:
  c = condition("O"); t = c~message
  if c~additional \== .nil then if c~additional~items > 0 then t = c~additional[1]
  g~text(self~hexX(0), 1, t, .OodGfx~rgb(200, 0, 0))
::method paintRun unguarded private           -- bytes k up to b of a row, on both sides
  expose charset fontKey unit little
  use strict arg g, y, part, k, b, colour, signs
  if b <= k then return
  if signs == .nil then g~text(self~textX(k), y, charset~shown(part~substr(k + 1, b - k)), colour, fontKey)
  else do                                 -- two bytes to a character: ASCII in runs, any other at its own place
    run = ""
    do i = k + 1 to b + 1
      c = .nil; if i <= b & signs~hasIndex(i) then c = signs[i]
      if i <= b & c == .nil then do; if run \== "" then run ||= " "; iterate; end
      if i <= b then if c~length = 1 then do; if run == "" then from = i; run ||= c; iterate; end
      if run \== "" then g~text(self~textX(from - 1), y, run, colour, fontKey)
      run = ""
      if i <= b then g~text(self~textX(i - 1), y, c, colour, fontKey)
    end
  end
  if unit > 1 then do
    if little then part = oodTurned(part, unit)
    do s over self~slotsOf(k, b, part~length)
      do while s[1] < s[2]                -- (to the wider gap after eight)
        e = min(s[2] - s[1], 8 - s[1] // 8)
        t = ""; do i = s[1] to s[1] + e - 1; if i > s[1] & i // unit = 0 then t ||= " "; t ||= part~subchar(i + 1)~c2x; end
        g~text(self~hexX(s[1]), y, t, colour, fontKey)
        s[1] += e
      end
    end
    return
  end
  do while k < b                          -- (to the wider gap after eight)
    e = min(b - k, 8 - k // 8)
    g~text(self~hexX(k), y, oodSpacedHex(part~substr(k + 1, e)), colour, fontKey)
    k += e
  end
::method caretAt unguarded private        -- a frame: written over; a stroke: put in
  expose overwrite cellW cellH
  use strict arg g, x, y, colour
  if overwrite then g~frame(x - 1, y, cellW + 2, cellH, colour)
  else g~fill(x - 1, y, 2, cellH, colour)

::class OodCharSetPair                    -- from one set of characters into another
::method init; expose table; use strict arg from, to; table = to~of8(from~latinOf(xrange("00"x, "FF"x)))
::method make; expose table; use strict arg b; return b~translate(table, xrange("00"x, "FF"x))
::class OodWordTurner
::method init; expose n; use strict arg n
::method make; expose n; use strict arg b; return oodTurnWords(b, n)
::routine oodTurned public                -- each word turned round, the last one as long as it is
  use strict arg b, n
  out = ""
  do i = 1 to b~length by n; out ||= b~substr(i, min(n, b~length - i + 1))~reverse; end
  return out
::routine oodSpacedHex public             -- "4D 5A ...", a blank more after eight
  use strict arg b
  out = .mutableBuffer~new
  h = b~c2x
  do i = 1 to h~length by 16
    e = h~substr(i, min(16, h~length - i + 1))
    t = ""; do k = 1 to e~length by 2; t ||= e~substr(k, 2)" "; end
    if i + 16 <= h~length then t ||= " "
    out~append(t)
  end
  return out~string~strip("T")
::routine oodOffset public                -- a place as a person sees it, in hexadecimal
  use strict arg at
  numeric digits 20
  return (at - 1)~d2x
::routine oodOffsetTyped public           -- "1A0x", "x1A0", "0x1A0", "416", "+16", "-10x" (from here), "end"; a place, or .nil
  use strict arg typed, here, length
  numeric digits 20
  t = typed~strip~upper~changeStr("'", "")
  if t == "END" | t == "-1" then return length + 1
  way = ""
  if "+-"~pos(t~left(1)) > 0 & t \== "" then do; way = t~left(1); t = t~substr(2)~strip; end
  hex = .false
  if t~left(2) == "0X" then do; hex = .true; t = t~substr(3); end
  else if t~left(1) == "X" then do; hex = .true; t = t~substr(2); end
  else if t~right(1) == "X" | t~right(1) == "H" then do; hex = .true; t = t~left(t~length - 1); end
  if t == "" then return .nil
  if hex then do; if \t~dataType("X") | t~length > 15 then return .nil; n = t~space(0)~x2d; end
  else do; if \t~dataType("W") | t~length > 18 then return .nil; n = t + 0; end
  if way == "+" then at = here + n
  else if way == "-" then at = here - n
  else at = n + 1
  if at < 1 | at > length + 1 then return .nil
  return at

::requires "OodUi.cls"
::requires "OodBytes.cls"
::requires "OodSurface.cls"
::requires "OodRichEdit.cls"
