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

/* t25_scm_real.rex -- Muse's SvnPlugin and CvsPlugin against the real svn
   and cvs commands, in scratch repositories this test makes.  Muse's own
   t24_scm_plugins runs them against stand-ins (fakesvn, fakecvs), as neither
   tool was installed where Muse wrote them; this one closes that gap where
   the tools are installed, and skips each, saying so, where it is not.
   Architecture: Tom Dyer.  Plugins: Muse (Meta Muse).  This test: Claude
   (Opus 5.5).

   usage: rexx t25_scm_real.rex   (REXX_PATH: src, plugins/svn, plugins/cvs) */
checks = 0; fails = 0
nl = "0a"x; tab = "09"x
tmp = SysTempFileName("/tmp/t25-scm-?????")
address system "mkdir -p" tmp
text1 = "say 'one'" || nl
address system "svn --version --quiet > /dev/null 2>&1 && svnadmin --version --quiet > /dev/null 2>&1"
if rc \= 0 then say "t25_scm_real: SKIP svn (svn or svnadmin is not installed)"
else do
  address system "svnadmin create" tmp"/svnrepo && svn checkout -q file://"tmp"/svnrepo" tmp"/svnwc"
  p = .SvnPlugin~new("svn")
  p~language("en")
  p~setSetting("workdir", tmp"/svnwc")
  call check "svn: list empty", p~scmList == ""
  call check "svn: status of a new file", p~scmStatus("foo.rex", "")~left(9) == "STATE NEW"
  r = p~scmCommit("foo.rex", text1, "Add foo", "")
  call check "svn: first commit", r~pos("REF 1") > 0, r
  call check "svn: open, exact text", p~scmOpen("foo.rex") == "REF 1" || nl || "TEXT" || nl || text1, p~scmOpen("foo.rex")
  call check "svn: status current", p~scmStatus("foo.rex", "1") == "STATE CURRENT"
  r = p~scmCommit("foo.rex", text1, "Same", "1")
  call check "svn: nothing to commit, refused", r~pos("STATUS refused") > 0, r
  r = p~scmCommit("foo.rex", "say 'two'" || nl, "Second", "1")
  call check "svn: second commit", r~pos("REF 2") > 0, r
  call check "svn: the old ref has moved", p~scmStatus("foo.rex", "1")~left(11) == "STATE MOVED", p~scmStatus("foo.rex", "1")
  r = p~scmCommit("foo.rex", "say 'three'" || nl, "Stale", "1")
  call check "svn: a commit from a moved ref, refused", r~pos("STATUS refused") > 0, r
  h = p~scmHistory("foo.rex")
  call check "svn: history, newest first", h~word(1) == "2" & h~pos("Second") > 0 & h~pos("Add foo") > 0, h
  call check "svn: at revision 1", p~scmAt("foo.rex", "1") == text1
  r = p~scmCommit("sub/bar.cls", "/* bar */" || nl, "Bar in a new folder", "")
  call check "svn: a new folder goes with its file", r~pos("REF 3") > 0, r
  p~setSetting("folder", "sub")
  call check "svn: list a folder", p~scmList == "sub/bar.cls" || tab || "3", p~scmList
  p~setSetting("folder", "")
  call check "svn: list the root's programs", p~scmList == "foo.rex" || tab || "2", p~scmList
end
address system "cvs --version > /dev/null 2>&1"
if rc \= 0 then say "t25_scm_real: SKIP cvs (cvs is not installed)"
else do
  cr = tmp"/cvsroot"
  address system "cvs -Q -d" cr "init && mkdir -p" tmp"/imp && cd" tmp"/imp && cvs -Q -d" cr "import -m start mod vendor start && cd" tmp "&& cvs -Q -d" cr "checkout -d cvswc mod"
  c = .CvsPlugin~new("cvs")
  c~language("en")
  c~setSetting("workdir", tmp"/cvswc")
  call check "cvs: list empty", c~scmList == "", c~scmList
  r = c~scmCommit("foo.rex", text1, "Add foo", "")
  call check "cvs: first commit, revision 1.1", r~pos("REF 1.1") > 0, r
  call check "cvs: open, exact text", c~scmOpen("foo.rex") == "REF 1.1" || nl || "TEXT" || nl || text1, c~scmOpen("foo.rex")
  call check "cvs: status current", c~scmStatus("foo.rex", "1.1") == "STATE CURRENT", c~scmStatus("foo.rex", "1.1")
  r = c~scmCommit("foo.rex", "say 'two' /* $Id$ */" || nl, "Second", "1.1")
  call check "cvs: second commit, 1.2", r~pos("REF 1.2") > 0, r
  call check "cvs: a keyword kept as stored, not expanded", c~scmOpen("foo.rex")~pos("$Id$") > 0, c~scmOpen("foo.rex")
  h = c~scmHistory("foo.rex")
  call check "cvs: history, newest first", h~word(1) == "1.2" & h~pos("Add foo") > 0, h
  call check "cvs: at 1.1", c~scmAt("foo.rex", "1.1") == text1, c~scmAt("foo.rex", "1.1")
  r = c~scmCommit("foo.rex", "say 'x'" || nl, "Stale", "1.1")
  call check "cvs: a commit from a moved ref, refused", r~pos("STATUS refused") > 0, r
  call check "cvs: list", c~scmList == "foo.rex" || tab || "1.2", c~scmList
end
address system "rm -rf" tmp
say "t25_scm_real:" checks - fails "of" checks "checks passed"
return fails <> 0

check:
  use arg label, ok, got = ""
  checks += 1
  if ok then say "  ok  " label
  else do
    say "  FAIL" label
    say "       got:" got~changeStr(nl, " | ")~changeStr(tab, " -> ")
    fails += 1
  end
  return

::requires "SvnPlugin.cls"
::requires "CvsPlugin.cls"
