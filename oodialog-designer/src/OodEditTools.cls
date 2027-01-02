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

/* OodEditTools.cls -- the programmer's tools of OodRichEdit: work on whole
   lines, a block of columns, several carets, folding, bookmarks, macros.
   Each action is a command (a method with the editor as its argument), so a
   key map, a menu and a macro all run it the same way: ed~run("sortLines").
   Design: docs/EDITOR.md.  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

/* The commands.  OodEditCommands inherits them. */
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodEditToolCommands public mixinclass Object
-- whole lines: those the selection touches, else the caret's
::method duplicateLines
  use arg ed
  r = ed~touchedLines
  t = ed~buffer~lines~section(r[1], r[2] - r[1] + 1)
  ed~putLines(r[1], r[2], t~copy~~appendAll(t), r[2] + 1, r[2] + t~items)
::method deleteLines
  use arg ed
  r = ed~touchedLines
  b = ed~buffer
  a = b~offsetOf(r[1], 1); z = b~offsetOf(r[2], b~line(r[2])~length + 1)
  if r[2] < b~lineCount then z += 1        -- its line end goes too: the one after, or for the last line the one before
  else if r[1] > 1 then a -= 1
  col = b~posOf(ed~sel~caret)[2]
  ed~edit(a, z, "", "USER")
  ed~moveTo(b~offsetOf(min(r[1], b~lineCount), col))
::method moveLinesUp
  use arg ed
  self~swapLines(ed, -1)
::method moveLinesDown
  use arg ed
  self~swapLines(ed, 1)
::method swapLines private
  use arg ed, way
  r = ed~touchedLines; b = ed~buffer
  if r[1] + way < 1 | r[2] + way > b~lineCount then return
  a = b~posOf(ed~sel~anchor); c = b~posOf(ed~sel~caret)
  t = b~lines~section(r[1], r[2] - r[1] + 1)
  if way < 0 then ed~putLines(r[1] - 1, r[2], t~copy~~append(b~line(r[1] - 1)), r[1], r[2])
  else ed~putLines(r[1], r[2] + 1, .array~of(b~line(r[2] + 1))~~appendAll(t), r[1], r[2])
  ed~select(b~offsetOf(a[1] + way, a[2]), b~offsetOf(c[1] + way, c[2]))
::method joinLines                        -- the next line (or the selected ones) on this one, one blank between
  use arg ed
  r = ed~touchedLines; b = ed~buffer
  if r[1] = r[2] then r[2] = min(r[2] + 1, b~lineCount)
  if r[1] = r[2] then return
  t = b~line(r[1])~strip("T")
  do i = r[1] + 1 to r[2]
    n = b~line(i)~strip
    at = t~length + 1
    if n \== "" then do; if t \== "" then t = t" "n; else t = n; end
  end
  ed~putLines(r[1], r[2], .array~of(t), r[1], r[1])
  ed~moveTo(b~offsetOf(r[1], at))
::method indentLines
  use arg ed
  r = ed~touchedLines
  t = .array~new
  do i = r[1] to r[2]
    l = ed~buffer~line(i)
    if l \== "" then l = "  "l
    t~append(l)
  end
  ed~putLines(r[1], r[2], t)
::method outdentLines
  use arg ed
  r = ed~touchedLines
  t = .array~new
  do i = r[1] to r[2]
    l = ed~buffer~line(i)
    do 2 while l~left(1) == " "; l = l~substr(2); end
    if l~left(1) == "09"x then l = l~substr(2)
    t~append(l)
  end
  ed~putLines(r[1], r[2], t)
::method toggleComment                    -- the language's line comment before each line, or taken off when all have it
  use arg ed
  m = ed~lang~lineComment
  if m == "" then return
  r = ed~touchedLines
  all = .true; ind = 9999
  do i = r[1] to r[2]
    l = ed~buffer~line(i)
    if l~strip == "" then iterate
    if \l~strip("L")~startsWith(m) then all = .false
    ind = min(ind, l~verify(" "))
  end
  if ind = 9999 then return
  t = .array~new
  do i = r[1] to r[2]
    l = ed~buffer~line(i)
    select
      when l~strip == "" then nop
      when all then do
        p = l~pos(m); n = m~length
        if l~substr(p + n, 1) == " " then n += 1
        l = l~delStr(p, n)
      end
      otherwise l = l~insert(m" ", ind - 1)
    end
    t~append(l)
  end
  ed~putLines(r[1], r[2], t)
::method sortLines
  use arg ed
  self~sorted(ed, "UP")
::method sortLinesDown
  use arg ed
  self~sorted(ed, "DOWN")
::method uniqueLines                      -- the first of each stays, wherever the others stand
  use arg ed
  self~sorted(ed, "ONCE")
::method reverseLines
  use arg ed
  self~sorted(ed, "TURN")
::method sorted private                   -- with a block of columns: by what stands in them; with no selection: the whole text
  use arg ed, how
  k = ed~block
  if k \== .nil then do; r = .array~of(k~top, k~bottom); c = k~left; w = k~width; end
  else do
    r = ed~touchedLines; c = 1; w = 0
    if r[1] = r[2] then r = .array~of(1, ed~buffer~lineCount)
    if r[2] > r[1] & ed~buffer~line(r[2]) == "" & r[2] = ed~buffer~lineCount then r[2] = r[2] - 1   -- (not the empty line after the last line end)
  end
  t = ed~buffer~lines~section(r[1], r[2] - r[1] + 1)
  select case how
    when "TURN" then do
      n = .array~new
      do i = t~items to 1 by -1; n~append(t[i]); end
      t = n
    end
    when "ONCE" then do
      seen = .set~new; n = .array~new
      do l over t
        key = "k" || self~columnsOf(l, c, w)
        if seen~hasItem(key) then iterate
        seen~put(key); n~append(l)
      end
      t = n
    end
    otherwise t = t~stableSortWith(.OodLineOrder~new(c, w, how == "DOWN"))
  end
  ed~putLines(r[1], r[2], t, r[1], r[1] + t~items - 1)
::method columnsOf private
  use strict arg l, c, w
  if w = 0 then return l~substr(oodColAt(l, c))
  return oodCellSub(l, c, w)
::method trimLines                        -- blanks at the ends of lines: the selected ones, else all
  use arg ed
  r = ed~touchedLines
  if r[1] = r[2] then r = .array~of(1, ed~buffer~lineCount)
  t = .array~new
  do i = r[1] to r[2]; t~append(ed~buffer~line(i)~strip("T")~strip("T", "09"x)~strip("T")); end
  keep = ed~buffer~posOf(ed~sel~caret)
  was = ed~sel~isEmpty
  ed~putLines(r[1], r[2], t)
  if was then ed~moveTo(ed~buffer~offsetOf(keep[1], keep[2]))
::method tabsToBlanks                     -- tab stops every 8 columns
  use arg ed
  t = .array~new
  do l over ed~buffer~lines
    do while l~pos("09"x) > 0
      p = l~pos("09"x)
      l = l~left(p - 1) || copies(" ", 8 - (p - 1) // 8) || l~substr(p + 1)
    end
    t~append(l)
  end
  ed~putLines(1, ed~buffer~lineCount, t)
-- letters: the selection (a block too), else the word at the caret
::method upperCase
  use arg ed
  self~letters(ed, "UPPER")
::method lowerCase
  use arg ed
  self~letters(ed, "LOWER")
::method letters private
  use arg ed, how
  if ed~block \== .nil then do
    t = ed~blockTexts
    do i = 1 to t~items; t[i] = t[i]~send(how); end
    ed~blockPut(t, .true)
    return
  end
  a = ed~sel~start; z = ed~sel~end
  if a = z then do; w = ed~wordAt(a); a = w[1]; z = w[2]; end
  if a = z then return
  keep = ed~sel~copy
  ed~edit(a, z, ed~buffer~substr(a, z)~send(how), "USER")
  ed~select(keep~anchor, keep~caret)
-- brackets
::method gotoBracket
  use arg ed
  p = ed~bracketPair
  if p \== .nil then if p[2] > 0 then ed~moveTo(p[2])
::method selectToBracket
  use arg ed
  p = ed~bracketPair
  if p == .nil then return
  if p[2] = 0 then return
  ed~select(min(p[1], p[2]), max(p[1], p[2]) + 1)
::method gotoLine
  use arg ed
  ed~openGoto
-- several carets
::method caretAbove
  use arg ed
  self~caretBeside(ed, -1)
::method caretBelow
  use arg ed
  self~caretBeside(ed, 1)
::method caretBeside private
  use arg ed, way
  p = .nil
  do s over ed~extra~copy~~append(ed~sel)
    q = ed~buffer~cellOf(s~caret)
    if p == .nil then p = q
    if q[1] * way > p[1] * way then p = q
  end
  n = ed~lineStep(p[1], way)
  if n \= p[1] then ed~addCaret(ed~buffer~atCell(n, p[2]))
::method selectNextSame                   -- the word, then each next one like it, with a caret of its own
  use arg ed
  if ed~sel~isEmpty then do
    w = ed~wordAt(ed~sel~caret)
    ed~select(w[1], w[2])
    return
  end
  t = ed~selectedText
  taken = .set~new; last = 0
  do s over ed~extra~copy~~append(ed~sel); taken~put(s~start); last = max(last, s~start); end
  text = ed~buffer~text
  p = text~pos(t, last + t~length)
  if p = 0 then p = text~pos(t)
  do while p > 0 & taken~hasItem(p); p = text~pos(t, p + t~length); end
  if p > 0 then ed~addCaret(p + t~length, p)
::method selectAllSame
  use arg ed
  if ed~sel~isEmpty then self~selectNextSame(ed)
  t = ed~selectedText
  if t == "" then return
  ed~oneCaret
  text = ed~buffer~text
  me = ed~sel~start
  p = text~pos(t); all = .array~new
  do while p > 0
    if p \= me then all~append(.OodSelection~new(p, p + t~length))
    p = text~pos(t, p + t~length)
  end
  ed~addCarets(all)
::method oneCaret
  use arg ed
  ed~oneCaret
-- a block of columns
::method columnMode
  use arg ed
  ed~columnMode = \ed~columnMode
::method blockLeft;      use arg ed; ed~moveBlock(0, -1)
::method blockRight;     use arg ed; ed~moveBlock(0, 1)
::method blockUp;        use arg ed; ed~moveBlock(-1, 0)
::method blockDown;      use arg ed; ed~moveBlock(1, 0)
::method blockPageUp;    use arg ed; ed~moveBlock(-ed~pageLines, 0)
::method blockPageDown;  use arg ed; ed~moveBlock(ed~pageLines, 0)
::method blockHome;      use arg ed; ed~moveBlock(0, -99999)
::method blockEnd        -- the end of the longest line in it
  use arg ed
  k = ed~block
  if k == .nil then do; p = ed~buffer~cellOf(ed~sel~caret); a = p[1]; z = a; at = p[2]; end
  else do; a = k~top; z = k~bottom; at = k~c2; end
  n = 0
  do i = a to z; l = ed~buffer~line(i); n = max(n, oodCell(l, l~length + 1)); end
  ed~moveBlock(0, n - at)
::method insertNumbers                    -- 1, 2, 3 ... down the block; a number selected on its first line is where it starts
  use arg ed
  k = ed~block
  if k == .nil then return
  first = ed~blockTexts[1]~strip
  n = 1; w = 0
  if first \== "" & first~dataType("W") then do; n = first; if first~left(1) == "0" then w = first~length; end
  t = .array~new
  h = k~bottom - k~top
  wide = max(length(n), length(n + h))
  do i = n to n + h
    if w > 0 then t~append(i~right(max(w, wide), "0"))
    else t~append(i~right(wide))
  end
  ed~blockPut(t, .true)
-- folding
::method toggleFold
  use arg ed
  ed~folds~toggle(ed~buffer~posOf(ed~sel~caret)[1])
::method foldAll
  use arg ed
  ed~folds~foldAll
::method unfoldAll
  use arg ed
  ed~folds~unfoldAll
::method foldMatches                      -- only the lines with what the find bar looks for
  use arg ed
  ed~showMatches
-- what the host does (it is told editorNote(editor, what)): the studio finds, and goes there
::method findInFiles;     use arg ed; ed~tellHost("FINDINFILES")
::method nextResult;      use arg ed; ed~tellHost("NEXTRESULT")
::method previousResult;  use arg ed; ed~tellHost("PREVIOUSRESULT")
::method definition;      use arg ed; ed~tellHost("DEFINITION")
::method uses;            use arg ed; ed~tellHost("USES")
::method names;           use arg ed; ed~tellHost("NAMES")
::method rename;          use arg ed; ed~tellHost("RENAME")
::method goBack;          use arg ed; ed~tellHost("BACK")
::method fullScreen;      use arg ed; ed~tellHost("FULLSCREEN")
-- bookmarks
::method toggleBookmark
  use arg ed
  ed~toggleBookmark
::method nextBookmark
  use arg ed
  ed~gotoBookmark(1)
::method previousBookmark
  use arg ed
  ed~gotoBookmark(-1)
::method clearBookmarks
  use arg ed
  ed~clearBookmarks
-- macros
::method toggleOverwrite; use arg ed; ed~toggleOverwrite
::method zoomIn;          use arg ed; ed~zoom(1)
::method zoomOut;         use arg ed; ed~zoom(-1)
::method zoomNormal;      use arg ed; ed~zoom(0)
::method toggleBlanks;    use arg ed; ed~showBlanks = \ed~showBlanks; ed~invalidateAll; ed~holdView
::method recordMacro
  use arg ed
  ed~recordMacro
::method playMacro
  use arg ed
  ed~playMacro

::class OodLineOrder                      -- by some columns; the letters' case only when nothing else tells two lines apart
::method init
  expose from width down
  use strict arg from, width, down
::method compare
  expose from width down
  use strict arg a, b
  if width = 0 then do; x = a~substr(oodColAt(a, from)); y = b~substr(oodColAt(b, from)); end
  else do; x = oodCellSub(a, from, width); y = oodCellSub(b, from, width); end
  r = 0
  if x~strip~dataType("N") & y~strip~dataType("N") then r = sign(x - y)   -- numbers as numbers
  if r = 0 then r = x~caselessCompareTo(y)
  if r = 0 then r = x~compareTo(y)
  if down then return -r
  return r

/* A block of columns: from its anchor (l1, c1) to its caret (l2, c2).  A
   column may be past a line's end: the line is made longer when something is
   put there.  No width: one caret on every line. */
::class OodEditBlock public
::attribute l1
::attribute c1
::attribute l2
::attribute c2
::method init
  expose l1 c1 l2 c2
  use strict arg l1, c1, l2, c2
::method top
  expose l1 l2
  return min(l1, l2)
::method bottom
  expose l1 l2
  return max(l1, l2)
::method left
  expose c1 c2
  return min(c1, c2)
::method width
  expose c1 c2
  return abs(c1 - c2)

/* Folds: which lines are not shown.  A fold is .array~of(line, last): the
   line stays, those after it to last are hidden; line 0 hides from the top.
   It is also the view's row map: rowCount, lineAt(row), rowOf(line).  (The
   comparison has a row map of its own, with empty rows in it.) */
::class OodEditFolds public
::method init
  expose ed folds rows
  use strict arg ed
  folds = .array~new; rows = .nil
::method isEmpty
  expose folds
  return folds~items = 0
::method items
  expose folds
  return folds~items
::method changed private
  expose ed rows folds
  rows = .nil
  if folds~items = 0 then ed~rowMap = .nil
  else ed~rowMap = self
  ed~foldsChanged
::method headed                           -- the last hidden line of the fold on this line, or 0
  expose folds
  use strict arg line
  do f over folds; if f[1] = line then return f[2]; end
  return 0
::method hides                            -- the fold that hides a line, or .nil
  expose folds
  use strict arg line
  do f over folds; if line > f[1] & line <= f[2] then return f; end
  return .nil
/* rangeAt: the last line of what a line heads, or 0.  A directive (::method,
   ::class ...) goes to the next one; else what is indented deeper below it. */
::method rangeAt
  expose ed
  use strict arg line
  b = ed~buffer; n = b~lineCount
  t = b~line(line)
  if t~strip == "" then return 0
  last = line
  if t~strip("L")~left(2) == "::" then do
    do i = line + 1 to n
      l = b~line(i)~strip("L")
      if l~left(2) == "::" then leave
      if l \== "" then last = i
    end
    do while last > line & b~line(last)~left(2) == "/*"   -- (a comment there belongs to the next one)
      last -= 1
    end
  end
  else do
    ind = t~verify(" " || "09"x)
    do i = line + 1 to n
      l = b~line(i)
      if l~strip == "" then iterate
      if l~verify(" " || "09"x) <= ind then leave
      last = i
    end
  end
  if last = line then return 0
  return last
::method toggle                           -- on the line itself, else on the nearest line above that heads it
  expose folds
  use strict arg line
  do i = 1 to folds~items
    if folds[i][1] = line then do; folds~delete(i); self~changed; return .true; end
  end
  do l = line to 1 by -1
    e = self~rangeAt(l)
    if e >= line & e > l then do; self~add(l, e); self~changed; return .true; end
  end
  return .false
::method add private
  expose folds
  use strict arg line, last
  out = .array~new
  do f over folds                         -- those inside it go into it
    if f[1] > line & f[2] <= last then iterate
    if f[1] = line then iterate
    out~append(f)
  end
  out~append(.array~of(line, last))
  folds = out
::method foldAll                          -- every directive's body; a text without directives: every outermost range
  expose ed folds
  folds = .array~new
  b = ed~buffer
  some = .false
  do l over b~lines while \some; some = (l~left(2) == "::"); end
  i = 1
  do while i <= b~lineCount
    e = 0
    if \some then e = self~rangeAt(i)
    else if b~line(i)~left(2) == "::" then e = self~rangeAt(i)
    if e > i then do; folds~append(.array~of(i, e)); i = e; end
    i += 1
  end
  self~changed
::method unfoldAll
  expose folds
  if folds~items = 0 then return
  folds = .array~new
  self~changed
::method showOnly                         -- the lines to show, a set of numbers; the others are folded away
  expose ed folds
  use strict arg wanted
  folds = .array~new
  head = 0; last = 0
  do i = 1 to ed~buffer~lineCount
    if wanted~hasItem(i) then do
      if last > head then folds~append(.array~of(head, last))
      head = i; last = i
    end
    else last = i
  end
  if last > head then folds~append(.array~of(head, last))
  self~changed
::method reveal                           -- opens what hides a line; .true if something did
  expose folds
  use strict arg line
  f = self~hides(line)
  if f == .nil then return .false
  do while f \== .nil
    folds~delete(folds~index(f))           -- (removeItem would leave a hole in the array)
    f = self~hides(line)
  end
  self~changed
  return .true
::method textChanged                      -- lines first .. first+removed are now first .. first+added
  expose folds
  use strict arg first, removed, added
  if folds~items = 0 then return
  out = .array~new
  d = added - removed; lost = .false
  do f over folds
    select
      when f[2] < first then out~append(f)
      when f[1] > first + removed then out~append(.array~of(f[1] + d, f[2] + d))
      when f[1] = first & removed = 0 & added = 0 then out~append(f)
      otherwise lost = .true              -- the change reached into it: open
    end
  end
  folds = out
  if d \= 0 | lost then self~changed
::method reset
  expose folds
  if folds~items = 0 then return
  folds = .array~new
  self~changed
-- the row map
::method build private
  expose ed folds rows rowsOf
  rows = .array~new; rowsOf = .array~new
  n = ed~buffer~lineCount
  jump = .directory~new
  do f over folds
    e = jump~at(f[1])
    if e == .nil then jump~put(f[2], f[1])
    else jump~put(max(e, f[2]), f[1])
  end
  i = 1
  e = jump~at(0)
  if e \== .nil then do; do k = 1 to e; rowsOf[k] = 1; end; i = e + 1; end
  do while i <= n
    rows~append(i); rowsOf[i] = rows~items
    e = jump~at(i)
    if e \== .nil then do
      do k = i + 1 to e; rowsOf[k] = rows~items; end
      i = e
    end
    i += 1
  end
::method rowCount
  expose rows
  if rows == .nil then self~build
  return rows~items
::method lineAt
  expose rows
  use strict arg row
  if rows == .nil then self~build
  if row < 1 then return 0
  if row > rows~items then return 0
  return rows[row]
::method rowOf
  expose rows rowsOf
  use strict arg line
  if rows == .nil then self~build
  if line < 1 | rowsOf~items = 0 then return 1
  if line > rowsOf~items then return rowsOf[rowsOf~items]
  return rowsOf[line]

/* A macro: the commands run and the text typed, in order.  As text, one to
   a line, so that it can be kept in a file and read (or written) by hand. */
::class OodEditMacro public
::attribute steps get
::method init
  expose steps
  use strict arg text = ""
  steps = .array~new
  do l over text~makeArray("0a"x)
    if l~strip == "" then iterate
    parse var l name what
    if name~caselessEquals("type") then steps~append(.array~of("insertText", x2c(what~strip)))
    else steps~append(.array~of(name, .nil))
  end
::method add
  expose steps
  use strict arg name, text = .nil
  if name == "insertText" & steps~items > 0 then do
    s = steps[steps~items]
    if s[1] == "insertText" then do; s[2] = s[2] || text; return; end
  end
  steps~append(.array~of(name, text))
::method string                           -- typed text in hexadecimal: any byte, and no blank is lost
  expose steps
  out = .array~new
  do s over steps
    if s[1] == "insertText" then out~append("type" s[2]~c2x)
    else out~append(s[1])
  end
  return out~makeString("L", "0a"x)

::requires "OodEditModel.cls"
