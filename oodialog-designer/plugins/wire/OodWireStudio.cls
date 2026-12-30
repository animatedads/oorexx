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

/* OodWireStudio.cls -- (the wire plugin) the Wire studio: a Wire
   application designed in the manner of VisPro/REXX, as Wire Direct
   Linux's Builder meant: its structure as a tree, the chosen element's
   properties in the designer's property grid, its events, and an event's
   behaviour in OodRichEdit, drafted from Wire's scaffold and committed
   through Wire's own draft checks (OodWireDesign); Run shows the
   application on the ooDialog renderer with what was committed; Save
   writes the .wire file and the behaviour class beside it.
   Architecture: Tom Dyer.  Wire, its Builder session and drafts: ChatGPT.
   This studio: Claude (Opus 5.5).

     .OodWireStudio~new("greeter.wire")~execute("SHOWTOP")
   The designer's studio opens it from File > Open a Wire application. */

::requires "ooDialog.cls"
::requires "OodSurfaceDlg.cls"
::requires "OodRichEditDlg.cls"
::requires "OodEditRexx.cls"
::requires "OodNls.cls"
::requires "OodWireDesign.cls"
::requires "OodWireRenderer.cls"
::requires "OodSplitter.cls"

::class OodWireTexts public inherit OodNls
::attribute current class
::method text class
  use strict arg key, ...
  if \self~current~isA(.OodWireTexts) then do
    t = self~new
    t~nlsUse("", "en", .resources)
    self~current = t
  end
  forward to (self~current) message "NLS"

::class OodWireStudio public subclass UserDialog inherit OodSurfaceHost OodSplitterHost OodPropertyGridHost OodRichEditHost
::constant IDTREE   100
::constant IDGRID   110
::constant IDEVENTS 126
::constant IDCOMMIT 130
::constant IDREMOVE 131
::constant IDRUN    132
::constant IDSAVE   133
::constant IDSTAT   140
::constant IDCODE   150
::attribute design
::attribute editor
::attribute grid
::attribute element                        -- the chosen element's id, or ""
::attribute trigger                        -- the chosen event, or ""
::attribute treeMap
::attribute lastApp                        -- the application last run (tests read it)
::method init
  use strict arg what
  forward class (super) arguments (.array~new) continue
  if what~isA(.OodWireDesign) then self~design = what
  else self~design = .OodWireDesign~fromFile(what)
  self~element = ""; self~trigger = ""; self~lastApp = .nil
  self~create(10, 10, 480, 320, .OodWireTexts~text("wire.title", self~design~name), "CENTER THICKFRAME")
::method defineDialog
  T = .OodWireTexts
  self~createTreeView(self~IDTREE, 0, 0, 10, 10, "LINES BUTTONS ATROOT SHOWSELALWAYS")
  self~definePropertyGrid(self~IDGRID, 0, 0, 10, 10, 111, 112, 113, 114, "grid")
  self~createListBox(self~IDEVENTS, 0, 0, 10, 10, "VSCROLL NOTIFY")
  self~defineRichEdit(self~IDCODE, 151, 0, 0, 40, 30, "code", 152, 153)
  self~createPushButton(self~IDCOMMIT, 0, 0, 10, 10, "", T~text("wire.commit"), "onCommit")
  self~createPushButton(self~IDREMOVE, 0, 0, 10, 10, "", T~text("wire.remove"), "onRemove")
  self~createPushButton(self~IDRUN, 0, 0, 10, 10, "", T~text("wire.run"), "onRun")
  self~createPushButton(self~IDSAVE, 0, 0, 10, 10, "", T~text("wire.save"), "onSave")
  self~createStaticText(self~IDSTAT, 0, 0, 10, 10, "", "")
  self~defineSplitBar(120, "bar1")
  self~defineSplitBar(121, "bar2")
  self~defineSplitBar(122, "bar3")
::method initDialog
  self~grid = .OodPropertyGrid~new(.OodPropertySet~new)
  self~grid~listener = self
  self~attachPropertyGrid(self~IDGRID, self~grid)
  self~editor = self~richEdit(self~IDCODE, 151, 152, 153)
  self~editor~lang = .OodRexxLanguage~new  -- ooRexx's colours; completion is the studio's (later)
  self~connectTreeViewEvent(self~IDTREE, "SELCHANGED", "onTree")
  self~connectListBoxEvent(self~IDEVENTS, "SELCHANGE", "onEvent")
  self~fillTree
  tp = .OodSplitPane~new("tree"); tp~fill(self~newTreeView(self~IDTREE), 2)
  gp = .OodSplitPane~new("grid"); gp~fill(.OodWireGridBox~new(self, self~IDGRID, 114), 2)
  ep = .OodSplitPane~new("events"); ep~fill(self~newListBox(self~IDEVENTS), 2)
  cp = .OodSplitPane~new("code"); cp~fill(.OodWireCodeBox~new(self), 2)
  top = .OodSplit~new("V", gp, ep, 0.62, 122)
  top~minFirst = 80; top~minSecond = 60
  right = .OodSplit~new("H", top, cp, 0.42, 121)
  right~minFirst = 60; right~minSecond = 100
  outer = .OodSplit~new("V", tp, right, 180, 120)
  outer~keep = "FIRST"; outer~minFirst = 80
  sp = .OodSplitter~new(outer)
  sp~margins = "2 2 2 2"
  self~attachSplitter(sp)
  self~chooseElement(self~design~name)     -- the window first, on every platform (Qt's tree selects its first item itself)
::method status unguarded
  use strict arg text
  self~newStatic(self~IDSTAT)~setText(text)

-- the structure
::method fillTree unguarded
  tv = self~newTreeView(self~IDTREE)
  tv~deleteAll
  self~treeMap = .table~new
  do e over self~design~elements
    a = .array~new
    a[e["DEPTH"] + 1] = e["LABEL"]
    a[e["DEPTH"] + 4] = "EXPANDED"
    h = tv~sendWith("ADD", a)
    self~treeMap[h] = e["ID"]
  end
::method onTree unguarded
  use arg id, old, oldData, new
  eid = self~treeMap[new]
  if eid == .nil then return 0
  self~chooseElement(eid)
  return 0
::method chooseElement unguarded
  use strict arg eid
  self~element = eid; self~trigger = ""
  self~grid~setProperties(self~propertySet(eid))
  self~fillEvents
  self~editor~setText("")
  if self~design~eventsOf(eid) == "" then self~status(.OodWireTexts~text("wire.noEvents", self~design~kindOf(eid) eid))
  else self~status(.OodWireTexts~text("wire.chooseEvent", self~design~kindOf(eid) eid))
::method fillEvents unguarded
  lb = self~newListBox(self~IDEVENTS)
  lb~deleteAll
  if self~element == "" then return
  do ev over self~design~eventsOf(self~element)~makeArray(" ")
    if self~design~bound(self~element, ev) then lb~add(.OodWireTexts~text("wire.eventBound", ev))
    else lb~add(ev)
  end
::method onEvent unguarded
  i = self~newListBox(self~IDEVENTS)~selectedIndex
  if i < 1 | self~element == "" then return 0
  ev = self~design~eventsOf(self~element)~word(i)
  if ev == self~trigger then return 0      -- the event already open: its text stays as it is
  self~trigger = ev
  self~editor~setText(self~design~draft(self~element, ev))
  self~status(.OodWireTexts~text("wire.editing", self~design~methodName(self~element, ev)))
  return 0

-- behaviour
::method onCommit unguarded
  if self~element == "" | self~trigger == "" then do; self~status(.OodWireTexts~text("wire.chooseFirst")); return 0; end
  why = self~design~commit(self~element, self~trigger, self~editor~text)
  if why \== "" then do; self~status(.OodWireTexts~text("wire.refused", why)); return 0; end
  keep = self~trigger
  self~fillEvents
  self~newListBox(self~IDEVENTS)~select(.OodWireTexts~text("wire.eventBound", keep))   -- (Qt reports this as a choice, later: onEvent ignores the same event)
  self~trigger = keep
  self~status(.OodWireTexts~text("wire.bound", self~design~methodName(self~element, keep)))
  return 0
::method onRemove unguarded
  if self~element == "" | self~trigger == "" then do; self~status(.OodWireTexts~text("wire.chooseFirst")); return 0; end
  if \self~design~unbind(self~element, self~trigger) then do; self~status(.OodWireTexts~text("wire.notBound")); return 0; end
  m = self~design~methodName(self~element, self~trigger)
  self~fillEvents
  self~trigger = ""
  self~editor~setText("")
  self~status(.OodWireTexts~text("wire.removed", m))
  return 0
::method onRun unguarded
  self~status(.OodWireTexts~text("wire.running"))
  signal on syntax name failed
  app = self~design~application(.OodWireRenderer~new)
  self~lastApp = app
  app~run
  self~toTheTop                            -- the studio active again when the application's window closes (Qt leaves no window active)
  self~newTreeView(self~IDTREE)~assignFocus
  self~status(.OodWireTexts~text("wire.ran", self~design~bindings~items))
  return 0
failed:
  c = condition("O")
  a = c~at("ADDITIONAL"); why = c~at("MESSAGE")
  if c~at("CODE") == 88.900 & a \== .nil then why = a~makeString("L", " ")
  self~status(.OodWireTexts~text("wire.runFailed", why))
  return 0
::method onSave unguarded
  signal on syntax name failed
  p = self~design~save
  self~status(.OodWireTexts~text("wire.saved", p, self~design~behaviourPath))
  return 0
failed:
  self~status(.OodWireTexts~text("wire.runFailed", condition("O")~at("MESSAGE")))
  return 0
::method cancel unguarded                  -- Escape: the rich editor's first (it closes its own find bar or list)
  if self~richEditTookEscape then return 0
  forward class (super)

-- properties: the grid, the design decides
::method propertySet unguarded
  use strict arg eid
  ps = .OodPropertySet~new
  do p over self~design~propertiesOf(eid)
    key = p[1]; v = p[2]; kind = "TEXT"; choices = .nil
    select
      when wordPos(key, "visible enabled expand") > 0 then do
        kind = "BOOL"
        if v == "" then v = (key \== "expand")  -- unset: the renderer's default (shown, enabled, not expanding)
        else v = (v == "true")
      end
      when key == "orientation" then do; kind = "CHOICE"; choices = .array~of("horizontal", "vertical"); end
      otherwise nop
    end
    prop = ps~add(.OodProperty~new(key, key, kind, v, "", choices))
    prop~data = eid
  end
  if self~design~kindOf(eid) == "VirtualList" then do p over self~design~dataOf(eid)   -- fed from a database table (v0.51)
    prop = ps~add(.OodProperty~new("data."p[1], .OodWireTexts~text("wire.data."p[1]), "TEXT", p[2]))
    prop~data = eid
  end
  k = ps~add(.OodProperty~new("kind", .OodWireTexts~text("wire.kind"), "TEXT", self~design~kindOf(eid)))
  k~readOnly = .true; k~data = eid
  return ps
::method propertyChanging unguarded
  use arg grid, prop, new
  if prop~kind == "BOOL" then do
    if new == .true then new = "true"
    else new = "false"
  end
  if prop~name~left(5) == "data." then why = self~design~setData(prop~data, prop~name~substr(6), new)
  else why = self~design~setProperty(prop~data, prop~name, new)
  if why \== "" then return why
  return .true
::method propertyChanged unguarded
  use arg grid, prop, old
  self~status(.OodWireTexts~text("wire.set", prop~name, prop~data))

::resource strings.en
wire.title = Wire studio: %1
wire.chooseEvent = %1: choose an event.
wire.noEvents = %1 reports no events: set its properties.
wire.editing = Editing %1: Commit binds it.
wire.chooseFirst = Choose an element and an event first.
wire.refused = Refused: %1
wire.bound = Bound %1.
wire.eventBound = %1 (bound)
wire.notBound = That event has no behaviour bound.
wire.removed = Removed %1.
wire.running = Running the application...
wire.ran = Ran, with %1 bindings.
wire.runFailed = Could not run: %1
wire.saved = Saved %1 and %2.
wire.set = Set %1 of %2.
wire.kind = Kind
wire.data.database = Data: database folder
wire.data.table = Data: table
wire.data.key = Data: key column
wire.data.subject = Data: subject column
wire.data.from = Data: from column
wire.data.date = Data: date column
wire.commit = Commit
wire.remove = Remove
wire.run = Run
wire.save = Save
::END
::resource strings.de
wire.title = Wire-Studio: %1
wire.chooseEvent = %1: wählen Sie ein Ereignis.
wire.noEvents = %1 meldet keine Ereignisse: setzen Sie seine Eigenschaften.
wire.editing = %1 wird bearbeitet: Übernehmen bindet es.
wire.chooseFirst = Wählen Sie zuerst ein Element und ein Ereignis.
wire.refused = Abgelehnt: %1
wire.bound = %1 gebunden.
wire.eventBound = %1 (gebunden)
wire.notBound = An dieses Ereignis ist kein Verhalten gebunden.
wire.removed = %1 entfernt.
wire.running = Die Anwendung läuft...
wire.ran = Gelaufen, mit %1 Bindungen.
wire.runFailed = Konnte nicht laufen: %1
wire.saved = %1 und %2 gespeichert.
wire.set = %1 von %2 gesetzt.
wire.kind = Art
wire.data.database = Daten: Datenbankordner
wire.data.table = Daten: Tabelle
wire.data.key = Daten: Schlüsselspalte
wire.data.subject = Daten: Betreffspalte
wire.data.from = Daten: Von-Spalte
wire.data.date = Daten: Datumsspalte
wire.commit = Übernehmen
wire.remove = Entfernen
wire.run = Ausführen
wire.save = Speichern
::END

/* the grid placed, with its scroll bar (as the studio's) */
::class OodWireGridBox public
::method init
  expose dlg id barId
  use arg dlg, id, barId
::method placeAt
  expose dlg id barId
  use arg x, y, w, h
  g = dlg~newPushButton(id); g~moveTo(x, y); g~resizeTo(w - 14, h)
  grid = dlg~surfaceControl(id)
  if grid \== .nil then grid~clientOrigin = .array~of(x, y)
  b = dlg~newScrollBar(barId); b~moveTo(x + w - 14, y); b~resizeTo(14, h)

/* the code pane: the editor with its bars, and under it the buttons and the
   status line */
::class OodWireCodeBox public
::method init
  expose dlg
  use arg dlg
::method placeAt
  expose dlg
  use arg x, y, w, h
  sb = 14; row = 24
  eh = max(30, h - row)
  v = dlg~newPushButton(dlg~IDCODE); v~moveTo(x, y); v~resizeTo(w - sb, eh - sb)
  b = dlg~newScrollBar(152); b~moveTo(x + w - sb, y); b~resizeTo(sb, eh - sb)
  b = dlg~newScrollBar(153); b~moveTo(x, y + eh - sb); b~resizeTo(w - sb, sb)
  bx = x
  do id over .array~of(dlg~IDCOMMIT, dlg~IDREMOVE, dlg~IDRUN, dlg~IDSAVE)
    p = dlg~newPushButton(id); p~moveTo(bx, y + eh + 2); p~resizeTo(70, row - 4)
    bx += 74
  end
  s = dlg~newStatic(dlg~IDSTAT); s~moveTo(bx + 4, y + eh + 5); s~resizeTo(max(10, x + w - bx - 4), row - 8)
  ed = dlg~editor
  if ed \== .nil then do
    ed~view~syncBars(.true)
    ed~view~paintAll
  end
