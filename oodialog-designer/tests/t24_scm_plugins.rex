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

/*----------------------------------------------------------------------------*/
/* t24_scm_plugins.rex (Muse's test_scm_plugins.rex) -- headless tests for */
/* SvnPlugin.cls and CvsPlugin.cls.                                          */
/*                                                                            */
/* Neither svn nor cvs is installed where this was written, so the plugins   */
/* are driven against the fake command scripts beside this file (fakesvn,    */
/* fakecvs: test doubles implementing the subcommands and output shapes the  */
/* plugins use, in the real tools' formats).  The test copies them into a    */
/* temp bin folder as "svn" and "cvs", puts that first on PATH, seeds temp   */
/* repositories and working copies, and drives both plugins through list,     */
/* open, status, commit, history and at, plus the refusals: moved-on,        */
/* nothing-to-commit, empty message, bad path, not a working copy, and the   */
/* tool missing from PATH altogether.                                        */
/*                                                                            */
/* Run it from a folder holding SvnPlugin.cls, CvsPlugin.cls, fakesvn,       */
/* fakecvs and the Designer sources they require (OodPlugins.cls,            */
/* OodNls.cls, OodUi.cls):                                                   */
/*                                                                            */
/*   rexx test_scm_plugins.rex                                               */
/*                                                                            */
/* Exits 0 when all checks pass.  Architecture: Tom Dyer.  Plugins and test: */
/* Muse (Meta Muse).                                                        */
/*----------------------------------------------------------------------------*/
signal on syntax name onSyntax
passed = 0
failed = 0
tab = "09"x
nl = "0a"x

parse source . . prog
here = filespec("PATH", prog)
if here == "" then here = "./"
base = SysTempFileName("/tmp/oodscm-?????")
call SysMkDir base
bin = base"/bin"
call SysMkDir bin
address system 'cp "'here'fakesvn" "'bin'/svn" && cp "'here'fakecvs" "'bin'/cvs" && chmod +x "'bin'/svn" "'bin'/cvs"'
if rc \= 0 then do
  say "FAIL  could not stage the fake svn/cvs from" here
  exit 1
end
oldPath = value("PATH",, "ENVIRONMENT")
call value "PATH", bin":"oldPath, "ENVIRONMENT"
.local~probe = .RefusalProbe~new

say "SVN plugin"
say "=========="
repo = base"/svn-repo"
wc = base"/svn-wc"
call mkDirs repo"/.fakehist"
call mkDirs wc"/.svn"
call writeFile repo"/.fakerev", "0"
call writeFile wc"/.svn/fake-url", "file://"repo
p = .SvnPlugin~new("svn")
p~language("en")
p~setSetting("workdir", wc)
p~setSetting("username", "alice")
.local~svnP = p
call check "svn provides scm", p~provides == "scm"
call check "svn version", p~module_version == "0.1.0"
call check "svn settingLines", p~settingLines~pos("workdir" || tab || "text") > 0
call checkEq "svn list empty at first", p~scmList, ""
call refusal "svn open missing refused", ".local~svnP~scmOpen('nope.rex')", "not in the repository"
call check "svn status new", p~scmStatus("foo.rex", "")~left(9) == "STATE NEW"

text1 = "/* foo */" || nl || "say 'one $Id$'" || nl
r = p~scmCommit("foo.rex", text1, "Add foo" || nl || "with detail", "")
call checkAnswer "svn commit new file", r, "STATUS ok", "REF 1", "Committed revision 1"
call checkEq "svn open exact text", p~scmOpen("foo.rex"), "REF 1" || nl || "TEXT" || nl || text1
call checkEq "svn status current", p~scmStatus("foo.rex", "1"), "STATE CURRENT"
r = p~scmCommit("foo.rex", text1, "Same again", "1")
call checkAnswer "svn commit nothing refused", r, "STATUS refused", "REF 1", "Nothing to commit"
text2 = "/* foo */" || nl || "say 'two'" || nl
r = p~scmCommit("foo.rex", text2, "Second version", "1")
call checkAnswer "svn commit changed file", r, "STATUS ok", "REF 2", "Committed revision 2"
hist = ansLines(p~scmHistory("foo.rex"))
call check "svn history two entries", hist~items = 2, hist~items
call checkEq "svn history newest", hist[1], "2" || tab || "2026-12-12 09:00:00 +0000" || tab || "alice" || tab || "Second version"
call checkEq "svn history first line of message", hist[2]~substr(hist[2]~lastPos(tab) + 1), "Add foo"
call checkEq "svn at first revision", p~scmAt("foo.rex", "1"), text1
call checkEq "svn list", p~scmList, "foo.rex" || tab || "2"

r = p~scmCommit("sub/bar.cls", "/* bar */" || nl, "Add bar in a new folder", "")
call checkAnswer "svn commit new folder chain", r, "STATUS ok", "REF 3", "Committed revision 3"
call checkEq "svn list is not recursive", p~scmList, "foo.rex" || tab || "2"
p~setSetting("folder", "sub")
call checkEq "svn list folder", p~scmList, "sub/bar.cls" || tab || "3"
p~setSetting("folder", "")

-- a file with a blank in its name, seeded in the store by hand
textS = "/* spaced */" || nl
call writeFile repo"/with space.rex", textS
call writeFile repo"/.fakehist/with space.rex.rev", "3 alice" || nl
call writeFile repo"/.fakehist/with space.rex.v3", textS
call writeFile repo"/.fakehist/with space.rex.log.3", "alice" || tab || "2026-12-12 09:00:00 +0000" || nl || "Seeded" || nl
call check "svn list blank in name", p~scmList~pos("with space.rex" || tab || "3") > 0
call checkEq "svn open blank in name", p~scmOpen("with space.rex"), "REF 3" || nl || "TEXT" || nl || textS

-- the repository moves on behind the editor's back (the fake, by hand)
text3 = "/* foo */" || nl || "say 'three'" || nl
call writeFile wc"/foo.rex", text3
call writeFile base"/msg.txt", "Third by hand" || nl
address system 'svn commit --non-interactive -F "'base'/msg.txt" "'wc'/foo.rex"' with output stem o. error stem e.
call check "svn hand commit ran", rc = 0, rc
call check "svn status moved", p~scmStatus("foo.rex", "2")~left(11) == "STATE MOVED"
r = p~scmCommit("foo.rex", text2, "Stale edit", "2")
call checkAnswer "svn commit moved refused", r, "STATUS refused", "REF 2", "moved on"
call checkEq "svn open after move", p~scmOpen("foo.rex"), "REF 4" || nl || "TEXT" || nl || text3

call refusal "svn at bad revision refused", ".local~svnP~scmAt('foo.rex', '999')", "svn cat failed"
call checkEq "svn history missing file empty", p~scmHistory("nope.rex"), ""
p~setSetting("folder", "nosuch")
call refusal "svn list missing folder refused", ".local~svnP~scmList", "svn list failed"
p~setSetting("folder", "")
call writeFile wc"/manual.rex", "/* manual */" || nl
address system 'svn add --non-interactive "'wc'/manual.rex"' with output stem o. error stem e.
call check "svn hand add ran", rc = 0, rc
r = p~scmCommit("manual.rex", "/* manual */" || nl, "Added by hand, committed here", "")
call checkAnswer "svn commit already scheduled", r, "STATUS ok", "REF 5", "Committed revision 5"

r = p~scmCommit("foo.rex", text3, "", "4")
call checkAnswer "svn commit empty message refused", r, "STATUS refused", "REF 4", "Say what the commit changes"
call refusal "svn bad path refused", ".local~svnP~scmOpen('../foo.rex')", "not a path"
call refusal "svn empty path refused", ".local~svnP~scmOpen('')", "No file named"
p2 = .SvnPlugin~new("svn2"); p2~language("en"); p2~setSetting("workdir", base)
.local~svnP2 = p2
call refusal "svn not a working copy refused", ".local~svnP2~scmList", "not an svn working copy"
p3 = .SvnPlugin~new("svn3"); p3~language("en")
.local~svnP3 = p3
call refusal "svn no workdir refused", ".local~svnP3~scmList", "Give the working copy"
call value "PATH", "/nonexistent-oodscm", "ENVIRONMENT"
call refusal "svn tool missing refused", ".local~svnP~scmList", "No svn here"
call value "PATH", bin":"oldPath, "ENVIRONMENT"
p~language("de")
call check "svn settingLines German", p~settingLines~pos("Arbeitskopie") > 0
p~language("en")

say ""
say "CVS plugin"
say "=========="
root = base"/cvs-root"
wc2 = base"/cvs-wc"
call mkDirs root"/module"
call mkDirs wc2"/CVS"
call writeFile wc2"/CVS/Root", root
call writeFile wc2"/CVS/Repository", "module"
call writeFile wc2"/CVS/Entries", ""
q = .CvsPlugin~new("cvs")
q~language("en")
q~setSetting("workdir", wc2)
.local~cvsP = q
call check "cvs provides scm", q~provides == "scm"
call check "cvs version", q~module_version == "0.1.0"
call check "cvs settingLines", q~settingLines~pos("cvsroot" || tab || "text") > 0
call checkEq "cvs list empty at first", q~scmList, ""
call refusal "cvs open missing refused", ".local~cvsP~scmOpen('nope.rex')", "not in the repository"
call check "cvs status new", q~scmStatus("foo.rex", "")~left(9) == "STATE NEW"

r = q~scmCommit("foo.rex", text1, "Add foo", "")
call checkAnswer "cvs commit new file", r, "STATUS ok", "REF 1.1", "Committed revision 1.1"
call checkEq "cvs open exact text, $Id$ unexpanded", q~scmOpen("foo.rex"), "REF 1.1" || nl || "TEXT" || nl || text1
call checkEq "cvs list", q~scmList, "foo.rex" || tab || "1.1"
r = q~scmCommit("notes.txt", "not code" || nl, "Add notes", "")
call checkAnswer "cvs commit text file", r, "STATUS ok", "REF 1.1", "Committed revision 1.1"
call checkEq "cvs list filters extensions", q~scmList, "foo.rex" || tab || "1.1"
call checkEq "cvs status current", q~scmStatus("foo.rex", "1.1"), "STATE CURRENT"
r = q~scmCommit("foo.rex", text1, "Same again", "1.1")
call checkAnswer "cvs commit nothing refused", r, "STATUS refused", "REF 1.1", "Nothing to commit"
r = q~scmCommit("foo.rex", text2, "Second version" || nl || "in detail", "1.1")
call checkAnswer "cvs commit changed file", r, "STATUS ok", "REF 1.2", "Committed revision 1.2"
hist = ansLines(q~scmHistory("foo.rex"))
call check "cvs history two entries", hist~items = 2, hist~items
call checkEq "cvs history newest", hist[1], "1.2" || tab || "2026/12/12 09:00:00" || tab || "tester" || tab || "Second version"
call checkEq "cvs history oldest message", hist[2]~substr(hist[2]~lastPos(tab) + 1), "Add foo"
call checkEq "cvs at first revision", q~scmAt("foo.rex", "1.1"), text1

call writeFile wc2"/foo.rex", text3
call writeFile base"/msg2.txt", "Third by hand" || nl
address system 'cd "'wc2'" && cvs -f commit -F "'base'/msg2.txt" "foo.rex"' with output stem o. error stem e.
call check "cvs hand commit ran", rc = 0, rc
call check "cvs status moved", q~scmStatus("foo.rex", "1.2")~left(11) == "STATE MOVED"
r = q~scmCommit("foo.rex", text2, "Stale edit", "1.2")
call checkAnswer "cvs commit moved refused", r, "STATUS refused", "REF 1.2", "moved on"
call checkEq "cvs open after move", q~scmOpen("foo.rex"), "REF 1.3" || nl || "TEXT" || nl || text3

call refusal "cvs at bad revision refused", ".local~cvsP~scmAt('foo.rex', '9.9')", "cvs update failed"
call checkEq "cvs history missing file empty", q~scmHistory("nope.rex"), ""
q~setSetting("folder", "nosuch")
call checkEq "cvs list missing folder empty", q~scmList, ""
q~setSetting("folder", "")
call writeFile wc2"/manual.rex", "/* manual */" || nl
address system 'cd "'wc2'" && cvs -f add -kk "manual.rex"' with output stem o. error stem e.
call check "cvs hand add ran", rc = 0, rc
r = q~scmCommit("manual.rex", "/* manual */" || nl, "Added by hand, committed here", "")
call checkAnswer "cvs commit already scheduled", r, "STATUS ok", "REF 1.1", "Committed revision 1.1"

r = q~scmCommit("newdir/baz.rex", "/* baz */" || nl, "Add baz", "")
call checkAnswer "cvs commit new folder refused", r, "STATUS refused", "REF ", "not under CVS"
call check "cvs refused commit left no folder", \SysIsFileDirectory(wc2"/newdir")
call mkDirs wc2"/sub/CVS"
call writeFile wc2"/sub/CVS/Root", root
call writeFile wc2"/sub/CVS/Repository", "module/sub"
call writeFile wc2"/sub/CVS/Entries", ""
r = q~scmCommit("sub/bar.cls", "/* bar */" || nl, "Add bar", "")
call checkAnswer "cvs commit in subfolder", r, "STATUS ok", "REF 1.1", "Committed revision 1.1"
q~setSetting("folder", "sub")
call checkEq "cvs list folder", q~scmList, "sub/bar.cls" || tab || "1.1"
q~setSetting("folder", "")
q2 = .CvsPlugin~new("cvs2"); q2~language("en")
q2~setSetting("workdir", wc2); q2~setSetting("cvsroot", root)
call check "cvs explicit cvsroot list", q2~scmList~pos("foo.rex" || tab || "1.3") > 0

r = q~scmCommit("foo.rex", text3, "", "1.3")
call checkAnswer "cvs commit empty message refused", r, "STATUS refused", "REF 1.3", "Say what the commit changes"
call refusal "cvs bad path refused", ".local~cvsP~scmOpen('../foo.rex')", "not a path"
call refusal "cvs empty path refused", ".local~cvsP~scmOpen('')", "No file named"
q3 = .CvsPlugin~new("cvs3"); q3~language("en"); q3~setSetting("workdir", base)
.local~cvsP3 = q3
call refusal "cvs not a working copy refused", ".local~cvsP3~scmList", "not a CVS working copy"
q4 = .CvsPlugin~new("cvs4"); q4~language("en")
.local~cvsP4 = q4
call refusal "cvs no workdir refused", ".local~cvsP4~scmList", "Give the working copy"
call value "PATH", "/nonexistent-oodscm", "ENVIRONMENT"
call refusal "cvs tool missing refused", ".local~cvsP~scmList", "No cvs here"
call value "PATH", bin":"oldPath, "ENVIRONMENT"
q~language("de")
call check "cvs settingLines German", q~settingLines~pos("Arbeitskopie") > 0
q~language("en")

call value "PATH", oldPath, "ENVIRONMENT"
say ""
say "===================================="
say "passed:" passed "  failed:" failed
if failed = 0 then do
  say "RESULT: PASS"
  address system 'rm -rf "'base'"'
end
else do
  say "RESULT: FAIL (temp kept at" base")"
end
exit failed

onSyntax:
  say "FAIL  syntax error at line" sigl":" condition("D")
  say "temp kept at" base
  exit 1

check: procedure expose passed failed
  use strict arg label, ok, detail = ""
  if ok then do
    passed = passed + 1
    say "  PASS  " label
  end
  else do
    failed = failed + 1
    say "  FAIL  " label detail
  end
  return

checkEq: procedure expose passed failed
  use strict arg label, got, want
  if got == want then call check label, .true
  else call check label, .false, "got ["got"] want ["want"]"
  return

-- a commit answer: STATUS line, REF line, NOTE holding the needle
checkAnswer: procedure expose passed failed
  use strict arg label, answer, statusLine, refLine, needle
  lines = ansLines(answer)
  ok = lines~items >= 3
  if ok then ok = lines[1] == statusLine & lines[2] == refLine & lines[3]~pos(needle) > 0
  call check label, ok, "answer ["answer"]"
  return

-- an operation that must be refused (93.900) with the needle in its reason
refusal: procedure expose passed failed
  use strict arg label, expr, needle
  msg = .local~probe~run(expr)
  call check label, msg~pos(needle) > 0, "reason ["msg"]"
  return

ansLines: procedure
  use strict arg text
  lines = text~makeArray("0a"x)
  if lines~items > 0 then if lines[lines~items] == "" then lines~delete(lines~items)
  return lines

writeFile: procedure
  use strict arg path, text
  s = .stream~new(path)
  s~open("write replace")
  s~charOut(text)
  s~close
  return

mkDirs: procedure
  use strict arg dir
  if dir == "" | SysIsFileDirectory(dir) then return
  call mkDirs dir~left(dir~lastPos("/") - 1)
  call SysMkDir dir
  return

/* Runs an expression and answers the refusal's reason, or "" with the
   answer when nothing was refused.  A method, because a method's SIGNAL
   ON SYNTAX traps a RAISE SYNTAX from the methods it calls; an internal
   routine's does not. */
::class RefusalProbe
::method run
  use strict arg expr
  signal on syntax name refused
  interpret "r =" expr
  return "NO REFUSAL: "r
refused:
  return condition("O")["MESSAGE"]

::requires "SvnPlugin.cls"
::requires "CvsPlugin.cls"
