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

/* OodStudioDialogs.cls -- the native designer's smaller dialogs, each a
   page panel's counterpart: a read-only text view (Program, All code), a
   list of name = value entries (Variables, Shared scope, Libraries) and
   Insert an action on a control.  Only upstream ooDialog calls.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */

/* A text to read, in OodRichEdit with its language's colours, read only.
   Ctrl+A and Ctrl+C copy from it as from any editor. */
::class OodTextViewDlg public subclass UserDialog inherit OodRichEditHost
::method init
  expose text lang
  use strict arg title, text, lang = "rexx"
  forward class (super) arguments (.array~new) continue
  self~create(20, 20, 400, 260, title, "CENTER THICKFRAME")
::method cancel unguarded
  if self~richEditTookEscape then return 0
  forward class (super)
::method defineDialog
  self~defineRichEdit(100, 101, 4, 4, 392, 230, "view", 102, 103)
  self~createPushButton(IDOK, 336, 242, 60, 14, "DEFAULT", .OodUi~text("btn.close"))
::method initDialog
  expose text lang ed
  ed = self~richEdit(100, 101, 102, 103)
  .OodLanguages~use(ed, lang)
  ed~setText(text)
  ed~readOnly = .true
  ed~proxy~focus
::method editor
  expose ed
  return ed

/* A list of name = value entries: pick one to change it, Add or Change,
   Remove.  The host gives a model: rows (TAB-separated lines), put(name,
   value) and remove(name), each answering "" or why not. */
::class OodNameValueDlg public subclass UserDialog
::attribute model
::method init
  expose model hint valueOnly
  use strict arg title, model, hint = "", valueOnly = .false
  forward class (super) arguments (.array~new) continue
  self~create(30, 30, 280, 170, title, "CENTER")
::method defineDialog
  expose hint valueOnly
  -- the fields first: the first control has the focus when the dialog opens
  if \valueOnly then do
    self~createStaticText(-1, 6, 102, 40, 10, "", .OodUi~text("studio.nv.name"))
    self~createEdit(101, 46, 100, 70, 12, "AUTOSCROLLH")
    self~createStaticText(-1, 122, 102, 30, 10, "", .OodUi~text("studio.nv.value"))
    self~createEdit(102, 152, 100, 122, 12, "AUTOSCROLLH")
  end
  else self~createEdit(102, 6, 100, 268, 12, "AUTOSCROLLH")
  self~createListBox(100, 6, 6, 268, 90, "VSCROLL NOTIFY")
  self~createPushButton(110, 6, 118, 60, 14, "", .OodUi~text("btn.add"), "onPut")
  self~createPushButton(111, 70, 118, 60, 14, "", .OodUi~text("studio.nv.remove"), "onRemove")
  self~createStaticText(112, 6, 136, 268, 16, "", hint)
  self~createPushButton(IDOK, 214, 152, 60, 14, "DEFAULT", .OodUi~text("btn.close"))
::method initDialog
  expose valueOnly
  self~connectListBoxEvent(100, "SELCHANGE", "onPick")
  self~fill
::method fill private
  expose model rows
  lb = self~newListBox(100)
  lb~deleteAll
  rows = .array~new
  do r over model~rows~makeArray("0a"x)
    if r == "" then iterate
    rows~append(r)
    parse var r n "09"x v
    if v == "" then lb~add(n)
    else lb~add(n "=" v)
  end
::method onPick unguarded
  expose rows valueOnly
  i = self~newListBox(100)~selectedIndex
  if i < 1 | i > rows~items then return 0
  parse value rows[i] with n "09"x v
  if \valueOnly then self~newEdit(101)~setText(n)
  else v = n
  self~newEdit(102)~setText(v)
  return 0
::method onPut unguarded
  expose model valueOnly
  v = self~newEdit(102)~getText~strip
  if valueOnly then do; n = v; v = ""; end
  else n = self~newEdit(101)~getText~strip
  why = model~put(n, v)
  self~say(why)
  if why == "" then self~fill
  return 0
::method onRemove unguarded
  expose model rows valueOnly
  i = self~newListBox(100)~selectedIndex
  if i < 1 | i > rows~items then return 0
  parse value rows[i] with n "09"x .
  why = model~remove(n)
  self~say(why)
  if why == "" then self~fill
  return 0
::method say private
  expose hint
  use strict arg why
  t = why
  if t == "" then t = hint
  self~newStatic(112)~setText(t)

/* Insert an action on a control (VisPro's drag a control onto the code):
   the controls on the left, the chosen one's actions on the right; Insert
   puts the action's code at the editor's caret.  It opens on the control
   whose event is in the editor, its first action chosen.  The host gives the
   control names and actionsFor (label TAB code lines). */
::class OodInsertDlg public subclass UserDialog
::attribute chosen get                     -- the code chosen, or ""
::method init
  expose design names chosen first
  use strict arg design, names, first = 1
  chosen = ""
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection                     -- (else execute's setData, after initDialog, empties what it filled: t50_dialogs)
  self~create(30, 30, 300, 170, .OodUi~text("insert.head"), "CENTER")
::method defineDialog
  self~createListBox(100, 6, 6, 100, 140, "VSCROLL NOTIFY")
  self~createListBox(101, 112, 6, 182, 140, "VSCROLL NOTIFY")
  self~createPushButton(IDOK, 168, 152, 60, 14, "DEFAULT", .OodUi~text("studio.insert"))
  self~createPushButton(IDCANCEL, 234, 152, 60, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose names first
  lb = self~newListBox(100)
  do n over names
    lb~add(n)
  end
  self~connectListBoxEvent(100, "SELCHANGE", "onControl")
  self~connectListBoxEvent(101, "DBLCLK", "ok")
  lb~selectIndex(first)                    -- the open event's control, and its first action
  self~onControl
::method onControl unguarded
  expose design names codes
  i = self~newListBox(100)~selectedIndex
  if i < 1 then return 0
  lb = self~newListBox(101)
  lb~deleteAll
  codes = .array~new
  do line over design~actionsFor(names[i])~makeArray("0a"x)
    if line == "" then iterate
    parse var line label "09"x code
    lb~add(label)
    codes~append(code)
  end
  if codes~items > 0 then lb~selectIndex(1)  -- its first action, chosen (Qt calls this again when the control is chosen by program)
  return 0
::method ok unguarded
  expose codes chosen
  i = self~newListBox(101)~selectedIndex
  if var("CODES") then if i >= 1 & i <= codes~items then chosen = codes[i]
  return self~ok:super

/* One of a list, chosen: chosen is its number, 0 if none (Close). */
::class OodPickDlg public subclass UserDialog
::attribute chosen get
::method init
  expose labels chosen
  use strict arg title, labels
  chosen = 0
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection                     -- (else execute's setData, after initDialog, empties what it filled: t50_dialogs)
  self~create(30, 30, 260, 130, title, "CENTER")
::method defineDialog
  self~createListBox(100, 6, 6, 248, 100, "VSCROLL NOTIFY")
  self~createPushButton(IDOK, 128, 112, 60, 14, "DEFAULT", .OodUi~text("studio.openIt"))
  self~createPushButton(IDCANCEL, 194, 112, 60, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose labels
  lb = self~newListBox(100)
  do l over labels
    lb~add(l)
  end
  lb~selectIndex(1)
  self~connectListBoxEvent(100, "DBLCLK", "ok")
::method ok unguarded
  expose chosen
  chosen = self~newListBox(100)~selectedIndex
  if chosen < 0 then chosen = 0
  return self~ok:super

::requires "ooDialog.cls"
::requires "OodRichEditDlg.cls"
::requires "OodLanguages.cls"
::requires "OodCompareDlg.cls"           -- (v0.90)
::requires "OodUi.cls"
::requires "OodStudioBridge.cls"

/* Plugins (v0.54, the page's Plugins... panel): every plugin of the index,
   switched on or off; the chosen one's summary and settings.  A setting is
   set from the field under the list; a secret goes to the host's secret
   store (OodSecrets) from a password field and never comes back, as the
   page keeps it.  host: an OodPluginHost. */
::class OodPluginsDlg public subclass UserDialog
::attribute host
::attribute preselect                      -- a plugin's id chosen when it opens ("" none)
::method init
  use strict arg host, preselect = ""
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection                     -- (else execute's setData, after initDialog, empties what it filled: t50_dialogs)
  self~host = host; self~preselect = preselect
  self~create(30, 20, 300, 220, .OodUi~text("plugins.title"), "CENTER")
::method defineDialog
  self~createListBox(100, 6, 6, 288, 64, "VSCROLL NOTIFY")
  self~createPushButton(101, 6, 72, 80, 14, "", .OodUi~text("plugins.switch"), "onSwitch")
  self~createStaticText(102, 6, 90, 288, 34, "", "")
  self~createListBox(103, 6, 126, 288, 40, "VSCROLL NOTIFY")
  self~createEdit(104, 6, 170, 200, 12, "AUTOSCROLLH")
  self~createPasswordEdit(105, 6, 170, 200, 12, "AUTOSCROLLH")
  self~createPushButton(106, 210, 169, 40, 14, "", .OodUi~text("plugins.set"), "onSet")
  self~createStaticText(107, 6, 188, 288, 10, "", "")
  self~createPushButton(IDOK, 234, 202, 60, 14, "DEFAULT", .OodUi~text("btn.close"))
::method initDialog
  expose ids settings
  ids = .array~new; settings = .array~new
  self~connectListBoxEvent(100, "SELCHANGE", "onPick")
  self~connectListBoxEvent(103, "SELCHANGE", "onSetting")
  self~newEdit(105)~hide
  self~fill
  i = ids~index(self~preselect)
  if i \== .nil then do; self~newListBox(100)~selectIndex(i); self~onPick; end
::method fill private
  expose ids
  lb = self~newListBox(100)
  at = lb~selectedIndex
  lb~deleteAll
  ids = .array~new
  do l over self~host~catalogueLines~makeArray("0a"x)
    if l == "" then iterate
    parse var l id "09"x title "09"x . "09"x . "09"x on
    ids~append(id)
    if on == 1 then lb~add(title .OodUi~text("plugins.isOn"))
    else lb~add(title)
  end
  if at > 0 then lb~selectIndex(at)
::method chosen private                     -- the chosen plugin's id, or ""
  expose ids
  i = self~newListBox(100)~selectedIndex
  if i < 1 | i > ids~items then return ""
  return ids[i]
::method onPick unguarded
  id = self~chosen
  if id == "" then return 0
  summary = ""; on = 0
  do l over self~host~catalogueLines~makeArray("0a"x)
    parse var l lid "09"x . "09"x s "09"x . "09"x lon
    if lid == id then do; summary = s; on = lon; end
  end
  self~newStatic(102)~setText(summary)
  self~fillSettings(on == 1)
  return 0
::method fillSettings private
  expose settings
  use strict arg on
  lb = self~newListBox(103)
  lb~deleteAll
  settings = .array~new
  if \on then return
  do l over self~host~settingLines(self~chosen)~makeArray("0a"x)
    if l == "" then iterate
    parse var l key "09"x kind "09"x label "09"x v
    settings~append(.array~of(key, kind))
    if kind == "secret" & v == "" then v = .OodUi~text("plugins.notSet")
    lb~add(label":" v)
  end
::method onSwitch unguarded
  id = self~chosen
  if id == "" then do; self~say(.OodUi~text("plugins.chooseFirst")); return 0; end
  signal on syntax name refused
  on = self~host~enabledIds~wordPos(id) > 0
  if on then self~host~disable(id)
  else self~host~enable(id)
  signal off syntax
  self~fill
  self~onPick
  if on then self~say(.OodUi~text("plugins.off", id))
  else self~say(.OodUi~text("plugins.on", id))
  return 0
refused:
  self~say(dlgRefusal(condition("O")))
  return 0
::method onSetting unguarded               -- a setting chosen: its field (a password field for a secret)
  expose settings
  i = self~newListBox(103)~selectedIndex
  if i < 1 | i > settings~items then return 0
  secret = settings[i][2] == "secret"
  if secret then do; self~newEdit(104)~hide; self~newEdit(105)~show; self~newEdit(105)~setText(""); end
  else do
    self~newEdit(105)~hide; self~newEdit(104)~show
    parse value self~host~settingLines(self~chosen)~makeArray("0a"x)[i] with . "09"x . "09"x . "09"x v
    self~newEdit(104)~setText(v)
  end
  return 0
::method onSet unguarded
  expose settings
  i = self~newListBox(103)~selectedIndex
  if i < 1 | i > settings~items then do; self~say(.OodUi~text("plugins.chooseSetting")); return 0; end
  key = settings[i][1]
  if settings[i][2] == "secret" then do
    v = self~newEdit(105)~getText
    self~newEdit(105)~setText("")          -- not kept here
  end
  else v = self~newEdit(104)~getText
  signal on syntax name refused
  why = self~host~setSetting(self~chosen, key, v)
  signal off syntax
  if why \== "" & why \== .nil then do; self~say(why); return 0; end
  self~fillSettings(.true)
  self~newListBox(103)~selectIndex(i)
  self~say(.OodUi~text("plugins.setDone", key))
  return 0
refused:
  self~say(dlgRefusal(condition("O")))
  return 0
::method say private
  use strict arg text
  self~newStatic(107)~setText(text)

/* Ask (v0.54, the page's Ask... panel): a task for an assist plugin; its
   proposal beside the code it was asked about, with its status, model,
   cost and notes.  Apply only when the plugin passed it (STATUS ok: it
   compiles, has no :: line, passes Boston Crab) and it changes something;
   the studio then puts it in the editor.  host: an OodPluginHost; code and
   context: the open code and what it is. */
::class OodAskDlg public subclass UserDialog
::attribute applied                        -- the code applied, or .nil
::attribute used                           -- the plugin last asked ("" none)
::method init
  expose host code context ids preferred
  use strict arg host, code, context = "", preferred = ""
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection                     -- (else execute's setData, after initDialog, empties what it filled: t50_dialogs)
  ids = host~enabledFor("assist")~space~makeArray(" ")
  self~applied = .nil
  self~create(20, 16, 420, 260, .OodUi~text("ask.title"), "CENTER THICKFRAME")
::method defineDialog
  self~createEdit(101, 6, 6, 300, 12, "AUTOSCROLLH")          -- the task first: it has the focus
  self~createComboBox(100, 310, 6, 104, 60, "LIST VSCROLL")
  self~createPushButton(102, 310, 22, 50, 14, "", .OodUi~text("ask.propose"), "onAsk")
  self~createStaticText(103, 6, 24, 300, 10, "", "")
  self~createEdit(104, 6, 40, 202, 150, "MULTILINE READONLY VSCROLL HSCROLL")
  self~createEdit(105, 212, 40, 202, 150, "MULTILINE READONLY VSCROLL HSCROLL")
  self~createListBox(106, 6, 194, 408, 40, "VSCROLL")
  self~createPushButton(107, 274, 240, 80, 14, "", .OodUi~text("studio.askApply"), "onApply")
  self~createPushButton(IDCANCEL, 358, 240, 56, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose ids code preferred
  cb = self~newComboBox(100)
  do id over ids; cb~add(id); end
  at = ids~index(preferred)                -- the plugin asked last time, else the first
  if at == .nil then at = 1
  if ids~items > 0 then cb~selectIndex(at)
  self~used = ""
  self~newEdit(104)~setText(code~changeStr("0a"x, "0d0a"x))
  self~newPushButton(107)~disable
  if ids~items = 0 then self~newStatic(103)~setText(.OodUi~text("ask.noPlugin"))
::method onAsk unguarded
  expose host code context ids proposal
  i = self~newComboBox(100)~selectedIndex
  if i < 1 then do; self~newStatic(103)~setText(.OodUi~text("ask.noPlugin")); return 0; end
  task = self~newEdit(101)~getText
  self~newStatic(103)~setText(.OodUi~text("ask.asking"))
  self~newPushButton(107)~disable
  signal on syntax name failed
  self~used = ids[i]
  out = host~assist(ids[i], task, code, context)
  signal off syntax
  status = "failed"; model = ""; cost = ""; notes = .array~new; proposal = ""
  ls = out~makeArray("0a"x)
  do j = 1 to ls~items
    w = ls[j]~word(1); rest = ls[j]~subword(2)
    select
      when w == "CODE" then do
        do k = j + 1 to ls~items
          if k > j + 1 then proposal ||= "0a"x
          proposal ||= ls[k]
        end
        leave
      end
      when w == "STATUS" then status = rest
      when w == "MODEL" then model = rest
      when w == "COST" then cost = rest
      when w == "NOTE" then notes~append(rest)
      otherwise nop
    end
  end
  info = .OodUi~text("ask.status." || status)
  if model \== "" then info = info " " .OodUi~text("ask.model", model)
  if cost \== "" then info = info " " .OodUi~text("ask.cost", cost)
  self~newStatic(103)~setText(info)
  self~newEdit(105)~setText(proposal~changeStr("0a"x, "0d0a"x))
  lb = self~newListBox(106); lb~deleteAll
  do n over notes; lb~add(n); end
  if status == "ok" & proposal \== code then self~newPushButton(107)~enable
  return 0
failed:
  self~newStatic(103)~setText(dlgRefusal(condition("O")))
  return 0
::method onApply unguarded
  expose proposal
  self~applied = proposal
  self~cancel
  return 0

::routine dlgRefusal                       -- a refusal's reason (93.900's text, or the condition's message)
  use strict arg c
  a = c~at("ADDITIONAL")
  if a \== .nil, a~items > 0 then return a[1]~string
  if c~at("MESSAGE") \== .nil then return c~at("MESSAGE")
  return c~at("ERRORTEXT")

/* Repository (v0.55, the page's Repository... panel): the open design in a
   plugin's repository or store (git, SSC, svn, cvs: OodPluginHost~scm).
   Open a file from it (it becomes the design), Check whether it moved on,
   the Changes since it was opened, Commit with a message, its History, and
   any earlier version viewed or opened.  The studio gives:
     studio~repoOpen(name, text)   .true when the text was a design and opened
     studio~repoText               the program the design writes
     studio~repoCurrent            .nil or .array(plugin, path, ref, base text), kept between openings
     studio~repoPlugin             the plugin used last */
::class OodRepoDlg public subclass UserDialog
::method init
  expose studio host ids files hist
  use strict arg studio, host
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection                     -- (else execute's setData, after initDialog, empties what it filled: t50_dialogs)
  ids = host~enabledFor("scm")~space~makeArray(" ")
  files = .array~new; hist = .array~new
  self~create(20, 14, 420, 296, .OodUi~text("scm.title"), "CENTER")
::method defineDialog
  self~createEdit(104, 32, 74, 200, 12, "AUTOSCROLLH")                     -- the file first: it has the focus
  self~createComboBox(100, 6, 6, 160, 60, "LIST VSCROLL")
  self~createPushButton(101, 170, 5, 60, 14, "", .OodUi~text("scm.refresh"), "onList")
  self~createListBox(102, 6, 24, 226, 46, "VSCROLL NOTIFY")
  self~createStaticText(-1, 6, 76, 26, 10, "", .OodUi~text("scm.path"))
  self~createPushButton(103, 236, 24, 60, 14, "", .OodUi~text("scm.open"), "onOpen")
  self~createPushButton(105, 236, 73, 60, 14, "", .OodUi~text("scm.check"), "onCheck")
  self~createStaticText(106, 6, 90, 408, 10, "", "")
  self~createStaticText(-1, 6, 104, 200, 10, "", .OodUi~text("scm.changes"))
  self~createEdit(107, 6, 116, 408, 60, "MULTILINE READONLY VSCROLL HSCROLL")
  self~createEdit(108, 6, 180, 344, 12, "AUTOSCROLLH")
  self~createPushButton(109, 354, 179, 60, 14, "", .OodUi~text("scm.commit"), "onCommit")
  self~createStaticText(-1, 6, 198, 60, 10, "", .OodUi~text("scm.history"))
  self~createPushButton(111, 70, 196, 50, 13, "", .OodUi~text("scm.refresh"), "onHistory")
  self~createListBox(110, 6, 212, 226, 54, "VSCROLL NOTIFY")
  self~createPushButton(112, 236, 212, 60, 14, "", .OodUi~text("scm.view"), "onView")
  self~createPushButton(114, 236, 230, 90, 14, "", .OodUi~text("scm.openVersion"), "onOpenVersion")
  self~createPushButton(116, 236, 248, 90, 14, "", .OodUi~text("scm.compare"), "onCompareVersion")   -- (v0.90)
  self~createStaticText(115, 6, 270, 340, 20, "", "")
  self~createPushButton(IDCANCEL, 354, 276, 60, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose studio ids
  cb = self~newComboBox(100)
  do id over ids; cb~add(id); end
  at = ids~index(studio~repoPlugin)
  if at == .nil then at = 1
  if ids~items > 0 then cb~selectIndex(at)
  else self~note(.OodUi~text("studio.repoNoPlugin"))
  cur = studio~repoCurrent
  if cur \== .nil then self~newEdit(104)~setText(cur[2])
  self~showChanges
::method pid private
  expose ids
  i = self~newComboBox(100)~selectedIndex
  if i < 1 | i > ids~items then do; refusal = .OodUi~text("studio.repoNoPlugin"); raise syntax 93.900 array(refusal); end
  return ids[i]
::method scm private                       -- one operation, its lines
  expose host studio
  use strict arg op, a1 = "", a2 = "", a3 = "", a4 = ""
  id = self~pid
  studio~repoPlugin = id
  return host~scm(id, op, a1, a2, a3, a4)
::method onList unguarded
  expose files
  signal on syntax name refused
  out = self~scm("LIST")
  signal off syntax
  lb = self~newListBox(102); lb~deleteAll
  files = .array~new
  do l over out~makeArray("0a"x)
    if l == "" then iterate
    parse var l path "09"x note
    files~append(path)
    if note == "" then lb~add(path); else lb~add(path " " note)
  end
  if files~items = 0 then self~note(.OodUi~text("scm.none"))
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method chosenPath private                -- the file field, else the file chosen in the list
  expose files
  p = self~newEdit(104)~getText~strip
  if p \== "" then return p
  i = self~newListBox(102)~selectedIndex
  if i >= 1 & i <= files~items then return files[i]
  return ""
::method onOpen unguarded
  path = self~chosenPath
  if path == "" then do; self~note(.OodUi~text("studio.repoChooseFile")); return 0; end
  self~openFile(path, "")
  return 0
::method openFile private
  expose studio
  use strict arg path, ref
  signal on syntax name refused
  if ref == "" then do
    out = self~scm("OPEN", path)
    parse var out "REF" r "0a"x "TEXT" "0a"x text
    r = r~strip
  end
  else do; text = self~scm("AT", path, ref); r = ref; end
  signal off syntax
  if \studio~repoOpen(filespec("name", path~translate("/", "\")), text) then do
    self~note(.OodUi~text("scm.notOpened", path)); return
  end
  if ref == "" then studio~repoCurrent = .array~of(self~pid, path, r, text)
  self~newEdit(104)~setText(path)
  self~note(.OodUi~text("scm.opened", path, r~left(12)))
  self~showChanges
  self~onCheck
  return
refused:
  self~note(dlgRefusal(condition("O")))
::method onCheck unguarded
  expose studio
  st = self~newStatic(106)
  cur = studio~repoCurrent
  path = self~newEdit(104)~getText~strip
  if cur == .nil then do; st~setText(.OodUi~text("scm.state.NEW")); return 0; end
  if cur[2] \== path then do; st~setText(.OodUi~text("scm.state.NEW")); return 0; end
  signal on syntax name refused
  out = self~scm("STATUS", path, cur[3])
  signal off syntax
  state = "UNKNOWN"; notes = ""
  do l over out~makeArray("0a"x)
    if l~word(1) == "STATE" then state = l~word(2)
    if l~word(1) == "NOTE" then notes = notes " " l~subword(2)
  end
  st~setText(.OodUi~text("scm.state." || state) || notes)
  return 0
refused:
  st~setText(dlgRefusal(condition("O")))
  return 0
::method showChanges private               -- the lines changed since it was opened, two either side
  expose studio
  cur = studio~repoCurrent
  base = ""
  if cur \== .nil then if cur[2] == self~newEdit(104)~getText~strip then base = cur[4]
  now = studio~repoText
  d = oodLineDiff(base~changeStr("0d0a"x, "0a"x)~makeArray("0a"x), now~changeStr("0d0a"x, "0a"x)~makeArray("0a"x))
  out = .array~new
  changed = 0
  do i = 1 to d~items
    if d[i][1] \== " " then changed += 1
  end
  if changed = 0 then do; self~newEdit(107)~setText(.OodUi~text("scm.noChanges")); return 0; end
  gap = .false
  do i = 1 to d~items
    near = .false
    do j = max(1, i - 2) to min(d~items, i + 2)
      if d[j][1] \== " " then near = .true
    end
    if \near then do; if \gap then out~append("..."); gap = .true; iterate; end
    gap = .false
    out~append(d[i][1] d[i][2])
  end
  self~newEdit(107)~setText(out~makeString("L", "0d0a"x))
  return changed
::method onCommit unguarded
  expose studio
  path = self~newEdit(104)~getText~strip
  if path == "" then do; self~note(.OodUi~text("studio.repoChooseFile")); return 0; end
  msg = self~newEdit(108)~getText
  text = studio~repoText
  cur = studio~repoCurrent
  ref = ""
  if cur \== .nil then if cur[2] == path then ref = cur[3]
  signal on syntax name refused
  out = self~scm("COMMIT", path, text, msg, ref)
  signal off syntax
  status = "failed"; newRef = ""; notes = ""
  do l over out~makeArray("0a"x)
    if l~word(1) == "STATUS" then status = l~word(2)
    if l~word(1) == "REF" then newRef = l~subword(2)
    if l~word(1) == "NOTE" then notes = notes " " l~subword(2)
  end
  self~note(.OodUi~text("scm.status." || status) || notes)
  if status == "ok" then do
    if newRef == "" then newRef = ref
    studio~repoCurrent = .array~of(self~pid, path, newRef, text)
    self~newEdit(108)~setText("")
    self~showChanges
    self~onCheck
    self~onHistory
  end
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method onHistory unguarded
  expose hist
  path = self~newEdit(104)~getText~strip
  if path == "" then return 0
  signal on syntax name refused
  out = self~scm("HISTORY", path)
  signal off syntax
  lb = self~newListBox(110); lb~deleteAll
  hist = .array~new
  do l over out~makeArray("0a"x)
    if l == "" then iterate
    parse var l ref "09"x when "09"x who "09"x msg
    hist~append(ref)
    lb~add(ref~left(12) when who msg)
  end
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method chosenRef private                 -- the version chosen in the history, else the newest
  expose hist
  if \var("HIST") then return ""
  if hist~items = 0 then return ""
  i = self~newListBox(110)~selectedIndex
  if i < 1 | i > hist~items then i = 1
  return hist[i]
::method onView unguarded
  ref = self~chosenRef
  if ref == "" then do; self~note(.OodUi~text("studio.repoNoHistory")); return 0; end
  signal on syntax name refused
  text = self~scm("AT", self~newEdit(104)~getText~strip, ref)
  signal off syntax
  .OodTextViewDlg~new(ref~left(12), text)~execute("SHOWTOP")
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method onCompareVersion unguarded        -- the chosen version (the newest, when none is) beside the design now (v0.90)
  expose studio
  path = self~newEdit(104)~getText~strip
  ref = self~chosenRef
  if path == "" | ref == "" then do; self~note(.OodUi~text("studio.repoNoHistory")); return 0; end
  signal on syntax name refused
  text = self~scm("AT", path, ref)
  signal off syntax
  call oodCompareSides .OodCompareSide~new(path ref~left(12), text, , "rexx"), .OodCompareSide~new(.OodUi~text("cmp.now"), studio~repoText, , "rexx")
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method onOpenVersion unguarded
  ref = self~chosenRef
  if ref == "" then do; self~note(.OodUi~text("studio.repoNoHistory")); return 0; end
  self~openFile(self~newEdit(104)~getText~strip, ref)
  return 0
::method note private
  use strict arg text
  self~newStatic(115)~setText(text)


/* Strings (v0.55, the page's Strings panel): the design's languages and
   every key's text in each.  The languages are set as a list, the base
   first; a key's text is set in a language; a key of one's own added (for
   self~nls(key) in event code) or removed; a language exported to a file
   for a translator (<design>_<lang>.txt beside the design) and read back.
   The fields come first, each followed by its button, so Tab walks them. */
::class OodStringsDlg public subclass UserDialog
::method init
  expose studio
  use strict arg studio
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection                     -- (else execute's setData, after initDialog, empties the languages field)
  self~create(24, 16, 420, 270, .OodUi~text("strings.title"), "CENTER")
::method defineDialog
  self~createStaticText(-1, 6, 6, 60, 10, "", .OodUi~text("strings.langsLabel"))
  self~createEdit(101, 70, 5, 120, 12, "AUTOSCROLLH")
  self~createPushButton(102, 194, 4, 70, 14, "", .OodUi~text("strings.setLangs"), "onLanguages")
  self~createStaticText(-1, 6, 24, 60, 10, "", .OodUi~text("strings.key"))
  self~createEdit(103, 70, 23, 120, 12, "AUTOSCROLLH")
  self~createEdit(104, 194, 23, 160, 12, "AUTOSCROLLH")
  self~createPushButton(105, 358, 22, 56, 14, "", .OodUi~text("strings.setText"), "onSet")
  self~createComboBox(106, 70, 40, 60, 60, "LIST VSCROLL")
  self~createStaticText(-1, 6, 42, 60, 10, "", .OodUi~text("strings.inLang"))
  self~createPushButton(107, 194, 39, 70, 14, "", .OodUi~text("strings.addKey"), "onAddKey")
  self~createPushButton(108, 268, 39, 70, 14, "", .OodUi~text("strings.removeKey"), "onRemoveKey")
  self~createListBox(100, 6, 58, 408, 150, "VSCROLL NOTIFY")
  self~createPushButton(109, 6, 212, 90, 14, "", .OodUi~text("strings.export"), "onExport")
  self~createPushButton(110, 100, 212, 90, 14, "", .OodUi~text("strings.import"), "onImport")
  self~createStaticText(111, 6, 232, 408, 18, "", "")
  self~createPushButton(IDCANCEL, 354, 250, 60, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose studio
  self~connectListBoxEvent(100, "SELCHANGE", "onPick")
  self~newEdit(101)~setText(studio~design~languages~makeString("L", " "))
  self~fill
::method d private
  expose studio
  return studio~design
::method fill private                      -- the table, a row a key; the language list for setting texts
  expose rows langs
  lines = self~d~stringLines~makeArray("0a"x)
  langs = lines[1]~makeArray("09"x)
  langs~delete(1)
  cb = self~newComboBox(106)
  had = cb~selected
  cb~deleteAll
  do l over langs; if l \== "" then cb~add(l); end
  if langs~items > 0 then do
    i = langs~index(had)
    if i == .nil then i = langs~items     -- the newest language, where the work is
    cb~selectIndex(i)
  end
  lb = self~newListBox(100)
  lb~deleteAll
  rows = .array~new
  do i = 2 to lines~items
    if lines[i] == "" then iterate
    f = lines[i]~makeArray("09"x)
    rows~append(f)
    t = f[1]":"
    do j = 2 to f~items - 1
      v = f[j]; if v == "" then v = "-"
      t = t v
      if j < f~items - 1 then t = t "|"
    end
    lb~add(t)
  end
::method onPick unguarded
  expose rows langs
  i = self~newListBox(100)~selectedIndex
  if i < 1 | i > rows~items then return 0
  self~newEdit(103)~setText(rows[i][1])
  j = self~newComboBox(106)~selectedIndex
  if j >= 1 then self~newEdit(104)~setText(rows[i][j + 1])
  return 0
::method lang private
  expose langs
  j = self~newComboBox(106)~selectedIndex
  if j < 1 | j > langs~items then return ""
  return langs[j]
::method onLanguages unguarded
  expose studio
  signal on syntax name refused
  self~d~setLanguages(self~newEdit(101)~getText~space)
  signal off syntax
  studio~designChanged
  self~fill
  self~note(.OodUi~text("strings.langsSet", self~d~languages~makeString("L", " ")))
  self~focusControl(103)                    -- the key next
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method onSet unguarded
  expose studio
  key = self~newEdit(103)~getText~strip; lang = self~lang
  if key == "" | lang == "" then do; self~note(.OodUi~text("strings.keyAndLang")); return 0; end
  signal on syntax name refused
  self~d~setString(lang, key, self~newEdit(104)~getText)
  signal off syntax
  studio~designChanged
  self~fill
  self~note(.OodUi~text("strings.set", key, lang))
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method onAddKey unguarded
  expose studio
  key = self~newEdit(103)~getText~strip
  signal on syntax name refused
  self~d~addString(key, self~newEdit(104)~getText)
  signal off syntax
  studio~designChanged
  self~fill
  self~note(.OodUi~text("strings.keyAdded", key))
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method onRemoveKey unguarded
  expose studio
  key = self~newEdit(103)~getText~strip
  signal on syntax name refused
  self~d~removeString(key)
  signal off syntax
  studio~designChanged
  self~fill
  self~note(.OodUi~text("strings.keyRemoved", key))
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method fileFor private                   -- <design>_<lang>.txt, beside the design (or here, when it has no file)
  expose studio
  use strict arg lang
  name = self~d~getProp("form", "name")"_"lang".txt"
  if studio~path == "" then return name
  return filespec("location", studio~path) || name
::method onExport unguarded
  lang = self~lang
  if lang == "" then do; self~note(.OodUi~text("strings.keyAndLang")); return 0; end
  f = self~fileFor(lang)
  signal on syntax name refused
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(self~d~exportLanguage(lang)); s~close
  signal off syntax
  self~note(.OodUi~text("strings.exportedTo", f))
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method onImport unguarded
  expose studio
  lang = self~lang
  if lang == "" then do; self~note(.OodUi~text("strings.keyAndLang")); return 0; end
  f = self~fileFor(lang)
  if \SysFileExists(f) then do; self~note(.OodUi~text("strings.noFile", f)); return 0; end
  signal on syntax name refused
  s = .stream~new(f); s~open("READ"); t = s~charIn(1, s~chars); s~close
  r = self~d~importLanguage(lang, t)
  signal off syntax
  studio~designChanged
  self~fill
  self~note(r~changeStr("0a"x, "  "))
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method note private
  use strict arg text
  self~newStatic(111)~setText(text)

/* Insert a block (the page's palette) or change one (v0.56): the block's code, from
   the palette's kinds or typed.  chosen is "" when closed without it. */
::class OodBlockDlg public subclass UserDialog
::constant PALETTE "say|say ""text""|assign|name = value|if|if condition then do;  nop;end|if ... else|if condition then do;  nop;end;else do;  nop;end|do ... to|do i = 1 to 10;  nop;end|do ... over|do item over collection;  nop;end|do while|do while condition;  nop;end|select|select;  when condition then nop;  otherwise nop;end|call|call routineName|self~method|self~methodName|return|return|leave|leave|nop|nop|do ... catch|do;  nop;catch co = syntax;  say co~message;end|do ... finally|do;  nop;catch co = syntax;  say co~message;finally;  nop;end"
::attribute chosen get                       -- (set by ok, which runs while execute holds the guard: not through the guarded setter)
::method init
  expose block header kinds texts chosen
  use strict arg block, header = .nil
  chosen = ""
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection                     -- (else execute's setData, after initDialog, empties the code field)
  kinds = .array~new; texts = .array~new
  p = self~PALETTE~makeArray("|")
  do i = 1 to p~items by 2
    kinds~append(p[i]); texts~append(p[i + 1]~changeStr(";", "0a"x))
  end
  if header == .nil then title = .OodUi~text("blocks.title")
  else title = .OodUi~text("blocks.change", block)
  self~create(30, 20, 300, 170, title, "CENTER")
::method defineDialog
  expose block header
  self~createEdit(102, 6, 18, 288, 96, "MULTILINE WANTRETURN VSCROLL")    -- first: it has the focus
  self~createStaticText(-1, 6, 6, 120, 10, "", .OodUi~text("blocks.text"))
  if header == .nil then do
    self~createStaticText(-1, 6, 120, 40, 10, "", .OodUi~text("blocks.kind"))
    self~createComboBox(101, 50, 118, 120, 120, "LIST VSCROLL")
    if block > 0 then note = .OodUi~text("blocks.after", block)
    else note = .OodUi~text("blocks.atEnd")
    self~createStaticText(103, 6, 136, 288, 10, "", note)
    self~createPushButton(IDOK, 172, 150, 60, 14, "DEFAULT", .OodUi~text("blocks.insert"))
  end
  else self~createPushButton(IDOK, 172, 150, 60, 14, "DEFAULT", .OodUi~text("blocks.changeBtn"))
  self~createPushButton(IDCANCEL, 236, 150, 58, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose header kinds texts
  if header == .nil then do
    self~newEdit(102)~setText(texts[1]~changeStr("0a"x, "0d0a"x))
    cb = self~newComboBox(101)
    do k over kinds; cb~add(k); end
    cb~selectIndex(1)
    self~connectComboBoxEvent(101, "SELENDOK", "onKind")
  end
  else do
    e = self~newEdit(102)
    e~setText(header)
    e~select(header~length + 1, header~length + 1)   -- the caret at its end
  end
::method onKind unguarded
  expose texts
  i = self~newComboBox(101)~selectedIndex
  if i >= 1 & i <= texts~items then self~newEdit(102)~setText(texts[i]~changeStr("0a"x, "0d0a"x))
  return 0
::method ok unguarded
  expose chosen
  chosen = self~newEdit(102)~getText~changeStr("0d0a"x, "0a"x)~strip("T", "0a"x)
  return self~ok:super

/* Libraries from providers (v0.56): the page's Libraries panel.  A provider, its
   libraries (found by a word), a library's details; Install puts it, with what
   its ::requires reach, in lib/ beside the design; Use also adds its ::requires. */
::class OodLibrariesDlg public subclass UserDialog
::method init
  expose studio shelf pids libIds
  use strict arg studio, shelf
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  pids = .array~new; libIds = .array~new
  self~create(20, 14, 420, 278, .OodUi~text("libs.title"), "CENTER")
::method defineDialog
  self~createStaticText(-1, 6, 7, 50, 10, "", .OodUi~text("libs.provider"))
  self~createComboBox(100, 58, 5, 200, 80, "LIST VSCROLL")
  self~createEdit(101, 264, 5, 90, 12, "AUTOSCROLLH")
  self~createPushButton(102, 358, 4, 56, 14, "", .OodUi~text("libs.find"), "onFind")
  self~createListBox(103, 6, 22, 200, 196, "VSCROLL NOTIFY")
  self~createEdit(104, 212, 22, 202, 92, "MULTILINE READONLY VSCROLL")
  self~createStaticText(-1, 212, 118, 202, 10, "", .OodUi~text("libs.file"))
  self~createListBox(111, 212, 130, 202, 88, "VSCROLL")      -- the file to install, the library's main one chosen (v0.83)
  self~createPushButton(105, 6, 222, 90, 14, "", .OodUi~text("libs.install"), "onInstall")
  self~createPushButton(106, 100, 222, 110, 14, "", .OodUi~text("libs.use"), "onUse")
  self~createPushButton(108, 254, 222, 160, 14, "", .OodUi~text("libs.refresh"), "onRefresh")
  self~createStaticText(-1, 6, 242, 80, 10, "", .OodUi~text("libs.repoLabel"))
  self~createEdit(109, 88, 240, 160, 12, "AUTOSCROLLH")
  self~createPushButton(110, 254, 239, 160, 14, "", .OodUi~text("libs.addRepo"), "onAddRepo")
  self~createStaticText(107, 6, 258, 340, 16, "", "")
  self~createPushButton(IDCANCEL, 354, 258, 60, 14, "", .OodUi~text("btn.close"))
::method initDialog
  self~fillProviders(1)
  self~connectComboBoxEvent(100, "SELENDOK", "onFind")
  self~connectListBoxEvent(103, "SELCHANGE", "onPick")
  self~onFind
::method fillProviders private              -- the shelf's providers, the one at index chosen
  expose shelf pids kinds
  use strict arg chosen
  cb = self~newComboBox(100)
  cb~deleteAll
  pids = .array~new; kinds = .array~new
  do l over shelf~providerLines~makeArray("0a"x)
    if l == "" then iterate
    parse var l id "09"x kind "09"x title
    pids~append(id); kinds~append(kind); cb~add(title)
  end
  if pids~items > 0 then cb~selectIndex(min(chosen, pids~items))
::method onRefresh unguarded                 -- the page's discovery: every library in the repository's tree (one GitHub request)
  expose shelf pids kinds
  i = self~newComboBox(100)~selectedIndex
  if i < 1 | i > pids~items then return 0
  if kinds[i] \== "github" then do; self~note(.OodUi~text("libs.notGitHub", pids[i])); return 0; end
  signal on syntax name refused
  n = shelf~provider(pids[i])~refreshFromGitHub
  signal off syntax
  self~onFind
  self~note(.OodUi~text("libs.refreshed", n, pids[i]))
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method onAddRepo unguarded                 -- another GitHub repository as a provider: owner/repo[@branch]
  expose shelf pids
  t = self~newEdit(109)~getText~strip
  parse var t owner "/" repo "@" branch
  if owner == "" | repo == "" | owner~verify(" ") \= 0 | repo~pos("/") > 0 then do
    self~note(.OodUi~text("libs.repoBad")); return 0
  end
  if branch == "" then branch = "main"
  id = owner"/"repo
  signal on syntax name refused
  if shelf~providerLines~caselessPos(id || "09"x) = 0 then
    shelf~register(.OxGitHubProvider~new(id, id, owner, repo, branch))
  signal off syntax
  self~fillProviders(pids~items + 1)
  do i = 1 to pids~items
    if pids[i]~caselessEquals(id) then self~newComboBox(100)~selectIndex(i)
  end
  self~note(.OodUi~text("libs.repoAdded", id))
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method note private
  use strict arg text
  self~newStatic(107)~setText(text)
::method pid private
  expose pids
  i = self~newComboBox(100)~selectedIndex
  if i < 1 | i > pids~items then return ""
  return pids[i]
::method onFind unguarded                    -- the provider's libraries, those holding the word
  expose shelf libIds
  lb = self~newListBox(103)
  lb~deleteAll
  libIds = .array~new
  signal on syntax name refused
  text = shelf~catalogueLines(self~pid, self~newEdit(101)~getText~strip)
  signal off syntax
  do l over text~makeArray("0a"x)
    if l == "" then iterate
    parse var l id "09"x name "09"x version "09"x files "09"x .
    libIds~append(id)
    t = name
    if version \== "" then t = t version
    lb~add(t "("files")")
  end
  if libIds~items > 0 then do
    lb~selectIndex(1)                        -- the first, chosen (and shown: Qt tells SELCHANGE for it later)
    self~onPick
  end
  else self~newEdit(104)~setText("")
  self~note(.OodUi~text("libs.found", libIds~items))
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method chosenLib private
  expose libIds
  i = self~newListBox(103)~selectedIndex
  if i < 1 | i > libIds~items then return ""
  return libIds[i]
::method onPick unguarded
  expose shelf files
  files = .array~new
  lb = self~newListBox(111); lb~deleteAll
  id = self~chosenLib
  if id == "" then return 0
  signal on syntax name refused
  out = .array~new; main = ""; dir = ""
  do l over shelf~details(id)~makeArray("0a"x)
    parse var l k "09"x v
    if k == "" then iterate
    if k == "main" then main = v
    if k == "dir" then dir = v
    if k == "file" then files~append(v)
    else out~append(k":" v)
  end
  self~newEdit(104)~setText(out~makeString("L", "0d0a"x))
  do f over files                          -- shown from the library's folder on
    if dir \== "" & f~pos(dir"/") = 1 then f = f~substr(dir~length + 2)
    lb~add(f)
  end
  at = files~index(main)
  if at == .nil then at = 1
  if files~items > 0 then lb~selectIndex(at)
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0
::method installChosen private               -- the chosen file of the chosen library installed: its path, or "" (and why)
  expose shelf files
  id = self~chosenLib
  if id == "" then do; self~note(.OodUi~text("libs.none")); return ""; end
  signal on syntax name refused
  i = self~newListBox(111)~selectedIndex
  if i >= 1 & i <= files~items then return shelf~install(id, files[i])
  return shelf~install(id)
refused:
  self~note(dlgRefusal(condition("O")))
  return ""
::method onInstall unguarded
  path = self~installChosen
  if path \== "" then self~note(.OodUi~text("libs.installed", path))
  return 0
::method onUse unguarded
  expose studio
  path = self~installChosen
  if path == "" then return 0
  signal on syntax name refused
  req = studio~useLibrary(path)
  self~note(.OodUi~text("libs.used", path~substr(path~lastPos("/") + 1), req))
  return 0
refused:
  self~note(dlgRefusal(condition("O")))
  return 0

/* Data map (v0.57): every component's endpoint -- what flows over it, where
   it goes, how it is protected -- and whether the form's residency and the
   TLS rule let the program be made (docs/PREPACKAGED.md). */
::class OodDataMapDlg public subclass UserDialog
::method init
  expose design
  use strict arg design
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  self~create(24, 16, 440, 210, .OodUi~text("datamap.title"), "CENTER")
::method defineDialog
  self~createStaticText(101, 6, 6, 428, 10, "", "")
  self~createListBox(102, 6, 20, 428, 150, "VSCROLL HSCROLL")
  self~createStaticText(103, 6, 174, 340, 20, "", "")
  self~createPushButton(IDCANCEL, 374, 190, 60, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose design
  self~newStatic(101)~setText(.OodUi~text("datamap.residency", design~getProp("form", "residency")))
  lb = self~newListBox(102)
  rows = design~dataMap
  bad = 0
  do r over rows
    verdict = .OodUi~text("datamap.ok")
    if r["PROBLEM"] \== "" then do; verdict = .OodUi~text("datamap.refused", r["PROBLEM"]); bad += 1; end
    res = r["RESIDENCY"]
    if res == "" then res = "?"
    lb~add(.OodUi~text("datamap.row", r["COMPONENT"], r["KIND"], r["ENDPOINT"], res, r["PROTECTION"], verdict) "--" r["FLOWS"])
  end
  if rows~items = 0 then self~newStatic(103)~setText(.OodUi~text("datamap.none"))
  else self~newStatic(103)~setText(.OodUi~text("datamap.summary", rows~items, bad))

/* Code layout (v0.63, OodLayout.cls): the layouts there are, the chosen
   one's rules, and whose it is to be: the person's own (Use it for me), or
   the project's (Use it for this project).  A layout of one's own is a copy
   of a shipped one in ~/.ood-layouts, changed in any editor: it is offered
   here with the rest.  The host (the studio) answers project and
   layoutChanged. */
::class OodLayoutDlg public subclass UserDialog
::method init
  expose host layouts
  use strict arg host
  layouts = .OodLayout~available
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  self~create(24, 16, 400, 220, .OodUi~text("layout.title"), "CENTER")
::method defineDialog
  self~createStaticText(101, 6, 6, 388, 10, "", "")
  self~createListBox(102, 6, 20, 150, 170, "VSCROLL NOTIFY")
  self~createEdit(103, 162, 20, 232, 170, "MULTILINE READONLY VSCROLL HSCROLL")
  self~createPushButton(104, 6, 196, 90, 14, "", .OodUi~text("layout.mine"), "onMine")
  self~createPushButton(105, 100, 196, 110, 14, "", .OodUi~text("layout.project"), "onProject")
  self~createPushButton(IDCANCEL, 334, 196, 60, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose host layouts
  lb = self~newListBox(102)
  do a over layouts; lb~add(a[2] "(" || a[1] || ")"); end
  self~connectListBoxEvent(102, "SELCHANGE", "onChosen")
  self~showWhich
  if layouts~items > 0 then do
    lb~selectIndex(1)
    self~onChosen
  end
::method showWhich private
  expose host
  ch = .OodLayout~chosen(host~project)
  self~newStatic(101)~setText(.OodUi~text("layout.which", ch[1]~name, .OodUi~text("layout.from." || ch[2]~lower)))
::method chosen private                    -- the layout chosen in the list: .array(id, name, file), or .nil
  expose layouts
  i = self~newListBox(102)~selectedIndex
  if i < 1 | i > layouts~items then return .nil
  return layouts[i]
::method onChosen unguarded
  a = self~chosen
  if a == .nil then return 0
  t = .OodLayout~fromFile(a[3])~lines
  self~newEdit(103)~setText(t~changeStr("0a"x, "0d0a"x))
  return 0
::method onMine unguarded
  expose host
  a = self~chosen
  if a == .nil then return 0
  f = .OodLayout~chooseMine(a[1])
  self~showWhich
  host~layoutChanged(.OodUi~text("layout.chosenMine", a[2], f))
  return 0
::method onProject unguarded
  expose host
  a = self~chosen
  if a == .nil then return 0
  host~project~layout = a[1]
  host~project~dirty = .true
  self~showWhich
  host~layoutChanged(.OodUi~text("layout.chosenProject", a[2]))
  return 0
::requires "OodLayout.cls"
