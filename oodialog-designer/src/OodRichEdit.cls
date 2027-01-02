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
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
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
  -- the programmer's tools (OodEditTools.cls)
  self~bind("68+S+C", "duplicateLines"); self~bind("75+S+C", "deleteLines")
  self~bind("38+A", "moveLinesUp");      self~bind("40+A", "moveLinesDown")
  self~bind("191+C", "toggleComment");   self~bind("111+C", "toggleComment")
  self~bind("71+C", "gotoLine")
  self~bind("221+C", "gotoBracket");     self~bind("221+S+C", "selectToBracket")
  self~bind("38+C+A", "caretAbove");     self~bind("40+C+A", "caretBelow")
  self~bind("68+C", "selectNextSame");   self~bind("76+S+C", "selectAllSame")
  self~bind("67+A", "columnMode")
  self~bind("37+S+A", "blockLeft");      self~bind("39+S+A", "blockRight")
  self~bind("38+S+A", "blockUp");        self~bind("40+S+A", "blockDown")
  self~bind("113+C", "toggleBookmark");  self~bind("113", "nextBookmark"); self~bind("113+S", "previousBookmark")
  self~bind("219+A", "toggleFold");      self~bind("219+S+A", "foldAll");  self~bind("221+S+A", "unfoldAll")
  self~bind("70+S+C", "findInFiles");    self~bind("115", "nextResult");   self~bind("115+S", "previousResult")
  self~bind("123", "definition");        self~bind("123+S", "uses"); self~bind("117+S", "rename");       self~bind("84+C", "names")
  self~bind("37+A", "goBack")
  self~bind("122", "fullScreen")
  self~bind("45", "toggleOverwrite")
  self~bind("187+C", "zoomIn");          self~bind("189+C", "zoomOut");    self~bind("48+C", "zoomNormal")
  self~bind("82+C+A", "recordMacro");    self~bind("80+C+A", "playMacro")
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
::class OodEditCommands public inherit OodEditToolCommands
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
  if by > 0 then ed~moveTo(ed~buffer~charNext(s~caret), extend)
  else ed~moveTo(ed~buffer~charStart(max(1, s~caret - 1)), extend)
::method moveV
  use arg ed, by, extend
  s = ed~sel
  p = ed~buffer~cellOf(s~caret)
  goal = s~goalCol                       -- (a cell)
  if goal = 0 then goal = p[2]
  line = ed~lineStep(p[1], by)
  ed~moveTo(ed~buffer~atCell(line, goal), extend)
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
  ed~edit(ed~buffer~charStart(s~caret - 1), s~caret, "")
::method delete
  use arg ed
  s = ed~sel
  if \s~isEmpty then do; ed~edit(s~start, s~end, ""); return; end
  if s~caret > ed~buffer~length then return
  ed~edit(s~caret, ed~buffer~charNext(s~caret), "")
::method newline                         -- a line end and the language's indent; Enter also accepts a proposal
  use arg ed
  if ed~proposal \== .nil then do; self~acceptAssist(ed); return; end
  p = ed~buffer~posOf(ed~sel~start)
  before = ed~buffer~line(p[1])~left(p[2] - 1)
  ed~edit(ed~sel~start, ed~sel~end, "0a"x || ed~lang~indentAfter(before))
::method tab                             -- spaces to the next stop of two; Tab also accepts a proposal
  use arg ed
  if ed~proposal \== .nil then do; self~acceptAssist(ed); return; end
  if ed~nextPlace(1) then return
  if ed~sel~isEmpty & ed~templates \== .nil then do   -- a template's name alone on its line: the template
    p = ed~buffer~posOf(ed~sel~caret)
    w = ed~buffer~line(p[1])~left(p[2] - 1)~strip("B", " ")
    if w \== "" & w~words = 1 & ed~buffer~line(p[1])~substr(p[2])~strip == "" then if ed~expandTemplate(w, ed~sel~caret - w~length) then return
  end
  if \ed~sel~isEmpty then if ed~selectedText~pos("0a"x) > 0 then do; self~indentLines(ed); return; end
  p = ed~buffer~posOf(ed~sel~start)
  n = 2 - (ed~buffer~cellOf(ed~sel~start)[2] - 1) // 2
  ed~edit(ed~sel~start, ed~sel~end, copies(" ", n))
-- Tab as a key: in the page the browser moves the focus out of the proxy and
-- no tab reaches it; on Windows a tab reaches it as well.  So the key does
-- the work, takes the focus back, and the proxy's tab that may follow is let go.
::method tabKey
  use arg ed
  ed~expectTab
  self~tab(ed)
  if ed~proxy \== .nil then ed~proxy~focus
::method untab                           -- up to two spaces off the start of the line (of each line selected)
  use arg ed
  if ed~nextPlace(-1) then return
  if \ed~sel~isEmpty then if ed~selectedText~pos("0a"x) > 0 then do; self~outdentLines(ed); return; end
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
::method toggleAsCode;    use arg ed; ed~toggleSearch("CODE")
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
    when ed~extra~items > 0 | ed~block \== .nil then ed~oneCaret
    otherwise nop
  end

/* OodEditor: the editor itself, with no ooDialog in it.  surface: the
   control it paints on (getDC and the other drawing calls of an ooDialog
   control), or .nil for none.  proxy: the input proxy (setText, selectAll,
   getText, focus), or .nil. */
::class OodEditor public
::constant module_version "0.5.0"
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
::attribute extra get                    -- the carets beside the first: OodSelection objects
::attribute block get                    -- an OodEditBlock, or .nil
::attribute columnMode get               -- selecting makes a block of columns
::attribute folds get                    -- an OodEditFolds
::attribute rowMap                       -- which row of the view shows which line; .nil: row n is line n
::attribute decor                        -- lineColour(line), parts(line), gapColour(row): backgrounds (the comparison's); .nil
::attribute showFolds                    -- + and - in the gutter
::attribute bookmarks get                -- line numbers, in order
::attribute macro                        -- an OodEditMacro: the one recorded last, or .nil
::attribute recording get
::attribute overwrite get                -- what is typed replaces what stands there (Insert)
::attribute showBlanks                   -- a dot for a blank, a line for a tab
::attribute rightMargin                  -- a line after this column; 0: none
::attribute lineMark                     -- the caret's line has a colour of its own
::attribute markSame                     -- the word at the caret marked wherever it stands
::attribute sameWord get                 -- that word, or ""
::attribute templates                    -- an OodTemplates, or .nil
::attribute places get                   -- the places of a template being filled in: .array~of(number, start, length)
::attribute twinned                      -- (v0.101) another editor shows the same text: shareText
::attribute listener                     -- told editorNote(editor, what): COLUMN, MACRO, BOOKMARK, SCROLL, CARET, OVERWRITE, ZOOM, COPY, TEXT (it changed); or .nil
::method init
  expose focused keepView searchEnabled search findField findBar findStatus findAnchor prevPending barKeys keyMap commands lastProxy proxyBase pastePending holdsSel -
         dragging draggingSel dropMark pendingDrag downX downY tip tipX tipY tipKey styles view proxy listener playing recording macro gotoText each quiet foldsMoved textMoved -
         dirtyFrom dirtyTo showFolds overwrite showBlanks rightMargin lineMark markSame sameWord templates caretWas bracketPair own marksShared
  use strict arg surface = .nil, proxy = .nil
  styles = .OodEditStyles~new
  keyMap = .OodEditKeyMap~new
  commands = .OodEditCommands~new
  focused = .true; keepView = .false; bracketPair = .nil
  dropMark = 0; dragging = .false; pendingDrag = .false; draggingSel = .false; downX = 0; downY = 0
  searchEnabled = .true
  search = .OodSearchOptions~new
  findField = ""; findBar = ""; findStatus = ""; findAnchor = 1; prevPending = .false
  barKeys = .OodEditKeyMap~empty
  barKeys~bind("27", "closeFind");  barKeys~bind("114", "findNext");  barKeys~bind("114+S", "findPrevious")
  barKeys~bind("65+A", "replaceAll"); barKeys~bind("82+A", "toggleRegex"); barKeys~bind("67+A", "toggleCase")
  barKeys~bind("87+A", "toggleWord"); barKeys~bind("9", "switchField"); barKeys~bind("70+C", "find")
  barKeys~bind("72+C", "replace"); barKeys~bind("76+A", "foldMatches"); barKeys~bind("75+A", "toggleAsCode")
  tip = .nil; tipX = 0; tipY = 0; tipKey = ""
  lastProxy = ""; proxyBase = 1; pastePending = .false; holdsSel = .false
  dirtyFrom = 0; dirtyTo = 0
  showFolds = .false; macro = .nil; recording = .false; listener = .nil
  overwrite = .false; showBlanks = .false; rightMargin = 0; lineMark = .false; markSame = .false; sameWord = ""; templates = .nil
  self~twinned = .false; own = .false; marksShared = .false; quiet = .false; each = .false; playing = .false; gotoText = ""; foldsMoved = .false; textMoved = .false; caretWas = 0
  view = .nil
  self~freshText
  if surface \== .nil then view = .OodEditView~new(self, surface)
/* What belongs to one text: the text, its undo steps, its language with what
   goes with that, folds, marks, carets.  An editor window has one editor and
   many texts: detach takes one text's things out, attach puts others in. */
::method freshText private
  expose buffer sel undoStack lang states guards field broker hovers dropHandlers searcher findings proposal proposals proposalAt readOnly extra block columnMode -
         rowMap decor bookmarks folds places
  buffer = .OodTextBuffer~new("")
  sel = .OodSelection~new(1)
  undoStack = .OodUndoStack~new
  lang = .OodPlainLanguage~new
  states = .OodLineStates~new(lang)
  guards = .OodGuardChain~new
  field = .OodFieldContext~new
  broker = .OodAssistBroker~new(guards, field)
  broker~add(.OodWordProvider~new)
  broker~add(.OodTemplateProvider~new(self))
  findings = .array~new
  proposal = .nil; proposals = .array~new; proposalAt = 0
  dropHandlers = .array~of(.OodTextDrop~new, .OodObjectDrop~new, .OodFileDrop~new)
  searcher = .OodRexxSearch~new
  hovers = .OodHoverBroker~new
  hovers~add(.OodFindingHover~new)
  readOnly = .false
  extra = .array~new; block = .nil; columnMode = .false; rowMap = .nil; decor = .nil
  bookmarks = .array~new; places = .array~new
  folds = .OodEditFolds~new(self)
  buffer~addListener(self)
/* (v0.101) One text in two editors.  This one shows the other's text: the buffer,
   the undo steps and the bookmarks are the same objects; carets, selection,
   folds and the place shown are its own.  A change made in one is seen by the
   other (bufferChanged); whoever owns both calls ~mirror on the other, to have
   it painted.  Before: newText, then the language (OodLanguages~use). */
::method newText                         -- an empty text of its own; a shared one is let go
  expose buffer marksShared
  buffer~removeListener(self)
  self~dropProposal(.false); self~hideTip
  marksShared = .false; self~twinned = .false
  self~freshText
  self~invalidateAll
::method shareText
  expose buffer undoStack bookmarks states folds sel readOnly textMoved marksShared
  use strict arg other
  buffer~removeListener(self)
  buffer = other~buffer; undoStack = other~undoStack; bookmarks = other~bookmarks
  readOnly = other~readOnly
  if buffer~isLarge then self~plainHelp
  marksShared = .true; self~twinned = .true; other~twinned = .true
  buffer~addListener(self)
  states~invalidateFrom(1)
  folds~reset
  sel~set(min(other~sel~caret, buffer~length + 1))
  textMoved = .false
  self~refreshFindings
  self~invalidateAll
::method mirror                          -- the text was changed in the other editor: shown here, where one was
  expose textMoved
  textMoved = .false
  self~refreshFindings
  self~holdView
  self~after
/* (v0.106) A text of any size (OodLargeText.cls): what would read all of it (guards, completion, a
   count of what is found, folds over the whole) is left out.  Before: newText, then the language. */
::method takeBuffer
  expose buffer undoStack states sel lang textMoved
  use strict arg new
  buffer~removeListener(self)
  buffer = new
  buffer~addListener(self)
  undoStack~init
  self~plainHelp
  sel~set(1)
  textMoved = .false
  self~invalidateAll
::method plainHelp                       -- a large text has colours, and no more help than that
  expose guards field broker hovers lang states
  guards = .OodGuardChain~new; field = .OodFieldContext~new
  broker = .OodAssistBroker~new(guards, field); hovers = .OodHoverBroker~new
  states = .OodNearStates~new(lang)
::method detach                          -- this text's things as a directory; the editor has an empty text then
  expose buffer sel undoStack lang states guards field broker hovers dropHandlers searcher readOnly extra block columnMode rowMap decor bookmarks folds places view
  self~dropProposal(.false); self~hideTip
  d = .directory~new
  d["BUFFER"] = buffer; d["SEL"] = sel; d["UNDO"] = undoStack; d["LANG"] = lang; d["STATES"] = states
  d["GUARDS"] = guards; d["FIELD"] = field; d["BROKER"] = broker; d["HOVERS"] = hovers; d["DROPS"] = dropHandlers
  d["SEARCHER"] = searcher; d["READONLY"] = readOnly; d["EXTRA"] = extra; d["BLOCK"] = block; d["COLUMNS"] = columnMode
  d["ROWMAP"] = rowMap; d["DECOR"] = decor; d["MARKS"] = bookmarks; d["FOLDS"] = folds; d["PLACES"] = places
  d["TOP"] = 1; d["LEFT"] = 1
  if view \== .nil then do; d["TOP"] = view~topRow; d["LEFT"] = view~leftCol; end
  self~freshText
  return d
::method attach                          -- what detach gave, put back
  expose buffer sel undoStack lang states guards field broker hovers dropHandlers searcher readOnly extra block columnMode rowMap decor bookmarks folds places view -
         bracketPair textMoved foldsMoved keepView sameWord caretWas
  use strict arg d
  buffer = d["BUFFER"]; sel = d["SEL"]; undoStack = d["UNDO"]; lang = d["LANG"]; states = d["STATES"]
  guards = d["GUARDS"]; field = d["FIELD"]; broker = d["BROKER"]; hovers = d["HOVERS"]; dropHandlers = d["DROPS"]
  searcher = d["SEARCHER"]; readOnly = d["READONLY"]; extra = d["EXTRA"]; block = d["BLOCK"]; columnMode = d["COLUMNS"]
  rowMap = d["ROWMAP"]; decor = d["DECOR"]; bookmarks = d["MARKS"]; folds = d["FOLDS"]; places = d["PLACES"]
  bracketPair = .nil; textMoved = .false; foldsMoved = .false; sameWord = ""; caretWas = 0
  self~refreshFindings
  if view \== .nil then view~setTop(d["TOP"], d["LEFT"])
  self~invalidateAll
  keepView = .true
  self~after(.false)
  self~syncProxy(.true)
-- the language: a new one resets the line states
::method "LANG="
  expose lang states buffer
  use strict arg lang
  if buffer~isLarge then states = .OodNearStates~new(lang)
  else states = .OodLineStates~new(lang)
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
  expose buffer sel block
  if block \== .nil then return self~blockTexts~makeString("L", "0a"x)
  return buffer~substr(sel~start, sel~end)
::method pageLines
  expose view
  if view == .nil then return 20
  return max(1, view~rows - 1)
-- buffer listener
::method bufferLoaded
  expose states folds bookmarks extra block textMoved
  use arg buf
  textMoved = .true
  self~dropPlaces
  states~invalidateFrom(1)
  folds~reset
  bookmarks~empty; extra~empty; block = .nil
::method bufferChanged
  expose states dirtyFrom dirtyTo folds bookmarks textMoved rowMap own marksShared view
  use arg buf, change, firstLine, removedLines, addedLines
  textMoved = .true
  if self~twinned & \own then self~carried(change)
  if self~twinned & \own & view \== .nil then if folds~isEmpty then   -- (what is shown stays where it is when lines come or go above it)
    if firstLine + removedLines < view~topRow then view~setTop(max(1, view~topRow + addedLines - removedLines), view~leftCol)
  self~movePlaces(change)
  if rowMap \== .nil then self~invalidateAll   -- (another comparison, other rows)
  folds~textChanged(firstLine, removedLines, addedLines)
  if \marksShared & bookmarks~items > 0 & removedLines \= addedLines then do
    -- a mark after the change moves with its line; one on a line taken out goes to where that was
    was = bookmarks~copy; bookmarks~empty
    cut = change~at > buf~offsetOf(firstLine, 1)   -- the front of the first line stayed
    last = firstLine + removedLines
    do m over was
      if m > last | (m = last & (removedLines > 0 | \cut)) then m = m - removedLines + addedLines
      else if m > firstLine then m = firstLine
      if \bookmarks~hasItem(m) then bookmarks~append(m)
    end
  end
  states~invalidateFrom(firstLine)
  if removedLines \= addedLines then self~invalidateAll   -- lines below moved
  else self~dirty(firstLine, firstLine + addedLines)
::method carried private                 -- (v0.101) the carets move with the text that the other editor changed
  expose sel extra block
  use strict arg change
  rl = change~removed~length; il = change~inserted~length; at = change~at
  self~dropProposal(.false)
  block = .nil
  do s over .array~of(sel)~~appendAll(extra)
    was = .array~of(s~anchor, s~caret)
    do i = 1 to 2
      if was[i] >= at + rl & was[i] > at then was[i] = was[i] - rl + il
      else if was[i] > at then was[i] = at
    end
    s~set(was[1], was[2])
  end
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
  expose sel buffer undoStack each
  use strict arg offset, extend = .false
  offset = buffer~charStart(max(1, min(offset, buffer~length + 1)))
  if \each then self~oneCaret
  self~markSel
  if extend then sel~caret = offset
  else sel~set(offset)
  sel~goalCol = 0
  self~dropProposal(.false)
  self~markSel
  undoStack~close
::method select
  expose sel buffer each
  use strict arg anchor, caret
  if \each then self~oneCaret
  self~markSel
  a = max(1, min(anchor, buffer~length + 1)); c = max(1, min(caret, buffer~length + 1))
  lo = buffer~charStart(min(a, c)); hi = max(a, c)
  if buffer~charStart(hi) < hi then hi = buffer~charNext(hi)   -- (whole characters)
  if a <= c then sel~set(lo, hi); else sel~set(hi, lo)
  sel~goalCol = 0
  self~markSel
::method markSel private                 -- the selections' lines are dirty
  expose sel buffer undoStack extra block
  do s over extra; self~dirty(buffer~posOf(s~start)[1], buffer~posOf(s~end)[1]); end
  if block \== .nil then self~dirty(block~top, block~bottom)
  a = buffer~posOf(sel~start)[1]; b = buffer~posOf(sel~end)[1]
  self~dirty(a, b)
-- the one way the editor changes the text: replace, undo record, findings
::method edit
  expose buffer sel undoStack readOnly own
  use strict arg a, b, text, origin = "USER", typing = .false, keepCaret = .false
  if readOnly then return .nil
  before = sel~copy
  self~dropProposal(.false)
  own = .true
  c = buffer~replace(a, b, text, origin)
  own = .false
  if c == .nil then return .nil
  if \keepCaret then sel~set(a + text~changeStr("0d0a"x, "0a"x)~length)
  else sel~set(max(1, min(sel~caret, buffer~length + 1)))
  undoStack~record(c, before, sel, typing)
  self~refreshFindings
  return c
::method undoStep
  expose buffer undoStack sel own
  own = .true
  back = undoStack~undo(buffer)
  own = .false
  self~oneCaret
  if back \== .nil then do; sel~set(back~anchor, back~caret); self~refreshFindings; self~invalidateAll; end
::method redoStep
  expose buffer undoStack sel own
  own = .true
  fwd = undoStack~redo(buffer)
  own = .false
  self~oneCaret
  if fwd \== .nil then do; sel~set(fwd~anchor, fwd~caret); self~refreshFindings; self~invalidateAll; end
-- guards
::method refreshFindings                  -- the TYPE stage on the whole text; marks change: repaint all
  expose guards field buffer findings quiet
  if quiet then return                   -- (several edits in one command: once, after the last)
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
  expose broker buffer sel proposal undoStack own
  if proposal == .nil then return
  p = proposal
  if p~kind == "TEMPLATE" then do
    self~dropProposal
    self~expandTemplate(p~text, p~replaceStart)
    return
  end
  before = sel~copy
  self~dropProposal
  own = .true
  c = broker~accept(buffer, p)
  own = .false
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
  view~scrollBy(view~rowOf(line) - view~topRow, 0)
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
      if which == "V" then n = view~barRow(pos) + 1 - view~topRow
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
  if self~twinned then self~undoStack~close   -- (what is typed in the other pane is a step of its own)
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
  expose search gotoText
  use strict arg field
  if field == "GOTO" then return gotoText
  if field == "FIND" then return search~pattern
  return search~replacement
::method openFind                         -- the bar open, the find field with the keys; withReplace: both fields
  expose findBar findField findAnchor sel search searchEnabled
  use strict arg withReplace = .false
  if \searchEnabled then return
  ahead = self~typeAhead
  self~overlayChanging
  if withReplace then findBar = "REPLACE"
  else if findBar == "" | findBar == "GOTO" then findBar = "FIND"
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
::method openGoto                         -- the bar asks for a line: "120", or "120,8" for a column too
  expose findBar findField gotoText findStatus buffer
  ahead = self~typeAhead
  self~overlayChanging
  findBar = "GOTO"; findField = "GOTO"; gotoText = ""
  findStatus = "of" buffer~lineCount
  self~dropProposal
  self~hideTip
  self~syncProxy(.true)
  if ahead \== "" then self~typeIn(ahead)
::method gotoTyped private
  expose gotoText findStatus buffer
  parse value gotoText~strip~strip("L", ":") with n "," c
  n = n~strip; c = c~strip
  if \n~dataType("W") then do; findStatus = "a number, or 120,8"; return; end
  if \c~dataType("W") then c = 1
  if n < 0 then n = buffer~lineCount + 1 + n   -- (-1: the last line)
  self~closeFind
  n = max(1, min(n, buffer~lineCount))
  self~moveTo(buffer~atCell(n, max(1, c)))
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
  if findBar == "" | findBar == "GOTO" then return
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
    when what == "CODE" then search~asCode = \search~asCode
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
  raw = now
  run = ""
  if now~pos("0a"x) > 0 then do           -- Enter: find, or in the replace field replace and find
    now = now~changeStr("0a"x, "")
    run = "FIND"; if findField == "REPLACE" then run = "REPLACE"
  end
  if now~pos("09"x) > 0 then do; now = now~changeStr("09"x, ""); if run == "" then run = "SWITCH"; end
  self~overlayChanging
  if findField == "GOTO" then do
    self~setGoto(now)
    lastProxy = now
    if run == "" then return .false
    lastProxy = raw                        -- (what the proxy holds has been read: closing the bar finds no typing in it)
    self~gotoTyped
    return .true
  end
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
    when findField == "FIND" & self~buffer~isLarge then nop   -- (Enter looks: not each letter)
    when findField == "FIND" then self~findFrom(findAnchor, .false)   -- as you type: from where the search began
    otherwise nop
  end
  return run \== ""                       -- a line end or tab was taken out: the proxy is set again
::method countMatches private
  expose searcher search findStatus buffer lang
  search~codeKind = "text"                -- (as code: the reader of the editor's language)
  if oodSourceKinds()~hasItem(lang~name) then search~codeKind = lang~name
  why = searcher~check(search)
  if why \== "" then do; findStatus = why; return 0; end
  if buffer~isLarge then do; findStatus = ""; return 1; end   -- (not counted: that reads all of it)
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
  if buffer~isLarge then do
    m = buffer~find(searcher, search, from, backwards)
    if m == .nil & search~wrap then do
      if backwards then m = buffer~find(searcher, search, buffer~length + 1, .true)
      else m = buffer~find(searcher, search, 1)
    end
    if m == .nil then do; findStatus = "no match"; return .nil; end
    self~select(m~start, m~end)
    return m
  end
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
  if buffer~isLarge then do               -- (only what is selected is looked at, with a character each side)
    m = .nil
    if \sel~isEmpty & sel~end - sel~start < 100000 then do
      a = max(1, sel~start - 1)
      m = searcher~find(buffer~substr(a, sel~end + 1), search, sel~start - a + 1, .false)
      if m \== .nil then m = .OodSearchMatch~new(m~start + a - 1, m~length, m~text)
    end
  end
  else m = searcher~find(buffer~text, search, sel~start, .false)
  if m \== .nil then if m~start = sel~start & m~end = sel~end then do
    r = searcher~replacementFor(m, search)
    self~edit(m~start, m~end, r, "USER", .false)
    sel~set(m~start + r~length)
  end
  self~findFrom(sel~caret, .false)
::method replaceAll                         -- every match, last first, as one undo step; answers how many
  expose searcher search buffer undoStack sel findStatus
  if searcher~check(search) \== "" then return 0
  if buffer~isLarge then do               -- one change, however many
    self~overlayChanging
    before = sel~copy
    r = buffer~replaceEach(searcher, search)
    if r[1] == .nil then do; findStatus = "no match"; return 0; end
    sel~set(min(sel~caret, buffer~length + 1))
    undoStack~record(r[1], before, sel, .false)
    self~invalidateAll
    findStatus = r[2] "replaced"
    return r[2]
  end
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
::method tooMuch private                 -- (v0.106) would a command read or write too much of a large text?
  use strict arg low
  if wordPos(low, "foldall foldmatches togglefold selectallsame") > 0 then return .true
  if wordPos(low, "sortlines sortlinesdown uniquelines reverselines trimlines tabstoblanks indentlines outdentlines togglecomment duplicatelines movelinesup movelinesdown joinlines uppercase lowercase insertnumbers") = 0 then return .false
  r = self~touchedLines
  if r[2] - r[1] > 50000 then return .true
  return r[1] = r[2] & wordPos(low, "sortlines sortlinesdown uniquelines reverselines trimlines tabstoblanks") > 0   -- (without a selection they take all lines)
::method key
  expose keyMap commands sel lastProxy pastePending escapeUsed tabDone
  use strict arg code, shift = .false, control = .false, alt = .false
  escapeUsed = .false
  if code = 9 & \shift then if var("TABDONE") then do      -- the tab that came before its key
    was = tabDone; drop tabDone
    if time("F") - was < 1000000 then return .true
  end
  if code = 27 then escapeUsed = self~escapeWanted
  -- Ctrl+V and Shift+Insert: the next change of the proxy is a paste
  if (code = 86 & control) | (code = 45 & shift) then pastePending = .true
  if (code = 67 | code = 88) & control & \shift & \alt then if self~selectedText \== "" then self~note("COPY")   -- (the proxy does it; the host may keep it)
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
    if name == "delete" & (self~block \== .nil | self~extra~items > 0) & lastProxy \== "" then return .false
  end
  self~run(name)
  -- the proxy's own undo, if it ran, is not ours: its change is dropped by the reset
  if name == "undo" | name == "redo" then self~syncProxy(.true, .true)
  return .true
-- Escape: in a dialog the platform also turns it into IDCANCEL, which would
-- close the dialog.  The host asks takeEscape first: .true when this editor
-- had something for Escape to close (or has just closed it) and so the
-- dialog stays.
::method escapeWanted
  return self~proposal \== .nil | self~tip \== .nil | self~findField \== "" | self~draggingSelection | self~extra~items > 0 | self~block \== .nil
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
  expose commands extra block columnMode recording macro
  use strict arg name, arg2 = .nil
  low = name~lower
  if self~buffer~isLarge then if self~tooMuch(low) then do; self~note("TOOMUCH"); return; end
  if recording then if wordPos(low, "recordmacro playmacro cancelassist") = 0 then macro~add(name, arg2)
  if columnMode | block \== .nil then low = self~blockCommand(low, arg2)
  select
    when low == "" then nop                -- the block did it
    when low \== name~lower then commands~send(low, self)
    when extra~items > 0 & wordPos(low, self~perCaret) > 0 then self~atEachCaret(name, arg2)
    when arg2 == .nil then commands~send(name, self)
    otherwise commands~send(name, self, arg2)
  end
  self~after
::method perCaret private                 -- the commands that several carets carry out, each at its place
  return "left right up down home end wordleft wordright selectleft selectright selectup selectdown selecthome selectend" -
         "selectwordleft selectwordright inserttext backspace delete newline tab tabkey uppercase lowercase"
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
   typing it still holds.  Typing that arrived between a key and its reset
   is written back with it (typedLate), and its CHANGE then takes it in. */
::method proxyChanged                     -- the proxy's text now
  use strict arg now
  if self~applyProxy(now) then self~after(.true)
  else self~after(.false)
::method applyProxy private               -- answers .true if the proxy must be reset
  expose lastProxy proxyBase sel pastePending holdsSel tabDone
  use strict arg now
  now = now~changeStr("0d0a"x, "0a"x)
  if now == lastProxy then return .false  -- the echo of our own setText, or nothing new
  if self~findField \== "" then return self~barTyped(now)
  if self~block \== .nil | self~extra~items > 0 then return self~manyTyped(now)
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
  do while p > 0 & (oodCharStart(old, p + 1) <= p | oodCharStart(now, p + 1) <= p); p -= 1; end   -- (whole characters: two may begin with the same byte)
  do while q > 0 & (oodCharStart(old, old~length - q + 1) <= old~length - q | oodCharStart(now, now~length - q + 1) <= now~length - q); q -= 1; end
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
    wasSel = \sel~isEmpty
    if text == "0a"x then self~commandOnly("newline")
    else do; self~commandOnly("tab"); tabDone = time("F"); end   -- (typing ran ahead: its key is still to come)
    if \sel~isEmpty then return .true   -- (lines indented: still selected)
    proxyBase = sel~caret - lastProxy~length   -- the proxy's end is the caret again
    return .false
  end
  if text~right(1) == "09"x & text~length < 20 & text~countStr("09"x) = 1 & text~pos("0a"x) = 0 & pastePending \== .true & a = b then do
    -- letters and the Tab typed after them in one change: the letters, then the command
    p9 = text~left(text~length - 1)
    self~recordTyping(p9, 0, .false)
    self~edit(a, b, p9, "USER", .true)
    self~commandOnly("tab"); tabDone = time("F")
    if \sel~isEmpty then return .true
    proxyBase = sel~caret - lastProxy~length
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
        self~recordTyping(piece, 0, .false)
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
  self~recordTyping(text, b - a, \sel~isEmpty)
  if self~overwrite & a = b & origin == "USER" & text \== "" & text~pos("0a"x) = 0 then do   -- over what stands there, to the line's end at most
    p9 = self~buffer~posOf(a)
    l9 = self~buffer~line(p9[1]); b = p9[2]
    do oodCharCount(text) while b <= l9~length; b = oodCharNext(l9, b); end
    b = a + b - p9[2]
  end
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
  expose commands recording macro
  use strict arg name
  if recording then do
    p = self~proposal
    if p == .nil then macro~add(name)
    else self~recordTyping(p~text, self~sel~caret - p~replaceStart, .false)   -- (it takes the proposal: that text)
  end
  commands~send(name, self)
::method after                            -- after anything: scroll to the caret, repaint what changed, the proxy
  expose view dirtyFrom dirtyTo keepView bracketPair buffer rowMap foldsMoved textMoved listener markSame sameWord sel caretWas places
  use strict arg resetProxy = .true
  if rowMap \== .nil & keepView \== .true then if rowMap == self~folds then self~folds~reveal(buffer~posOf(self~sel~caret)[1])
  if markSame then do
    w = self~wordToMark
    if w \== sameWord then do; sameWord = w; dirtyFrom = -1; end
  end
  if view \== .nil & foldsMoved then do; view~clampTop; foldsMoved = .false; end
  if view \== .nil then do
    r = view~overlayLines                 -- the overlays as drawn and as they are now
    if r \== .nil then self~dirty(r[1], r[2])
    if places~items > 0 then if self~placeHere = 0 then self~dropPlaces   -- (the caret has left the template)
    old = bracketPair                     -- the brackets marked before and now: their lines repainted
    bracketPair = self~matchBracket
    do pair over .array~of(old, bracketPair)
      if pair == .nil then iterate
      do o over pair
        if o > 0 then self~dirty(buffer~posOf(o)[1])
      end
    end
    scrolled = .false
    if keepView then keepView = .false
    else if view~ensureVisible then do; dirtyFrom = -1; scrolled = .true; end
    if dirtyFrom = -1 then view~paintAll
    else if dirtyFrom > 0 then view~paintLines(dirtyFrom, dirtyTo)
  end
  dirtyFrom = 0; dirtyTo = 0
  if view \== .nil then view~syncBars
  if resetProxy then self~syncProxy
  if listener == .nil then return
  if textMoved then do; textMoved = .false; listener~editorNote(self, "TEXT"); end
  at = sel~caret"/"sel~anchor
  if at \== caretWas then do; caretWas = at; listener~editorNote(self, "CARET"); end
  if view \== .nil then if scrolled then listener~editorNote(self, "SCROLL")
-- Type-ahead.  A command that writes the proxy (the find bar opened or
-- closed, its field changed) would wipe typing already in it whose CHANGE
-- has not been handled: keys pressed straight after Ctrl+F or Tab.  That
-- typing came after the command's key, so it belongs where the keys go
-- now: typeAhead takes it out before the write, typeIn puts it there after.
-- (The one place the proxy is read ahead; the CHANGEs that follow then find
-- nothing new.)  A line end or tab in it is left out: their keys are
-- commands of their own.
::method wordToMark private              -- the word selected, or the one at the caret
  expose sel buffer lang
  if self~block \== .nil then return ""
  if sel~isEmpty then do
    p = buffer~posOf(sel~caret); l = buffer~line(p[1])
    a = p[2]; b = p[2]
    do while a > 1; if \lang~isWordChar(l~substr(a - 1, 1)) then leave; a -= 1; end
    do while b <= l~length; if \lang~isWordChar(l~substr(b, 1)) then leave; b += 1; end
    w = l~substr(a, b - a)~strip("T", ".")
  end
  else do
    if sel~end - sel~start > 80 then return ""
    w = self~selectedText
    if w~verify(lang~wordChars) > 0 then return ""
  end
  if w~length < 2 | w~dataType("W") then return ""
  return w
-- a template put in at the caret, its places to fill in: Tab goes to the next
::method expandTemplate                  -- from: where its name starts (it is replaced)
  expose buffer sel templates places
  use strict arg name, from = (sel~start)
  if templates == .nil then return .false
  t = templates~named(name, self~lang~name)
  if t == .nil then return .false
  p = buffer~posOf(from)
  line = buffer~line(p[1])
  indent = line~left(max(0, line~verify(" ") - 1))
  if line~strip == "" then indent = line
  made = t~filled(indent~left(min(indent~length, p[2] - 1)))
  self~dropPlaces
  if self~edit(from, sel~end, made[1]) == .nil then return .false
  self~dirty(p[1], buffer~posOf(sel~caret)[1])
  do q over made[2]; places~append(.array~of(q[1], from + q[2] - 1, q[3])); end
  if places~items > 0 then self~toPlace(1)
  return .true
::method toPlace                         -- the place with this rank in the order they are filled in
  expose places placeAt sel placed
  use strict arg n
  placed = .true
  order = self~placeOrder
  if n < 1 then n = 1
  if n > order~items then do; self~dropPlaces; return; end
  placeAt = order[n]
  do q over places
    if q[1] \== placeAt then iterate
    self~select(q[2], q[2] + q[3])
    leave
  end
  if placeAt = 0 then self~dropPlaces     -- the last one: done
::method placeOrder private              -- the numbers there are: 1, 2 ... and 0 last
  expose places
  seen = .set~new; out = .array~new
  do n = 1 to 99
    do q over places; if q[1] = n then if \seen~hasItem(n) then do; seen~put(n); out~append(n); end; end
  end
  do q over places; if q[1] = 0 then do; out~append(0); leave; end; end
  return out
::method nextPlace                       -- by: 1 on, -1 back; .false: no template is being filled in
  expose places placeAt buffer
  use strict arg by = 1
  if places~items = 0 then return .false
  -- a place with the same number says the same
  first = .nil
  do q over places; if q[1] = placeAt then do; if self~sel~caret >= q[2] & self~sel~caret <= q[2] + q[3] then first = q; end; end
  if first \== .nil then do
    text = buffer~substr(first[2], first[2] + first[3])
    do i = 1 to places~items
      if i > places~items then leave
      q = places[i]
      if q[1] \== placeAt | q == first then iterate
      if buffer~substr(q[2], q[2] + q[3]) == text then iterate
      copied = q
      keep = places; places = .array~new  -- (moved by hand: this change is in one of them)
      self~edit(q[2], q[2] + q[3], text, "USER", .false, .true)
      places = keep
      d = text~length - copied[3]
      do x over places; if x \== copied & x[2] > copied[2] then x[2] = x[2] + d; end
      copied[3] = text~length
    end
    self~invalidateAll
  end
  self~toPlace(self~placeOrder~index(placeAt) + by)
  return .true
::method placeHere private               -- which place the caret is in; 0: none
  expose places sel
  do i = 1 to places~items
    q = places[i]
    if sel~caret >= q[2] & sel~caret <= q[2] + q[3] then return i
  end
  return 0
::method dropPlaces
  expose places
  if places~items = 0 then return
  places = .array~new
  self~invalidateAll
::method movePlaces private              -- the text changed: the places move with it; the one being filled in grows
  expose places placeAt
  use strict arg change
  if places~items = 0 then return
  a = change~at; b = a + change~removed~length; d = change~inserted~length - change~removed~length
  into = .nil
  do q over places; if q[1] == placeAt & a >= q[2] & b <= q[2] + q[3] then into = q; end
  do q over places
    select
      when q == into then q[3] = q[3] + d
      when q[2] >= b then q[2] = q[2] + d
      when q[2] + q[3] <= a then nop
      otherwise do; self~dropPlaces; return; end
    end
  end
::method toggleOverwrite
  expose overwrite
  overwrite = \overwrite
  self~note("OVERWRITE")
::method zoom                            -- the letters larger (1), smaller (-1), as they were (0)
  expose view
  use strict arg by
  if view == .nil then return
  if by = 0 then view~fontSize = 10
  else view~fontSize = view~fontSize + by
  view~clampTop
  self~invalidateAll
  self~note("ZOOM")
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
-- Typed after the command's key and before this write of the proxy: its CHANGE
-- is still to come.  It is written back with the proxy, and that CHANGE takes
-- it in where the caret is now, a line end as the newline command it is.
::method typedLate private
  expose proxy lastProxy tabPending
  if proxy == .nil then return ""
  now = proxy~getText~changeStr("0d0a"x, "0a"x)
  if now == lastProxy then return ""
  if now~startsWith(lastProxy) then late = now~substr(lastProxy~length + 1)
  else if self~readOnly then return ""
  else do                                 -- what differs, in whole characters
    p = 0
    do while p < min(lastProxy~length, now~length)
      if lastProxy~substr(p + 1, 1) \== now~substr(p + 1, 1) then leave
      p += 1
    end
    q = 0
    do while q < min(lastProxy~length, now~length) - p
      if lastProxy~substr(lastProxy~length - q, 1) \== now~substr(now~length - q, 1) then leave
      q += 1
    end
    do while p > 0 & oodCharStart(now, p + 1) <= p; p -= 1; end
    do while q > 0 & oodCharStart(now, now~length - q + 1) <= now~length - q; q -= 1; end
    late = now~substr(p + 1, now~length - p - q)
  end
  if var("TABPENDING") then if tabPending == .true & late~left(1) == "09"x then do   -- the Tab key's own tab
    tabPending = .false
    late = late~substr(2)
  end
  return late
::method writeProxy private
  expose proxy
  use strict arg t, late
  if late == "" then do
    proxy~setText(t~changeStr("0a"x, "0d0a"x))
    proxy~selectAll
  end
  else do                                 -- (a selection: the typing replaces it, as it does in the field)
    proxy~setText(late~changeStr("0a"x, "0d0a"x))
    proxy~caretToEnd
  end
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
::method clipText private
  expose extra
  if self~block \== .nil then do
    if self~block~width = 0 then return ""
    return self~selectedText
  end
  out = .array~new; some = .false
  do s over self~caretsInOrder[1]
    out~append(self~buffer~substr(s~start, s~end))
    if \s~isEmpty then some = .true
  end
  if \some then return ""
  return out~makeString("L", "0a"x)
::method syncProxy                        -- the proxy after a command: moved if it can be, else written
  expose proxy lastProxy proxyBase sel holdsSel findField placed
  use strict arg force = .false, keep = (\force)   -- keep: typing not handled yet stays in the proxy
  if findField \== "" then do            -- the bar has the keys: the proxy holds its field, caret at the end
    t = self~fieldText(findField)
    if \force & t == lastProxy then return
    lastProxy = t; holdsSel = .false
    if proxy \== .nil then do; proxy~setText(t); proxy~caretToEnd; end
    return
  end
  if self~block \== .nil | self~extra~items > 0 then do   -- it holds what a copy should take: the block, or every selection
    t = self~clipText
    if \force & t == "" & lastProxy == "" then do; proxyBase = sel~caret; return; end
    if \force & t \== "" & holdsSel == .true & t == lastProxy then return
    late = ""
    if keep then late = self~typedLate
    lastProxy = t; proxyBase = sel~start; holdsSel = (t \== "")
    if proxy == .nil then return
    self~writeProxy(t, late)
    return
  end
  if \force then do
    if sel~isEmpty & holdsSel \== .true then do
      if lastProxy == "" then do; proxyBase = sel~caret; return; end
      if sel~caret = proxyBase + lastProxy~length then return
    end
    if \sel~isEmpty & holdsSel == .true & proxyBase = sel~start & lastProxy == self~selectedText then return
  end
  -- a template's place selected: what was typed while it was put in is still in
  -- the proxy, and belongs in that place
  ahead = ""
  if var("PLACED") then do
    drop placed
    if proxy \== .nil then do
      now = proxy~getText~changeStr("0d0a"x, "0a"x)
      if now~startsWith(lastProxy) then ahead = now~substr(lastProxy~length + 1)
      ahead = ahead~strip("L", "09"x)     -- (the Tab itself)
      if ahead~verify(xrange("00"x, "1F"x), "M") > 0 then ahead = ahead~left(ahead~verify(xrange("00"x, "1F"x), "M") - 1)
    end
  end
  if ahead \== "" then self~edit(sel~start, sel~end, ahead, "USER", .true)
  late = ""
  if keep & ahead == "" then late = self~typedLate
  t = self~selectedText
  lastProxy = t
  proxyBase = sel~start
  holdsSel = (t \== "")
  if proxy == .nil then return
  self~writeProxy(t, late)
  if ahead \== "" then do; proxyBase = sel~caret - t~length; self~invalidateAll; self~after(.false); end
::method mouseDown
  expose view sel dragging pendingDrag draggingSel downX downY
  use strict arg x, y, shift = .false, control = .false
  if view == .nil then return
  field = view~barFieldAt(x, y)
  if field \== .nil then do               -- a click on the find bar: its field takes the keys
    if field \== "" then self~focusField(field)
    self~after
    return
  end
  if self~findField \== "" then self~focusText
  if self~showFolds & x < view~foldW then do   -- the gutter's + or -
    line = view~lineAt(view~topRow + max(0, y) % view~cellH)
    if line > 0 then do; self~folds~toggle(line); self~holdView; self~after; end
    return
  end
  if control & \shift & view~popupRowAt(x, y) = 0 then do   -- Ctrl and a click: one caret more
    self~addCaret(view~hit(x, y))
    self~after
    return
  end
  if \shift & \sel~isEmpty & self~block == .nil then do        -- down in the selection: perhaps the start of dragging it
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
  row = view~topRow + max(0, min(y, sz[2] - 1)) % view~cellH
  if y < 0 then row = view~topRow - 1
  if y >= sz[2] then row = view~topRow + view~rows
  line = view~lineNear(max(1, min(row, view~rowCount)))
  col = view~leftCol + max(0, format((x - view~textX) / view~cellW, , 0))
  if x >= sz[1] then col = view~leftCol + view~cols
  if self~columnMode then do
    k = self~block
    if k == .nil then do; p = buffer~cellOf(self~sel~anchor); self~setBlock(p[1], p[2], line, col); end
    else self~setBlock(k~l1, k~c1, line, col)
    self~after
    return
  end
  self~moveTo(buffer~atCell(line, max(1, col)), .true)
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

/* ---- the programmer's tools: what the commands of OodEditTools.cls stand on ---- */
::method touchedLines                     -- .array~of(first, last): the lines of the block, the selection or the caret
  expose buffer sel block
  if block \== .nil then return .array~of(block~top, block~bottom)
  a = buffer~posOf(sel~start); b = buffer~posOf(sel~end)
  if b[1] > a[1] & b[2] = 1 then return .array~of(a[1], b[1] - 1)   -- (up to a line's start: not that line)
  return .array~of(a[1], b[1])
::method putLines                         -- lines l1 to l2 replaced by others; then s1 to s2 are selected (or hold the caret)
  expose buffer sel
  use strict arg l1, l2, lines, s1 = 0, s2 = 0
  many = \sel~isEmpty | self~block \== .nil
  p = buffer~posOf(sel~caret)
  was = buffer~line(p[1])~length
  self~edit(buffer~offsetOf(l1, 1), buffer~offsetOf(l2, buffer~line(l2)~length + 1), lines~makeString("L", "0a"x), "USER")
  if s1 = 0 then do; s1 = l1; s2 = l1 + lines~items - 1; end
  if many then self~select(buffer~offsetOf(s1, 1), buffer~offsetOf(s2, buffer~line(s2)~length + 1))
  else do
    col = p[2]
    if s1 = p[1] & col > 1 then col = max(1, col + buffer~line(s1)~length - was)   -- (indented: the caret goes along)
    self~moveTo(buffer~offsetOf(min(s1, buffer~lineCount), col))
  end
::method wordAt                           -- .array~of(from, to): the word at an offset; from = to: none
  expose buffer lang
  use strict arg o
  text = buffer~text
  a = o; b = o
  do while a > 1; if \lang~isWordChar(text~substr(a - 1, 1)) then leave; a -= 1; end
  do while b <= text~length; if \lang~isWordChar(text~substr(b, 1)) then leave; b += 1; end
  return .array~of(a, b)
::method lineStep                         -- the line so many rows up or down, folded and empty rows passed over
  expose buffer rowMap
  use strict arg line, by
  if rowMap == .nil then return max(1, min(line + by, buffer~lineCount))
  n = rowMap~rowCount
  row = max(1, min(rowMap~rowOf(line) + by, n))
  do r = row to 1 + (n - 1) * (by > 0) by 1 - 2 * (by < 0)
    if rowMap~lineAt(r) > 0 then return rowMap~lineAt(r)
  end
  return line
::method holdView                         -- the next repaint does not scroll to the caret
  expose keepView
  keepView = .true
/* spliceLines: lines at .. at+count-1 replaced by others (none: taken out;
   count 0: put in before line at).  A line past the last goes to the end. */
::method spliceLines
  expose buffer
  use strict arg at, count, lines
  n = buffer~lineCount
  t = lines~makeString("L", "0a"x)
  e = at + count                          -- the first line after them
  select
    when count = 0 & lines~items = 0 then return
    when count = 0 then do
      if at <= n then do; a = buffer~offsetOf(at, 1); self~edit(a, a, t || "0a"x, "USER"); end
      else do; a = buffer~length + 1; self~edit(a, a, "0a"x || t, "USER"); end
    end
    when lines~items > 0 then self~edit(buffer~offsetOf(at, 1), buffer~offsetOf(e - 1, buffer~line(e - 1)~length + 1), t, "USER")
    when e <= n then self~edit(buffer~offsetOf(at, 1), buffer~offsetOf(e, 1), "", "USER")
    otherwise do
      a = buffer~offsetOf(at, 1)
      if at > 1 then a -= 1               -- (the last lines: the line end before them goes)
      self~edit(a, buffer~length + 1, "", "USER")
    end
  end
::method tellHost                         -- a command that is the host's to carry out
  use strict arg what
  self~note(what)
::method note private
  expose listener
  use strict arg what
  if listener \== .nil then listener~editorNote(self, what)
::method setGoto private
  expose gotoText
  use strict arg gotoText
-- several carets
::method oneCaret
  expose extra block
  if extra~items = 0 & block == .nil then return
  self~markSel
  extra~empty; block = .nil
  self~invalidateAll
::method addCaret                         -- the new one is the one the view follows (follow .false: it is not)
  expose extra sel undoStack buffer block
  use strict arg caret, anchor = (caret), follow = .true
  if block \== .nil then self~oneCaret
  if caret = sel~caret & anchor = sel~anchor then return
  do i = 1 to extra~items                 -- one is there: it goes
    if extra[i]~caret = caret then do
      if anchor = caret then do; self~markSel; extra~delete(i); end
      return
    end
  end
  self~dropProposal(.false)
  undoStack~close
  if follow then do
    extra~append(sel~copy)
    sel~set(anchor, caret); sel~goalCol = 0
  end
  else extra~append(.OodSelection~new(anchor, caret))
  self~markSel
::method addCarets                        -- many at once: selections (OodSelection), beside the one there is
  expose extra undoStack
  use strict arg many
  self~oneCaret
  undoStack~close
  extra~appendAll(many)
  self~invalidateAll
::method caretsInOrder private            -- every selection from the first in the text; the item at " me" is the one the view follows
  expose extra sel
  all = extra~copy
  all~append(sel~copy)
  me = all[all~items]
  all = all~stableSortWith(.OodSelectionOrder~new)
  return .array~of(all, me)
::method caretsBack private               -- after each one's work, last first: shifts[i] is what the i-th added to the text
  expose extra sel
  use strict arg all, me, shifts
  add = 0
  do i = 1 to all~items
    s = all[i]
    s~anchor = s~anchor + add; s~caret = s~caret + add
    add += shifts[i]
  end
  extra~empty
  sel~set(me~anchor, me~caret); sel~goalCol = me~goalCol
  seen = .set~of(me~caret)
  do s over all
    if s == me | seen~hasItem(s~caret) then iterate   -- two that met are one
    seen~put(s~caret)
    extra~append(s)
  end
  self~markSel
::method atEachCaret private              -- a command at every caret, last first, as one undo step
  expose sel buffer undoStack commands each
  use strict arg name, arg2 = .nil
  c = self~caretsInOrder; all = c[1]
  self~manyStart
  each = .true
  shifts = .array~new
  do i = all~items to 1 by -1
    s = all[i]
    was = buffer~length
    sel~set(s~anchor, s~caret); sel~goalCol = s~goalCol
    if arg2 == .nil then commands~send(name, self)
    else commands~send(name, self, arg2)
    s~anchor = sel~anchor; s~caret = sel~caret; s~goalCol = sel~goalCol
    shifts[i] = buffer~length - was
  end
  each = .false
  self~caretsBack(all, c[2], shifts)
  self~manyEnd
::method manyStart private
  expose undoStack sel quiet
  undoStack~openGroup(sel)
  quiet = .true
::method manyEnd private
  expose undoStack quiet
  undoStack~closeGroup
  quiet = .false
  self~refreshFindings
/* The proxy's text while there are several carets or a block: what came (or
   went) at its end comes (or goes) at every caret. */
::method manyTyped private
  expose lastProxy holdsSel proxyBase pastePending sel block buffer each readOnly extra
  use strict arg now
  old = lastProxy
  pasted = pastePending == .true
  pastePending = .false
  if readOnly then return .true
  whole = holdsSel == .true
  if block \== .nil then if block~width > 0 then whole = .true
  p = 0; q = 0
  if \whole then do
    do while p < min(old~length, now~length); if old~substr(p + 1, 1) \== now~substr(p + 1, 1) then leave; p += 1; end
    do while q < min(old~length, now~length) - p
      if old~substr(old~length - q, 1) \== now~substr(now~length - q, 1) then leave
      q += 1
    end
  end
  text = now~substr(p + 1, now~length - p - q)
  from = p - old~length; to = -q           -- from the caret, when nothing is selected
  lastProxy = now; holdsSel = .false
  self~dropProposal(.false)
  origin = "USER"; if pasted then origin = "PASTE"
  if text == "09"x & \pasted then do
    if self~tabExpected then return .true
    text = "  "
  end
  self~recordTyping(text, to - from, whole)
  if block \== .nil then do
    if text~pos("0a"x) > 0 & \pasted then do   -- Enter: the block is done with
      self~oneCaret
      self~commandOnly("newline")
      return .true
    end
    if \whole then block = .OodEditBlock~new(block~l1, max(1, block~c2 + from), block~l2, max(1, block~c2 + to))
    self~blockPut(self~forEachLine(text, block~bottom - block~top + 1), .false, origin)
    return pasted
  end
  c = self~caretsInOrder; all = c[1]
  if text~pos("0a"x) > 0 & \pasted then do
    self~atEachCaret("newline")
    return .true
  end
  texts = .array~new
  if pasted then texts = text~makeArray("0a"x)
  if texts~items \= all~items then do; texts = .array~new; do all~items; texts~append(text); end; end
  self~manyStart
  each = .true
  shifts = .array~new
  do i = all~items to 1 by -1
    s = all[i]
    a = s~start; b = s~end
    if \whole then do; b = max(1, s~caret + to); a = max(1, s~caret + from); end
    sel~set(s~anchor, s~caret)
    was = buffer~length
    self~edit(a, b, texts[i], origin)
    s~anchor = a + texts[i]~length; s~caret = s~anchor; s~goalCol = 0
    shifts[i] = buffer~length - was
  end
  each = .false
  self~caretsBack(all, c[2], shifts)
  self~manyEnd
  return pasted
::method forEachLine private              -- a text for each of n lines: a text of several lines gives each its own
  use strict arg text, n
  lines = text~makeArray("0a"x)
  out = .array~new
  do i = 1 to n
    select
      when lines~items <= 1 then out~append(text)
      when i <= lines~items then out~append(lines[i])
      otherwise out~append("")
    end
  end
  return out
-- a block of columns
::method "COLUMNMODE="
  expose columnMode
  use strict arg columnMode
  if \columnMode then self~oneCaret
  self~note("COLUMN")
::method setBlock
  expose block extra sel buffer undoStack
  use strict arg l1, c1, l2, c2
  self~markSel
  extra~empty
  l1 = max(1, min(l1, buffer~lineCount)); l2 = max(1, min(l2, buffer~lineCount))
  c1 = max(1, c1); c2 = max(1, c2)
  block = .OodEditBlock~new(l1, c1, l2, c2)
  sel~set(buffer~atCell(l2, c2))
  self~dropProposal(.false)
  undoStack~close
  self~markSel
::method moveBlock                        -- its caret so many rows and columns on; none yet: one starts at the caret
  expose block buffer sel
  use strict arg rows, cols
  if block == .nil then do; p = buffer~cellOf(sel~caret); a = .OodEditBlock~new(p[1], p[2], p[1], p[2]); end
  else a = block
  line = a~l2
  if rows \= 0 then line = self~lineStep(line, rows)
  self~setBlock(a~l1, a~c1, line, max(1, a~c2 + cols))
::method blockTexts                       -- what stands in the block, a string for each line
  expose block buffer
  out = .array~new
  do i = block~top to block~bottom; out~append(oodCellSub(buffer~line(i), block~left, block~width)); end
  return out
::method blockPut                         -- a text for each line in the block's place, one undo step; keep: they are the block now
  expose block buffer sel
  use strict arg texts, keep = .false, origin = "USER"
  k = block
  c = k~left; w = k~width; wide = 0
  self~manyStart
  do i = k~bottom to k~top by -1
    t = texts[i - k~top + 1]
    wide = max(wide, oodCell(t, t~length + 1) - 1)
    l = buffer~line(i); cells = oodCell(l, l~length + 1) - 1
    if cells < c - 1 then do            -- the line ends before the block: made longer, if there is something to put
      if t~strip == "" then iterate
      a = buffer~offsetOf(i, l~length + 1)
      self~edit(a, a, copies(" ", c - 1 - cells) || t, origin)
    end
    else self~edit(buffer~atCell(i, c), buffer~atCell(i, c + w), t, origin)
  end
  if keep then block = .OodEditBlock~new(k~l1, c, k~l2, c + wide)
  else block = .OodEditBlock~new(k~l1, c + wide, k~l2, c + wide)
  sel~set(buffer~atCell(block~l2, block~c2))
  self~markSel
  self~manyEnd
::method blockCommand private             -- a command while a block stands, or in column mode: "" when it is done, else the name to run
  expose block columnMode
  use strict arg name, arg2 = .nil
  if columnMode & name~startsWith("select") then do
    way = name~substr(7)
    if wordPos(way, "left right up down home end pageup pagedown") > 0 then return "block"way
  end
  if block == .nil then return name
  n = block~bottom - block~top + 1
  select
    when name == "inserttext" & arg2 \== .nil then self~blockPut(self~forEachLine(arg2, n))
    when wordPos(name, "backspace delete") > 0 then do
      if block~width = 0 then do
        c = block~c2
        if name == "delete" then block = .OodEditBlock~new(block~l1, c, block~l2, c + 1)
        else do
          if c = 1 then return ""
          block = .OodEditBlock~new(block~l1, c - 1, block~l2, c)
        end
      end
      self~blockPut(self~forEachLine("", n))
    end
    when name == "newline" then do; self~oneCaret; return name; end
    otherwise return name
  end
  return ""
-- folds
::method foldsChanged                     -- (the folds tell): a caret that would be hidden goes to the fold's line
  expose folds sel buffer foldsMoved
  f = folds~hides(buffer~posOf(sel~caret)[1])
  if f \== .nil then do
    l = f[1]; if l = 0 then l = f[2] + 1
    sel~set(buffer~offsetOf(min(l, buffer~lineCount), 1))
  end
  foldsMoved = .true
  self~invalidateAll
::method showMatches                      -- only the lines the find bar's pattern (or the word at the caret) is in; again: all
  expose folds search searcher buffer sel findStatus
  if \folds~isEmpty then do; folds~unfoldAll; return 0; end
  if search~pattern == "" then do
    w = self~wordAt(sel~caret)
    search~pattern = buffer~substr(w[1], w[2])
  end
  if searcher~check(search) \== "" then return 0
  all = searcher~findAll(buffer~text, search)
  if all~items = 0 then do; findStatus = "no match"; return 0; end
  wanted = .set~new
  do m over all; wanted~put(buffer~posOf(m~start)[1]); end
  folds~showOnly(wanted)
  return wanted~items
-- bookmarks
::method toggleBookmark
  expose bookmarks buffer sel
  use strict arg line = (buffer~posOf(sel~caret)[1])
  if bookmarks~hasItem(line) then bookmarks~delete(bookmarks~index(line))
  else do
    at = 0
    do i = 1 to bookmarks~items; if bookmarks[i] < line then at = i; end
    if at = 0 then bookmarks~insert(line, .nil)
    else bookmarks~insert(line, at)
  end
  self~dirty(line)
  self~note("BOOKMARK")
::method gotoBookmark                     -- the next one (way 1) or the one before (-1), round the ends
  expose bookmarks buffer sel
  use strict arg way
  if bookmarks~items = 0 then return
  line = buffer~posOf(sel~caret)[1]
  to = 0
  if way > 0 then do
    do m over bookmarks until to > 0; if m > line then to = m; end
    if to = 0 then to = bookmarks[1]
  end
  else do
    do m over bookmarks; if m < line then to = m; end
    if to = 0 then to = bookmarks[bookmarks~items]
  end
  self~moveTo(buffer~offsetOf(to, 1))
::method clearBookmarks
  expose bookmarks
  bookmarks~empty
  self~invalidateAll
-- macros
::method recordMacro                      -- on; again: off
  expose recording macro
  if recording then recording = .false
  else do; macro = .OodEditMacro~new; recording = .true; end
  self~note("MACRO")
::method recordTyping private
  expose recording macro
  use strict arg text, taken, selected
  if \recording then return
  if selected & text == "" then macro~add("backspace")
  if \selected then do taken; macro~add("backspace"); end
  if text \== "" then macro~add("insertText", text)
::method playMacro                        -- so many times; one undo step
  expose macro recording undoStack sel playing
  use strict arg times = 1
  if recording then self~recordMacro
  if macro == .nil | playing then return
  playing = .true
  undoStack~openGroup(sel)
  do times
    do s over macro~steps; self~run(s[1], s[2]); end
  end
  undoStack~closeGroup
  playing = .false

::class OodSelectionOrder
::method compare
  use strict arg a, b
  return sign(a~start - b~start)

/* OodEditView: layout and painting.  A monospaced font, measured once; the
   gutter with line numbers; then per line its background runs, text runs,
   finding marks, caret and assist ghost text. */
::class OodEditView public
::attribute topRow get                   -- the first row shown; without folds or gaps, row n is line n
::attribute leftCol get
::attribute cellW get
::attribute cellH get
::attribute painted get                  -- how many lines the last paint drew (the tests read it)
::method init
  expose ed surface topRow leftCol fonts brushes pens cellW cellH painted fontName fontSize
  use strict arg ed, surface, fontName = "Courier New", fontSize = 10
  topRow = 1; leftCol = 1
  fonts = .nil; brushes = .directory~new; pens = .directory~new
  cellW = 0; cellH = 0; painted = 0
::attribute fontSize get
::method "FONTSIZE="
  expose fontSize fonts
  use strict arg n
  fontSize = max(6, min(n, 32)); fonts = .nil
::method setTop                           -- where it is scrolled to, not painted
  expose topRow leftCol
  use strict arg topRow, leftCol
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
-- rows and lines: the editor's row map, or one line a row
::method rowCount
  expose ed
  if ed~rowMap == .nil then return ed~buffer~lineCount
  return ed~rowMap~rowCount
::method lineAt                           -- the line of a row; 0: an empty row, or none
  expose ed
  use strict arg row
  if ed~rowMap \== .nil then return ed~rowMap~lineAt(row)
  if row < 1 | row > ed~buffer~lineCount then return 0
  return row
::method lineNear                         -- the line of a row, or for an empty row the one below it, else above
  expose ed
  use strict arg row
  n = self~rowCount
  do r = max(1, row) to n; l = self~lineAt(r); if l > 0 then return l; end
  do r = min(row, n) to 1 by -1; l = self~lineAt(r); if l > 0 then return l; end
  return 1
::method rowOf
  expose ed
  use strict arg line
  if ed~rowMap == .nil then return line
  return ed~rowMap~rowOf(line)
::method topLine                          -- the first line shown
  expose topRow
  return self~lineNear(topRow)
::method foldW                            -- the gutter's room for + and -
  expose ed cellW
  if \ed~showFolds then return 0
  self~measure
  return trunc(cellW) + 5
::method gutterW
  expose ed cellW
  self~measure
  return (length(ed~buffer~lineCount) + 1) * cellW + 6 + self~foldW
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
  expose ed topRow leftCol
  p = ed~buffer~cellOf(ed~sel~caret)
  if ed~block \== .nil then p = .array~of(ed~block~l2, ed~block~c2)
  row = self~rowOf(p[1])
  t = topRow; l = leftCol
  if row < topRow then topRow = row
  if row >= topRow + self~rows then topRow = row - self~rows + 1
  if p[2] < leftCol then leftCol = p[2]
  if p[2] >= leftCol + self~cols then leftCol = p[2] - self~cols + 1
  topRow = max(1, topRow)
  return t \= topRow | l \= leftCol
::method clampTop                         -- (rows may have gone: the top is one that is there)
  expose topRow
  topRow = max(1, min(topRow, self~rowCount - self~rows + 1))
::method scrollBy                          -- lines down (negative: up) and columns right
  expose ed topRow leftCol
  use strict arg n, cols = 0
  t = max(1, min(topRow + n, max(1, self~rowCount - self~rows + 1)))
  l = max(1, min(leftCol + cols, max(1, ed~buffer~maxLineLength + 2 - self~cols)))
  if t = topRow & l = leftCol then return
  topRow = t; leftCol = l
  self~paintAll
  if ed~listener \== .nil then ed~listener~editorNote(ed, "SCROLL")
::method clientSize
  return self~size
::method setBars
  expose vbar hbar barState
  use strict arg vbar, hbar
  barState = ""
  self~syncBars(.true)
::method barRow                             -- the row above the top for a place of the bar
  expose ed
  use strict arg pos
  n = self~rowCount - self~rows
  if ed~buffer~isLarge & n > 20000 then return pos * n % 20000
  return pos
::method syncBars                           -- the bars' ranges and thumbs as the view is; only what changed is sent
  expose ed vbar hbar barState topRow leftCol
  use strict arg force = .false
  if \var("VBAR") then return
  if vbar == .nil & hbar == .nil then return
  vmax = max(0, self~rowCount - self~rows)
  at = topRow - 1
  if ed~buffer~isLarge & vmax > 20000 then do; at = at * 20000 % vmax; vmax = 20000; end   -- (the bar has 20000 steps then; barRow)
  hmax = max(0, ed~buffer~maxLineLength + 1 - self~cols)
  st = vmax at hmax leftCol - 1
  if \force & st == barState then return
  old = barState; barState = st
  if vbar \== .nil then do
    if force | old~word(1) \= vmax then vbar~setRange(0, vmax)
    vbar~setPos(at)
  end
  if hbar \== .nil then do
    if force | old~word(3) \= hmax then hbar~setRange(0, hmax)
    hbar~setPos(leftCol - 1)
  end
::method hit                              -- pixels in the surface -> an offset; strict: .nil off the text
  expose ed topRow leftCol cellW cellH
  use strict arg x, y, strict = .false
  self~measure
  row = topRow + max(0, y) % cellH
  if row > self~rowCount then do
    if strict then return .nil
    if ed~rowMap == .nil then return ed~buffer~length + 1
    row = self~rowCount
  end
  line = self~lineAt(row)
  if line = 0 then do
    if strict then return .nil
    return ed~buffer~offsetOf(self~lineNear(row), 1)
  end
  if strict then do                       -- the character under the pointer, not the gap nearest it
    col = leftCol + trunc((x - self~textX) / cellW) + 1
    if x < self~textX then return .nil
    l = ed~buffer~line(line); i = oodColAt(l, col - 1); if i > l~length | col >= oodCell(l, l~length + 1) then return .nil
    return ed~buffer~offsetOf(line, oodCharNext(l, i))
  end
  col = leftCol + max(0, format((x - self~textX) / cellW, , 0))
  return ed~buffer~atCell(line, col)
::method pointOf                          -- an offset -> the pixels of its column's left edge and its row's top
  expose ed topRow leftCol cellW cellH
  use strict arg offset
  self~measure
  p = ed~buffer~cellOf(offset)
  return .array~of(trunc(self~textX + (p[2] - leftCol) * cellW), (self~rowOf(p[1]) - topRow) * cellH)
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
  if ed~findBar == "GOTO" then return 1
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
  if ed~findBar == "GOTO" then return "GOTO"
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
  if ed~findBar == "GOTO" then fields = .array~of("GOTO")
  if ed~findBar == "REPLACE" then fields~append("REPLACE")
  do i = 1 to fields~items
    f = fields[i]
    y = r[2] + 2 + (i - 1) * cellH
    surface~fontColor(0, dc)
    label = "Find:"; if f == "REPLACE" then label = "Replace:"
    if f == "GOTO" then label = "Line:"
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
    if f \== "REPLACE" then note = ed~findStatus
    else note = "Alt+A all"
    colour = self~rgb(90, 90, 90)
    if f == "FIND" & (note~left(3) == "not" | note == "no match") then colour = self~rgb(200, 0, 0)
    surface~fontColor(colour, dc)
    surface~writeDirect(dc, fx + fw + 6, y + 1, note~left(max(0, trunc((r[3] - fx - fw - 8) / cellW))))
  end
  if ed~findBar == "GOTO" then do; self~frame(dc, r, self~rgb(150, 150, 150)); return; end
  y = r[2] + 2 + fields~items * cellH
  o = ed~search
  flags = "regex" self~onOff(o~regex)"  case" self~onOff(o~matchCase)"  word" self~onOff(o~wholeWord)"  code" self~onOff(o~asCode)"   Esc"
  surface~fontColor(self~rgb(90, 90, 90), dc)
  surface~writeDirect(dc, r[1] + 4, y + 1, flags)
  self~frame(dc, r, self~rgb(150, 150, 150))
::method onOff private
  use strict arg b
  if b then return "on"
  return "off"
::method overlayLines                      -- the buffer lines under the overlays drawn last and those to draw now
  expose drawnRects topRow cellH ed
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
  if ed~rowMap \== .nil then return .array~of(1, 999999999)   -- (there may be empty rows under them)
  return .array~of(topRow + a, topRow + b)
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
  self~paintRows(1, self~rows)
::method paintLines                        -- buffer lines a to b, those on screen
  expose topRow ed
  use strict arg a, b
  if ed~rowMap \== .nil then do
    if a > 1 then a = self~rowOf(a)
    if b <= ed~buffer~lineCount then b = self~rowOf(b)
  end
  first = max(a, topRow) - topRow + 1
  last = min(b, topRow + self~rows - 1) - topRow + 1
  if last >= first then self~paintRows(first, last)
::method paintRows private
  expose ed surface topRow painted cellH
  use strict arg r0, r1
  self~measure
  dc = surface~getDC
  if dc == 0 | dc == .nil then return
  surface~transparentText(dc)
  painted = 0
  do row = r0 to r1
    self~paintRow(dc, row, topRow + row - 1)
    painted += 1
  end
  if r1 >= self~rows then do               -- the part of a row left at the bottom
    y = self~rows * cellH; z = self~size
    if y < z[2] then do
      R = surface~clientRect~class
      surface~fillRect(dc, R~new(0, y, self~gutterW, z[2]), self~brush(self~rgb(240, 240, 240)))
      surface~fillRect(dc, R~new(self~gutterW, y, z[1], z[2]), self~brush(self~rgb(255, 255, 255)))
    end
  end
  self~paintOverlays(dc)                   -- over the lines, always last
  surface~freeDC(dc)
::method paintRow private
  expose ed surface fonts cellW cellH leftCol
  use strict arg dc, row, mapRow
  y = (row - 1) * cellH
  width = self~size[1]
  gw = self~gutterW
  tx = self~textX
  R = surface~clientRect~class
  st = ed~styles
  white = self~rgb(255, 255, 255)
  line = self~lineAt(mapRow)
  gutter = self~rgb(240, 240, 240)
  if line > 0 then if ed~bookmarks~hasItem(line) then gutter = self~rgb(150, 190, 255)
  surface~fillRect(dc, R~new(0, y, gw, y + cellH), self~brush(gutter))
  if line = 0 then do                      -- below the text, or a gap the other side of a comparison fills
    colour = white
    if ed~decor \== .nil & mapRow <= self~rowCount then colour = ed~decor~gapColour(mapRow)
    surface~fillRect(dc, R~new(gw, y, width, y + cellH), self~brush(colour))
    self~marginLine(dc, y, tx, gw, width)
    return
  end
  surface~fontToDC(dc, fonts["NORMAL"])
  surface~fontColor(st~colour("gutter"), dc)
  num = line
  surface~writeDirect(dc, gw - 4 - length(num) * cellW, y + 1, num)
  folded = ed~folds~headed(line)
  if ed~showFolds then do
    if folded > 0 then surface~writeDirect(dc, 3, y + 1, "+")
    else if ed~folds~rangeAt(line) > 0 then surface~writeDirect(dc, 3, y + 1, "-")
  end
  -- the background, in stretches side by side (nothing is filled twice: no
  -- flicker): the line's colour, the parts that differ, the selections
  text = ed~buffer~line(line)
  lineStart = ed~buffer~offsetOf(line, 1)
  base = white; marks = .array~new
  if ed~lineMark & ed~decor == .nil & ed~sel~isEmpty then if ed~buffer~posOf(ed~sel~caret)[1] = line then base = self~rgb(255, 250, 225)
  if ed~decor \== .nil then do
    c = ed~decor~lineColour(line)
    if c \== .nil then base = c
    do p over ed~decor~parts(line); marks~append(.array~of(p[1], p[1] + p[2], p[3])); end
  end
  if ed~sameWord \== "" then do           -- the word at the caret, wherever it stands
    w = ed~sameWord; at = text~caselessPos(w)
    do while at > 0
      whole = \ed~lang~isWordChar(text~substr(at + w~length, 1)) | text~substr(at + w~length, 1) == "."
      if at > 1 & whole then whole = \ed~lang~isWordChar(text~substr(at - 1, 1)) | text~substr(at - 1, 1) == "."
      if whole then marks~append(.array~of(at, at + w~length, self~rgb(219, 238, 208)))
      at = text~caselessPos(w, at + w~length)
    end
  end
  do q over ed~places                      -- a template's places
    if q[2] + q[3] < lineStart | q[2] > lineStart + text~length then iterate
    marks~append(.array~of(max(1, q[2] - lineStart + 1), min(text~length, q[2] + q[3] - lineStart) + 1, self~rgb(255, 224, 178)))
  end
  blue = self~rgb(173, 214, 255)
  k = ed~block
  if k \== .nil then do
    if line >= k~top & line <= k~bottom & k~width > 0 then marks~append(.array~of(k~left, k~left + k~width, blue, .true))   -- (cells)
  end
  else do s over ed~extra~copy~~append(ed~sel)
    if s~isEmpty then iterate
    s0 = s~start - lineStart + 1; s1 = s~end - lineStart + 1   -- columns
    if s~end > lineStart + text~length then s1 = text~length + 2   -- the line end selected too
    if s1 <= 1 | s0 > text~length + 1 then iterate
    marks~append(.array~of(max(1, s0), s1, blue))
  end
  fills = .array~of(.array~of(gw, width, base))
  ascii = oodIsAscii(text)
  do m over marks
    if \ascii then if m[4] == .nil then m = .array~of(oodCell(text, m[1]), oodCell(text, m[2]), m[3])
    if m[2] <= leftCol then iterate
    x0 = tx + (max(m[1], leftCol) - leftCol) * cellW
    x1 = min(width, tx + (m[2] - leftCol) * cellW)
    if x1 <= x0 then iterate
    cut = .array~new
    do f over fills
      if f[2] <= x0 | f[1] >= x1 then do; cut~append(f); iterate; end
      if f[1] < x0 then cut~append(.array~of(f[1], x0, f[3]))
      cut~append(.array~of(max(f[1], x0), min(f[2], x1), m[3]))
      if f[2] > x1 then cut~append(.array~of(x1, f[2], f[3]))
    end
    fills = cut
  end
  do f over fills; surface~fillRect(dc, R~new(f[1], y, f[2], y + cellH), self~brush(f[3])); end
  self~marginLine(dc, y, tx, gw, width)
  if ed~showBlanks then do                 -- what is seen of blanks and tabs
    grey = self~brush(self~rgb(170, 170, 170))
    first = oodColAt(text, leftCol)
    do c = first to min(text~length, first + self~cols * 4)
      ch = text~substr(c, 1); if ch \== " " & ch \== "09"x then iterate
      cell = c; if \ascii then cell = oodCell(text, c)
      x = trunc(tx + (cell - leftCol) * cellW); m = y + cellH % 2
      if ch == " " then surface~fillRect(dc, R~new(trunc(x + cellW / 2) - 1, m, trunc(x + cellW / 2) + 1, m + 2), grey)
      else if ch == "09"x then surface~fillRect(dc, R~new(x + 1, m, trunc(x + cellW) - 1, m + 2), grey)
    end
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
  if folded > 0 then do                    -- how much is folded away, after the text
    surface~fontToDC(dc, fonts["NORMAL"])
    surface~fontColor(st~colour("ghost"), dc)
    at = max(oodCell(text, text~length + 2), leftCol)
    surface~writeDirect(dc, trunc(tx + (at - leftCol) * cellW), y + 1, "... (" || folded - line || ")")
  end
  -- finding marks: a line under the text, red for BLOCK, orange for WARN
  do f over ed~findings
    if f~severity == "INFO" then iterate
    fa = ed~buffer~posOf(f~start); fb = ed~buffer~posOf(f~start + f~length)
    if line < fa[1] | line > fb[1] then iterate
    c0 = 1; if line = fa[1] then c0 = fa[2]
    c1 = text~length + 1; if line = fb[1] then c1 = fb[2]
    c0 = oodCell(text, c0); c1 = oodCell(text, c1)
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
      q = ed~buffer~cellOf(o)
      if q[1] \= line | q[2] < leftCol then iterate
      bx = trunc(tx + (q[2] - leftCol) * cellW)
      self~frame(dc, .array~of(bx, y + 1, trunc(bx + cellW) + 1, y + cellH), colour)
    end
  end
  if ed~dropMark > 0 then do                -- where a drop would go: a blue bar
    q = ed~buffer~cellOf(ed~dropMark)
    if q[1] = line & q[2] >= leftCol then do
      surface~objectToDC(dc, self~pen(self~rgb(0, 90, 220), 3))
      dx = trunc(tx + (q[2] - leftCol) * cellW)
      surface~drawLine(dc, dx, y + 1, dx, y + cellH - 2)   -- inside the row: a 3-pixel pen's ends stay in it
    end
  end
  if ed~focused & ed~findField == "" then do   -- the other carets
    cols = .array~new
    if k \== .nil then do; if line >= k~top & line <= k~bottom then cols~append(k~c2); end
    else do s over ed~extra
      q = ed~buffer~cellOf(s~caret)
      if q[1] = line then cols~append(q[2])
    end
    if cols~items > 0 then surface~objectToDC(dc, self~pen(0, 2))
    do c over cols
      if c < leftCol then iterate
      cx = tx + (c - leftCol) * cellW
      surface~drawLine(dc, cx, y + 1, cx, y + cellH - 1)
    end
  end
  if k \== .nil then return
  cp = ed~buffer~cellOf(ed~sel~caret)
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
::method marginLine private                -- the line at the right margin
  expose ed surface cellW cellH leftCol
  use strict arg dc, y, tx, gw, width
  if ed~rightMargin < 1 then return
  x = trunc(tx + (ed~rightMargin + 1 - leftCol) * cellW)
  if x <= gw | x >= width then return
  surface~fillRect(dc, surface~clientRect~class~new(x, y, x + 1, y + cellH), self~brush(self~rgb(205, 205, 205)))
::method run private                       -- one run of text in a style, clipped to the columns shown
  expose ed surface fonts cellW leftCol
  use strict arg dc, y, text, col, len, style
  ascii = oodIsAscii(text); first = leftCol
  if \ascii then do                       -- from the first character that is whole in sight
    first = oodColAt(text, leftCol); if oodCell(text, first) < leftCol then first = oodCharNext(text, first)
  end
  if col + len <= first then return
  if col < first then do; len -= first - col; col = first; end
  piece = text~substr(col, len)~translate(" ", "09"x)
  if piece~strip == "" then return
  st = ed~styles
  if st~bold(style) then surface~fontToDC(dc, fonts["BOLD"])
  else surface~fontToDC(dc, fonts["NORMAL"])
  surface~fontColor(st~colour(style), dc)
  if ascii then surface~writeDirect(dc, self~textX + (col - leftCol) * cellW, y + 1, piece)
  else do p over oodPieces(text~translate(" ", "09"x), col, len)
    if p[2]~strip \== "" then surface~writeDirect(dc, self~textX + (p[1] - leftCol) * cellW, y + 1, p[2])
  end

::requires "OodEditModel.cls"
::requires "OodEditLang.cls"
::requires "OodEditGuard.cls"
::requires "OodEditAssist.cls"
::requires "OodEditSearch.cls"
::requires "OodEditDrop.cls"
::requires "OodEditTools.cls"
::requires "OodTemplates.cls"
::requires "OodLargeText.cls"
