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
/* re07_tools.rex -- the programmer's tools in a real dialog: a block of
   columns, several carets, folds, a macro, Go to line, by the keys.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
dlg = .ToolsDemo~new
dlg~execute("SHOWTOP")
return 0
::requires "ooDialog.cls"
::requires "OodRichEditDlg.cls"
::requires "OodEditRexx.cls"
::class ToolsDemo subclass UserDialog inherit OodRichEditHost
::method cancel unguarded
  if self~richEditTookEscape then return 0
  forward class (super)
::method init
  forward class (super) continue
  self~create(10, 10, 320, 170, "OodRichEdit: the tools", "CENTER")
::method defineDialog
  self~defineRichEdit(100, 101, 5, 5, 310, 135, "code", 102, 103)
  self~createPushButton(IDOK, 250, 150, 60, 14, "DEFAULT", "OK")
::method initDialog
  expose code
  code = self~richEdit(100, 101, 102, 103)
  code~lang = .OodRexxLanguage~new
  code~showFolds = .true
  nl = "0a"x
  code~setText("alpha = 1" || nl || "beta = 2" || nl || "gamma = 3" || nl || "::method one" || nl || "  return alpha" || nl || "::method two" || nl || "  return alpha" || nl)
  code~proxy~focus
::method ok
  expose code
  do l over code~buffer~lines; say "|" || l; end
  say "folds:" code~folds~items "carets:" code~extra~items + 1
  return self~ok:super
