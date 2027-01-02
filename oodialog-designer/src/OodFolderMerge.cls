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

/* OodFolderMerge.cls -- three folders: base, mine and theirs; what each side did to every file,
   what is merged by itself and what a person decides, and the result written.
     m = .OodFolderMerge~new(base, mine, theirs)
     m~entries                              -- OodMergeEntry: name, state, take ...
     m~undecided~items
     m~write(into)                          -- .array~of("" or why not, files written, .array of names left, .array of names not written)
   into: a folder that is new or empty, or mine itself.  Nothing is ever deleted: in mine itself a
   file that should go stays, and its name is among those left.
   Design: docs/COMPARE.md ("Three folders").  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

::class OodMergeEntry public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-02"
::attribute name get                      -- with / between folders
::attribute state get                     -- SAME, MINE, THEIRS (only that side changed it), MERGED (both, in different places), CONFLICT
::attribute mine get                      -- what mine did: "", CHANGED, ADDED, DELETED
::attribute theirs get
::attribute take                          -- what goes into the result: MINE, THEIRS, TEXT, or "": not decided
::attribute text                          -- with TEXT: the merged text
::attribute binary get
::method init
  expose name state mine theirs take text binary
  use strict arg name, state, mine, theirs, take, text = "", binary = .false
::method gone                             -- is the result no file?
  expose mine theirs take
  if take == "MINE" then return mine == "DELETED" | (mine == "" & theirs == "ADDED")
  if take == "THEIRS" then return theirs == "DELETED" | (theirs == "" & mine == "ADDED")
  return .false

::class OodFolderMerge public
::attribute base get
::attribute mine get
::attribute theirs get
::attribute entries get
::method init
  expose base mine theirs entries options files
  use strict arg base, mine, theirs, options = .nil
  sep = .File~separator
  base = base~strip("T", sep); mine = mine~strip("T", sep); theirs = theirs~strip("T", sep)
  files = .directory~new
  files["B"] = .OodFolderCompare~filesIn(base); files["M"] = .OodFolderCompare~filesIn(mine); files["T"] = .OodFolderCompare~filesIn(theirs)
  names = .set~new
  do s over .array~of("B", "M", "T"); do n over files[s]~allIndexes; names~put(n); end; end
  entries = .array~new
  do n over names~allItems~sort; entries~append(self~look(n)); end
::method did private                      -- what a side did to a file
  expose base files
  use strict arg n, side, root
  inBase = files["B"]~hasIndex(n); here = files[side]~hasIndex(n)
  if \here then do; if inBase then return "DELETED"; return ""; end
  if \inBase then return "ADDED"
  if same(base, files["B"][n], root, files[side][n], n) then return ""
  return "CHANGED"
::method look private
  expose base mine theirs files options
  use strict arg n
  m = self~did(n, "M", mine); t = self~did(n, "T", theirs)
  if m == "" & t == "" then return .OodMergeEntry~new(n, "SAME", "", "", "MINE")
  if t == "" then return .OodMergeEntry~new(n, "MINE", m, "", "MINE")
  if m == "" then return .OodMergeEntry~new(n, "THEIRS", "", t, "THEIRS")
  if m == "DELETED" & t == "DELETED" then return .OodMergeEntry~new(n, "SAME", m, t, "MINE")
  if m == "DELETED" | t == "DELETED" then return .OodMergeEntry~new(n, "CONFLICT", m, t, "")
  if same(mine, files["M"][n], theirs, files["T"][n], n) then return .OodMergeEntry~new(n, "SAME", m, t, "MINE")
  old = ""; if files["B"]~hasIndex(n) then old = self~read("BASE", n)
  a = self~read("MINE", n); b = self~read("THEIRS", n)
  if oodIsBinary(a) | oodIsBinary(b) | oodIsBinary(old) then return .OodMergeEntry~new(n, "CONFLICT", m, t, "", , .true)
  x = self~merger(n, old, a, b)
  if x~conflicts~items > 0 then return .OodMergeEntry~new(n, "CONFLICT", m, t, "")
  return .OodMergeEntry~new(n, "MERGED", m, t, "TEXT", x~text("", ""))
::method merger private
  expose options
  use strict arg n, old, a, b
  o = .nil; if options \== .nil then o = options~forFile(n, a)
  if o == .nil then return .OodMerge3~new(lf(old), lf(a), lf(b))
  return .OodMerge3~new(lf(old), lf(a), lf(b), o)
::method marked                           -- a conflict's text with git's marks; "": it has none (bytes, or one side deleted it)
  expose mine theirs
  use strict arg e
  if e~binary | e~mine == "DELETED" | e~theirs == "DELETED" then return ""
  old = ""; if self~has("BASE", e~name) then old = self~read("BASE", e~name)
  return self~merger(e~name, old, self~read("MINE", e~name), self~read("THEIRS", e~name))~text(mine, theirs)
::method has
  expose files
  use strict arg side, n
  return files[side~left(1)]~hasIndex(n)
::method path                             -- side: BASE, MINE, THEIRS
  expose base mine theirs
  use strict arg side, n
  select case side~left(1)
    when "B" then root = base
    when "M" then root = mine
    otherwise root = theirs
  end
  return root || .File~separator || n~translate(.File~separator, "/")
::method read
  use strict arg side, n
  return oodReadFile(self~path(side, n))
::method undecided
  expose entries
  out = .array~new
  do e over entries; if e~take == "" then out~append(e); end
  return out
::method count
  expose entries
  use strict arg state
  n = 0; do e over entries; if e~state == state then n += 1; end
  return n
/* ---- the result ---- */
::method refuses                          -- "" or why it cannot be written there
  expose base mine theirs
  use strict arg into
  if into == "" then return .OodUi~text("fm.noInto")
  here = .File~new(into)~absolutePath
  if here == .File~new(mine)~absolutePath then return ""
  do f over .array~of(base, mine, theirs)
    p = .File~new(f)~absolutePath
    if here == p | here~startsWith(p || .File~separator) then return .OodUi~text("fm.notThere", into)
  end
  f = .File~new(into)
  if \f~exists then return ""
  if \f~isDirectory then return .OodUi~text("fm.noFolder", into)
  if f~listFiles~items > 0 then return .OodUi~text("fm.notEmpty", into)
  return ""
::method write
  expose mine entries
  use strict arg into, marks = .false     -- marks: conflicts not decided go in with git's marks (mine, where there are none)
  none = .array~new
  into = into~strip("T", .File~separator)
  why = self~refuses(into)
  if why \== "" then return .array~of(why, 0, none, none)
  if \marks & self~undecided~items > 0 then return .array~of(.OodUi~text("fm.undecided", self~undecided~items), 0, none, none)
  inPlace = .File~new(into)~absolutePath == .File~new(mine)~absolutePath
  n = 0; left = .array~new; bad = .array~new
  do e over entries
    take = e~take; text = e~text
    if take == "" then do
      text = self~marked(e); take = "TEXT"
      if text == "" then do; take = "MINE"; if e~mine == "DELETED" then take = "THEIRS"; end
    end
    if e~take \== "" then if e~gone then do
      if inPlace then if self~has("MINE", e~name) then left~append(e~name)
      iterate
    end
    if take == "MINE" & \self~has("MINE", e~name) then iterate   -- (both deleted it)
    if inPlace & take == "MINE" then iterate
    if \put(self, e, take, text, into) then bad~append(e~name)
    else n += 1
  end
  return .array~of("", n, left, bad)

::routine put
  use strict arg merge, e, take, text, into
  signal on syntax name unwritten
  signal on notready name unwritten
  to = into || .File~separator || e~name~translate(.File~separator, "/")
  .File~new(filespec("location", to))~makeDirs
  if take \== "TEXT" then return SysFileCopy(merge~path(take, e~name), to) = 0
  if merge~has("MINE", e~name) then if merge~read("MINE", e~name)~pos("0d0a"x) > 0 then text = text~changeStr("0a"x, "0d0a"x)
  s = .stream~new(to)
  if s~open("WRITE REPLACE")~left(5) \== "READY" then return .false
  s~charOut(text); s~close
  return .true
unwritten:
  return .false
::routine same                            -- byte for byte
  use strict arg a, la, b, lb, n
  if la \= lb then return .false
  sep = .File~separator; n = n~translate(sep, "/")
  return oodReadFile(a || sep || n) == oodReadFile(b || sep || n)
::routine lf
  use strict arg t
  return t~changeStr("0d0a"x, "0a"x)

::requires "OodUi.cls"
::requires "OodCompare.cls"
