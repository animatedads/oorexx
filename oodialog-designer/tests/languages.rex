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

/* languages.rex -- the Contacts example in English and German: its texts in
   ::RESOURCE strings.en and strings.de, an event string with %1.  Shared by
   tools/build.rex (site/examples/ContactsDE.rex) and tests/wincheck.rex.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx languages.rex [out.rex]                                       */
parse arg outFile
d = .contactsDeDesign~build
if outFile \= "" then do
  st = .stream~new(outFile~strip)
  st~open("write replace")
  st~charOut(d~generate)
  st~close
  say "languages: wrote" outFile~strip
end
return d

::requires "OodDesigner.cls"
::requires "views.rex"

::class contactsDeDesign public
::method build class
  d = .viewsDesign~build
  d~setProp("form", "name", "ContactsDE")
  d~setLanguages("en de")
  d~setString("de", "form.title", "Kontakte")
  d~setString("de", "tabMain.tabs", "Personen|Notizen")
  d~setString("de", "lvPeople.columns", "Name:80|Rolle:84|Seit:30")
  d~setString("de", "btnClose.text", "Schließen")
  d~setString("de", "mnuAdd.popup", "&Personen")
  d~setString("de", "mnuAdd.text", "Rexx-Person &hinzufügen")
  d~setString("de", "mnuExit.text", "&Beenden")
  d~setString("de", "mnuGrid.popup", "&Ansicht")
  d~setString("de", "mnuGrid.text", "&Gitterlinien")
  d~addString("msg.count", "%1 people")
  d~setString("de", "msg.count", "%1 Personen")
  d~setEventCode("mnuAdd", "CLICKED", -
    'self~lvPeople~addRow( , , "Rony Flatscher", "BSF4ooRexx", 2000)' || "0a"x || -
    'self~lblInfo~setText(self~nls("msg.count", self~lvPeople~items))')
  return d
