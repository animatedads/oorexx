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

/* LogonPlugin.cls -- the plugin "logon": the logon panel component
   (logon-component.txt, its runtime OodLogonComponent.cls) and its builder,
   the dialog that sets where a logon is checked:
     source    a users file beside the program, or a directory (LDAP)
     users     the users file (tools/oodusers.rex makes its lines)
     endpoint  ldaps://host:636 (or ldap://... with plain=test), for LDAP
     dn        the DN template, %u for the user
     residency where the directory is (UK, EU, ...; LOCAL for this computer)
     tries     refusals before the panel shuts
   No secret is set here: the user types the password when the program runs.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                          */

::requires "OodPlugins.cls"
::requires "OodComponents.cls"
::requires "ooDialog.cls"

::class LogonPlugin public subclass OodPlugin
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
::method builder                          -- the builder of a placed logon panel: a dialog to execute
  use strict arg studio, name
  return .OodLogonBuilder~new(studio, name)

::class OodLogonBuilder public subclass UserDialog
::method init
  expose studio name
  use strict arg studio, name
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  self~create(30, 20, 300, 178, lgT("title", name), "CENTER")
::method defineDialog
  self~createStaticText(-1, 8, 10, 90, 10, "", lgT("source"))
  self~createComboBox(101, 100, 8, 190, 60, "LIST")
  self~createStaticText(-1, 8, 28, 90, 10, "", lgT("users"))
  self~createEdit(102, 100, 26, 190, 12, "AUTOSCROLLH")
  self~createStaticText(-1, 8, 46, 90, 10, "", lgT("endpoint"))
  self~createEdit(103, 100, 44, 190, 12, "AUTOSCROLLH")
  self~createStaticText(-1, 8, 64, 90, 10, "", lgT("dn"))
  self~createEdit(104, 100, 62, 190, 12, "AUTOSCROLLH")
  self~createStaticText(-1, 8, 82, 90, 10, "", lgT("residency"))
  self~createEdit(105, 100, 80, 60, 12, "UPPER")
  self~createCheckBox(106, 170, 81, 120, 10, "", lgT("plain"))
  self~createStaticText(-1, 8, 100, 90, 10, "", lgT("tries"))
  self~createEdit(107, 100, 98, 30, 12, "NUMBER")
  self~createStaticText(108, 8, 118, 284, 30, "", lgT("note"))
  self~createPushButton(IDOK, 170, 156, 60, 14, "DEFAULT", lgT("ok"))
  self~createPushButton(IDCANCEL, 234, 156, 58, 14, "", lgT("cancel"))
::method initDialog
  expose studio name
  st = oodSettings(studio~design~getProp(name, "settings"))
  cb = self~newComboBox(101)
  cb~add(lgT("source.file")); cb~add(lgT("source.ldap"))
  if oodAt(st, "SOURCE")~caselessEquals("ldap") then cb~selectIndex(2)
  else cb~selectIndex(1)
  self~newEdit(102)~setText(oodAt(st, "USERS"))
  ep = oodAt(st, "ENDPOINT")
  if ep~left(5) == "file:" then ep = ""
  self~newEdit(103)~setText(ep)
  self~newEdit(104)~setText(oodAt(st, "DN"))
  self~newEdit(105)~setText(oodAt(st, "RESIDENCY"))
  if oodAt(st, "PLAIN")~caselessEquals("test") then self~newCheckBox(106)~check
  self~newEdit(107)~setText(oodAt(st, "TRIES"))
::method ok unguarded                     -- the settings into the design; refused, the dialog stays
  expose studio name
  d = studio~design
  text = d~getProp(name, "settings")
  ldap = (self~newComboBox(101)~selectedIndex = 2)
  users = self~newEdit(102)~getText~strip
  ep = self~newEdit(103)~getText~strip
  if ldap then do
    if ep == "" then return self~refuse(lgT("err.endpoint"))
    text = oodSettingsAdd(text, "source", "ldap")
    text = oodSettingsAdd(text, "endpoint", ep)
  end
  else do
    if users == "" then users = "users.txt"
    text = oodSettingsAdd(text, "source", "file")
    text = oodSettingsAdd(text, "endpoint", "file:"users)
  end
  text = oodSettingsAdd(text, "users", users)
  text = oodSettingsAdd(text, "dn", self~newEdit(104)~getText~strip)
  res = self~newEdit(105)~getText~strip~upper
  if \ldap then res = "LOCAL"
  text = oodSettingsAdd(text, "residency", res)
  if self~newCheckBox(106)~checked then text = oodSettingsAdd(text, "plain", "test")
  else text = oodSettingsAdd(text, "plain", "")
  n = self~newEdit(107)~getText~strip
  if \datatype(n, "W") then n = 3
  text = oodSettingsAdd(text, "tries", max(1, n))
  why = oodEndpointProblem(oodAt(oodSettings(text), "ENDPOINT"), res, d~getProp("form", "residency"), oodAt(oodSettings(text), "PLAIN"))
  if why \== "" then return self~refuse(why)
  signal on syntax name refused
  d~setProp(name, "settings", text)
  signal off syntax
  studio~componentChanged(name)
  return self~ok:super
refused:
  return self~refuse(condition("O")~message)
::method refuse private
  use strict arg why
  self~newStatic(108)~setText(why)
  return 0

::routine lgT                             -- the builder's texts, in the designer's language
  use strict arg key, a1 = ""
  lang = "en"
  if .OodUi~current~isA(.OodUi) then lang = .OodUi~current~nlsLanguage~left(2)
  t = .nil
  do l over .resources~lgTexts
    parse var l k "=" v
    k = k~strip
    if k~caselessEquals(lang"."key) then t = v~strip
    if t == .nil, k~caselessEquals("en."key) then t = v~strip
  end
  if t == .nil then return key
  return t~changeStr("%1", a1)

::resource lgTexts
en.title = Logon panel %1
de.title = Anmeldefeld %1
en.source = Checked against
de.source = Geprüft gegen
en.source.file = a users file (development, demonstrations)
de.source.file = eine Benutzerdatei (Entwicklung, Vorführung)
en.source.ldap = a directory (LDAP)
de.source.ldap = ein Verzeichnis (LDAP)
en.users = Users file
de.users = Benutzerdatei
en.endpoint = Directory
de.endpoint = Verzeichnis
en.dn = DN template (%u: the user)
de.dn = DN-Vorlage (%u: der Benutzer)
en.residency = The directory is in
de.residency = Das Verzeichnis liegt in
en.plain = plain, for a test only
de.plain = unverschlüsselt, nur zum Test
en.tries = Refusals before it shuts
de.tries = Ablehnungen bis zum Schließen
en.note = The password is typed when the program runs and never kept. A directory is reached by ldaps://host:636 unless it is on this computer.
de.note = Das Kennwort wird beim Lauf eingegeben und nie behalten. Ein Verzeichnis wird über ldaps://host:636 erreicht, außer es liegt auf diesem Rechner.
en.err.endpoint = Give the directory: ldaps://host:636
de.err.endpoint = Das Verzeichnis angeben: ldaps://host:636
en.ok = OK
de.ok = OK
en.cancel = Cancel
de.cancel = Abbrechen
::END
