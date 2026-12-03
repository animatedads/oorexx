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

/* gadgets.rex -- the "Tree view, track bar, date picker" example.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx gadgets.rex [out.rex]                                        */
parse arg outFile
d = .gadgetsDesign~build
if outFile \= "" then do
  st = .stream~new(outFile~strip)
  st~open("write replace")
  st~charOut(d~generate)
  st~close
  say "gadgets: wrote" outFile~strip
end
return d

::requires "OodDesigner.cls"

::class gadgetsDesign public
::method build class
  d = .OodDesign~new("Gadgets")
  d~setProp("form", "title", "Tree view, track bar, date picker")
  d~setProp("form", "w", 220)
  d~setProp("form", "h", 120)
  n = d~addControl("TREEVIEW", 8, 8)
  d~setProp(n, "name", "tvRexx")
  d~setGeometry("tvRexx", 8, 8, 96, 86)
  d~setProp("tvRexx", "nodes", "ooRexx|.Interpreter|.Extensions|..ooDialog|..RxSock|..BSF4ooRexx|Classic Rexx|.Regina")
  n = d~addControl("TRACKBAR", 112, 8)
  d~setProp(n, "name", "trkLevel")
  d~setGeometry("trkLevel", 112, 8, 100, 16)
  d~setProp("trkLevel", "max", 50)
  d~setProp("trkLevel", "pos", 30)
  n = d~addControl("PUSHBUTTON", 112, 28)
  d~setProp(n, "name", "btnRead")
  d~setGeometry("btnRead", 112, 28, 100, 14)
  d~setProp("btnRead", "text", "&Read the level")
  n = d~addControl("DATETIME", 112, 50)
  d~setProp(n, "name", "dtpWhen")
  d~setGeometry("dtpWhen", 112, 50, 100, 12)
  n = d~addControl("STATIC", 112, 70)
  d~setProp(n, "name", "lblOut")
  d~setGeometry("lblOut", 112, 70, 100, 24)
  d~setProp("lblOut", "text", "")
  n = d~addControl("PUSHBUTTON", 156, 100)
  d~setProp(n, "name", "btnClose")
  d~setGeometry("btnClose", 156, 100, 56, 14)
  d~setProp("btnClose", "text", "Close")
  d~setProp("btnClose", "role", "CANCEL")
  d~setEventCode("tvRexx", "SELCHANGED", -
    'use arg id, old, oldData, new, newData, action, tree'   || "0a"x || -
    'self~lblOut~setText("Node:" tree~itemText(new))')
  d~setEventCode("btnRead", "CLICKED", 'self~lblOut~setText("Level:" self~trkLevel~pos)')
  d~setEventCode("dtpWhen", "DATETIMECHANGE", -
    'use arg dt'                                              || "0a"x || -
    'self~lblOut~setText("Date:" dt~isoDate~left(10))')
  return d
