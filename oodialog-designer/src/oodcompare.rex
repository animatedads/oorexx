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
                                                       three folders: into is asked for, or given here
   Without a window:
     -patch           a unified diff on the output
     -report FILE     an HTML page
     -parts           by classes, methods, functions, paragraphs: which are changed,
                      renamed, moved, or only on one side (-all: every one)
     -design          two forms made with the designer: control by control
     -window          with -design: in its window, where a difference can be taken over
     -list            two folders, or three: what differs; two archives or documents: which parts
     -text [FILE]     the text of one document (.pdf .docx .odt .pptx .odp; .xlsx .ods: its sheets; .zip: what
                      is in it); of two: what differs.  -patch and -report take it by themselves
     -merge           the merged text to into (else: the output); no window
                      three folders: into is needed; conflicts go in with git's marks
     -table           two tables (CSV, TSV) cell by cell; two workbooks: each sheet
                      three (mine theirs base [into]): merged by their key; where both changed a cell
                      mine stays, and it is named
     -key NAMES       with -table: the columns that say which row is which, "id" or "id,day"
                      (else: guessed); "" the rows in their order
     -numbers         with -table: 1.50 is 1.5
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
     git config diff.ood.textconv 'rexx oodcompare.rex -text'     (.gitattributes: *.docx diff=ood)
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
signal on syntax name failed
args = .syscargs
o = .OodCompareOptions~new
names = .array~new; do_ = "WINDOW"; to = ""; every = .false; window = .false; key = .nil; numbers = .false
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
    when "-table" then do_ = "TABLE"
    when "-text" then do_ = "TEXT"
    when "-key" then do; i += 1; key = args[i]; end
    when "-numbers" then numbers = .true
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
if do_ == "TEXT" & names~items = 1 then do       -- (v0.108) a document's text, for git's textconv and for pipes
  if \SysFileExists(names[1]) then exit wrong("not there:" names[1])
  call charout , textOf(oodReadFile(names[1]))
  exit 0
end
if names~items < 2 then exit wrong("two files or two folders are needed (-h says more)")
do n over names~section(1, min(3, names~items)); if \SysFileExists(n) then exit wrong("not there:" n); end
if o~check \== "" then exit wrong(o~check)
folders = .File~new(names[1])~isDirectory
if folders \= .File~new(names[2])~isDirectory then exit wrong("a file and a folder cannot be compared")
if folders & wordPos(do_, "PATCH REPORT PARTS DESIGN TABLE") > 0 then exit wrong("folders: the window, -list or -merge")
if names~items > 2 then if .File~new(names[3])~isDirectory \= folders then exit wrong("the base is a file and they are folders, or the other way round")
select case do_
  when "LIST" then do
    if \folders then do
      p = .context~package~loadPackage("OodPdf.cls"); k = p~findRoutine("oodHolds"); h = p~findRoutine("oodHolder")
      a = oodReadFile(names[1]); b = oodReadFile(names[2])
      if \k~call(a) | \k~call(b) then exit wrong("-list is for folders, archives and documents")
      c = p~findClass("OodArchiveCompare")~new(h~call(a), h~call(b))
      do e over c~entries; if e[2] \== "SAME" then say e[2]~left(9) e[1]; end
      exit c~count("SAME") \= c~entries~items
    end
    if names~items > 2 then do
      p = .context~package~loadPackage("OodFolderMerge.cls")
      m = p~findClass("OodFolderMerge")~new(names[3], names[1], names[2])
      do e over m~entries; if e~state \== "SAME" then say e~state~left(9) e~name "(" || (e~mine e~theirs)~space || ")"; end
      exit m~count("SAME") \= m~entries~items
    end
    f = .OodFolderCompare~new(names[1], names[2], o)
    do e over f~entries; if e[2] \== "SAME" then say e[2]~left(9) e[1]; end
    exit f~count("SAME") + f~count("LAYOUT") \= f~entries~items
  end
  when "MERGE" then do
    if names~items < 3 then exit wrong("a merge needs mine, theirs and base")
    if folders then do
      if names~items < 4 then exit wrong("the merge of folders needs mine, theirs, base and into")
      p = .context~package~loadPackage("OodFolderMerge.cls")
      m = p~findClass("OodFolderMerge")~new(names[3], names[1], names[2])
      r = m~write(names[4], .true)
      if r[1] \== "" then exit wrong(r[1])
      do e over m~undecided; say "CONFLICT " e~name "(" || (e~mine e~theirs)~space || ")"; end
      do n over r[3]; say "not deleted:" n; end
      do n over r[4]; say "not written:" n; end
      if r[4]~items > 0 then exit 2
      exit m~undecided~items > 0
    end
    m = .OodMerge3~new(oodReadFile(names[3]), oodReadFile(names[1]), oodReadFile(names[2]), o~forFile(names[1]))
    t = m~text(names[1], names[2])
    if names~items > 3 then do; if \put(names[4], t) then exit wrong("not written:" names[4]); end
    else call charout , t
    exit m~conflicts~items > 0
  end
  when "TABLE" then do
    if names~items > 2 then do            -- (v0.109) mine theirs base [into]
      p = .context~package~loadPackage("OodTableMerge.cls"); x = p~findClass("OodTableOptions")~new
      if key \== .nil then x~keys = key~makeArray(",")
      m = p~findClass("OodTableMerge3")~new(oodReadFile(names[3]), oodReadFile(names[1]), oodReadFile(names[2]), x)
      if m~refuses \== "" then exit wrong(m~refuses)
      do e over m~undecided
        t = "CONFLICT" e~key e~column
        if e~key \== "" & e~column \== "" then t = t": mine" '"'e~mine'"' "theirs" '"'e~theirs'"'
        if names~items > 3 then say t; else .error~say(t)
      end
      if names~items > 3 then do; if \put(names[4], m~text) then exit wrong("not written:" names[4]); end
      else call charout , m~text
      exit m~undecided~items > 0
    end
    p = .context~package~loadPackage("OodTableCompare.cls")
    t = p~findClass("OodTable"); x = p~findClass("OodTableOptions")~new
    x~numbers = numbers; x~ignoreCase = o~ignoreCase; x~ignoreBlanks = o~ignoreBlanks \== ""
    if key \== .nil then do
      if key~strip == "" then x~inOrder = .true
      else x~keys = key~makeArray(",")
    end
    a = oodReadFile(names[1]); b = oodReadFile(names[2])
    k = .context~package~loadPackage("OodArchive.cls")~findClass("OodArchive")
    if k~is(a) & k~is(b) then do          -- (v0.108) workbooks
      a = k~new(a); b = k~new(b); same = .true
      if a~kind \== "SHEETS" | b~kind \== "SHEETS" then exit wrong("-table is for tables and workbooks")
      do n over a~sheetNames
        if \b~sheetNames~hasItem(n) then do; say "- ["n"]"; same = .false; iterate; end
        c = p~findClass("OodTableCompare")~new(t~new(a~sheet(n)), t~new(b~sheet(n)), x)
        say "["n"]"; do l over c~report; say l; end
        same = same & c~isEqual
      end
      do n over b~sheetNames; if \a~sheetNames~hasItem(n) then do; say "+ ["n"]"; same = .false; end; end
      exit \same
    end
    c = p~findClass("OodTableCompare")~new(t~new(a), t~new(b), x)
    do l over c~report; say l; end
    exit \c~isEqual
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
  when "TEXT" then do                     -- (two of them: as -patch, which takes a document's text anyway)
    a = textOf(oodReadFile(names[1])); b = textOf(oodReadFile(names[2]))
    c = .OodCompare~new(a, b, o)
    if \c~same then call charout , c~patch(names[1], names[2])
    exit \c~same
  end
  when "PATCH", "REPORT" then do
    a = oodReadFile(names[1]); b = oodReadFile(names[2])
    if a \== b then do                     -- (v0.108) of a document its text, of an archive what is in it
      x = a; y = b; a = textOf(a, .true); b = textOf(b, .true)
      if a == b then do; say "the files" names[1] "and" names[2] "differ, their text does not (-list says where)"; exit 1; end
    end
    if oodIsBinary(a) | oodIsBinary(b) then do
      if a == b then exit 0
      if do_ == "PATCH" then do; say "the files" names[1] "and" names[2] "differ (no text)"; exit 1; end
      p = .context~package~loadPackage("OodByteDiff.cls"); q = .context~package~loadPackage("OodBytes.cls")~findClass("OodBytes")
      r = p~findRoutine("oodByteSides")~call(q~new(a), q~new(b))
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
textOf: procedure                         -- always: what cannot be read stays as it is, and that is said
  use strict arg bytes, always = .false
  p = .context~package~loadPackage("OodPdf.cls")
  if \p~findRoutine("oodHolds")~call(bytes) then return bytes
  if always then signal on syntax name unread
  return p~findRoutine("oodHolder")~call(bytes)~asText
unread:
  c = condition("O"); t = c~message; if c~additional \== .nil then if c~additional~items > 0 then t = c~additional[1]
  .error~say("oodcompare: not read as an archive:" t)
  return bytes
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
