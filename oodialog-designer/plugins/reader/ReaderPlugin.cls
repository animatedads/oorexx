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

/* ReaderPlugin.cls -- the plugin "reader": the evidence reader component
   (reader-component.txt, its runtime OodReaderComponent.cls) and its builder,
   the dialog that sets what reads the document:
     engine     the SLAM reader on this computer, or a model command
     slam       the SLAM reader's package (oorexx_slam_bostoncrab_v0.61)
     command    the model command (e.g. claude -p), given the question on
                standard input
     endpoint   where the command sends it (https://api.example.com)
     residency  where that endpoint is (UK, EU, US, ...)
   The SLAM reader's endpoint is local:boston-crab, LOCAL.  No secret is set
   here: a model command keeps its own credentials.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                          */

::requires "OodPlugins.cls"
::requires "OodComponents.cls"
::requires "ooDialog.cls"

::class ReaderPlugin public subclass OodPlugin
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-13"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-13"
::method resources
  return .resources
::method provides
  return "component"
::method builder
  use strict arg studio, name
  return .OodReaderBuilder~new(studio, name)

::class OodReaderBuilder public subclass UserDialog
::method init
  expose studio name
  use strict arg studio, name
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  self~create(30, 20, 320, 170, rdT("title", name), "CENTER")
::method defineDialog
  self~createStaticText(-1, 8, 10, 90, 10, "", rdT("engine"))
  self~createComboBox(101, 100, 8, 210, 60, "LIST")
  self~createStaticText(-1, 8, 28, 90, 10, "", rdT("slam"))
  self~createEdit(102, 100, 26, 210, 12, "AUTOSCROLLH")
  self~createStaticText(-1, 8, 46, 90, 10, "", rdT("command"))
  self~createEdit(103, 100, 44, 210, 12, "AUTOSCROLLH")
  self~createStaticText(-1, 8, 64, 90, 10, "", rdT("endpoint"))
  self~createEdit(104, 100, 62, 210, 12, "AUTOSCROLLH")
  self~createStaticText(-1, 8, 82, 90, 10, "", rdT("residency"))
  self~createEdit(105, 100, 80, 60, 12, "UPPER")
  self~createStaticText(106, 8, 100, 302, 46, "", rdT("note"))
  self~createPushButton(IDOK, 190, 150, 60, 14, "DEFAULT", rdT("ok"))
  self~createPushButton(IDCANCEL, 254, 150, 58, 14, "", rdT("cancel"))
::method initDialog
  expose studio name
  st = oodSettings(studio~design~getProp(name, "settings"))
  cb = self~newComboBox(101)
  cb~add(rdT("engine.slam")); cb~add(rdT("engine.command"))
  if oodAt(st, "ENGINE")~caselessEquals("command") then cb~selectIndex(2)
  else cb~selectIndex(1)
  self~newEdit(102)~setText(oodAt(st, "SLAM"))
  self~newEdit(103)~setText(oodAt(st, "COMMAND"))
  ep = oodAt(st, "ENDPOINT")
  if ep~left(6) == "local:" then ep = ""
  self~newEdit(104)~setText(ep)
  self~newEdit(105)~setText(oodAt(st, "RESIDENCY"))
::method ok unguarded
  expose studio name
  d = studio~design
  text = d~getProp(name, "settings")
  byCommand = (self~newComboBox(101)~selectedIndex = 2)
  slam = self~newEdit(102)~getText~strip
  if slam == "" then slam = "oorexx_slam_bostoncrab_v0.61"
  cmd = self~newEdit(103)~getText~strip
  ep = self~newEdit(104)~getText~strip
  res = self~newEdit(105)~getText~strip~upper
  if byCommand then do
    if cmd == "" then return self~refuse(rdT("err.command"))
    if ep == "" | res == "" then return self~refuse(rdT("err.endpoint"))
    text = oodSettingsAdd(text, "engine", "command")
  end
  else do
    ep = "local:boston-crab"; res = "LOCAL"
    text = oodSettingsAdd(text, "engine", "slam")
  end
  why = oodEndpointProblem(ep, res, d~getProp("form", "residency"))
  if why \== "" then return self~refuse(why)
  text = oodSettingsAdd(text, "slam", slam)
  text = oodSettingsAdd(text, "command", cmd)
  text = oodSettingsAdd(text, "endpoint", ep)
  text = oodSettingsAdd(text, "residency", res)
  signal on syntax name refused
  d~setProp(name, "settings", text)
  signal off syntax
  studio~componentChanged(name)
  return self~ok:super
refused:
  return self~refuse(condition("O")~message)
::method refuse private
  use strict arg why
  self~newStatic(106)~setText(why)
  return 0

::routine rdT
  use strict arg key, a1 = ""
  lang = "en"
  if .OodUi~current~isA(.OodUi) then lang = .OodUi~current~nlsLanguage~left(2)
  t = .nil
  do l over .resources~rdTexts
    parse var l k "=" v
    k = k~strip
    if k~caselessEquals(lang"."key) then t = v~strip
    if t == .nil, k~caselessEquals("en."key) then t = v~strip
  end
  if t == .nil then return key
  return t~changeStr("%1", a1)

::resource rdTexts
en.title = Evidence reader %1
de.title = Beweisleser %1
en.engine = Read by
de.engine = Gelesen von
en.engine.slam = the SLAM reader, on this computer
de.engine.slam = dem SLAM-Leser, auf diesem Rechner
en.engine.command = a model command (its endpoint declared)
de.engine.command = einem Modellbefehl (sein Endpunkt angegeben)
en.slam = SLAM reader package
de.slam = Paket des SLAM-Lesers
en.command = Model command
de.command = Modellbefehl
en.endpoint = It sends to
de.endpoint = Er sendet an
en.residency = That endpoint is in
de.residency = Dieser Endpunkt liegt in
en.note = The SLAM reader answers only what the document supports, and otherwise says CANNOT TELL; nothing leaves this computer. A model command sends the document and question to its endpoint: give where that is, and the form's residency decides.
de.note = Der SLAM-Leser beantwortet nur, was das Dokument stützt, und sagt sonst CANNOT TELL; nichts verlässt diesen Rechner. Ein Modellbefehl sendet Dokument und Frage an seinen Endpunkt: angeben, wo er liegt; der Datenstandort des Formulars entscheidet.
en.err.command = Give the model command (for example: claude -p)
de.err.command = Den Modellbefehl angeben (zum Beispiel: claude -p)
en.err.endpoint = Give the command's endpoint and where it is (https://api.example.com, US)
de.err.endpoint = Den Endpunkt des Befehls angeben und wo er liegt (https://api.example.com, US)
en.ok = OK
de.ok = OK
en.cancel = Cancel
de.cancel = Abbrechen
::END
