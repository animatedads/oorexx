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

/* CvsPlugin.cls -- an optional extra for the ooDialog Designer and the ooRexx
   Object Editor: CVS source control, the program or class file in a CVS
   working copy.  Architecture: Tom Dyer.  The git plugin it mirrors:
   Claude (Opus 5.5).  CVS design and code: Muse (Meta Muse), at Tom's
   invitation.  German: Muse (Meta Muse), for a native speaker to check.

   One way to the repository: the cvs command, in a working copy (ADDRESS
   SYSTEM), outside a browser.  Its credentials are CVS's own (CVSROOT, the
   working copy's CVS/Root, CVS_RSH and friends from the environment).
   A file's ref is its repository revision, as a string ("1.3"): CVS
   revisions are per file, where svn's are global.  Open and at read the
   repository version without keyword expansion (-kk), so the text an
   editor holds is the text that is stored, $Id$ and all; a new file is
   added with -kk to match.  Commit is refused when the repository moved
   on since the file was opened.

   Every operation answers lines, as OodPluginHost~scm says; what fails is
   refused (93.900) with the reason in the designer's language. */

::requires "OodPlugins.cls"

::class CvsPlugin public subclass OodPlugin
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"

::method init
  use strict arg id
  self~init:super(id)
  self~setSetting("workdir", "")
  self~setSetting("cvsroot", "")
  self~setSetting("folder", "")

::method resources
  return .resources

::method provides
  return "scm"

::method settingLines
  out = .array~new
  out~append("workdir" || "09"x || "text" || "09"x || self~nls("set.workdir"))
  out~append("cvsroot" || "09"x || "text" || "09"x || self~nls("set.cvsroot"))
  out~append("folder" || "09"x || "text" || "09"x || self~nls("set.folder"))
  return out~makeString("L", "0a"x)

-- the backend: the cvs command in the working copy
::method backend private
  return .CvsCliBackend~new(self)

::method scmList
  return self~backend~list
::method scmOpen
  use strict arg path
  path = self~checked(path)                -- the path first: no backend for a bad one
  return self~backend~open(path)
::method scmStatus
  use strict arg path, ref
  path = self~checked(path)
  return self~backend~status(path, ref)
::method scmCommit
  use strict arg path, text, message, ref
  if message~strip == "" then return "STATUS refused" || "0a"x || "REF" ref || "0a"x || "NOTE" self~nls("err.noMessage")
  path = self~checked(path)
  return self~backend~commit(path, text, message, ref)
::method scmHistory
  use strict arg path
  path = self~checked(path)
  return self~backend~history(path)
::method scmAt
  use strict arg path, ref
  path = self~checked(path)
  return self~backend~at(path, ref)

-- a path in the repository: no "..", no leading /
::method checked
  use strict arg path
  path = path~strip~changeStr("\", "/")
  if path == "" then self~refuse("err.noPath")
  if path~left(1) == "/" | ("/"path"/")~pos("/../") > 0 then self~refuse("err.badPath", path)
  return path

::method refuse
  use strict arg key, a1 = "", a2 = ""
  do; refusal = self~nls(key, a1, a2); raise syntax 93.900 array(refusal); end


/* The cvs command, in a working copy (ADDRESS SYSTEM): outside a browser.
   CVS works from inside the working copy, so every command cds there first
   (on Windows the working copy must be on the process's drive: cmd's cd
   does not change drive without /d, and /d is not a sh builtin). */
::class CvsCliBackend public
::method init
  expose plugin dir
  use strict arg plugin
  if plugin~inBrowser then plugin~refuse("err.noCvsHere")   -- said first: no setting would help (v0.81)
  dir = plugin~setting("workdir")~strip
  if dir == "" then plugin~refuse("err.noWorkdir")
  if \SysIsFileDirectory(dir"/CVS") then plugin~refuse("err.notRepo", dir)

-- the global options every command carries: no ~/.cvsrc, the root if given
::method rootOpt private
  expose plugin
  root = plugin~setting("cvsroot")~strip
  if root == "" then return ""
  return ' -d "'root'"'

-- one cvs command; its output lines (an array); refused when it fails
::method cvs private
  expose plugin dir
  use strict arg args, okCodes = "0"
  out. = ""; err. = ""
  signal on failure name noCvs
  address system 'cd "'dir'" && cvs -f' || self~rootOpt args with output stem out. error stem err.
  if wordpos(rc, okCodes) = 0 then do
    msg = ""
    do i = 1 to err.0
      msg = msg err.i
    end
    plugin~refuse("err.cvs", args~word(1), msg~strip)
  end
  lines = .array~new
  do i = 1 to out.0
    lines~append(out.i)
  end
  return lines
noCvs:
  plugin~refuse("err.noCvsHere")

-- a file's repository revision and CVS state ("Up-to-date", "Locally
-- Modified", "Locally Added", "Unknown", ...), from cvs status, which asks
-- the repository.  The revision is "" when the repository has no such file.
-- Read from the output, not the exit code: cvs versions differ on both.
::method fileStatus private
  use strict arg path
  rev = ""; state = ""
  do l over self~cvs('status "'path'"', "0 1")
    p = l~pos("Repository revision:")
    if p > 0 then do
      w = l~substr(p + 20)~strip~word(1)
      if w~verify("0123456789.") = 0 & w~pos(".") > 0 then rev = w
    end
    p = l~pos("Status:")
    if p > 0 then state = l~substr(p + 7)~strip
  end
  return .array~of(rev, state)

::method repoRev private
  use strict arg path
  return self~fileStatus(path)[1]

-- CVS has no repository listing to mirror git's: the files are the working
-- copy's own, that CVS knows, each with its repository revision.  A file
-- in the repository but not in the working copy is not listed.
::method list
  expose plugin dir
  folder = plugin~setting("folder")~strip("B", "/")
  where = dir
  if folder \== "" then where = dir"/"folder
  out = .array~new
  call SysFileTree where"/*", files., "FO"
  do i = 1 to files.0
    name = filespec("NAME", files.i)
    if wordpos(name~substr(name~lastPos(".") + 1)~lower, "rex cls rexx") = 0 then iterate
    path = name
    if folder \== "" then path = folder"/"name
    rev = self~repoRev(path)
    if rev \== "" then out~append(path || "09"x || rev)
  end
  return out~sort~makeString("L", "0a"x)

::method open
  expose plugin
  use strict arg path
  ref = self~repoRev(path)
  if ref == "" then plugin~refuse("err.noFile", path)
  return "REF" ref || "0a"x || "TEXT" || "0a"x || self~print(path, "")

-- a file's text in the repository, as stored (no keyword expansion), written
-- to a file and read back: no line ending is lost, as it would be in a stem.
-- Without a revision it is the head, sticky tags set aside (-A); with one,
-- that revision.
::method print private
  expose dir
  use strict arg path, revOpt
  tmp = SysTempFileName(dir"/CVS/oodshow-?????")
  opt = revOpt
  if opt == "" then opt = " -A"
  self~cvs('update -p -kk'opt' "'path'" > "'tmp'"')
  s = .stream~new(tmp)
  s~open("read")
  t = s~charIn(1, s~chars)
  s~close
  call SysFileDelete tmp
  return t

::method status
  expose plugin
  use strict arg path, ref
  now = self~repoRev(path)
  if now == "" then return "STATE NEW" || "0a"x || "NOTE" plugin~nls("st.new")
  if now == ref then return "STATE CURRENT"
  return "STATE MOVED" || "0a"x || "NOTE" plugin~nls("st.moved")

::method commit
  expose plugin dir
  use strict arg path, text, message, ref
  st = self~fileStatus(path)
  now = st[1]
  if now \== ref then return "STATUS refused" || "0a"x || "REF" ref || "0a"x || "NOTE" plugin~nls("err.moved")
  if now == "" then do
    -- a new file's folder must already be under CVS: adding folders is the
    -- user's, by hand, first (cvs add of a folder makes it in the
    -- repository at once, which a refused commit should not have done)
    parent = ""
    if path~pos("/") > 0 then parent = path~left(path~lastPos("/") - 1)
    pdir = dir
    if parent \== "" then pdir = dir"/"parent
    if \SysIsFileDirectory(pdir"/CVS") then do
      shown = parent
      if shown == "" then shown = "."
      return "STATUS refused" || "0a"x || "REF" ref || "0a"x || "NOTE" plugin~nls("err.noCvsDir", shown)
    end
  end
  call cvsMakeDirsFor dir"/"path
  s = .stream~new(dir"/"path)
  s~open("write replace")
  s~charOut(text)
  s~close
  if now == "" & st[2] \== "Locally Added" then self~cvs('add -kk "'path'"')
  if self~fileStatus(path)[2] == "Up-to-date" then
    return "STATUS refused" || "0a"x || "REF" now || "0a"x || "NOTE" plugin~nls("err.nothing")
  msgFile = SysTempFileName(dir"/CVS/oodmsg-?????")
  m = .stream~new(msgFile)
  m~open("write replace")
  m~charOut(message)
  m~close
  lines = self~cvs('commit -F "'msgFile'" "'path'"')
  call SysFileDelete msgFile
  rev = ""
  do l over lines
    do marker over .array~of("new revision: ", "initial revision: ")
      p = l~pos(marker)
      if p > 0 then do
        rest = l~substr(p + marker~length)
        parse var rest rev ";" .
        rev = rev~strip
      end
    end
  end
  if rev == "" then return "STATUS refused" || "0a"x || "REF" now || "0a"x || "NOTE" plugin~nls("err.nothing")
  return "STATUS ok" || "0a"x || "REF" rev || "0a"x || "NOTE" plugin~nls("ok.commit", rev)

::method history
  use strict arg path
  if self~repoRev(path) == "" then return ""
  out = .array~new
  rev = ""; author = ""; date = ""; first = ""; stage = 0
  do l over self~cvs('log "'path'"')
    if l~length >= 20 & (l~verify("-") = 0 | l~verify("=") = 0) then do
      if rev \== "" & out~items < 20 then out~append(rev || "09"x || date || "09"x || author || "09"x || first)
      rev = ""; stage = 0
      iterate
    end
    select
      when stage = 0 then do                        -- seeking "revision 1.3"
        if l~left(9) == "revision " then do
          rev = l~word(2)
          author = ""; date = ""; first = ""; stage = 1
        end
      end
      when stage = 1 then do                        -- "date: ...;  author: ...;  state: ..."
        p = l~pos("date:")
        if p > 0 then do
          rest = l~substr(p + 5)
          parse var rest date ";" rest
          date = date~strip
          p = rest~pos("author:")
          if p > 0 then do
            rest = rest~substr(p + 7)
            parse var rest author ";" .
            author = author~strip
          end
        end
        stage = 2
      end
      otherwise do                                  -- the message; its first line
        if first == "" then first = l
      end
    end
  end
  if rev \== "" & out~items < 20 then out~append(rev || "09"x || date || "09"x || author || "09"x || first)
  return out~makeString("L", "0a"x)

::method at
  use strict arg path, ref
  return self~print(path, ' -r "'ref'"')


::routine cvsMakeDirsFor
  use strict arg file
  dir = file~left(file~lastPos("/") - 1)
  if dir == "" | SysIsFileDirectory(dir) then return
  call cvsMakeDirsFor dir
  call SysMkDir dir
  return

::resource strings.en
set.workdir = Working copy (the checked-out module)
set.cvsroot = CVSROOT (blank: the working copy's own)
set.folder = Folder in the working copy
err.noPath = No file named.
err.badPath = %1 is not a path in the repository.
err.noMessage = Say what the commit changes.
err.noWorkdir = Give the working copy in the cvs plugin's settings.
err.notRepo = %1 is not a CVS working copy.
err.noFile = %1 is not in the repository.
err.moved = The repository moved on since the file was opened; open it again.
err.nothing = Nothing to commit: the file is as it was.
err.noCvsDir = %1 is not under CVS: add the folder to CVS first, then commit the file.
err.cvs = cvs %1 failed: %2
err.noCvsHere = No cvs here: the cvs plugin needs ooRexx outside a browser, and cvs installed.
st.new = Not in the repository yet: a commit adds it.
st.moved = The repository moved on since the file was opened.
ok.commit = Committed revision %1.
::END

::resource strings.de
-- Deutsch: übersetzt von Muse (Meta Muse); bitte von einem Muttersprachler prüfen
set.workdir = Arbeitskopie (das ausgecheckte Modul)
set.cvsroot = CVSROOT (leer: der eigene der Arbeitskopie)
set.folder = Ordner in der Arbeitskopie
err.noPath = Keine Datei genannt.
err.badPath = %1 ist kein Pfad im Repository.
err.noMessage = Sagen, was der Commit ändert.
err.noWorkdir = Die Arbeitskopie in den Einstellungen des cvs-Plugins angeben.
err.notRepo = %1 ist keine CVS-Arbeitskopie.
err.noFile = %1 ist nicht im Repository.
err.moved = Das Repository hat sich seit dem Öffnen der Datei weiterbewegt; sie erneut öffnen.
err.nothing = Nichts zu committen: die Datei ist unverändert.
err.noCvsDir = %1 ist nicht unter CVS: den Ordner zuerst zu CVS hinzufügen, dann die Datei committen.
err.cvs = cvs %1 schlug fehl: %2
err.noCvsHere = Hier gibt es kein cvs: das cvs-Plugin braucht ooRexx außerhalb eines Browsers, und ein installiertes cvs.
st.new = Noch nicht im Repository: ein Commit fügt sie hinzu.
st.moved = Das Repository hat sich seit dem Öffnen der Datei weiterbewegt.
ok.commit = Revision %1 committet.
::END
