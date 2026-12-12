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
::requires "OodUi.cls"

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
