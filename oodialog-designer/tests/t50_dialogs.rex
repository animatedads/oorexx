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

/* t50_dialogs.rex -- a rule for every dialog of the designer: one that fills
   an entry field, a check box or a radio button (or chooses in a list) in
   initDialog turns ooDialog's
   automatic data detection off.  (Else execute's setData, which runs after
   initDialog, empties what was filled.)
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
parse source . . me                        -- (the package's folder: the one above this program's)
root = filespec("location", me)".."
bad = 0; n = 0
places = oodFolderPlaces(root"/src", "*.cls")~~appendAll(oodFolderPlaces(root"/plugins", "*.cls"))
do p over places                          -- by its clauses, so that it does not matter how the file is laid out
  name = ""; off = .false; fills = 0; method = ""; dialog = .false
  src = oodSourceOf("rexx", p~text); words = .array~new
  do i = 1 to src~key~items + 1
    k = ";"; if i <= src~key~items then k = src~key[i]
    if k \== ";" then do; words~append(k); iterate; end
    s = ""; do w over words; s = s || w~substr(1 + (w~left(1) == "+"))~substr(2); end
    if words~items > 1 then if words[1]~right(2) == "::" then do
      d = words[2]~substr(2)~lower
      if wordPos(d, "class routine requires") > 0 then do
        call classEnds
        name = ""; if words~items > 2 then name = words[3]~substr(2)
        dialog = d == "class" & s~caselessPos("subclass") > 0 & (s~caselessPos("Dialog") > 0 | s~caselessPos("Window") > 0)
      end
      else if d == "method" & words~items > 2 then method = words[3]~substr(2)~lower
      words~empty; iterate
    end
    if s~caselessPos("noAutoDetection") > 0 then off = .true
    if method == "initdialog" then do
      if s~caselessPos("newEdit(") > 0 & s~caselessPos("~setText(") > 0 then fills += 1
      if (s~caselessPos("newCheckBox(") > 0 | s~caselessPos("newRadioButton(") > 0) & s~caselessPos("~check") > 0 then fills += 1
      if s~caselessPos("~selectIndex(") > 0 then fills += 1
    end
    words~empty
  end
  call classEnds
end
if bad = 0 then say "  ok   none of" n "dialogs loses what initDialog fills in"
say "t50_dialogs:" (1 - (bad > 0)) "of 1 checks passed"
return bad > 0
classEnds:
  if dialog then do
    n += 1
    if fills > 0 & \off then do; bad += 1; say "  FAIL" p~label":" name "fills" fills "control(s) in initDialog and leaves automatic detection on"; end
  end
  off = .false; fills = 0; method = ""; dialog = .false
  return
::requires "OodFindFiles.cls"
