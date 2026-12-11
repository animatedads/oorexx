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

/* people.rex -- the "People" example: a dialog bound to one object over five
   tables (oorexx_mapped_objects).  The Person of data/People.cls comes from
   ent.per, its phone from ent.per_ext, its addresses from ent.addr through
   ent.per_addr, its employer from ent.com.  The employer is chosen in a
   combo box; addresses are added and removed, and the selected one edited
   in the fields under the list.  OK saves it all in one
   transaction; a refusal is shown and the dialog stays open.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx people.rex [out.rex]                                         */
parse arg outFile
d = .peopleDesign~build
if outFile \= "" then do
  st = .stream~new(outFile~strip)
  st~open("write replace")
  st~charOut(d~generate)
  st~close
  say "people: wrote" outFile~strip
end
return d

::requires "OodDesigner.cls"

::class peopleDesign public
::method build class
  d = .OodDesign~new("People")
  d~setProp("form", "title", "A person")
  d~setProp("form", "w", 230)
  d~setProp("form", "h", 182)
  d~setProp("form", "object", "Person")
  d~setProp("form", "objectfile", "People.cls")
  d~setProp("form", "objectkey", "1")
  d~setProp("form", "databases", "ent=ent")
  call label d, "lblName", 8, 10, "Name"
  call field d, "txtName", 60, 8, "name"
  call label d, "lblPhone", 8, 26, "Phone"
  call field d, "txtPhone", 60, 24, "phone"
  call label d, "lblEmployer", 8, 42, "Employer"
  n = d~addControl("COMBOBOX", 60, 40)
  d~setProp(n, "name", "cboEmployer")
  d~setGeometry("cboEmployer", 60, 40, 120, 60)
  d~setProp("cboEmployer", "bind", "employer:name")
  n = d~addControl("CHECKBOX", 60, 56)
  d~setProp(n, "name", "chkActive")
  d~setProp("chkActive", "text", "Active")
  d~setProp("chkActive", "bind", "active")
  n = d~addControl("LISTVIEW", 8, 72)
  d~setProp(n, "name", "lvAddresses")
  d~setGeometry("lvAddresses", 8, 72, 214, 48)
  d~setProp("lvAddresses", "columns", "Street:120|Town:80")
  d~setProp("lvAddresses", "opts", "REPORT SHOWSELALWAYS SINGLESEL")
  d~setProp("lvAddresses", "exstyles", "FULLROWSELECT GRIDLINES")
  d~setProp("lvAddresses", "bind", "addresses:street,town")
  call label d, "lblStreet", 8, 126, "Street"
  call field d, "txtStreet", 60, 124, "@lvAddresses.street"
  d~setGeometry("txtStreet", 60, 124, 104, 12)
  call label d, "lblTown", 8, 142, "Town"
  call field d, "txtTown", 60, 140, "@lvAddresses.town"
  d~setGeometry("txtTown", 60, 140, 104, 12)
  call button d, "btnAddAddress", 170, 124, "Add", "add:lvAddresses"
  call button d, "btnRemoveAddress", 170, 140, "Remove", "remove:lvAddresses"
  n = d~addControl("PUSHBUTTON", 112, 160)
  d~setProp(n, "name", "btnOk")
  d~setGeometry("btnOk", 112, 160, 52, 14)
  d~setProp("btnOk", "text", "Save")
  d~setProp("btnOk", "role", "OK")
  n = d~addControl("PUSHBUTTON", 170, 160)
  d~setProp(n, "name", "btnCancel")
  d~setGeometry("btnCancel", 170, 160, 52, 14)
  d~setProp("btnCancel", "text", "Cancel")
  d~setProp("btnCancel", "role", "CANCEL")
  d~setEventCode("form", "SAVED", "say ""saved:"" self~object~name ""("" || self~object~phone || "")""" || "0a"x || -
    "say ""employer:"" oodValueOf(self~object, ""employer.name"")" || "0a"x || -
    "do a over self~object~addresses" || "0a"x || "  say ""address:"" a~street ""/"" a~town" || "0a"x || "end")
  return d

::routine label
  use arg d, name, x, y, text
  n = d~addControl("STATIC", x, y)
  d~setProp(n, "name", name)
  d~setGeometry(name, x, y, 48, 10)
  d~setProp(name, "text", text)
  return

::routine button
  use arg d, name, x, y, text, bind
  n = d~addControl("PUSHBUTTON", x, y)
  d~setProp(n, "name", name)
  d~setGeometry(name, x, y, 52, 12)
  d~setProp(name, "text", text)
  d~setProp(name, "bind", bind)
  return

::routine field
  use arg d, name, x, y, attr
  n = d~addControl("EDIT", x, y)
  d~setProp(n, "name", name)
  d~setGeometry(name, x, y, 120, 12)
  d~setProp(name, "text", "")
  d~setProp(name, "bind", attr)
  return
