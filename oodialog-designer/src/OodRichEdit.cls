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

/* OodRichEdit.cls -- a rich editor made of upstream ooDialog calls: an
   owner-drawn push button it paints (connectDraw, getDC), a small edit
   control that takes the typing (the input proxy), the Mouse class.
   Runs unchanged on Windows ooDialog, ooDialog/WASM and the Linux Qt6
   renderer.  Design: docs/RICHEDIT.md.  Architecture: Tom Dyer.
   Code: Claude (Opus 5.5).

   This file needs no ooDialog: the editor works through any object with
   the drawing calls of an ooDialog control, so it is tested without a
   dialog.  OodRichEditDlg.cls binds it to a dialog's controls.
   In a dialog (a UserDialog that inherits OodRichEditHost, from
   OodRichEditDlg.cls):
     defineDialog:  self~defineRichEdit(viewId, proxyId, x, y, cx, cy)
     initDialog:    ed = self~richEdit(viewId, proxyId)   -- an OodEditor
   then ed~setText, ed~text, ed~lang = .OodRexxLanguage~new, ed~guards,
   ed~field, ed~broker, ed~keyMap~bind("114", "myCommand"), ed~commands =
   a subclass of OodEditCommands.                                            */

/* OodEditKeyMap: "code[+S][+C][+A]" -> command name.  code: a Windows
   virtual key code.  Keys that change the proxy's text (letters, Tab,
   Enter, Ctrl+V, Ctrl+X) are not here: they arrive as text. */
::class OodEditKeyMap public
::method init
  expose map
  map = .directory~new
  move = "37 left 39 right 38 up 40 down 36 home 35 end 33 pageUp 34 pageDown"
  do i = 1 to move~words by 2
    k = move~word(i); c = move~word(i + 1)
    self~bind(k, c)
    self~bind(k"+S", "select"c~left(1)~upper || c~substr(2))
  end
  self~bind("37+C", "wordLeft");  self~bind("37+S+C", "selectWordLeft")
  self~bind("39+C", "wordRight"); self~bind("39+S+C", "selectWordRight")
  self~bind("36+C", "docStart");  self~bind("36+S+C", "selectDocStart")
  self~bind("35+C", "docEnd");    self~bind("35+S+C", "selectDocEnd")
  self~bind("8", "backspace")
  self~bind("46", "delete")
  self~bind("9", "tabKey")
  self~bind("9+S", "untab")
  self~bind("90+C", "undo")
  self~bind("89+C", "redo")
  self~bind("90+S+C", "redo")
  self~bind("65+C", "selectAll")
  self~bind("32+C", "assist")
  self~bind("112", "showTip")
  self~bind("27", "cancelAssist")
::method spec                           -- the map's key for a press
  use strict arg code, shift = .false, control = .false, alt = .false
  s = code
  if shift then s ||= "+S"
  if control then s ||= "+C"
  if alt then s ||= "+A"
  return s
::method bind
  expose map
  use strict arg spec, command
  map[spec~upper] = command
::method unbind
  expose map
  use strict arg spec
  map~remove(spec~upper)
::method commandFor
  expose map
  use strict arg code, shift = .false, control = .false, alt = .false
  return map[self~spec(code, shift, control, alt)~upper]   -- .nil: not bound

/* OodEditCommands: every editing action, one method each, taking the
   OodEditor.  Subclass and override one to change a behaviour. */
::class OodEditCommands public
-- moving the caret: extend .true keeps the anchor (a Shift move)
::method left;            use arg ed; self~moveH(ed, -1, .false)
::method right;           use arg ed; self~moveH(ed, 1, .false)
::method selectLeft;      use arg ed; self~moveH(ed, -1, .true)
::method selectRight;     use arg ed; self~moveH(ed, 1, .true)
::method up;              use arg ed; self~moveV(ed, -1, .false)
::method down;            use arg ed; self~moveV(ed, 1, .false)
::method selectUp;        use arg ed; self~moveV(ed, -1, .true)
::method selectDown;      use arg ed; self~moveV(ed, 1, .true)
::method pageUp;          use arg ed; self~moveV(ed, -ed~pageLines, .false)
::method pageDown;        use arg ed; self~moveV(ed, ed~pageLines, .false)
::method selectPageUp;    use arg ed; self~moveV(ed, -ed~pageLines, .true)
::method selectPageDown;  use arg ed; self~moveV(ed, ed~pageLines, .true)
::method home;            use arg ed; ed~moveTo(self~homeOf(ed), .false)
::method selectHome;      use arg ed; ed~moveTo(self~homeOf(ed), .true)
::method end;             use arg ed; ed~moveTo(self~endOf(ed), .false)
::method selectEnd;       use arg ed; ed~moveTo(self~endOf(ed), .true)
::method docStart;        use arg ed; ed~moveTo(1, .false)
::method selectDocStart;  use arg ed; ed~moveTo(1, .true)
::method docEnd;          use arg ed; ed~moveTo(ed~buffer~length + 1, .false)
::method selectDocEnd;    use arg ed; ed~moveTo(ed~buffer~length + 1, .true)
::method wordLeft;        use arg ed; ed~moveTo(self~wordFrom(ed, -1), .false)
::method wordRight;       use arg ed; ed~moveTo(self~wordFrom(ed, 1), .false)
::method selectWordLeft;  use arg ed; ed~moveTo(self~wordFrom(ed, -1), .true)
::method selectWordRight; use arg ed; ed~moveTo(self~wordFrom(ed, 1), .true)
::method selectAll
  use arg ed
  ed~select(1, ed~buffer~length + 1)
::method moveH
  use arg ed, by, extend
  s = ed~sel
  if \extend & \s~isEmpty then do        -- a selection collapses to the side moved to
    if by < 0 then ed~moveTo(s~start, .false)
    else ed~moveTo(s~end, .false)
    return
  end
  ed~moveTo(s~caret + by, extend)
::method moveV
  use arg ed, by, extend
  s = ed~sel
  p = ed~buffer~posOf(s~caret)
  goal = s~goalCol
  if goal = 0 then goal = p[2]
  line = max(1, min(p[1] + by, ed~buffer~lineCount))
  ed~moveTo(ed~buffer~offsetOf(line, goal), extend)
  ed~sel~goalCol = goal                  -- kept while moving up and down
::method homeOf                          -- first non-blank, or column 1 if already there
  use arg ed
  p = ed~buffer~posOf(ed~sel~caret)
  text = ed~buffer~line(p[1])
  first = text~verify(" " || "09"x)
  if first = 0 then first = text~length + 1
  if p[2] = first then first = 1
  return ed~buffer~offsetOf(p[1], first)
::method endOf
  use arg ed
  p = ed~buffer~posOf(ed~sel~caret)
  return ed~buffer~offsetOf(p[1], ed~buffer~line(p[1])~length + 1)
::method wordFrom                        -- the next word boundary in a direction
  use arg ed, dir
  text = ed~buffer~text
  o = ed~sel~caret
  n = text~length
  lang = ed~lang
  if dir < 0 then do
    do while o > 1; if lang~isWordChar(text~substr(o - 1, 1)) then leave; o -= 1; end
    do while o > 1; if \lang~isWordChar(text~substr(o - 1, 1)) then leave; o -= 1; end
  end
  else do
    do while o <= n; if \lang~isWordChar(text~substr(o, 1)) then leave; o += 1; end
    do while o <= n; if lang~isWordChar(text~substr(o, 1)) then leave; o += 1; end
  end
  return o
-- changing the text
::method insertText                      -- replaces the selection; typing: merges into the open undo step
  use arg ed, text, origin = "USER", typing = .true
  s = ed~sel
  ed~edit(s~start, s~end, text, origin, typing)
::method backspace
  use arg ed
  s = ed~sel
  if \s~isEmpty then do; ed~edit(s~start, s~end, ""); return; end
  if s~caret = 1 then return
  ed~edit(s~caret - 1, s~caret, "")
::method delete
  use arg ed
  s = ed~sel
  if \s~isEmpty then do; ed~edit(s~start, s~end, ""); return; end
  if s~caret > ed~buffer~length then return
  ed~edit(s~caret, s~caret + 1, "")
::method newline                         -- a line end and the language's indent; Enter also accepts a proposal
  use arg ed
  if ed~proposal \== .nil then do; self~acceptAssist(ed); return; end
  p = ed~buffer~posOf(ed~sel~start)
  before = ed~buffer~line(p[1])~left(p[2] - 1)
  ed~edit(ed~sel~start, ed~sel~end, "0a"x || ed~lang~indentAfter(before))
::method tab                             -- spaces to the next stop of two; Tab also accepts a proposal
  use arg ed
  if ed~proposal \== .nil then do; self~acceptAssist(ed); return; end
  p = ed~buffer~posOf(ed~sel~start)
  n = 2 - (p[2] - 1) // 2
  ed~edit(ed~sel~start, ed~sel~end, copies(" ", n))
-- Tab as a key: in the page the browser moves the focus out of the proxy and
-- no tab reaches it; on Windows a tab reaches it as well.  So the key does
-- the work, takes the focus back, and the proxy's tab that may follow is let go.
::method tabKey
  use arg ed
  ed~expectTab
  self~tab(ed)
  if ed~proxy \== .nil then ed~proxy~focus
::method untab                           -- up to two spaces off the start of the line
  use arg ed
  p = ed~buffer~posOf(ed~sel~caret)
  text = ed~buffer~line(p[1])
  n = 0
  do while n < 2 & text~substr(n + 1, 1) == " "; n += 1; end
  if n = 0 then return
  a = ed~buffer~offsetOf(p[1], 1)
  ed~edit(a, a + n, "", "USER", .false, .true)
::method undo
  use arg ed
  ed~undoStep
::method redo
  use arg ed
  ed~redoStep
-- assist: Ctrl+Space opens the list (typing a provider's trigger, . or ~
-- for ooRexx, opens it too); Up, Down, Page Up and Page Down move in it;
-- Tab or Enter accepts; Esc closes it; typing filters it
::method assist
  use arg ed
  ed~nextProposal
::method popupUp;       use arg ed; ed~movePopup(-1)
::method popupDown;     use arg ed; ed~movePopup(1)
::method popupPageUp;   use arg ed; ed~movePopup(-ed~popupRows)
::method popupPageDown; use arg ed; ed~movePopup(ed~popupRows)
-- tooltips: F1 shows what the hover providers say about the caret's place
::method showTip
  use arg ed
  ed~tipAtCaret
::method acceptAssist
  use arg ed
  ed~acceptProposal
::method cancelAssist
  use arg ed
  ed~dropProposal

/* OodEditor: the editor itself, with no ooDialog in it.  surface: the
   control it paints on (getDC and the other drawing calls of an ooDialog
   control), or .nil for none.  proxy: the input proxy (setText, selectAll,
   getText, focus), or .nil. */
::class OodEditor public
::constant module_version "0.2.0"
::attribute buffer get
::attribute sel get
::attribute undoStack get
::attribute lang get
::attribute states get
::attribute styles
::attribute guards
::attribute field
::attribute broker
::attribute keyMap
::attribute commands
::attribute view get
::attribute proxy
::attribute findings get                -- the TYPE stage's findings: OodFinding objects
::attribute proposal get                -- the proposal chosen in the open list, or .nil
::attribute proposals get               -- the open list
::attribute proposalAt get              -- which of them is chosen
::attribute hovers                       -- an OodHoverBroker: tooltip providers
::attribute tip get                      -- the tooltip shown: an OodHover, or .nil
::attribute tipX get                     -- where it points, in pixels
::attribute tipY get
::attribute readOnly
::method init
  expose hovers tip tipX tipY tipKey buffer sel undoStack lang states styles guards field broker keyMap commands view proxy findings proposal proposals proposalAt lastProxy proxyBase pastePending holdsSel readOnly dirtyFrom dirtyTo
  use strict arg surface = .nil, proxy = .nil
  buffer = .OodTextBuffer~new("")
  sel = .OodSelection~new(1)
  undoStack = .OodUndoStack~new
  lang = .OodPlainLanguage~new
  states = .OodLineStates~new(lang)
  styles = .OodEditStyles~new
  guards = .OodGuardChain~new
  field = .OodFieldContext~new
  broker = .OodAssistBroker~new(guards, field)
  broker~add(.OodWordProvider~new)
  keyMap = .OodEditKeyMap~new
  commands = .OodEditCommands~new
  findings = .array~new
  proposal = .nil; proposals = .array~new; proposalAt = 0
  hovers = .OodHoverBroker~new
  hovers~add(.OodFindingHover~new)
  tip = .nil; tipX = 0; tipY = 0; tipKey = ""
  lastProxy = ""; proxyBase = 1; pastePending = .false; holdsSel = .false
  readOnly = .false
  dirtyFrom = 0; dirtyTo = 0
  buffer~addListener(self)
  view = .nil
  if surface \== .nil then view = .OodEditView~new(self, surface)
-- the language: a new one resets the line states
::method "LANG="
  expose lang states
  use strict arg lang
  states = .OodLineStates~new(lang)
  self~invalidateAll
::method setGuards                       -- guards and field together; the broker follows
  expose guards field broker
  use strict arg guards, field = (field)
  broker~guards = guards
  broker~field = field
  self~refreshFindings
::method text
  expose buffer
  return buffer~text
::method setText                         -- the whole text; no undo; the caret at the start
  expose buffer sel undoStack
  use strict arg text, origin = "PROGRAM"
  buffer~load(text, origin)
  undoStack~init
  sel~set(1)
  self~refreshFindings
  self~invalidateAll
  self~after(.false)
  self~syncProxy(.true)                  -- the proxy's old text belongs to the old text: dropped
::method selectedText
  expose buffer sel
  return buffer~substr(sel~start, sel~end)
::method pageLines
  expose view
  if view == .nil then return 20
  return max(1, view~rows - 1)
-- buffer listener
::method bufferLoaded
  expose states
  use arg buf
  states~invalidateFrom(1)
::method bufferChanged
  expose states dirtyFrom dirtyTo
  use arg buf, change, firstLine, removedLines, addedLines
  states~invalidateFrom(firstLine)
  if removedLines \= addedLines then self~invalidateAll   -- lines below moved
  else self~dirty(firstLine, firstLine + addedLines)
-- painting bookkeeping: lines to repaint after this command
::method dirty
  expose dirtyFrom dirtyTo
  use strict arg a, b = (a)
  if dirtyFrom = -1 then return          -- everything already
  if dirtyFrom = 0 then do; dirtyFrom = a; dirtyTo = b; return; end
  dirtyFrom = min(dirtyFrom, a); dirtyTo = max(dirtyTo, b)
::method invalidateAll
  expose dirtyFrom
  dirtyFrom = -1
-- selection
::method moveTo                          -- the caret to an offset; extend keeps the anchor
  expose sel buffer undoStack
  use strict arg offset, extend = .false
  offset = max(1, min(offset, buffer~length + 1))
  self~markSel
  if extend then sel~caret = offset
  else sel~set(offset)
  sel~goalCol = 0
  self~dropProposal(.false)
  self~markSel
  undoStack~close
::method select
  expose sel buffer
  use strict arg anchor, caret
  self~markSel
  sel~set(max(1, min(anchor, buffer~length + 1)), max(1, min(caret, buffer~length + 1)))
  sel~goalCol = 0
  self~markSel
::method markSel private                 -- the selection's lines are dirty
  expose sel buffer undoStack
  a = buffer~posOf(sel~start)[1]; b = buffer~posOf(sel~end)[1]
  self~dirty(a, b)
-- the one way the editor changes the text: replace, undo record, findings
::method edit
  expose buffer sel undoStack readOnly
  use strict arg a, b, text, origin = "USER", typing = .false, keepCaret = .false
  if readOnly then return .nil
  before = sel~copy
  self~dropProposal(.false)
  c = buffer~replace(a, b, text, origin)
  if c == .nil then return .nil
  if \keepCaret then sel~set(a + text~changeStr("0d0a"x, "0a"x)~length)
  else sel~set(max(1, min(sel~caret, buffer~length + 1)))
  undoStack~record(c, before, sel, typing)
  self~refreshFindings
  return c
::method undoStep
  expose buffer undoStack sel
  back = undoStack~undo(buffer)
  if back \== .nil then do; sel~set(back~anchor, back~caret); self~refreshFindings; self~invalidateAll; end
::method redoStep
  expose buffer undoStack sel
  fwd = undoStack~redo(buffer)
  if fwd \== .nil then do; sel~set(fwd~anchor, fwd~caret); self~refreshFindings; self~invalidateAll; end
-- guards
::method refreshFindings                  -- the TYPE stage on the whole text; marks change: repaint all
  expose guards field buffer findings
  old = self~findingsKey
  findings = guards~verdict("TYPE", buffer~text, field, buffer)~findings
  if self~findingsKey \== old then self~invalidateAll
::method findingsKey private
  expose findings
  k = ""
  do f over findings
    k ||= f~start"."f~length"."f~severity" "
  end
  return k
::method verdict                          -- a stage's verdict on the whole text, provenance included
  expose guards field buffer
  use strict arg stage = "COMMIT"
  return guards~verdict(stage, buffer~text, field, buffer)
-- assist
::method nextProposal                    -- Ctrl+Space: opens the list, or moves down it
  expose proposal
  if proposal == .nil then self~openAssist(.true, "")
  else self~movePopup(1)
::method openAssist                      -- asks the providers; asked .false: only those a typed character opens
  expose broker buffer sel lang proposal proposals proposalAt
  use strict arg asked, typed = ""
  self~overlayChanging
  proposals = broker~propose(broker~request(buffer, sel~caret, lang, asked, typed))
  if proposals~items = 0 then do; proposal = .nil; proposalAt = 0; return; end
  proposalAt = 1
  proposal = proposals[1]
  self~markSel                            -- the caret's line: its grey rest of the chosen item
::method popupRows                        -- how many items the list shows at once
  return 8
::method movePopup
  expose proposal proposals proposalAt
  use strict arg by
  if proposal == .nil then return
  self~overlayChanging
  proposalAt = max(1, min(proposalAt + by, proposals~items))
  proposal = proposals[proposalAt]
  self~markSel
::method choose                           -- a row of the list, by number
  expose proposal proposals proposalAt
  use strict arg n
  if n < 1 | n > proposals~items then return
  self~overlayChanging
  proposalAt = n; proposal = proposals[n]
  self~markSel
::method acceptProposal
  expose broker buffer sel proposal undoStack
  if proposal == .nil then return
  p = proposal
  before = sel~copy
  self~dropProposal
  c = broker~accept(buffer, p)
  if c == .nil then return
  sel~set(p~replaceStart + p~text~length)
  undoStack~record(c, before, sel, .false)
  self~refreshFindings
::method dropProposal
  expose proposal proposals proposalAt
  use strict arg repaint = .true
  if proposal == .nil then return
  self~overlayChanging
  proposal = .nil; proposals = .array~new; proposalAt = 0
  if repaint then self~markSel
-- after a character typed: the open list follows the typing; a closed one
-- opens if a provider's trigger was typed; "(" shows the signature
-- typed: what one change of the proxy brought; when typing outruns the
-- events it is several characters, so the character that counts is the last
-- one that is not part of a word, if only word characters follow it
::method afterTyping                    -- hadList: the list was open before the edit (which closes it)
  expose proposal lang
  use strict arg typed, hadList = .false
  last = typed~right(1)
  if last == "(" then do; self~dropProposal; self~tipAtCaret(-1); return; end
  if typed~pos(")") > 0 then self~hideTip
  allWord = .true
  do i = 1 to typed~length
    if \lang~isWordChar(typed~substr(i, 1)) | typed~substr(i, 1) == "." then allWord = .false
  end
  if hadList & allWord then do
    self~openAssist(.true, last)
    if proposal \== .nil then return
  end
  key = last
  do i = typed~length to 1 by -1
    c = typed~substr(i, 1)
    if \lang~isWordChar(c) | c == "." then do; key = c; leave; end
  end
  self~openAssist(.false, key)
-- tooltips
::method tipAtCaret                       -- what the providers say at the caret (shift: -1 looks before an opening parenthesis)
  expose buffer sel lang findings hovers view
  use strict arg shift = 0
  o = sel~caret + shift - 1               -- the character before the caret; at the start, the one after
  if o < 1 then o = 1
  if o > buffer~length then return
  h = hovers~hover(hovers~request(buffer, o, lang, findings))
  if h == .nil then do; self~hideTip; return; end
  x = 0; y = 0
  if view \== .nil then do
    xy = view~pointOf(sel~caret)
    x = xy[1]; y = xy[2] + view~cellH
  end
  self~showTip(h, x, y)
::method mouseHover                       -- the pointer resting over the text, no button down
  expose view buffer lang findings hovers tip
  use strict arg x, y
  if view == .nil then return
  if view~inPopup(x, y) then return
  o = view~hit(x, y, .true)
  if o == .nil then do; self~hideTip; self~after(.false); return; end
  h = hovers~hover(hovers~request(buffer, o, lang, findings))
  if h == .nil then self~hideTip
  else self~showTip(h, x, y + view~cellH)
  self~after(.false)
::method showTip
  expose tip tipX tipY tipKey
  use strict arg h, x, y
  key = h~text"|"h~start
  if tip \== .nil & key == tipKey then return
  self~overlayChanging
  tip = h; tipX = x; tipY = y; tipKey = key
::method hideTip
  expose tip tipKey
  if tip == .nil then return
  self~overlayChanging
  tip = .nil; tipKey = ""
::method overlayChanging                  -- the lines under the list and the tooltip, as drawn now, to repaint
  expose view
  if view == .nil then return
  r = view~overlayLines
  if r \== .nil then self~dirty(r[1], r[2])
-- input: a key press (returns .true if a command ran), the proxy's text, the mouse
::method key
  expose keyMap commands sel lastProxy pastePending
  use strict arg code, shift = .false, control = .false, alt = .false
  -- Ctrl+V and Shift+Insert: the next change of the proxy is a paste
  if (code = 86 & control) | (code = 45 & shift) then pastePending = .true
  name = keyMap~commandFor(code, shift, control, alt)
  if name == .nil then return .false
  -- with the list open, the moving keys move in it
  if self~proposal \== .nil then do
    nav = .directory~of(("UP", "popupUp"), ("DOWN", "popupDown"), ("PAGEUP", "popupPageUp"), ("PAGEDOWN", "popupPageDown"))
    if nav~hasIndex(name~upper) then name = nav[name~upper]
  end
  if self~proxy \== .nil then do
    -- keys the platform carries out in the proxy itself: its CHANGE does the work
    if name == "backspace" & (\sel~isEmpty | lastProxy \== "") then return .false
    if name == "delete" & \sel~isEmpty then return .false
  end
  self~run(name)
  -- the proxy's own undo, if it ran, is not ours: its change is dropped by the reset
  if name == "undo" | name == "redo" then self~syncProxy(.true)
  return .true
::method run                              -- a command by name, then the screen and the proxy
  expose commands
  use strict arg name, arg2 = .nil
  if arg2 == .nil then commands~send(name, self)
  else commands~send(name, self, arg2)
  self~after
/* The input proxy.  Events arrive in the order they happened, but the
   proxy's text, read when a handler runs, may already hold typing done
   after that event.  So a handler never reads ahead: a command does not
   take in the proxy's text; typing is taken in by its own CHANGE, later.
   Its text stands for the model's text from proxyBase on, the platform's
   caret at its end.  A change is matched against what it held (lastProxy):
   the part that differs replaces the same part of the model.  After a
   command the proxy is moved, not written: proxyBase is set so that its
   end is the caret.  It is written (a reset) only when that cannot hold:
   a selection to show, a selection gone, or the caret moved away from
   typing it still holds.  Typing that arrives between a key and its reset
   is lost; that needs a key pressed and typing within one event's delay. */
::method proxyChanged                     -- the proxy's text now
  use strict arg now
  if self~applyProxy(now) then self~after(.true)
  else self~after(.false)
::method applyProxy private               -- answers .true if the proxy must be reset
  expose lastProxy proxyBase sel pastePending holdsSel
  use strict arg now
  now = now~changeStr("0d0a"x, "0a"x)
  if now == lastProxy then return .false  -- the echo of our own setText, or nothing new
  old = lastProxy
  p = 0                                   -- common head
  do while p < min(old~length, now~length)
    if old~substr(p + 1, 1) \== now~substr(p + 1, 1) then leave
    p += 1
  end
  q = 0                                   -- common tail, not overlapping the head
  do while q < min(old~length, now~length) - p
    if old~substr(old~length - q, 1) \== now~substr(now~length - q, 1) then leave
    q += 1
  end
  a = proxyBase + p
  b = proxyBase + old~length - q
  text = now~substr(p + 1, now~length - p - q)
  lastProxy = now
  holdsSel = .false
  if self~readOnly then return .true      -- nothing taken; the reset puts the proxy back
  if text == "09"x & self~tabExpected then do   -- the tab the Tab key already did: let go
    proxyBase = sel~caret - lastProxy~length
    return .false
  end
  if (text == "0a"x | text == "09"x) & a = sel~start & b = sel~end then do
    sel~set(a, b)
    if text == "0a"x then self~commandOnly("newline")
    else self~commandOnly("tab")
    proxyBase = sel~caret - lastProxy~length   -- the proxy's end is the caret again
    return .false
  end
  origin = "USER"
  if pastePending == .true then origin = "PASTE"
  pastePending = .false
  hadList = (self~proposal \== .nil)
  self~edit(a, b, text, origin, origin == "USER")
  if origin == "USER" & text \== "" then self~afterTyping(text, hadList)
  else if hadList & text == "" then self~openAssist(.true)   -- Backspace with the list open: it follows
  return .false
::method expectTab                       -- the Tab key ran its command; a tab from the proxy next is its echo
  expose tabPending
  tabPending = .true
::method tabExpected private
  expose tabPending
  if \var("TABPENDING") then return .false
  was = tabPending
  tabPending = .false
  return was == .true
::method commandOnly private
  expose commands
  use strict arg name
  commands~send(name, self)
::method after                            -- after anything: scroll to the caret, repaint what changed, the proxy
  expose view dirtyFrom dirtyTo
  use strict arg resetProxy = .true
  if view \== .nil then do
    r = view~overlayLines                 -- the overlays as drawn and as they are now
    if r \== .nil then self~dirty(r[1], r[2])
    if view~ensureVisible then dirtyFrom = -1
    if dirtyFrom = -1 then view~paintAll
    else if dirtyFrom > 0 then view~paintLines(dirtyFrom, dirtyTo)
  end
  dirtyFrom = 0; dirtyTo = 0
  if resetProxy then self~syncProxy
::method syncProxy                        -- the proxy after a command: moved if it can be, else written
  expose proxy lastProxy proxyBase sel holdsSel
  use strict arg force = .false
  if \force then do
    if sel~isEmpty & holdsSel \== .true then do
      if lastProxy == "" then do; proxyBase = sel~caret; return; end
      if sel~caret = proxyBase + lastProxy~length then return
    end
    if \sel~isEmpty & holdsSel == .true & proxyBase = sel~start & lastProxy == self~selectedText then return
  end
  t = self~selectedText
  lastProxy = t
  proxyBase = sel~start
  holdsSel = (t \== "")
  if proxy == .nil then return
  proxy~setText(t~changeStr("0a"x, "0d0a"x))
  proxy~selectAll
::method mouseDown
  expose view sel dragging
  use strict arg x, y, shift = .false
  if view == .nil then return
  row = view~popupRowAt(x, y)
  if row > 0 then do                     -- a click on the list: that one, accepted
    self~choose(row)
    self~acceptProposal
    self~after
    return
  end
  self~hideTip
  o = view~hit(x, y)
  self~moveTo(o, shift)
  dragging = .true
  self~after
::method mouseMove
  expose view dragging
  use strict arg x, y
  if view == .nil | \var("DRAGGING") then return
  if \dragging then return
  self~moveTo(view~hit(x, y), .true)
  self~after
::method mouseUp
  expose dragging
  dragging = .false
::method doubleClick                      -- selects the word under the pointer
  expose view buffer lang
  use strict arg x, y
  if view == .nil then return
  o = view~hit(x, y)
  text = buffer~text
  a = o; b = o
  do while a > 1; if \lang~isWordChar(text~substr(a - 1, 1)) then leave; a -= 1; end
  do while b <= text~length; if \lang~isWordChar(text~substr(b, 1)) then leave; b += 1; end
  self~select(a, b)
  self~after
::method wheel                            -- delta: 120 a notch, positive away from the user
  expose view
  use strict arg delta
  if view == .nil then return
  view~scrollBy(-sign(delta) * 3)

/* OodEditView: layout and painting.  A monospaced font, measured once; the
   gutter with line numbers; then per line its background runs, text runs,
   finding marks, caret and assist ghost text. */
::class OodEditView public
::attribute topLine get
::attribute leftCol get
::attribute cellW get
::attribute cellH get
::attribute painted get                  -- how many lines the last paint drew (the tests read it)
::method init
  expose ed surface topLine leftCol fonts brushes pens cellW cellH painted fontName fontSize
  use strict arg ed, surface, fontName = "Courier New", fontSize = 10
  topLine = 1; leftCol = 1
  fonts = .nil; brushes = .directory~new; pens = .directory~new
  cellW = 0; cellH = 0; painted = 0
::method measure private                 -- the font and the cell, once
  expose surface fonts cellW cellH fontName fontSize
  if fonts \== .nil then return
  fonts = .directory~new
  fonts["NORMAL"] = surface~createFontEx(fontName, fontSize)
  bold = .directory~new; bold~weight = 700
  fonts["BOLD"] = surface~createFontEx(fontName, fontSize, bold)
  dc = surface~getDC
  old = surface~fontToDC(dc, fonts["NORMAL"])
  size = surface~getTextExtent(dc, "MMMMMMMMMM")
  surface~fontToDC(dc, old)
  surface~freeDC(dc)
  cellW = size~width / 10
  cellH = size~height + 2
  if cellW <= 0 then cellW = 8
  if cellH <= 2 then cellH = 16
::method size private                     -- the surface's client size in pixels
  expose surface
  r = surface~clientRect
  return .array~of(r~right - r~left, r~bottom - r~top)
::method gutterW
  expose ed cellW
  self~measure
  return (length(ed~buffer~lineCount) + 1) * cellW + 6
::method textX
  return self~gutterW + 4
::method rows
  expose cellH
  self~measure
  return max(1, self~size[2] % cellH)
::method cols
  expose cellW
  self~measure
  return max(1, trunc((self~size[1] - self~textX) / cellW))
::method ensureVisible                    -- scrolls to the caret; .true if it scrolled
  expose ed topLine leftCol
  p = ed~buffer~posOf(ed~sel~caret)
  t = topLine; l = leftCol
  if p[1] < topLine then topLine = p[1]
  if p[1] >= topLine + self~rows then topLine = p[1] - self~rows + 1
  if p[2] < leftCol then leftCol = p[2]
  if p[2] >= leftCol + self~cols then leftCol = p[2] - self~cols + 1
  topLine = max(1, topLine)
  return t \= topLine | l \= leftCol
::method scrollBy
  expose ed topLine
  use strict arg n
  t = max(1, min(topLine + n, ed~buffer~lineCount))
  if t = topLine then return
  topLine = t
  self~paintAll
::method hit                              -- pixels in the surface -> an offset; strict: .nil off the text
  expose ed topLine leftCol cellW cellH
  use strict arg x, y, strict = .false
  self~measure
  line = topLine + max(0, y) % cellH
  if line > ed~buffer~lineCount then do
    if strict then return .nil
    return ed~buffer~length + 1
  end
  if strict then do                       -- the character under the pointer, not the gap nearest it
    col = leftCol + trunc((x - self~textX) / cellW) + 1
    if x < self~textX | col > ed~buffer~line(line)~length then return .nil
    return ed~buffer~offsetOf(line, col)
  end
  col = leftCol + max(0, format((x - self~textX) / cellW, , 0))
  return ed~buffer~offsetOf(line, col)
::method pointOf                          -- an offset -> the pixels of its column's left edge and its row's top
  expose ed topLine leftCol cellW cellH
  use strict arg offset
  self~measure
  p = ed~buffer~posOf(offset)
  return .array~of(trunc(self~textX + (p[2] - leftCol) * cellW), (p[1] - topLine) * cellH)
-- overlays: the completion list and the tooltip, drawn over the lines.
-- A rectangle is .array~of(left, top, right, bottom), or .nil.
::method popupRect
  expose ed cellW cellH
  self~measure
  if ed~proposal == .nil then return .nil
  n = min(ed~proposals~items, ed~popupRows)
  w = 0
  do i = 1 to ed~proposals~items
    p = ed~proposals[i]
    w = max(w, 2 + p~label~length + 2 + p~detail~length)
  end
  w = min(w + 1, max(10, self~cols - 1))
  xy = self~pointOf(ed~proposal~replaceStart)
  left = max(self~gutterW, xy[1] - 2 * cellW)
  width = trunc(w * cellW) + 4
  sz = self~size
  if left + width > sz[1] then left = max(0, sz[1] - width)
  top = xy[2] + cellH
  if top + n * cellH + 2 > sz[2] & xy[2] - n * cellH - 2 >= 0 then top = xy[2] - n * cellH - 2
  return .array~of(left, top, left + width, top + n * cellH + 2)
::method popupRowAt                       -- which item of the list is at (x, y): 0 if none
  expose ed cellH
  use strict arg x, y
  r = self~popupRect
  if r == .nil then return 0
  if x < r[1] | x >= r[3] | y < r[2] | y >= r[4] then return 0
  return self~popupFirst + (y - r[2] - 1) % cellH
::method inPopup
  use strict arg x, y
  return self~popupRowAt(x, y) > 0
::method popupFirst                       -- the first item shown: the chosen one stays in sight
  expose ed
  n = ed~popupRows
  return max(1, min(ed~proposalAt - n + 1, ed~proposals~items - n + 1), ed~proposalAt - n + 1)
::method tipLines
  expose ed
  if ed~tip == .nil then return .array~new
  out = .array~new
  do l over ed~tip~text~makeArray("0a"x)
    do while l~length > 60                 -- wrapped at a blank near 60 columns
      p = l~left(60)~lastPos(" ")
      if p < 20 then p = 60
      out~append(l~left(p)); l = l~substr(p + 1)
    end
    out~append(l)
  end
  return out
::method tipRect
  expose ed cellW cellH
  self~measure
  if ed~tip == .nil then return .nil
  lines = self~tipLines
  w = 0
  do l over lines; w = max(w, l~length); end
  width = trunc(w * cellW) + 8
  height = lines~items * cellH + 4
  sz = self~size
  left = max(0, min(ed~tipX, sz[1] - width))
  top = ed~tipY
  if top + height > sz[2] then top = max(0, ed~tipY - cellH - height)
  return .array~of(left, top, left + width, top + height)
::method overlayLines                      -- the buffer lines under the overlays drawn last and those to draw now
  expose drawnRects topLine cellH
  rs = .array~new
  if var("DRAWNRECTS") then do r over drawnRects; rs~append(r); end
  do r over .array~of(self~popupRect, self~tipRect)
    if r \== .nil then rs~append(r)
  end
  if rs~items = 0 then return .nil
  a = 999999999; b = 0
  do r over rs
    a = min(a, r[2] % cellH); b = max(b, (r[4] - 1) % cellH)
  end
  return .array~of(topLine + a, topLine + b)
::method paintOverlays private
  expose ed surface fonts cellW cellH drawnRects
  use strict arg dc
  drawnRects = .array~new
  R = surface~clientRect~class
  st = ed~styles
  pr = self~popupRect
  if pr \== .nil then do
    drawnRects~append(pr)
    first = self~popupFirst
    n = min(ed~proposals~items, ed~popupRows)
    surface~fontToDC(dc, fonts["NORMAL"])
    do i = 0 to n - 1
      k = first + i
      p = ed~proposals[k]
      y = pr[2] + 1 + i * cellH
      chosen = (k = ed~proposalAt)
      bg = self~rgb(250, 250, 250); fg = 0; dim = self~rgb(120, 120, 120)
      if chosen then do; bg = self~rgb(0, 120, 215); fg = self~rgb(255, 255, 255); dim = self~rgb(220, 230, 255); end
      surface~fillRect(dc, R~new(pr[1] + 1, y, pr[3] - 1, y + cellH), self~brush(bg))
      surface~fontColor(self~kindColour(p~kind, chosen), dc)
      surface~writeDirect(dc, pr[1] + 3, y + 1, p~kind~left(1))
      surface~fontColor(fg, dc)
      surface~writeDirect(dc, trunc(pr[1] + 3 + 2 * cellW), y + 1, p~label)
      if p~detail \== "" & p~detail \== p~label then do
        surface~fontColor(dim, dc)
        surface~writeDirect(dc, trunc(pr[1] + 3 + (4 + p~label~length) * cellW), y + 1, p~detail)
      end
    end
    self~frame(dc, pr, self~rgb(160, 160, 160))
  end
  tr = self~tipRect
  if tr \== .nil then do
    drawnRects~append(tr)
    surface~fillRect(dc, R~new(tr[1] + 1, tr[2] + 1, tr[3] - 1, tr[4] - 1), self~brush(self~rgb(255, 255, 225)))
    surface~fontToDC(dc, fonts["NORMAL"])
    surface~fontColor(0, dc)
    y = tr[2] + 2
    do l over self~tipLines
      surface~writeDirect(dc, tr[1] + 4, y, l)
      y += cellH
    end
    self~frame(dc, tr, self~rgb(120, 120, 120))
  end
::method frame private
  expose surface
  use strict arg dc, r, colour
  surface~objectToDC(dc, self~pen(colour))
  surface~drawLine(dc, r[1], r[2], r[3] - 1, r[2])
  surface~drawLine(dc, r[3] - 1, r[2], r[3] - 1, r[4] - 1)
  surface~drawLine(dc, r[3] - 1, r[4] - 1, r[1], r[4] - 1)
  surface~drawLine(dc, r[1], r[4] - 1, r[1], r[2])
::method kindColour private
  use strict arg kind, chosen
  if chosen then return self~rgb(255, 255, 255)
  select
    when kind == "CLASS" then return self~rgb(128, 0, 128)
    when kind == "METHOD" then return self~rgb(0, 90, 200)
    when kind == "KEYWORD" then return self~rgb(0, 0, 160)
    when kind == "VARIABLE" then return self~rgb(0, 120, 120)
    otherwise return self~rgb(120, 120, 120)
  end
::method brush private
  expose surface brushes
  use strict arg colour
  if \brushes~hasIndex(colour) then brushes[colour] = surface~createBrush(colour)
  return brushes[colour]
::method pen private
  expose surface pens
  use strict arg colour, width = 1
  k = colour"."width
  if \pens~hasIndex(k) then pens[k] = surface~createPen(width, "SOLID", colour)
  return pens[k]
::method rgb private
  use strict arg r, g, b
  return r + 256 * g + 65536 * b
::method paintAll
  expose topLine
  self~paintRows(1, self~rows)
::method paintLines                        -- buffer lines a to b, those on screen
  expose topLine
  use strict arg a, b
  first = max(a, topLine) - topLine + 1
  last = min(b, topLine + self~rows - 1) - topLine + 1
  if last >= first then self~paintRows(first, last)
::method paintRows private
  expose ed surface topLine painted
  use strict arg r0, r1
  self~measure
  dc = surface~getDC
  if dc == 0 | dc == .nil then return
  surface~transparentText(dc)
  painted = 0
  do row = r0 to r1
    self~paintRow(dc, row, topLine + row - 1)
    painted += 1
  end
  self~paintOverlays(dc)                   -- over the lines, always last
  surface~freeDC(dc)
::method paintRow private
  expose ed surface fonts cellW cellH leftCol
  use strict arg dc, row, line
  y = (row - 1) * cellH
  width = self~size[1]
  gw = self~gutterW
  tx = self~textX
  R = surface~clientRect~class
  st = ed~styles
  white = self~rgb(255, 255, 255)
  surface~fillRect(dc, R~new(0, y, gw, y + cellH), self~brush(self~rgb(240, 240, 240)))
  if line > ed~buffer~lineCount then do
    surface~fillRect(dc, R~new(gw, y, width, y + cellH), self~brush(white))
    return
  end
  surface~fontToDC(dc, fonts["NORMAL"])
  surface~fontColor(st~colour("gutter"), dc)
  num = line
  surface~writeDirect(dc, gw - 4 - length(num) * cellW, y + 1, num)
  -- the background: white, and the selection's part of this line
  text = ed~buffer~line(line)
  lineStart = ed~buffer~offsetOf(line, 1)
  s0 = ed~sel~start - lineStart + 1; s1 = ed~sel~end - lineStart + 1   -- columns
  if ed~sel~end > lineStart + text~length then s1 = text~length + 2       -- the line end selected too
  x0 = gw
  sx0 = tx + (max(s0, leftCol) - leftCol) * cellW
  sx1 = tx + (max(s1, leftCol) - leftCol) * cellW
  if ed~sel~isEmpty | s1 <= leftCol | s0 > text~length + 1 then
    surface~fillRect(dc, R~new(x0, y, width, y + cellH), self~brush(white))
  else do
    sx0 = max(sx0, tx)
    if sx0 > x0 then surface~fillRect(dc, R~new(x0, y, sx0, y + cellH), self~brush(white))
    surface~fillRect(dc, R~new(sx0, y, min(sx1, width), y + cellH), self~brush(self~rgb(173, 214, 255)))
    if sx1 < width then surface~fillRect(dc, R~new(sx1, y, width, y + cellH), self~brush(white))
  end
  -- the text: each run in its style, from the first column shown
  runs = ed~states~runs(ed~buffer, line)
  col = 1
  do r over runs
    if r[1] > col then self~run(dc, y, text, col, r[1] - col, "text")
    self~run(dc, y, text, r[1], r[2], r[3])
    col = r[1] + r[2]
  end
  if col <= text~length then self~run(dc, y, text, col, text~length - col + 1, "text")
  -- finding marks: a line under the text, red for BLOCK, orange for WARN
  do f over ed~findings
    if f~severity == "INFO" then iterate
    fa = ed~buffer~posOf(f~start); fb = ed~buffer~posOf(f~start + f~length)
    if line < fa[1] | line > fb[1] then iterate
    c0 = 1; if line = fa[1] then c0 = fa[2]
    c1 = text~length + 1; if line = fb[1] then c1 = fb[2]
    colour = self~rgb(230, 120, 0)
    if f~severity == "BLOCK" then colour = self~rgb(220, 0, 0)
    surface~objectToDC(dc, self~pen(colour, 2))
    surface~drawLine(dc, tx + (max(c0, leftCol) - leftCol) * cellW, y + cellH - 2, tx + (max(c1, leftCol) - leftCol) * cellW, y + cellH - 2)
  end
  -- the caret, and the proposal after it
  cp = ed~buffer~posOf(ed~sel~caret)
  if cp[1] = line & cp[2] >= leftCol then do
    cx = tx + (cp[2] - leftCol) * cellW
    p = ed~proposal
    if p \== .nil then do
      typed = ed~sel~caret - p~replaceStart
      ghost = p~text~substr(typed + 1)
      if ghost~pos("0a"x) > 0 then ghost = ghost~left(ghost~pos("0a"x) - 1) || " ..."
      colour = st~colour("ghost")
      if p~findings~items > 0 then colour = self~rgb(230, 120, 0)
      surface~fontToDC(dc, fonts["NORMAL"])
      surface~fontColor(colour, dc)
      surface~writeDirect(dc, cx + 1, y + 1, ghost)
    end
    surface~objectToDC(dc, self~pen(0, 2))
    surface~drawLine(dc, cx, y + 1, cx, y + cellH - 1)
  end
::method run private                       -- one run of text in a style, clipped to the columns shown
  expose ed surface fonts cellW leftCol
  use strict arg dc, y, text, col, len, style
  if col + len <= leftCol then return
  if col < leftCol then do; len -= leftCol - col; col = leftCol; end
  piece = text~substr(col, len)~translate(" ", "09"x)
  if piece~strip == "" then return
  st = ed~styles
  if st~bold(style) then surface~fontToDC(dc, fonts["BOLD"])
  else surface~fontToDC(dc, fonts["NORMAL"])
  surface~fontColor(st~colour(style), dc)
  surface~writeDirect(dc, self~textX + (col - leftCol) * cellW, y + 1, piece)

::requires "OodEditModel.cls"
::requires "OodEditLang.cls"
::requires "OodEditGuard.cls"
::requires "OodEditAssist.cls"
