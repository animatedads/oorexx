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
/* oodcompare.rex -- compare and merge from the command line, with or
   without a window.
     rexx oodcompare.rex [options] left right          the window: two files, or two folders
     rexx oodcompare.rex [options] mine theirs base [into]   a merge; its result goes to into (else: mine)
   Without a window:
     -patch           a unified diff on the output
     -report FILE     an HTML page
     -parts           by classes, methods, functions, paragraphs: which are changed,
                      renamed, moved, or only on one side (-all: every one)
     -design          two forms made with the designer: control by control
     -window          with -design: in its window, where a difference can be taken over
     -list            two folders: what differs
     -merge           the merged text to into (else: the output); no window
   What counts:  -i the letters' case does not, -b how many blanks does not,
     -w blanks do not at all, -B empty lines do not, -columns 7-72,
     -starting S, -containing S, -ending S leave out such lines (each may be repeated)
     -code            compared as code: line breaks, indenting, blanks and, in
                      Rexx, case and quotes do not count
     -code=KIND       the same, read as rexx c java javascript css sql cobol jcl
                      python json xml or text (else: by the file's name)
     -nocomments      with -code: the comments do not count either
   The end's code: 0 the same (or merged), 1 different (or conflicts left), 2 an error.
   With git:
     git config difftool.ood.cmd 'rexx oodcompare.rex "$LOCAL" "$REMOTE"'
     git config mergetool.ood.cmd 'rexx oodcompare.rex "$LOCAL" "$REMOTE" "$BASE" "$MERGED"'
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
signal on syntax name failed
args = .syscargs
o = .OodCompareOptions~new
names = .array~new; do_ = "WINDOW"; to = ""; every = .false; window = .false
i = 1
do while i <= args~items
  a = args[i]
  select case a
    when "-patch" then do_ = "PATCH"
    when "-list" then do_ = "LIST"
    when "-parts" then do_ = "PARTS"
    when "-all" then every = .true
    when "-design" then do_ = "DESIGN"
    when "-window" then window = .true
    when "-merge" then do_ = "MERGE"
    when "-report" then do; do_ = "REPORT"; i += 1; to = args[i]; end
    when "-i" then o~ignoreCase = .true
    when "-b" then o~ignoreBlanks = "CHANGE"
    when "-w" then o~ignoreBlanks = "ALL"
    when "-B" then o~ignoreBlankLines = .true
    when "-code" then o~asCode = .true
    when "-nocomments" then do; o~asCode = .true; o~ignoreComments = .true; end
    when "-columns" then do; i += 1; o~columns = args[i]; end
    when "-starting" then do; i += 1; o~ignoreStarting~append(args[i]); end
    when "-containing" then do; i += 1; o~ignoreContaining~append(args[i]); end
    when "-ending" then do; i += 1; o~ignoreEnding~append(args[i]); end
    when "-h", "-help", "--help" then do
      do n = 39 while n <= sourceLine() & sourceLine(max(1, n - 1))~pos("Architecture:") = 0; say sourceLine(n)~changeStr("/* ", "")~strip("T"); end
      exit 0
    end
    otherwise do
      if a~left(6) == "-code=" then do; o~asCode = .true; o~codeKind = a~substr(7); i += 1; iterate; end
      if a~left(1) == "-" & a \== "-" then exit wrong("no such option:" a "(-h says which there are)")
      names~append(a)
    end
  end
  i += 1
end
if names~items < 2 then exit wrong("two files or two folders are needed (-h says more)")
do n over names~section(1, min(3, names~items)); if \SysFileExists(n) then exit wrong("not there:" n); end
if o~check \== "" then exit wrong(o~check)
folders = .File~new(names[1])~isDirectory
if folders \= .File~new(names[2])~isDirectory then exit wrong("a file and a folder cannot be compared")
if folders & wordPos(do_, "PATCH REPORT MERGE PARTS DESIGN") > 0 then exit wrong("folders: the window, or -list")
select case do_
  when "LIST" then do
    if \folders then exit wrong("-list is for folders")
    f = .OodFolderCompare~new(names[1], names[2], o)
    do e over f~entries; if e[2] \== "SAME" then say e[2]~left(9) e[1]; end
    exit f~count("SAME") + f~count("LAYOUT") \= f~entries~items
  end
  when "MERGE" then do
    if names~items < 3 then exit wrong("a merge needs mine, theirs and base")
    m = .OodMerge3~new(oodReadFile(names[3]), oodReadFile(names[1]), oodReadFile(names[2]), o~forFile(names[1]))
    t = m~text(names[1], names[2])
    if names~items > 3 then do; if \put(names[4], t) then exit wrong("not written:" names[4]); end
    else call charout , t
    exit m~conflicts~items > 0
  end
  when "PARTS" then do
    a = oodReadFile(names[1]); b = oodReadFile(names[2])
    if oodIsBinary(a) | oodIsBinary(b) then exit wrong("no text")
    kind = o~codeKind; if kind == "" then kind = oodSourceKind(names[1], a)
    c = .OodPartsCompare~new(a, b, o, kind)
    if c~entries~items = 0 & a \== b then exit wrong("no classes, methods or the like are known in this kind of text:" kind)
    do l over c~report(every); say l; end
    exit \c~same
  end
  when "DESIGN" then do                   -- (the designer's model is needed only now)
    if window then do
      p = .context~package~loadPackage("OodDesignCompareDlg.cls")
      k = .array~of(p~findClass("OodDesignFile")~new(names[1]), p~findClass("OodDesignFile")~new(names[2]))
      do i = 1 to 2; if k[i]~design == .nil then exit wrong("no form of the designer's:" names[i]); end
      p~findRoutine("oodCompareDesigns")~call(k[1]~design, k[2]~design, names[1], names[2], k[1], k[2])
      exit 0
    end
    p = .context~package~loadPackage("OodDesignCompare.cls")
    d = .array~new
    do i = 1 to 2; d~append(p~findClass("OodDesign")~fromSource(oodReadFile(names[i]))); end
    c = p~findClass("OodDesignCompare")~new(d[1], d[2])
    do l over c~report; say l; end
    exit \c~same
  end
  when "PATCH", "REPORT" then do
    a = oodReadFile(names[1]); b = oodReadFile(names[2])
    if oodIsBinary(a) | oodIsBinary(b) then do
      if a == b then exit 0
      if do_ == "PATCH" then do; say "the files" names[1] "and" names[2] "differ (no text)"; exit 1; end
      p = .context~package~loadPackage("OodByteDiff.cls"); call .context~package~loadPackage("OodBytes.cls")
      r = p~findRoutine("oodByteSides")~call(.OodBytes~new(a), .OodBytes~new(b))
      a = r[1]; b = r[2]; o~columns = "11-58"
    end
    c = .OodCompare~new(a, b, o~forFile(names[1], a))
    if do_ == "PATCH" then do
      if c~same then exit 0                -- (what the options leave out is no difference)
      call charout , c~patch(names[1], names[2])
    end
    else if \put(to, c~report(names[1], names[2])) then exit wrong("not written:" to)
    exit \c~same
  end
  otherwise do                            -- the window: ooDialog is needed only now
    p = .context~package~loadPackage("OodCompareDlg.cls")
    base = ""; into = names[1]
    if names~items > 2 then base = names[3]
    if names~items > 3 then into = names[4]
    r = p~findRoutine("oodCompareNames")
    why = r~call(names[1], names[2], base, o, into)
    if why \== "" then exit wrong(why)
    exit 0
  end
end
failed:
  c = condition("O")
  t = c~message; if t == .nil then t = c~errorText
  exit wrong(t)
wrong:
  .error~say("oodcompare:" arg(1))
  return 2
::routine put
  use strict arg f, t
  s = .stream~new(f)
  if s~open("WRITE REPLACE")~left(5) \== "READY" then return .false
  s~charOut(t); s~close
  return .true
::requires "OodCompare.cls"
::requires "OodCompareParts.cls"
