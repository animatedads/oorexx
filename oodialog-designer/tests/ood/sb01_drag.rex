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
/* sb01_drag.rex -- (v0.104) a split bar goes as far as the pointer: dragged 60 pixels in
   several moves, and back 20, in a page as in Qt (found by the Qt6 chat, REQ-00018533).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
d = .BarDlg~new
d~execute("SHOWTOP")
say "right:" d~went[1] "left:" d~went[2]
return 0
::class BarDlg subclass UserDialog inherit OodSurfaceHost OodSplitterHost
::attribute went
::method init
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection; self~went = .array~new
  self~create(30, 30, 240, 120, "Bar", "CENTER")
::method defineDialog
  self~createListBox(100, 0, 0, 10, 10, "")
  self~defineSplitBar(120, "bar")
  self~createListBox(101, 0, 0, 10, 10, "")
  self~createPushButton(102, 0, 0, 30, 10, "", "mark")       -- (places are counted from it)
  self~createPushButton(IDOK, 200, 104, 36, 12, "DEFAULT", "Done")
::method initDialog
  expose split at splitter
  a = .OodSplitPane~new("a"); a~fill(self~newListBox(100), 1)
  b = .OodSplitPane~new("b"); b~fill(self~newListBox(101), 1)
  split = .OodSplit~new("V", a, b, 168, 120); split~keep = "FIRST"
  splitter = .OodSplitter~new(split); splitter~listener = self; splitter~margins = "0 20 0 30"
  self~attachSplitter(splitter)
  at = split~barRect[1]
::method splitMoved unguarded
  expose split at
  use arg splitter, moved
  self~went~append(split~barRect[1] - at); at = split~barRect[1]
::requires "ooDialog.cls"
::requires "OodSplitter.cls"
::requires "OodSurfaceDlg.cls"
