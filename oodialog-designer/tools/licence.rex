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

/* licence.rex -- put ooRexx's licence notice at the top of each of a
   package's own files, or check that it is there.  Written for the ooDialog
   Designer; the ooRexx Object Editor uses the same file (v0.27+).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx tools/licence.rex ROOT [check]
     Without "check": adds the notice to every file of the list below that
     does not have it yet, in that file's comment syntax, after a "#!" line
     or "<!doctype ...>" if there is one.  Run again, it changes nothing.
     With "check": changes nothing; says which files lack it.
   Exit: 0, or (check) the number of files without the notice.

   Which files: ROOT/licence.lst when there is one, else the designer's own
   list below.  licence.lst: one entry a line; "#" starts a comment.
     PATTERN            a SysFileTree pattern under ROOT, e.g. src's .cls files
     PATTERN recurse    the same, in the folders under it too
     - PATH             leave this file out (relative to ROOT)

   The licence is ooRexx's: the Common Public License v1.0 (CPLv1.0.txt,
   beside this package's README), with the text ooRexx's own files carry and
   the designer's copyright holder (Tom Dyer's decision, 2026-12-03).

   Not given the notice (their authors or their own licences decide):
     site/database-lab.css, site/database-lab.js and tools/database.rex
     (ChatGPT's Database Lab); programs the designer generates (tests/gen,
     the programs in tests/qt but make.rex, tests/wincheck.files, site/examples);
     vendor/, site/ood, the runtime and the plugins' estate files. */
-- from the command line one string; called as a routine (pkgcheck), two arguments
if arg() > 1 then use arg root, mode
else parse arg root mode .
root = root~strip
mode = mode~strip
if root == "" then do
  say "usage: rexx tools/licence.rex ROOT [check]"
  return 1
end
-- a full path: a relative root (".") left the file names it says cut short
-- and the files left out unmatched (v0.30)
root = qualify(root)~strip("T", "/")~strip("T", "\")
checkOnly = mode~caselessEquals("check")
files = .array~new
listFile = root"/licence.lst"
if SysIsFile(listFile) then do
  files = fromList(root, listFile)
  notOurs = files~notOurs
  files = files~files
  signal haveFiles
end
do pattern over .array~of("src/*.cls", "plugins/*.cls", "data/*.cls", "tests/*.rex", "tests/fixtures/*.mjs", -
                          "tools/*.rex", "tools/*.py", "tools/*.sh")
  opts = "FO"
  if pattern~left(8) == "plugins/" then opts = "FOS"       -- each plugin in a folder of its own
  call SysFileTree root"/"pattern, "f.", opts
  do i = 1 to f.0
    files~append(f.i)
  end
end
files~append(root"/tests/qt/make.rex")
-- site/ also holds what the build copies in (the runtime, the Object
-- Editor's panel, ooDialog/WASM): only the page's own files are named
do f over .array~of("designer.html", "designer.js", "designer.css", "graph.js", "oodnls.js", "plugins.js", "studio-work.js", "plugins.css", "components.js", "components.css", "project.js", "studio.html", "index.html")
  files~append(root"/site/"f)
end
notOurs = "site/database-lab.css site/database-lab.js tools/database.rex"
haveFiles:
missing = 0
added = 0
do file over files
  rel = file~substr(root~length + 2)~changeStr("\", "/")
  if wordpos(rel, notOurs) > 0 then iterate
  if rel~left(8) == "plugins/" & rel~right(4) \== ".cls" then iterate
  text = .stream~new(file)~charIn(1, .stream~new(file)~chars)
  -- marked: the copyright line in the notice at the top (this tool's own
  -- code holds the notice's words too, further down)
  if text~left(1500)~pos("Copyright (c) 2026 Tom Dyer. All rights reserved.") > 0 then iterate
  if checkOnly then do
    say "licence: MISSING" rel
    missing += 1
    iterate
  end
  call write file, withNotice(text, rel)
  say "licence: added" rel
  added += 1
end
if checkOnly then do
  if missing = 0 then say "licence: PASS every file of the package's own has the notice"
  return missing
end
say "licence:" added "file(s) given the notice"
return 0

-- the files licence.lst names: .directory with files (an array) and notOurs
fromList: procedure
  use strict arg root, listFile
  out = .directory~new
  out~files = .array~new
  out~notOurs = ""
  do line over .stream~new(listFile)~arrayIn
    line = line~strip
    if line == "" | line~left(1) == "#" then iterate
    if line~left(1) == "-" then do
      out~notOurs = out~notOurs line~substr(2)~strip
      iterate
    end
    parse var line pattern how .
    opts = "FO"
    if how~caselessEquals("recurse") then opts = "FOS"
    call SysFileTree root"/"pattern, "f.", opts
    do i = 1 to f.0
      out~files~append(f.i)
    end
  end
  return out

-- the text with the notice at its top, in the file's comment syntax
withNotice: procedure
  use strict arg text, rel
  nl = "0a"x
  if text~pos("0d0a"x) > 0 then nl = "0d0a"x
  ext = rel~substr(rel~lastPos(".") + 1)~lower
  first = ""
  rest = text
  -- a "#!" line or a doctype stays first
  if text~left(2) == "#!" | text~left(9)~caselessEquals("<!doctype") then do
    p = text~pos(nl)
    first = text~left(p - 1 + nl~length)
    rest = text~substr(p + nl~length)
  end
  lines = noticeLines()
  out = .mutableBuffer~new
  select
    when wordpos(ext, "py sh") > 0 then do
      do l over lines
        out~append(("#" l)~strip("T"), nl)
      end
      out~append(nl)
    end
    when ext == "html" then do
      out~append("<!--", nl)
      do l over lines
        out~append(("  " l)~strip("T"), nl)
      end
      out~append("-->", nl)
    end
    otherwise do     -- ooRexx, JavaScript, CSS: ooRexx's own box
      -- 80 columns, as in ooRexx: "/* ", 74 of text, " */"
      rule = "/*" || "-"~copies(76) || "*/"
      out~append(rule, nl)
      out~append("/*" || " "~copies(76) || "*/", nl)
      do l over lines
        if l~length > 74 then raise syntax 93.900 array("licence: a line of the notice is longer than the box:" l)
        out~append("/* " || l~left(74) || " */", nl)
      end
      out~append("/*" || " "~copies(76) || "*/", nl)
      out~append(rule, nl, nl)
    end
  end
  return first || out~string || rest

-- the notice: ooRexx's, with the designer's copyright holder
noticeLines: procedure
  return .array~of( -
    "Copyright (c) 2026 Tom Dyer. All rights reserved.", -
    "", -
    "This program and the accompanying materials are made available under", -
    "the terms of the Common Public License v1.0 which accompanies this", -
    "distribution. A copy is also available at the following address:", -
    "https://www.oorexx.org/license.html", -
    "", -
    "Redistribution and use in source and binary forms, with or", -
    "without modification, are permitted provided that the following", -
    "conditions are met:", -
    "", -
    "Redistributions of source code must retain the above copyright", -
    "notice, this list of conditions and the following disclaimer.", -
    "Redistributions in binary form must reproduce the above copyright", -
    "notice, this list of conditions and the following disclaimer in", -
    "the documentation and/or other materials provided with the distribution.", -
    "", -
    "Neither the name of Tom Dyer nor the names of the contributors", -
    "may be used to endorse or promote products derived from this", -
    "software without specific prior written permission.", -
    "", -
    "THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS", -
    """AS IS"" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT", -
    "LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS", -
    "FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT", -
    "OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,", -
    "SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED", -
    "TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,", -
    "OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY", -
    "OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING", -
    "NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS", -
    "SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.")

write: procedure
  use strict arg wrTo, wrData
  call SysFileDelete wrTo
  s = .stream~new(wrTo)
  s~open("write replace")
  s~charOut(wrData)
  s~close
  return
