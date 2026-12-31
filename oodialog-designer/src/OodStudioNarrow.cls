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

/* OodStudioNarrow.cls -- the studio on a narrow screen (a phone held upright).
   The studio's panes stand side by side and one under the other; on 400
   pixels of width none of them is wide enough to use.  Here one pane has the
   whole of the window, and a row of buttons under the tabs chooses it:
   Add (the palette), Design, Props, Editor, Output, More.  The studio goes
   to the pane the work needs: to Design when a kind is chosen to place, to
   Code when an event or a method is opened, to Output when a program runs.
   Editor always has code open: the selected control's event, else the form's
   first.  A list over it chooses what to edit, and the code stands in a plain
   multi-line entry field: the phone's own keyboard, selection and paste work
   in that, which they do not in a drawn editor.  (More turns the drawn
   editor, with its colours, on again.)
   The layout is taken when the window is narrower than 640 pixels, and
   given back when it is wider; View can fix it either way.
   Nothing of the wide layout is changed: its splits keep their places
   (OodSplitter's solo).
   Design: docs/STUDIO.md.  Architecture: Tom Dyer.  Code: Claude (Fable 5.2);
   v0.97 keys, Undo, Save, moving row, view per tab: Claude (Sonnet 5.6). */

::class OodStudioNarrow mixinclass Object public
::constant IDNARROW 490                    -- 490..495: the six buttons
::constant NARROWBELOW 640                 -- narrower than this, in pixels: one pane at a time
::constant NARROWROW 38                    -- the buttons' height, for a finger
::attribute narrow                         -- is the narrow layout in force?
::attribute narrowChoice                   -- AUTO (by the window's width), ON, OFF
::attribute narrowView                     -- ADD DESIGN PROPS CODE OUTPUT, or a pane's name (More)
::constant IDNTARGET 496                   -- Editor's list: what to edit
::constant IDNPLAIN 497                    -- Editor's plain entry field
::constant IDNRUN 498                      -- Editor's Run button
::constant IDNUNDO 499                     -- Editor's Undo
::constant IDNSAVE 500                     -- Editor's Save
::constant IDNKEY 501                      -- 501..511: the keys a phone's keyboard hides
::constant IDNMOVE 512                     -- 512..520: Design's arrows, sizes and Del, for a finger
::attribute narrowPlain                    -- Editor is the plain entry field (.true), or the drawn editor
::attribute narrowTargets                  -- the list's targets, in its order
::attribute startSize                      -- .nil, or .array(w, h): the window's size at its start, in pixels (a host that knows its screen; tests)
::method narrowDefine                      -- (defineDialog)
  self~narrow = .false; self~narrowChoice = "AUTO"; self~narrowView = "DESIGN"
  self~narrowPlain = .true; self~narrowTargets = .array~new
  self~createComboBox(self~IDNTARGET, 0, 0, 10, 120, "LIST VSCROLL")
  self~createEdit(self~IDNPLAIN, 0, 0, 10, 10, "MULTILINE WANTRETURN VSCROLL AUTOSCROLLV")
  self~createPushButton(self~IDNRUN, 0, 0, 10, 10, "", "", "onRun")
  self~createPushButton(self~IDNUNDO, 0, 0, 10, 10, "", "", "onUndo")
  self~createPushButton(self~IDNSAVE, 0, 0, 10, 10, "", "", "onSave")
  do i = 1 to 11
    self~createPushButton(self~IDNKEY + i - 1, 0, 0, 10, 10, "", "", "onNarrowKey" || i)
  end
  do i = 1 to 9
    self~createPushButton(self~IDNMOVE + i - 1, 0, 0, 10, 10, "", "", "onNarrowMove" || i)
  end
  if \self~startSize~isA(.Array) then self~startSize = .nil
  keys = "add design props code output more"
  do i = 1 to 6
    self~createPushButton(self~IDNARROW + i - 1, 0, 0, 10, 10, "", "", "onNarrow" || i)   -- (no text while they are put away: a wide window has other buttons of these names)
  end
::method narrowStart                       -- (initDialog, the splitter attached)
  self~connectComboBoxEvent(self~IDNTARGET, "SELCHANGE", "onNarrowTarget")
  signal on syntax name noFont             -- (code in a fixed-width font, where the renderer has fonts for an entry field)
  self~newEdit(self~IDNPLAIN)~setFont(self~createFontEx("Courier New", 11))
noFont:
  signal off syntax
  choice = value("OOD_STUDIO_LAYOUT", , "ENVIRONMENT")~upper   -- PHONE or NARROW, WIDE; else by the width
  if choice == "PHONE" | choice == "NARROW" then self~narrowChoice = "ON"
  if choice == "WIDE" then self~narrowChoice = "OFF"
  if self~startSize \== .nil then self~resizeTo(self~startSize[1], self~startSize[2])
  self~narrowDecide
::method narrowWanted private
  if self~narrowChoice == "ON" then return .true
  if self~narrowChoice == "OFF" then return .false
  r = self~clientRect
  return r~right - r~left < self~NARROWBELOW
::method narrowDecide unguarded            -- (at the start, at each resize, when View changes it) the layout for this width
  want = self~narrowWanted
  if want \== self~narrow then do
    self~narrow = want
    if \want then self~splitter~solo = .nil
  end
  self~narrowPlace
::method narrowMargins                     -- the splitter's margins for the layout in force
  if self~narrow then return "0" (28 + self~NARROWROW + 2) "0" self~narrowBottom
  return "2 28 2 22"
::method narrowBottom private              -- status of two lines; over it the trace's slider and steps on Output, the moving row on Design
  if self~narrowView == "OUTPUT" then return 36 + 30
  if self~narrowDesigning then return 36 + self~NARROWROW
  return 36
::method narrowPane                        -- the pane the chosen view shows
  v = self~narrowView
  select case v
    when "ADD" then return "palette"
    when "PROPS" then return "grid"
    when "OUTPUT" then return "output"
    when "CODE" then do
      if self~viewMode == "GRAPH" then return "graph"
      return "code"
    end
    when "DESIGN" then do                  -- the tab's own main pane
      kind = self~narrowTabKind
      if kind == "PLUGIN" then return "pluginView"
      if kind == "DOC" then return "docs"
      if kind == "OVERVIEW" then return "graph"
      return "canvas"
    end
    otherwise return v
  end
::method narrowTabKind private
  signal on syntax name none
  t = self~tabs[self~tabAt]
  if t == .nil then return ""
  return t~kind
none:
  return ""
::method narrowPlace unguarded             -- the buttons, the status line and the panes, for the layout in force
  r = self~clientRect
  w = r~right - r~left; h = r~bottom - r~top
  if self~narrow then do
    bw = w % 6
    do i = 1 to 6
      b = self~newPushButton(self~IDNARROW + i - 1)
      b~moveTo((i - 1) * bw, 28); b~resizeTo(bw + (i = 6) * (w - 6 * bw), self~NARROWROW)
    end
    self~splitter~solo = self~narrowPane
    self~narrowFont(.true)
  end
  else do
    self~narrowFont(.false)
    do i = 1 to 6
      b = self~newPushButton(self~IDNARROW + i - 1)
      b~moveTo(-80, -80); b~resizeTo(1, 1)
      if b~getText \== "" then b~setText("")
    end
    do id over .array~of(self~IDNRUN, self~IDNUNDO, self~IDNSAVE)
      b = self~newPushButton(id); if b~getText \== "" then b~setText("")
    end
  end
  self~splitter~margins = self~narrowMargins
  self~splitter~layoutClient(w, h)
  self~narrowMoves
  self~narrowEditor
  self~narrowMark
::method narrowFont private                -- the palette's rows for a finger (narrow), or as they were
  expose bigFont smallFont fontIs
  use strict arg big
  if \var("FONTIS") then fontIs = .false
  if big == fontIs then return
  signal on syntax name asItIs             -- (a renderer without fonts for a list: its own size stays)
  if \var("BIGFONT") then do
    bigFont = self~createFontEx("Segoe UI", 13)
    smallFont = self~createFontEx("Segoe UI", 8)
  end
  fontIs = big
  lb = self~newListBox(self~IDPAL)
  if big then lb~setFont(bigFont)
  else lb~setFont(smallFont)
asItIs:
  return
/* ---- Design: moving and sizing without a keyboard ---- */
::method narrowDesigning private            -- is the form's canvas shown as Design, in the narrow layout?
  if self~narrow \== .true then return .false
  return self~narrowView == "DESIGN" & self~narrowPane == "canvas"
::method narrowMoves private                -- the row under the canvas, or put away
  buttons = .array~new
  do i = 1 to 9; buttons~append(self~newPushButton(self~IDNMOVE + i - 1)); end
  if \self~narrowDesigning then do
    self~narrowKeysAway(buttons)
    return
  end
  a = self~splitter~area; x = a[1]; y = a[2] + a[4] + 2; w = a[3]
  labels = .array~of("←", "↑", "↓", "→", "W-", "W+", "H-", "H+", .OodUi~text("narrow.del"))
  bw = w % 9
  do i = 1 to 9
    b = buttons[i]
    b~moveTo(x + (i - 1) * bw, y); b~resizeTo(bw + (i = 9) * (w - 9 * bw), self~NARROWROW - 4)
    if b~getText \== labels[i] then b~setText(labels[i])
  end
::method narrowMove unguarded               -- a button of the row: the canvas's own key, a grid step
  use strict arg n
  if \self~narrowDesigning then return 0
  code = word("37 38 40 39 37 39 38 40 46", n)
  self~canvas~key(code, n >= 5 & n <= 8, .true)
  return 0
::method onNarrowMove1 unguarded; return self~narrowMove(1)
::method onNarrowMove2 unguarded; return self~narrowMove(2)
::method onNarrowMove3 unguarded; return self~narrowMove(3)
::method onNarrowMove4 unguarded; return self~narrowMove(4)
::method onNarrowMove5 unguarded; return self~narrowMove(5)
::method onNarrowMove6 unguarded; return self~narrowMove(6)
::method onNarrowMove7 unguarded; return self~narrowMove(7)
::method onNarrowMove8 unguarded; return self~narrowMove(8)
::method onNarrowMove9 unguarded; return self~narrowMove(9)
/* ---- Editor: what to edit, and a field to type in ---- */
::method narrowEditing private             -- is Editor shown, in the narrow layout?
  if self~narrow \== .true then return .false
  return self~narrowView == "CODE" & self~narrowPane == "code"
::method narrowEditor private              -- Editor's list and field placed, or put away
  list = self~newComboBox(self~IDNTARGET); plain = self~newEdit(self~IDNPLAIN); run = self~newPushButton(self~IDNRUN)
  undo = self~newPushButton(self~IDNUNDO); save = self~newPushButton(self~IDNSAVE)
  keys = .array~new
  do i = 1 to 11; keys~append(self~newPushButton(self~IDNKEY + i - 1)); end
  if \self~narrowEditing then do
    call oodPark self, .array~of(list, plain, run, undo, save)
    self~narrowKeysAway(keys)
    return
  end
  a = self~splitter~area; x = a[1]; y = a[2]; w = a[3]; h = a[4]; row = 34; rw = 76; bw = 56
  list~moveTo(x + 2, y + 4); list~resizeTo(w - rw - 2 * bw - 12, 240)
  undo~moveTo(x + w - rw - 2 * bw - 6, y + 1); undo~resizeTo(bw, row - 4)
  save~moveTo(x + w - rw - bw - 4, y + 1); save~resizeTo(bw, row - 4)
  run~moveTo(x + w - rw - 2, y + 1); run~resizeTo(rw, row - 4)
  if self~narrowPlain then do
    kw = w % 11; labels = self~narrowKeyLabels
    do i = 1 to 11                          -- (over the field: the phone's keyboard covers what is under it)
      k = keys[i]
      k~moveTo(x + (i - 1) * kw, y + row); k~resizeTo(kw + (i = 11) * (w - 11 * kw), row - 2)
      if k~getText \== labels[i] then k~setText(labels[i])
    end
    call oodPark self, .array~of(self~newPushButton(self~IDCODE), self~newScrollBar(152), self~newScrollBar(153))
    plain~moveTo(x + 2, y + 2 * row); plain~resizeTo(w - 4, max(20, h - 2 * row - 2))
  end
  else do
    call oodPark self, .array~of(plain)
    self~narrowKeysAway(keys)
    self~splitter~pane("code")~items[1][1]~placeAt(x, y + row, w, max(40, h - row))   -- (the pane's own box: the editor and its bars)
  end
::method narrowKeyLabels private
  return .array~of("~", ".", "::", '"', "'", "(", ")", "=", "||", "--", .OodUi~text("narrow.tab"))
::method narrowKeysAway private             -- the keys put away, with no text (test steps and hands find one button a name)
  use strict arg keys
  call oodPark self, keys
  do k over keys
    if k~getText \== "" then k~setText("")
  end
::method narrowKey private                  -- a key's text goes into the plain field at its caret
  use strict arg n
  if \self~narrowEditing | \self~narrowPlain then return 0
  t = .array~of("~", ".", "::", '"', "'", "(", ")", "=", "||", "--", "  ")[n]
  plain = self~newEdit(self~IDNPLAIN)
  before = plain~getText
  plain~replaceSelText(t)
  if plain~getText == before then plain~setText(before || t)   -- (the Qt6 renderer v0.39 replaces in one-line fields only: at the end there)
  signal on syntax name noFocus             -- (back to the field: a phone's keyboard stays up)
  self~focusControl(self~IDNPLAIN)
noFocus:
  return 0
::method onNarrowKey1 unguarded; return self~narrowKey(1)
::method onNarrowKey2 unguarded; return self~narrowKey(2)
::method onNarrowKey3 unguarded; return self~narrowKey(3)
::method onNarrowKey4 unguarded; return self~narrowKey(4)
::method onNarrowKey5 unguarded; return self~narrowKey(5)
::method onNarrowKey6 unguarded; return self~narrowKey(6)
::method onNarrowKey7 unguarded; return self~narrowKey(7)
::method onNarrowKey8 unguarded; return self~narrowKey(8)
::method onNarrowKey9 unguarded; return self~narrowKey(9)
::method onNarrowKey10 unguarded; return self~narrowKey(10)
::method onNarrowKey11 unguarded; return self~narrowKey(11)
::method narrowOpen private                -- Editor chosen: code is open (what was, else the selected control's first event, else the form's), the list says what
  if \self~codeTarget~isA(.Array) then do    -- (never set, it is not .nil either)
    d = self~design; owner = "form"
    sel = self~canvas~selection
    if sel~items = 1 then owner = sel[1]~id
    evs = d~eventNames(owner)~makeArray(" ")
    if evs~items = 0 then do; owner = "form"; evs = d~eventNames("form")~makeArray(" "); end
    ev = evs[1]
    do e over evs                          -- (one that has code already, before the first)
      if d~getEventCode(owner, e) \== "" then do; ev = e; leave; end
    end
    self~openCode(.array~of("EVENT", owner, ev))
  end
  else self~narrowLoad
  self~narrowList
::method narrowList unguarded              -- the list: every event of the form and its controls, and the methods; those with code marked
  d = self~design
  targets = .array~new; labels = .array~new
  owners = .array~of("form")
  do c over d~controls; owners~append(c~name); end
  do o over owners
    do ev over d~eventNames(o)~makeArray(" ")
      if ev == "" then iterate
      mark = ""; if d~getEventCode(o, ev) \== "" then mark = "  *"
      targets~append(.array~of("EVENT", o, ev)); labels~append(o":" self~eventLabel(ev) || mark)
    end
  end
  do m over d~methodNames~makeArray(" ")
    if m == "" then iterate
    targets~append(.array~of("METHOD", m)); labels~append("::method" m)
  end
  self~narrowTargets = targets
  list = self~newComboBox(self~IDNTARGET)
  list~deleteAll
  at = 0; now = self~codeTarget
  if \now~isA(.Array) then now = .nil
  do i = 1 to labels~items
    list~add(labels[i])
    if now \== .nil then if now~makeString("L", "|")~caselessEquals(targets[i]~makeString("L", "|")) then at = i
  end
  if at > 0 then list~selectIndex(at)
::method onNarrowTarget unguarded          -- another event or method chosen in the list
  i = self~newComboBox(self~IDNTARGET)~selectedIndex
  if i < 1 | i > self~narrowTargets~items then return 0
  self~openCode(self~narrowTargets[i])     -- (what was typed is kept first: commitCode)
  return 0
::method narrowLoad unguarded              -- (code was opened) the plain field shows it
  expose loaded
  loaded = .nil
  if \self~narrowEditing | \self~narrowPlain then return
  loaded = self~editor~text
  self~newEdit(self~IDNPLAIN)~setText(loaded~changeStr("0d0a"x, "0a"x)~changeStr("0a"x, "0d0a"x))
::method narrowTyped unguarded             -- (before the code is kept) what was typed in the plain field goes to the editor, as one edit
  expose loaded
  if \var("LOADED") then return
  if loaded == .nil then return
  typed = self~newEdit(self~IDNPLAIN)~getText~changeStr("0d0a"x, "0a"x)
  if typed == loaded~changeStr("0d0a"x, "0a"x) then return
  ed = self~editor
  loaded = typed
  ed~edit(1, ed~text~length + 1, typed)
::method narrowMark private                -- the chosen view's button says so
  if \self~narrow then return
  keys = "add design props code output more"; views = "ADD DESIGN PROPS CODE OUTPUT"
  at = views~wordPos(self~narrowView); if at = 0 then at = 6
  ids = .array~of(self~IDNRUN, self~IDNUNDO, self~IDNSAVE); names = "run undo save"
  do i = 1 to 3
    b = self~newPushButton(ids[i]); t = .OodUi~text("narrow."names~word(i))
    if b~getText \== t then b~setText(t)
  end
  do i = 1 to 6
    t = .OodUi~text("narrow."keys~word(i))
    if i = at then t = "[" t "]"
    b = self~newPushButton(self~IDNARROW + i - 1)
    if b~getText \== t then b~setText(t)
  end
::method narrowShow unguarded              -- a view by its name; nothing on a wide window
  use strict arg view
  if \self~narrow then return
  if view == self~narrowView then return
  if self~narrowView == "CODE" then self~commitCode   -- (leaving Editor: what was typed is kept)
  if self~narrowView == "PROPS" then do      -- (v0.97: a value typed and not entered is kept; one refused is dropped)
    if \self~grid~commitEdit then self~grid~cancelEdit
  end
  self~narrowView = view
  if view == "CODE" then self~narrowOpen
  if view == "ADD" then self~newListBox(self~IDPAL)~selectIndex(0)   -- (nothing chosen: a touch on any kind, the first too, is a choice)
  self~placeStatus
  self~narrowPlace
  if view == "CODE" then self~narrowLoad   -- (placed now: the field is Editor's)
::method narrowLeaveTab                     -- (v0.97, showTab) the tab being left keeps the view chosen on it
  expose tabViews
  use strict arg t
  if self~narrow \== .true | t == .nil then return
  if \var("TABVIEWS") then tabViews = .IdentityTable~new
  if self~narrowView == "PROPS" then do
    if \self~grid~commitEdit then self~grid~cancelEdit
  end
  tabViews[t] = self~narrowView
::method narrowEnterTab unguarded           -- (v0.97) the view last chosen on the tab now shown; Design on a new one
  expose tabViews
  use strict arg t
  if self~narrow \== .true | t == .nil then return
  want = "DESIGN"
  if var("TABVIEWS") then if tabViews~hasIndex(t) then want = tabViews[t]
  self~narrowView = ""                      -- (so that it is laid out and opened anew for this tab's form)
  self~narrowShow(want)
::method onNarrow1 unguarded;  self~narrowShow("ADD");    return 0
::method onNarrow2 unguarded;  self~narrowShow("DESIGN"); return 0
::method onNarrow3 unguarded;  self~narrowShow("PROPS");  return 0
::method onNarrow4 unguarded;  self~narrowShow("CODE");   return 0
::method onNarrow5 unguarded;  self~narrowShow("OUTPUT"); return 0
::method onNarrow6 unguarded               -- More: the other panes, by name
  panes = "tree graph findings classes agent docs pluginView"
  names = .array~new
  do p over panes~makeArray(" "); names~append(.OodUi~text("narrow.pane."p)); end
  if self~narrowPlain then names~append(.OodUi~text("narrow.rich"))
  else names~append(.OodUi~text("narrow.plain"))
  at = panes~wordPos(self~narrowView); if at = 0 then at = 1
  d = .OodChoiceDlg~new(.OodUi~text("narrow.more"), names, at)
  if d~execute("SHOWTOP") \= 1 then return 0
  if d~answer < 1 then return 0
  if d~answer > panes~words then do        -- Editor's kind changed: shown at once
    self~commitCode
    self~narrowPlain = \self~narrowPlain
    if self~narrowView == "CODE" then do; self~narrowPlace; self~narrowLoad; end
    else self~narrowShow("CODE")
    return 0
  end
  self~narrowShow(panes~word(d~answer))
  return 0
::method onNarrowAuto unguarded;  self~narrowChoose("AUTO"); return 0
::method onNarrowOn unguarded;    self~narrowChoose("ON");   return 0
::method onNarrowOff unguarded;   self~narrowChoose("OFF");  return 0
::method narrowChoose private
  use strict arg choice
  self~narrowChoice = choice
  self~narrowDecide
  self~placeStatus
  self~narrowPlace
  self~status(.OodUi~text("narrow.is."choice~lower))

::requires "OodEditWindow.cls"
::requires "OodStudioTabs.cls"              -- (oodPark)
