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

/* MainframePlugin.cls -- the plugin "mainframe": the mainframe screen
   component (mainframe-component.txt, its runtime OodMainframeComponent.cls) and
   its builder, the dialog that sets where the screens come from and what is
   read from them:
     endpoint   tn3270s://host:992, host:23 (plain=test), scripted:<file>
     residency  where the host is (UK, EU, ...; LOCAL for this computer)
     signon     a logon panel on the form, whose user signs on
     navigate   the sign-on steps (wait:TEXT|field:1=%u|field:2=%p|enter)
     fields     the screen map: NAME@row,column,length ...
   Each mapped field gets a label and a value on the form (role field.NAME),
   placed under the component's members; a field no longer mapped loses its
   two.  No secret is set here.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                          */

::requires "OodPlugins.cls"
::requires "OodComponents.cls"
::requires "OodMainframeMap.cls"
::requires "ooDialog.cls"

::class MainframePlugin public subclass OodPlugin
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::method resources
  return .resources
::method provides
  return "component"
::method builder
  use strict arg studio, name
  return .OodMainframeBuilder~new(studio, name)
::method mapFields class                  -- (OodMainframeMap.cls: without ooDialog, so a test reaches it)
  forward to (.OodMainframeMap)

::class OodMainframeBuilder public subclass UserDialog
::method init
  expose studio name
  use strict arg studio, name
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  self~create(30, 20, 320, 200, mfT("title", name), "CENTER")
::method defineDialog
  self~createStaticText(-1, 8, 10, 90, 10, "", mfT("endpoint"))
  self~createEdit(101, 100, 8, 210, 12, "AUTOSCROLLH")
  self~createStaticText(-1, 8, 28, 90, 10, "", mfT("residency"))
  self~createEdit(102, 100, 26, 60, 12, "UPPER")
  self~createCheckBox(103, 170, 27, 140, 10, "", mfT("plain"))
  self~createStaticText(-1, 8, 46, 90, 10, "", mfT("signon"))
  self~createComboBox(104, 100, 44, 120, 60, "LIST")
  self~createStaticText(-1, 8, 64, 90, 10, "", mfT("navigate"))
  self~createEdit(105, 100, 62, 210, 12, "AUTOSCROLLH")
  self~createStaticText(-1, 8, 82, 90, 10, "", mfT("fields"))
  self~createEdit(106, 100, 80, 210, 12, "AUTOSCROLLH")
  self~createStaticText(107, 8, 100, 302, 70, "", mfT("note"))
  self~createPushButton(IDOK, 190, 178, 60, 14, "DEFAULT", mfT("ok"))
  self~createPushButton(IDCANCEL, 254, 178, 58, 14, "", mfT("cancel"))
::method initDialog
  expose studio name panels
  d = studio~design
  st = oodSettings(d~getProp(name, "settings"))
  self~newEdit(101)~setText(oodAt(st, "ENDPOINT"))
  self~newEdit(102)~setText(oodAt(st, "RESIDENCY"))
  if oodAt(st, "PLAIN")~caselessEquals("test") then self~newCheckBox(103)~check
  cb = self~newComboBox(104)
  panels = .array~of("")
  cb~add(mfT("signon.none"))
  do c over d~components
    if c~prop("component") == "logon" then do; panels~append(c~name); cb~add(c~name); end
  end
  i = panels~index(oodAt(st, "SIGNON"))
  if i == .nil then i = 1
  if oodAt(st, "SIGNON") == "", panels~items == 2 then i = 2   -- the form's one logon panel, offered
  cb~selectIndex(i)
  self~newEdit(105)~setText(oodAt(st, "NAVIGATE"))
  self~newEdit(106)~setText(oodAt(st, "FIELDS"))
::method ok unguarded
  expose studio name panels
  d = studio~design
  text = d~getProp(name, "settings")
  ep = self~newEdit(101)~getText~strip
  if ep == "" then return self~refuse(mfT("err.endpoint"))
  res = self~newEdit(102)~getText~strip~upper
  sch = oodEndpointScheme(ep)
  if sch == "scripted" | sch == "file" then res = "LOCAL"
  plain = ""
  if self~newCheckBox(103)~checked then plain = "test"
  why = oodEndpointProblem(ep, res, d~getProp("form", "residency"), plain)
  if why \== "" then return self~refuse(why)
  fields = self~newEdit(106)~getText~space
  do spec over fields~makeArray(" ")
    parse var spec fname "@" row "," col "," len
    if \oodIsSymbol(fname) | \datatype(row, "W") | \datatype(col, "W") | \datatype(len, "W") then
      return self~refuse(mfT("err.field", spec))
  end
  i = self~newComboBox(104)~selectedIndex
  signon = ""
  if i > 1 & i <= panels~items then signon = panels[i]
  text = oodSettingsAdd(text, "endpoint", ep)
  text = oodSettingsAdd(text, "residency", res)
  text = oodSettingsAdd(text, "plain", plain)
  text = oodSettingsAdd(text, "signon", signon)
  text = oodSettingsAdd(text, "navigate", self~newEdit(105)~getText~strip)
  text = oodSettingsAdd(text, "fields", fields)
  signal on syntax name refused
  d~setProp(name, "settings", text)
  .OodMainframeMap~mapFields(d, name, fields)
  signal off syntax
  studio~componentChanged(name)
  return self~ok:super
refused:
  return self~refuse(condition("O")~message)
::method refuse private
  use strict arg why
  self~newStatic(107)~setText(why)
  return 0

::routine mfT
  use strict arg key, a1 = ""
  lang = "en"
  if .OodUi~current~isA(.OodUi) then lang = .OodUi~current~nlsLanguage~left(2)
  t = .nil
  do l over .resources~mfTexts
    parse var l k "=" v
    k = k~strip
    if k~caselessEquals(lang"."key) then t = v~strip
    if t == .nil, k~caselessEquals("en."key) then t = v~strip
  end
  if t == .nil then return key
  return t~changeStr("%1", a1)

::resource mfTexts
en.title = Mainframe screen %1
de.title = Großrechner-Bildschirm %1
en.endpoint = Host
de.endpoint = Host
en.residency = The host is in
de.residency = Der Host liegt in
en.plain = plain, for a test only
de.plain = unverschlüsselt, nur zum Test
en.signon = Signed on by
de.signon = Angemeldet durch
en.signon.none = (nobody: no sign-on)
de.signon.none = (niemand: keine Anmeldung)
en.navigate = Sign-on steps
de.navigate = Anmeldeschritte
en.fields = Screen map
de.fields = Bildschirmzuordnung
en.note = Host: tn3270s://host:992 (TLS), host:23 with plain for a test, or scripted:bank-screens.txt (recorded screens). Sign-on steps, a | apart: wait:TEXT, field:1=%u, field:2=%p, enter, pf:3. Screen map, a space apart: NAME@row,column,length (BALANCE@6,20,14): each gets a label and a value on the form.
de.note = Host: tn3270s://host:992 (TLS), host:23 unverschlüsselt zum Test, oder scripted:bank-screens.txt (aufgezeichnete Bildschirme). Anmeldeschritte, durch | getrennt: wait:TEXT, field:1=%u, field:2=%p, enter, pf:3. Bildschirmzuordnung, durch Leerzeichen getrennt: NAME@Zeile,Spalte,Länge (BALANCE@6,20,14): jeder bekommt eine Beschriftung und einen Wert auf dem Formular.
en.err.endpoint = Give the host: tn3270s://host:992, or scripted:<file>
de.err.endpoint = Den Host angeben: tn3270s://host:992, oder scripted:<Datei>
en.err.field = A screen map entry is NAME@row,column,length (not %1)
de.err.field = Ein Eintrag der Bildschirmzuordnung ist NAME@Zeile,Spalte,Länge (nicht %1)
en.ok = OK
de.ok = OK
en.cancel = Cancel
de.cancel = Abbrechen
::END
