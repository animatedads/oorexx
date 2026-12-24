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
::method empty class                    -- a key map with nothing bound
  m = self~new
  m~clear
  return m
::method clear
  expose map
  map = .directory~new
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
  self~bind("38+C", "scrollLineUp")
  self~bind("40+C", "scrollLineDown")
  self~bind("70+C", "find")
  self~bind("72+C", "replace")
  self~bind("114", "findNext")
  self~bind("114+S", "findPrevious")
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
-- search and replace (when the editor's searchEnabled is on): Ctrl+F opens
-- the find bar, Ctrl+H the find and replace bar; F3 and Shift+F3 find the
-- next and the previous.  In the bar: Enter finds (in the replace field it
-- replaces the match and finds the next), Shift+Enter finds back, Tab goes
-- to the other field, Alt+A replaces all, Alt+R regex, Alt+C match case,
-- Alt+W whole word, Esc back to the text.  How a match is found and what
-- replaces it are the editor's searcher's (an OodSearchHandler).
::method find;            use arg ed; ed~openFind(.false)
::method replace;         use arg ed; ed~openFind(.true)
::method findNext;        use arg ed; ed~findNext(.false)
::method findPrevious;    use arg ed; ed~findNext(.true)
::method replaceOne;      use arg ed; ed~replaceOne
::method replaceAll;      use arg ed; ed~replaceAll
::method toggleRegex;     use arg ed; ed~toggleSearch("REGEX")
::method toggleCase;      use arg ed; ed~toggleSearch("CASE")
::method toggleWord;      use arg ed; ed~toggleSearch("WORD")
::method closeFind;       use arg ed; ed~closeFind
::method switchField
  use arg ed
  ed~expectTab
  ed~switchFindField
  if ed~proxy \== .nil then ed~proxy~focus
-- scrolling without moving the caret: Ctrl+Up, Ctrl+Down
::method scrollLineUp
  use arg ed
  ed~scrollView(-1, 0)
::method scrollLineDown
  use arg ed
  ed~scrollView(1, 0)
-- tooltips: F1 shows what the hover providers say about the caret's place
::method showTip
  use arg ed
  ed~tipAtCaret
::method acceptAssist
  use arg ed
  ed~acceptProposal
::method cancelAssist                      -- Escape: the list, else the tooltip, else a dragged selection
  use arg ed
  select
    when ed~proposal \== .nil then ed~dropProposal
    when ed~tip \== .nil then ed~hideTip
    when ed~draggingSelection then ed~endDragOutside(.false)
    otherwise nop
  end

/* OodEditor: the editor itself, with no ooDialog in it.  surface: the
   control it paints on (getDC and the other drawing calls of an ooDialog
   control), or .nil for none.  proxy: the input proxy (setText, selectAll,
   getText, focus), or .nil. */
::class OodEditor public
::constant module_version "0.3.0"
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
::attribute focused get                  -- the editor has the keyboard (its caret is drawn only then)
::attribute dropHandlers get             -- OodDropHandler objects, asked in order
::attribute dropMark get                 -- where a drop would go now (0: none)
::attribute dragging get                 -- .true while the mouse button is down in the text
::attribute bracketPair get               -- the offsets of the bracket at the caret and its partner, or .nil
::attribute searchEnabled               -- the find bar and its keys: on or off
::attribute searcher                     -- an OodSearchHandler: how a match is found, what replaces it
::attribute search get                   -- the OodSearchOptions in use
::attribute findField get                -- "": the text has the keys; FIND or REPLACE: that field of the bar has them
::attribute findBar get                  -- "": closed; FIND; REPLACE (both fields)
::attribute findStatus get               -- "2 of 7", "no match", or why the pattern cannot be used
::attribute readOnly
::method init
  expose dropHandlers dropMark dragging pendingDrag draggingSel downX downY focused keepView bracketPair searchEnabled searcher search findField findBar findStatus findAnchor prevPending barKeys hovers tip tipX tipY tipKey buffer sel undoStack lang states styles guards field broker keyMap commands view proxy findings proposal proposals proposalAt lastProxy proxyBase pastePending holdsSel readOnly dirtyFrom dirtyTo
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
  focused = .true; keepView = .false; bracketPair = .nil
  dropHandlers = .array~of(.OodTextDrop~new, .OodObjectDrop~new, .OodFileDrop~new)
  dropMark = 0; dragging = .false; pendingDrag = .false; draggingSel = .false; downX = 0; downY = 0
  searchEnabled = .true
  searcher = .OodRexxSearch~new
  search = .OodSearchOptions~new
  findField = ""; findBar = ""; findStatus = ""; findAnchor = 1; prevPending = .false
  barKeys = .OodEditKeyMap~empty
  barKeys~bind("27", "closeFind");  barKeys~bind("114", "findNext");  barKeys~bind("114+S", "findPrevious")
  barKeys~bind("65+A", "replaceAll"); barKeys~bind("82+A", "toggleRegex"); barKeys~bind("67+A", "toggleCase")
  barKeys~bind("87+A", "toggleWord"); barKeys~bind("9", "switchField"); barKeys~bind("70+C", "find")
  barKeys~bind("72+C", "replace")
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
-- dropping: a handler for what is dropped, a mark where it would go
::method addDropHandler                    -- first: asked before the others
  expose dropHandlers
  use strict arg handler, first = .true
  if first then dropHandlers~insert(handler, .nil)
  else dropHandlers~append(handler)
::method handlerFor private
  expose dropHandlers readOnly
  use strict arg payload, offset
  if readOnly then return .nil
  do h over dropHandlers
    if h~accepts(self, payload, offset) then return h
  end
  return .nil
::method dragOver                          -- the pointer, with something, over (x, y): answers whether it may drop here
  expose view dropMark buffer
  use strict arg x, y, payload
  if view == .nil then return .false
  o = view~hit(x, y)
  h = self~handlerFor(payload, o)
  new = 0; if h \== .nil then new = o
  if new \= dropMark then do
    if dropMark > 0 then self~dirty(buffer~posOf(dropMark)[1])
    dropMark = new
    if dropMark > 0 then self~dirty(buffer~posOf(dropMark)[1])
    self~after(.false)
  end
  return h \== .nil
::method dragLeave
  expose dropMark buffer
  if dropMark = 0 then return
  self~dirty(buffer~posOf(dropMark)[1])
  dropMark = 0
  self~after(.false)
::method dropAt                              -- dropped at (x, y): .true if a handler took it
  expose view
  use strict arg x, y, payload
  if view == .nil then return .false
  return self~dropAtOffset(view~hit(x, y), payload)
::method dropAtOffset
  use strict arg offset, payload
  self~dragLeave
  h = self~handlerFor(payload, offset)
  if h == .nil then return .false
  done = h~drop(self, payload, offset)
  self~after
  return done
::method selectionPayload                    -- the selection, as something to drag
  expose sel
  return .OodDropPayload~new("TEXT", self~selectedText, "editor", self, .array~of(sel~start, sel~end), .false)
::method draggingSelection
  expose draggingSel
  return draggingSel == .true
-- scrolling and focus
::method scrollView                       -- by lines and columns; the caret stays where it is
  expose view keepView
  use strict arg lines, cols = 0
  if view == .nil then return
  view~scrollBy(lines, cols)
  keepView = .true
::method scrollTo                         -- the line at the top
  expose view keepView
  use strict arg line
  if view == .nil then return
  view~scrollBy(line - view~topLine, 0)
  keepView = .true
::method gotoLine                         -- the caret to a line's start, in sight
  expose buffer
  use strict arg n
  self~moveTo(buffer~offsetOf(max(1, min(n, buffer~lineCount)), 1))
  self~after
::method setScrollBars                    -- the bars the view keeps in step: objects with setRange(min, max), setPos(pos); or .nil
  expose view
  use strict arg vbar = .nil, hbar = .nil
  if view \== .nil then view~setBars(vbar, hbar)
::method scrollEvent                      -- a scroll bar's event: which (V or H), Windows' SB_ code, the thumb's position
  expose view keepView
  use strict arg which, code, pos = 0
  if view == .nil then return
  page = view~rows - 1
  if which == "H" then page = view~cols - 1
  select
    when code = 0 then n = -1
    when code = 1 then n = 1
    when code = 2 then n = -page
    when code = 3 then n = page
    when code = 4 | code = 5 then do
      if which == "V" then n = pos + 1 - view~topLine
      else n = pos + 1 - view~leftCol
    end
    when code = 6 then n = -999999999
    when code = 7 then n = 999999999
    otherwise do; view~syncBars(.true); return; end   -- the end of a scroll: the thumb where the view is
  end
  if which == "V" then view~scrollBy(n, 0)
  else view~scrollBy(0, n)
  view~syncBars(.true)                     -- the page puts the thumb back where the program says
  keepView = .true
::method setFocused                        -- the keyboard came or went
  expose focused
  use strict arg has
  if focused == has then return
  focused = has
  self~markSel
  self~after(.false)
::method matchBracket private              -- the bracket at or before the caret and its partner, or .nil
  expose buffer sel lang
  text = buffer~text
  pairs = lang~pairs
  do o over .array~of(sel~caret - 1, sel~caret)
    if o < 1 | o > text~length then iterate
    c = text~substr(o, 1)
    k = pairs~pos(c)
    if k = 0 then iterate
    if k // 2 = 1 then do; open = c; close = pairs~substr(k + 1, 1); step = 1; end
    else do; close = c; open = pairs~substr(k - 1, 1); step = -1; end
    depth = 0
    i = o
    do 20000 while i >= 1 & i <= text~length
      ch = text~substr(i, 1)
      if ch == open then depth += step
      else if ch == close then depth -= step
      if depth = 0 then return .array~of(o, i)
      i += step
    end
    return .array~of(o, 0)                 -- no partner: marked as unmatched
  end
  return .nil
-- search and replace
::method fieldText
  expose search
  use strict arg field
  if field == "FIND" then return search~pattern
  return search~replacement
::method openFind                         -- the bar open, the find field with the keys; withReplace: both fields
  expose findBar findField findAnchor sel search searchEnabled
  use strict arg withReplace = .false
  if \searchEnabled then return
  ahead = self~typeAhead
  self~overlayChanging
  if withReplace then findBar = "REPLACE"
  else if findBar == "" then findBar = "FIND"
  findField = "FIND"
  findAnchor = sel~start
  t = self~selectedText                   -- a one-line selection becomes what to find
  if t \== "" & t~pos("0a"x) = 0 then search~pattern = t
  self~dropProposal
  self~hideTip
  self~syncProxy(.true)
  if self~proxy \== .nil & search~pattern \== "" then self~proxy~selectAll   -- typing replaces what was there
  self~countMatches
  if ahead \== "" then self~typeIn(ahead, search~pattern \== "")
::method closeFind                        -- the bar closed, the keys back to the text
  expose findBar findField
  ahead = self~typeAhead
  self~overlayChanging
  findBar = ""; findField = ""
  self~syncProxy(.true)
  if self~proxy \== .nil then self~proxy~focus
  if ahead \== "" then self~typeIn(ahead)
::method focusField
  expose findField findBar
  use strict arg field
  if findBar == "" then return
  if field == "REPLACE" & findBar \== "REPLACE" then return
  ahead = self~typeAhead
  self~overlayChanging
  findField = field
  self~syncProxy(.true)
  if ahead \== "" then self~typeIn(ahead)
::method focusText                        -- the bar stays open; the keys go back to the text
  expose findField
  ahead = self~typeAhead
  self~overlayChanging
  findField = ""
  self~syncProxy(.true)
  if ahead \== "" then self~typeIn(ahead)
::method switchFindField
  expose findBar findField
  if findBar \== "REPLACE" then return
  ahead = self~typeAhead
  self~overlayChanging
  if findField == "FIND" then findField = "REPLACE"
  else findField = "FIND"
  self~syncProxy(.true)
  if self~proxy \== .nil then self~proxy~focus   -- the page's Tab moves the focus on: back to the proxy
  if ahead \== "" then self~typeIn(ahead)
::method toggleSearch
  expose search
  use strict arg what
  self~overlayChanging
  select
    when what == "REGEX" then search~regex = \search~regex
    when what == "CASE" then search~matchCase = \search~matchCase
    otherwise search~wholeWord = \search~wholeWord
  end
  self~countMatches
::method barKey private                   -- a key while the bar has them: its own map; others to the field
  expose barKeys prevPending
  use strict arg code, shift, control, alt
  if code = 13 & shift then prevPending = .true   -- Shift+Enter: the line end in the field finds back
  name = barKeys~commandFor(code, shift, control, alt)
  if name == .nil then return .false
  self~run(name)
  return .true
::method barTyped private                 -- the proxy's text while the bar has the keys
  expose findField search lastProxy prevPending findAnchor sel
  use strict arg now
  run = ""
  if now~pos("0a"x) > 0 then do           -- Enter: find, or in the replace field replace and find
    now = now~changeStr("0a"x, "")
    run = "FIND"; if findField == "REPLACE" then run = "REPLACE"
  end
  if now~pos("09"x) > 0 then do; now = now~changeStr("09"x, ""); if run == "" then run = "SWITCH"; end
  self~overlayChanging
  -- Enter or Tab over the field's selected text (as after Ctrl+F) replaced it
  -- in the proxy: the keys do not edit the field, so it keeps its text
  if run \== "" & now == "" then now = self~fieldText(findField)
  if findField == "FIND" then search~pattern = now
  else search~replacement = now
  lastProxy = now
  if run \== "" then lastProxy = "?"       -- the proxy still holds the line end or tab: set it again
  select
    when run == "FIND" then do; self~findNext(prevPending == .true); prevPending = .false; end
    when run == "REPLACE" then self~replaceOne
    when run == "SWITCH" then self~switchFindField
    when findField == "FIND" then self~findFrom(findAnchor, .false)   -- as you type: from where the search began
    otherwise nop
  end
  return run \== ""                       -- a line end or tab was taken out: the proxy is set again
::method countMatches private
  expose searcher search findStatus buffer
  why = searcher~check(search)
  if why \== "" then do; findStatus = why; return 0; end
  n = searcher~findAll(buffer~text, search)~items
  if n = 0 then findStatus = "no match"
  else findStatus = n "found"
  return n
::method findNext                         -- the next match after the selection (backwards: before it)
  expose sel
  use strict arg backwards = .false
  if backwards then self~findFrom(sel~start, .true)
  else self~findFrom(sel~end, .false)
::method findFrom                          -- selects the match found from an offset, wrapping if the options say
  expose searcher search buffer findStatus findAnchor
  use strict arg from, backwards = .false
  self~overlayChanging
  total = self~countMatches
  if total = 0 then return .nil
  text = buffer~text
  m = searcher~find(text, search, from, backwards)
  if m == .nil & search~wrap then do
    if backwards then m = searcher~find(text, search, text~length + 1, .true)
    else m = searcher~find(text, search, 1, .false)
  end
  if m == .nil then do; findStatus = "no match"; return .nil; end
  all = searcher~findAll(text, search)
  k = 0
  do i = 1 to all~items
    if all[i]~start = m~start then do; k = i; leave; end
  end
  if k > 0 then findStatus = k "of" total
  self~select(m~start, m~end)
  return m
::method replaceOne                        -- the selection, if it is a match: replaced; then the next
  expose searcher search sel buffer
  m = searcher~find(buffer~text, search, sel~start, .false)
  if m \== .nil then if m~start = sel~start & m~end = sel~end then do
    r = searcher~replacementFor(m, search)
    self~edit(m~start, m~end, r, "USER", .false)
    sel~set(m~start + r~length)
  end
  self~findFrom(sel~caret, .false)
::method replaceAll                         -- every match, last first, as one undo step; answers how many
  expose searcher search buffer undoStack sel findStatus
  if searcher~check(search) \== "" then return 0
  all = searcher~findAll(buffer~text, search)
  if all~items = 0 then do; findStatus = "no match"; return 0; end
  self~overlayChanging
  undoStack~openGroup(sel)
  do i = all~items to 1 by -1
    m = all[i]
    self~edit(m~start, m~end, searcher~replacementFor(m, search), "USER", .false)
  end
  undoStack~closeGroup
  findStatus = all~items "replaced"
  return all~items
-- input: a key press (returns .true if a command ran), the proxy's text, the mouse
::method key
  expose keyMap commands sel lastProxy pastePending escapeUsed
  use strict arg code, shift = .false, control = .false, alt = .false
  escapeUsed = .false
  if code = 27 then escapeUsed = self~escapeWanted
  -- Ctrl+V and Shift+Insert: the next change of the proxy is a paste
  if (code = 86 & control) | (code = 45 & shift) then pastePending = .true
  if self~findField \== "" then return self~barKey(code, shift, control, alt)
  name = keyMap~commandFor(code, shift, control, alt)
  if name == .nil then return .false
  if \self~searchEnabled & wordPos(name, "find replace findNext findPrevious") > 0 then return .false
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
-- Escape: in a dialog the platform also turns it into IDCANCEL, which would
-- close the dialog.  The host asks takeEscape first: .true when this editor
-- had something for Escape to close (or has just closed it) and so the
-- dialog stays.
::method escapeWanted
  return self~proposal \== .nil | self~tip \== .nil | self~findField \== "" | self~draggingSelection
::method takeEscape
  expose escapeUsed
  if self~escapeWanted then do
    self~key(27)
    escapeUsed = .false
    return .true
  end
  if escapeUsed == .true then do; escapeUsed = .false; return .true; end
  return .false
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
  if self~findField \== "" then return self~barTyped(now)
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
  if text~pos("0a"x) > 0 & pastePending \== .true & a = sel~start & b = sel~end then do
    -- typed, not pasted, with a line end among other characters: the page
    -- sends keys that come quickly as one change, so a line end typed just
    -- before "na" arrives as one text.  Each line end is the newline command
    -- (the language's indent; Enter takes an open proposal), as it is alone.
    hadList = (self~proposal \== .nil)
    rest = text
    piece = ""
    do while rest \== ""
      parse var rest piece "0a"x +0 rest
      if piece \== "" then do
        self~edit(sel~start, sel~end, piece, "USER", .true)
        self~afterTyping(piece, hadList)
        hadList = (self~proposal \== .nil)
      end
      if rest~left(1) == "0a"x then do
        rest = rest~substr(2)
        self~commandOnly("newline")
        hadList = .false
        piece = ""
      end
    end
    proxyBase = sel~caret - lastProxy~length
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
  expose view dirtyFrom dirtyTo keepView bracketPair buffer
  use strict arg resetProxy = .true
  if view \== .nil then do
    r = view~overlayLines                 -- the overlays as drawn and as they are now
    if r \== .nil then self~dirty(r[1], r[2])
    old = bracketPair                     -- the brackets marked before and now: their lines repainted
    bracketPair = self~matchBracket
    do pair over .array~of(old, bracketPair)
      if pair == .nil then iterate
      do o over pair
        if o > 0 then self~dirty(buffer~posOf(o)[1])
      end
    end
    if keepView then keepView = .false
    else if view~ensureVisible then dirtyFrom = -1
    if dirtyFrom = -1 then view~paintAll
    else if dirtyFrom > 0 then view~paintLines(dirtyFrom, dirtyTo)
  end
  dirtyFrom = 0; dirtyTo = 0
  if view \== .nil then view~syncBars
  if resetProxy then self~syncProxy
-- Type-ahead.  A command that writes the proxy (the find bar opened or
-- closed, its field changed) would wipe typing already in it whose CHANGE
-- has not been handled: keys pressed straight after Ctrl+F or Tab.  That
-- typing came after the command's key, so it belongs where the keys go
-- now: typeAhead takes it out before the write, typeIn puts it there after.
-- (The one place the proxy is read ahead; the CHANGEs that follow then find
-- nothing new.)  A line end or tab in it is left out: their keys are
-- commands of their own.
::method typeAhead private
  expose proxy lastProxy
  if proxy == .nil then return ""
  now = proxy~getText~changeStr("0d0a"x, "0a"x)
  if now == lastProxy then return ""
  old = lastProxy
  p = 0
  do while p < min(old~length, now~length)
    if old~substr(p + 1, 1) \== now~substr(p + 1, 1) then leave
    p += 1
  end
  q = 0
  do while q < min(old~length, now~length) - p
    if old~substr(old~length - q, 1) \== now~substr(now~length - q, 1) then leave
    q += 1
  end
  return now~substr(p + 1, now~length - p - q)~changeStr("0a"x, "")~changeStr("09"x, "")
::method typeIn private                   -- whole: the field's text was selected, so the typing replaces it
  expose proxy lastProxy findField
  use strict arg text, whole = .false
  if findField \== "" then do
    t = text
    if \whole then t = self~fieldText(findField) || text
    if proxy \== .nil then do; proxy~setText(t); proxy~caretToEnd; end
    self~barTyped(t)
    self~after
    return
  end
  self~run("insertText", text)
  self~syncProxy(.true)
::method syncProxy                        -- the proxy after a command: moved if it can be, else written
  expose proxy lastProxy proxyBase sel holdsSel findField
  use strict arg force = .false
  if findField \== "" then do            -- the bar has the keys: the proxy holds its field, caret at the end
    t = self~fieldText(findField)
    if \force & t == lastProxy then return
    lastProxy = t; holdsSel = .false
    if proxy \== .nil then do; proxy~setText(t); proxy~caretToEnd; end
    return
  end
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
  expose view sel dragging pendingDrag draggingSel downX downY
  use strict arg x, y, shift = .false
  if view == .nil then return
  field = view~barFieldAt(x, y)
  if field \== .nil then do               -- a click on the find bar: its field takes the keys
    if field \== "" then self~focusField(field)
    self~after
    return
  end
  if self~findField \== "" then self~focusText
  if \shift & \sel~isEmpty then do        -- down in the selection: perhaps the start of dragging it
    o = view~hit(x, y, .true)
    if o \== .nil then if o >= sel~start & o < sel~end then do
      pendingDrag = .true; downX = x; downY = y
      dragging = .false
      return
    end
  end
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
::method mouseMove                        -- a drag: the selection follows; past an edge the view scrolls
  expose view dragging buffer pendingDrag draggingSel downX downY
  use strict arg x, y
  if view == .nil then return
  if pendingDrag == .true then do          -- dragging the selection: once it has moved a few pixels
    if abs(x - downX) + abs(y - downY) >= 4 then do; draggingSel = .true; pendingDrag = .false; end
    else return
  end
  if draggingSel == .true then do
    self~dragOver(x, y, self~selectionPayload)
    return
  end
  if \dragging then return
  sz = view~clientSize
  line = view~topLine + max(0, min(y, sz[2] - 1)) % view~cellH
  if y < 0 then line = view~topLine - 1
  if y >= sz[2] then line = view~topLine + view~rows
  col = view~leftCol + max(0, format((x - view~textX) / view~cellW, , 0))
  if x >= sz[1] then col = view~leftCol + view~cols
  line = max(1, min(line, buffer~lineCount))
  self~moveTo(buffer~offsetOf(line, max(1, col)), .true)
  self~after
::method mouseUp                           -- copy: Ctrl was down (a dragged selection is copied, not moved)
  expose dragging pendingDrag draggingSel view
  use strict arg x = (-1), y = (-1), copy = .false
  dragging = .false
  if pendingDrag == .true then do          -- down in the selection and up without moving: a click
    pendingDrag = .false
    if view \== .nil & x >= 0 then do; self~moveTo(view~hit(x, y)); self~after; end
    return
  end
  if draggingSel == .true then do
    draggingSel = .false
    if view == .nil | x < 0 then do; self~dragLeave; return; end
    p = self~selectionPayload
    p~copy = copy
    sz = view~clientSize
    if x < 0 | y < 0 | x >= sz[1] | y >= sz[2] then do; self~dragLeave; return; end   -- let go outside: the host's to place
    self~dropAt(x, y, p)
  end
::method endDragOutside                    -- the host dropped the dragged selection elsewhere: a move takes it out here
  expose draggingSel sel
  use strict arg moved = .true
  draggingSel = .false
  self~dragLeave
  if moved then do
    self~edit(sel~start, sel~end, "", "USER")
    self~after
  end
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
::method wheel                            -- delta: 120 a notch, positive away from the user; Shift: sideways
  expose view
  use strict arg delta, shift = .false
  if view == .nil then return
  if shift then view~scrollBy(0, -sign(delta) * 4)
  else view~scrollBy(-sign(delta) * 3, 0)
  view~syncBars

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
::method scrollBy                          -- lines down (negative: up) and columns right
  expose ed topLine leftCol
  use strict arg n, cols = 0
  t = max(1, min(topLine + n, max(1, ed~buffer~lineCount - self~rows + 1)))
  l = max(1, min(leftCol + cols, max(1, ed~buffer~maxLineLength + 2 - self~cols)))
  if t = topLine & l = leftCol then return
  topLine = t; leftCol = l
  self~paintAll
::method clientSize
  return self~size
::method setBars
  expose vbar hbar barState
  use strict arg vbar, hbar
  barState = ""
  self~syncBars(.true)
::method syncBars                           -- the bars' ranges and thumbs as the view is; only what changed is sent
  expose ed vbar hbar barState topLine leftCol
  use strict arg force = .false
  if \var("VBAR") then return
  if vbar == .nil & hbar == .nil then return
  vmax = max(0, ed~buffer~lineCount - self~rows)
  hmax = max(0, ed~buffer~maxLineLength + 1 - self~cols)
  st = vmax topLine - 1 hmax leftCol - 1
  if \force & st == barState then return
  old = barState; barState = st
  if vbar \== .nil then do
    if force | old~word(1) \= vmax then vbar~setRange(0, vmax)
    vbar~setPos(topLine - 1)
  end
  if hbar \== .nil then do
    if force | old~word(3) \= hmax then hbar~setRange(0, hmax)
    hbar~setPos(leftCol - 1)
  end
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
-- the find bar, top right: Find (and Replace) fields, the status, the options
::method barRows
  expose ed
  if ed~findBar == "" then return 0
  if ed~findBar == "REPLACE" then return 3
  return 2
::method barRect
  expose ed cellW cellH
  self~measure
  n = self~barRows
  if n = 0 then return .nil
  sz = self~size
  width = min(trunc(52 * cellW) + 8, sz[1] - self~gutterW)
  return .array~of(sz[1] - width, 0, sz[1], n * cellH + 4)
::method barFieldAt                         -- .nil off the bar; FIND or REPLACE on a field's row; "" elsewhere on it
  expose ed cellH
  use strict arg x, y
  r = self~barRect
  if r == .nil then return .nil
  if x < r[1] | x >= r[3] | y < r[2] | y >= r[4] then return .nil
  row = (y - 2) % cellH + 1
  if row = 1 then return "FIND"
  if row = 2 & ed~findBar == "REPLACE" then return "REPLACE"
  return ""
::method paintBar private
  expose ed surface fonts cellW cellH
  use strict arg dc, r
  RC = surface~clientRect~class
  surface~fillRect(dc, RC~new(r[1] + 1, r[2] + 1, r[3] - 1, r[4] - 1), self~brush(self~rgb(236, 236, 236)))
  surface~fontToDC(dc, fonts["NORMAL"])
  fx = trunc(r[1] + 4 + 9 * cellW)          -- the fields start after "Replace: "
  fw = trunc(26 * cellW)
  fields = .array~of("FIND")
  if ed~findBar == "REPLACE" then fields~append("REPLACE")
  do i = 1 to fields~items
    f = fields[i]
    y = r[2] + 2 + (i - 1) * cellH
    surface~fontColor(0, dc)
    label = "Find:"; if f == "REPLACE" then label = "Replace:"
    surface~writeDirect(dc, r[1] + 4, y + 1, label)
    surface~fillRect(dc, RC~new(fx, y, fx + fw, y + cellH - 1), self~brush(self~rgb(255, 255, 255)))
    t = ed~fieldText(f)
    shown = t~right(min(t~length, 25))
    if shown \== "" then surface~writeDirect(dc, fx + 2, y + 1, shown)
    edge = self~rgb(160, 160, 160)
    if ed~findField == f then edge = self~rgb(0, 120, 215)
    self~frame(dc, .array~of(fx, y, fx + fw, y + cellH - 1), edge)
    if ed~findField == f then do           -- the caret at the end of the field
      surface~objectToDC(dc, self~pen(0, 1))
      cx = trunc(fx + 2 + shown~length * cellW)
      surface~drawLine(dc, cx, y + 1, cx, y + cellH - 2)
    end
    note = ""
    if f == "FIND" then note = ed~findStatus
    else note = "Alt+A all"
    colour = self~rgb(90, 90, 90)
    if f == "FIND" & (note~left(3) == "not" | note == "no match") then colour = self~rgb(200, 0, 0)
    surface~fontColor(colour, dc)
    surface~writeDirect(dc, fx + fw + 6, y + 1, note~left(max(0, trunc((r[3] - fx - fw - 8) / cellW))))
  end
  y = r[2] + 2 + fields~items * cellH
  o = ed~search
  flags = "regex" self~onOff(o~regex)"  case" self~onOff(o~matchCase)"  word" self~onOff(o~wholeWord)"   Esc"
  surface~fontColor(self~rgb(90, 90, 90), dc)
  surface~writeDirect(dc, r[1] + 4, y + 1, flags)
  self~frame(dc, r, self~rgb(150, 150, 150))
::method onOff private
  use strict arg b
  if b then return "on"
  return "off"
::method overlayLines                      -- the buffer lines under the overlays drawn last and those to draw now
  expose drawnRects topLine cellH
  rs = .array~new
  if var("DRAWNRECTS") then do r over drawnRects; rs~append(r); end
  do r over .array~of(self~popupRect, self~tipRect, self~barRect)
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
  br = self~barRect
  if br \== .nil then do
    drawnRects~append(br)
    self~paintBar(dc, br)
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
  -- the matching brackets: a frame round each, red if it has no partner
  bp = ed~bracketPair
  if bp \== .nil then do
    colour = self~rgb(130, 130, 130)
    if bp[2] = 0 then colour = self~rgb(220, 0, 0)
    do o over bp
      if o < 1 then iterate
      q = ed~buffer~posOf(o)
      if q[1] \= line | q[2] < leftCol then iterate
      bx = trunc(tx + (q[2] - leftCol) * cellW)
      self~frame(dc, .array~of(bx, y + 1, trunc(bx + cellW) + 1, y + cellH), colour)
    end
  end
  if ed~dropMark > 0 then do                -- where a drop would go: a blue bar
    q = ed~buffer~posOf(ed~dropMark)
    if q[1] = line & q[2] >= leftCol then do
      surface~objectToDC(dc, self~pen(self~rgb(0, 90, 220), 3))
      dx = trunc(tx + (q[2] - leftCol) * cellW)
      surface~drawLine(dc, dx, y + 1, dx, y + cellH - 2)   -- inside the row: a 3-pixel pen's ends stay in it
    end
  end
  cp = ed~buffer~posOf(ed~sel~caret)
  if cp[1] = line & cp[2] >= leftCol & ed~focused & ed~findField == "" then do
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
::requires "OodEditSearch.cls"
::requires "OodEditDrop.cls"
