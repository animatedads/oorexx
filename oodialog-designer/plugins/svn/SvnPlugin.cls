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

/* SvnPlugin.cls -- an optional extra for the ooDialog Designer and the ooRexx
   Object Editor: Subversion source control, the program or class file in an
   svn working copy.  Architecture: Tom Dyer.  The git plugin it mirrors:
   Claude (Opus 5.5).  SVN design and code: Muse (Meta Muse), at Tom's
   invitation.  German: Muse (Meta Muse), for a native speaker to check.

   One way to the repository: the svn command, in a working copy (ADDRESS
   SYSTEM), outside a browser.  Its credentials are svn's own (its credential
   cache): --non-interactive always, so it never waits at a prompt, and no
   password is ever put on a command line, where a process list would show
   it.  A file's ref is its last-changed revision in the repository, as a
   string ("42"); list, open, status and history read the repository (by
   URL, from the working copy's own info), and commit writes the working
   copy and commits the file, refused when the repository moved on since
   the file was opened.

   Every operation answers lines, as OodPluginHost~scm says; what fails is
   refused (93.900) with the reason in the designer's language. */

::requires "OodPlugins.cls"

::class SvnPlugin public subclass OodPlugin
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
  self~setSetting("folder", "")
  self~setSetting("username", "")

::method resources
  return .resources

::method provides
  return "scm"

::method settingLines
  out = .array~new
  out~append("workdir" || "09"x || "text" || "09"x || self~nls("set.workdir"))
  out~append("folder" || "09"x || "text" || "09"x || self~nls("set.folder"))
  out~append("username" || "09"x || "text" || "09"x || self~nls("set.username"))
  return out~makeString("L", "0a"x)

-- the backend: the svn command in the working copy
::method backend private
  return .SvnCliBackend~new(self)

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


/* The svn command, in a working copy (ADDRESS SYSTEM): outside a browser. */
::class SvnCliBackend public
::method init
  expose plugin dir url
  use strict arg plugin
  if plugin~inBrowser then plugin~refuse("err.noSvnHere")   -- said first: no setting would help (v0.81)
  dir = plugin~setting("workdir")~strip
  url = ""
  if dir == "" then plugin~refuse("err.noWorkdir")
  if \SysIsFileDirectory(dir"/.svn") then plugin~refuse("err.notRepo", dir)

-- the options every command carries: never a prompt, the user name if given
::method opts private
  expose plugin
  user = plugin~setting("username")~strip
  if user == "" then return "--non-interactive"
  return '--non-interactive --username "'user'"'

-- one svn command; its output lines (an array); refused when it fails
::method svn private
  expose plugin
  use strict arg args, okCodes = "0"
  out. = ""; err. = ""
  signal on failure name noSvn
  address system "svn" args with output stem out. error stem err.
  if wordpos(rc, okCodes) = 0 then do
    msg = ""
    do i = 1 to err.0
      msg = msg err.i
    end
    plugin~refuse("err.svn", args~word(1), msg~strip)
  end
  lines = .array~new
  do i = 1 to out.0
    lines~append(out.i)
  end
  return lines
noSvn:
  plugin~refuse("err.noSvnHere")

-- the working copy's repository URL, from its own info (no network for this)
::method repoUrl private
  expose plugin dir url
  if url \== "" then return url
  do l over self~svn('info' self~opts '"'dir'"')
    if l~left(5) == "URL: " then url = l~substr(6)~strip
  end
  if url == "" then plugin~refuse("err.notRepo", dir)
  return url

-- a path's repository URL; blanks in names are encoded, the rest is as given
::method urlFor private
  use strict arg path
  return self~repoUrl || "/" || path~changeStr(" ", "%20")

-- the last-changed revision of a path (file or folder) in the repository,
-- "" if it is not there.  Read from the output, not the exit code: svn
-- versions differ on whether a missing node is a warning or an error.
::method repoRev private
  use strict arg path
  do l over self~svn('info' self~opts '-r HEAD "'self~urlFor(path)'"', "0 1")
    if l~left(18) == "Last Changed Rev: " then return l~substr(19)~strip~word(1)
  end
  return ""

::method list
  expose plugin
  folder = plugin~setting("folder")~strip("B", "/")
  target = self~repoUrl
  if folder \== "" then target = self~urlFor(folder)
  out = .array~new
  do l over self~svn('list' self~opts '"'target'"')
    name = l~strip("T", "0d"x)
    if name == "" | name~right(1) == "/" then iterate
    if wordpos(name~substr(name~lastPos(".") + 1)~lower, "rex cls rexx") = 0 then iterate
    path = name
    if folder \== "" then path = folder"/"name
    out~append(path || "09"x || self~repoRev(path))
  end
  return out~makeString("L", "0a"x)

::method open
  expose plugin
  use strict arg path
  ref = self~repoRev(path)
  if ref == "" then plugin~refuse("err.noFile", path)
  return "REF" ref || "0a"x || "TEXT" || "0a"x || self~cat(path, "")

-- a file's text in the repository, as it is (written to a file and read
-- back: no line ending is lost, as it would be in an output stem)
::method cat private
  expose dir
  use strict arg path, revOpt
  tmp = SysTempFileName(dir"/.svn/oodshow-?????")
  self~svn('cat' self~opts revOpt '"'self~urlFor(path)'" > "'tmp'"')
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
  now = self~repoRev(path)
  if now \== ref then return "STATUS refused" || "0a"x || "REF" ref || "0a"x || "NOTE" plugin~nls("err.moved")
  call svnMakeDirsFor dir"/"path
  s = .stream~new(dir"/"path)
  s~open("write replace")
  s~charOut(text)
  s~close
  target = path
  if now == "" then do
    target = self~topNew(path)
    -- add it, unless it is already scheduled (an earlier attempt, or by hand)
    scheduled = .false
    do l over self~svn('status' self~opts '"'dir'/'path'"')
      if l~left(1) == "A" then scheduled = .true
    end
    if \scheduled then self~svn('add' self~opts '--parents "'dir'/'path'"')
  end
  if self~svn('status' self~opts '"'dir'/'target'"')~items = 0 then
    return "STATUS refused" || "0a"x || "REF" now || "0a"x || "NOTE" plugin~nls("err.nothing")
  msgFile = SysTempFileName(dir"/.svn/oodmsg-?????")
  m = .stream~new(msgFile)
  m~open("write replace")
  m~charOut(message)
  m~close
  lines = self~svn('commit' self~opts '-F "'msgFile'" "'dir'/'target'"')
  call SysFileDelete msgFile
  rev = ""
  do l over lines
    p = l~pos("Committed revision ")
    if p > 0 then do
      rest = l~substr(p + 19)
      parse var rest rev "."
      rev = rev~strip
    end
  end
  if rev == "" then return "STATUS refused" || "0a"x || "REF" now || "0a"x || "NOTE" plugin~nls("err.nothing")
  return "STATUS ok" || "0a"x || "REF" rev || "0a"x || "NOTE" plugin~nls("ok.commit", rev)

-- the highest part of a new path that is not in the repository yet (the
-- folder a commit must name so the new folders go with the file), or the
-- path itself when only the file is new
::method topNew private
  use strict arg path
  parts = path~makeArray("/")
  prefix = ""
  do i = 1 to parts~items - 1
    if prefix == "" then prefix = parts[i]
    else prefix = prefix"/"parts[i]
    if self~repoRev(prefix) == "" then return prefix
  end
  return path

::method history
  use strict arg path
  if self~repoRev(path) == "" then return ""
  out = .array~new
  rev = ""; author = ""; date = ""; first = ""; inMsg = .false
  do l over self~svn('log' self~opts '-l 20 "'self~urlFor(path)'"')
    if l~length >= 20 & l~verify("-") = 0 then do   -- the separator line
      if rev \== "" then out~append(rev || "09"x || date || "09"x || author || "09"x || first)
      rev = ""; inMsg = .false
      iterate
    end
    if rev == "" then do                            -- a header: r42 | who | date | 1 line
      if l~left(1) == "r" & l~pos(" | ") > 0 then do
        parse var l head " | " author " | " date " | " .
        rev = head~substr(2)~strip
        p = date~pos(" (")
        if p > 0 then date = date~left(p - 1)
        first = ""; inMsg = .false
      end
      iterate
    end
    if \inMsg then do                               -- the blank line after the header
      inMsg = .true
      iterate
    end
    if first == "" then first = l                   -- the message's first line
  end
  if rev \== "" & out~items < 20 then out~append(rev || "09"x || date || "09"x || author || "09"x || first)
  return out~makeString("L", "0a"x)

::method at
  use strict arg path, ref
  return self~cat(path, '-r "'ref'"')


::routine svnMakeDirsFor
  use strict arg file
  dir = file~left(file~lastPos("/") - 1)
  if dir == "" | SysIsFileDirectory(dir) then return
  call svnMakeDirsFor dir
  call SysMkDir dir
  return

::resource strings.en
set.workdir = Working copy
set.folder = Folder in the working copy
set.username = User name (blank: svn's own)
err.noPath = No file named.
err.badPath = %1 is not a path in the repository.
err.noMessage = Say what the commit changes.
err.noWorkdir = Give the working copy in the svn plugin's settings.
err.notRepo = %1 is not an svn working copy.
err.noFile = %1 is not in the repository.
err.moved = The repository moved on since the file was opened; open it again.
err.nothing = Nothing to commit: the file is as it was.
err.svn = svn %1 failed: %2
err.noSvnHere = No svn here: the svn plugin needs ooRexx outside a browser, and svn installed.
st.new = Not in the repository yet: a commit adds it.
st.moved = The repository moved on since the file was opened.
ok.commit = Committed revision %1.
::END

::resource strings.de
-- Deutsch: übersetzt von Muse (Meta Muse); bitte von einem Muttersprachler prüfen
set.workdir = Arbeitskopie
set.folder = Ordner in der Arbeitskopie
set.username = Benutzername (leer: der eigene von svn)
err.noPath = Keine Datei genannt.
err.badPath = %1 ist kein Pfad im Repository.
err.noMessage = Sagen, was der Commit ändert.
err.noWorkdir = Die Arbeitskopie in den Einstellungen des svn-Plugins angeben.
err.notRepo = %1 ist keine svn-Arbeitskopie.
err.noFile = %1 ist nicht im Repository.
err.moved = Das Repository hat sich seit dem Öffnen der Datei weiterbewegt; sie erneut öffnen.
err.nothing = Nichts zu committen: die Datei ist unverändert.
err.svn = svn %1 schlug fehl: %2
err.noSvnHere = Hier gibt es kein svn: das svn-Plugin braucht ooRexx außerhalb eines Browsers, und ein installiertes svn.
st.new = Noch nicht im Repository: ein Commit fügt sie hinzu.
st.moved = Das Repository hat sich seit dem Öffnen der Datei weiterbewegt.
ok.commit = Revision %1 committet.
::END
