/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.                */
/* All rights reserved.                                                       */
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
/* Neither the name of Rexx Language Association nor the names                */
/* of its contributors may be used to endorse or promote products             */
/* derived from this software without specific prior written permission.      */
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
/* t47_dropfiles: files dropped from the desktop, the proposed upstream connectDropFiles
   (RFE to the RexxLA developers, 11 Dec 2026).  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   As the Windows check (oodialog-designer upstream/dropfiles_check.rex): connected in init, before
   the dialog exists; a drop on the edit (id 100, Edit), on the list box with two files (id 101,
   ListBox), on the dialog's empty space (id 0, .nil), over a hidden control (skipped: id 0).  An
   edit must not take the drop as text.  The point is checked to be inside the dialog; names
   only, since full paths and pixels differ between renderers.

   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .DropDlg~new
if d~initCode \= 0 then do
  say "t47: the dialog could not be created"
  return 1
end
d~execute("SHOWTOP")
say "t47 ended"
return 0

::requires "ooDialog.cls"

::class DropDlg subclass UserDialog
::method init
  forward class (super) continue
  if \self~hasMethod("CONNECTDROPFILES") then do
    say "t47: no connectDropFiles"
    self~initCode = 1
    return
  end
  self~connectDropFiles
  self~create(30, 30, 260, 170, "Drop files here", "CENTER")
::method defineDialog
  self~createEdit(100, 10, 10, 240, 40, "MULTILINE")
  self~createListBox(101, 10, 56, 240, 60)
  self~createStaticText(102, 10, 125, 100, 20, "HIDDEN", "hidden")
  self~createStaticText(103, 10, 150, 160, 10, , "drop files")
  self~createPushButton(IDOK, 195, 150, 55, 14, "DEFAULT", "OK")
::method onDropFiles
  use arg files, point, id, control
  cls = ".nil"
  if control \== .nil then cls = control~class~id
  names = ""
  do f over files
    names = names filespec("name", f)
  end
  inside = point~x >= 0 & point~y >= 0
  say "drop:" files~items "file(s) on id" id "("cls"), point inside" inside":"names
  lb = self~newListBox(101)
  do f over files
    lb~add(filespec("name", f))
  end
  self~newStatic(103)~setText("dropped" lb~items)
::method ok
  say "edit holds:" "["self~newEdit(100)~getText"]"
  return self~ok:super
