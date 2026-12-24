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

/* OodReaderComponent.cls -- the evidence reader's runtime (docs/PREPACKAGED.md),
   shipped beside a program that has one.  Ask reads the document, the
   question and its choices (one a line) and shows the answer:
     engine=slam     the estate's SLAM reader, Boston Crab (setting slam: its
                     package, from ESTATE_PACKAGES), on this computer: it
                     answers only what the document supports and otherwise
                     says CANNOT TELL, with each choice's standing.  It runs
                     as a child process (its own REXX_PATH and libraries,
                     wordnet/env.sh), so native ooRexx, not ooDialog/WASM.
                     Its vocabulary is compiled once into a cache in the
                     temporary folder, never into the estate's package.
     engine=command  a model command (setting command, e.g. "claude -p"),
                     given the document, question and choices on standard
                     input; its answer is its standard output.  The command
                     sends them to its endpoint: the endpoint and its
                     residency are declared, and the form's residency
                     decides whether the program is made at all.
   Events: ANSWERED(answer), ERROR(why).  answer: the last one.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).  Boston Crab: Claude
   (Opus 5.5); Reasoned Thought: Claude and ChatGPT.                         */

::class OodReaderComponent public subclass OodComponent
::attribute answer get

::method module_version class
  return "0.1.0"

::method init
  expose answer
  forward class (super) continue
  answer = ""

::method ask unguarded                    -- the Ask button
  expose answer
  q = self~text("question")~strip
  doc = self~text("document")~changeStr("0d0a"x, "0a"x)
  choices = .array~new
  do c over self~text("choices")~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
    if c~strip \== "" then choices~append(c~strip)
  end
  if q == "" | doc~strip == "" then return self~shown(self~setting("askText", "Give the document and a question."))
  signal on syntax name failed
  if self~setting("engine")~caselessEquals("command") then answer = self~byCommand(doc, q, choices)
  else answer = self~bySlam(doc, q, choices)
  signal off syntax
  self~show("answer", answer~changeStr("0a"x, "0d0a"x))
  return self~fire("ANSWERED", answer)
failed:
  why = condition("O")~message
  self~log(why)
  self~show("answer", "Error:" why)
  return self~fire("ERROR", why)

::method shown private
  use strict arg text
  self~show("answer", text)
  return 0

::method bySlam private                   -- Boston Crab's qa.rex on a story folder of its own
  use strict arg doc, q, choices
  if choices~items < 2 then raise syntax 93.900 array("give at least two choices, one a line: the reader weighs each")
  if .File~separator \== "/" then raise syntax 93.900 array("the SLAM reader runs where there is a POSIX shell")
  pkg = self~estate(self~setting("slam", "oorexx_slam_bostoncrab_v0.61"))
  words = self~words(pkg)
  dir = self~scratch("ood-reader-ask")
  call put dir"/story.txt", doc
  qs = "Q|"q~changeStr("|", "/")
  do c over choices
    qs = qs || "0a"x || "A|"c~changeStr("|", "/")
  end
  call put dir"/questions.txt", qs || "0a"x
  do f over .array~of("concepts.words", "lexicon.words", "rules.words")
    call put dir"/"f, get(words"/"f)
  end
  out = self~shell(pkg, "rexx '"pkg"/qa.rex' '"dir"'")
  self~drop(dir)
  return self~slamAnswer(out)

::method slamAnswer private               -- "answer: ..." and each choice's standing, from qa.rex's report
  use strict arg out
  lines = .array~new
  do l over out
    s = l~strip
    if s~left(7) == "answer:" then lines~append(s~substr(8)~strip)
    else if s~left(4) == "not:", s~pos(" - ") > 0 then lines~append("  " s)
  end
  if lines~items = 0 then raise syntax 93.900 array("the reader gave no answer:" out~makeString("L", " / ")~left(200))
  return lines~makeString("L", "0a"x)

::method words private                    -- the package's vocabulary, compiled once into a cache of its own
  use strict arg pkg
  ver = pkg~substr(pkg~lastPos("/") + 1)
  cache = self~tempRoot"/ood-reader-"ver
  if SysFileExists(cache"/concepts.words") then return cache
  call SysMkDir cache
  call SysMkDir cache"/wordnet"
  do f over .array~of("concepts.src", "lexicon.src", "lexicon_uk.src", "rules.src")
    if SysFileExists(pkg"/"f) then call put cache"/"f, get(pkg"/"f)
  end
  call SysFileTree pkg"/wordnet/*.src", "w.", "FO"
  do i = 1 to w.0
    call put cache"/wordnet/"filespec("name", w.i), get(w.i)
  end
  out = self~shell(pkg, "rexx '"pkg"/compile.rex' '"cache"' quiet")
  if \SysFileExists(cache"/concepts.words") then raise syntax 93.900 array("the vocabulary did not compile:" out~makeString("L", " / ")~left(200))
  return cache

::method shell private                    -- a child process with the package's environment: its output lines
  use strict arg pkg, cmd
  root = self~estateRoot
  out = .array~new; err = .array~new
  full = "ALCHEMY_REPO_ROOT='"root"' bash -c "". '"pkg"/wordnet/env.sh' && cd '"pkg"' && "cmd""""
  address system full with output using (out) error using (err)
  if rc \= 0 then raise syntax 93.900 array("rc" rc":" err~makeString("L", " / ")~left(200))
  return out

::method byCommand private                -- the model command: the question on standard input, the answer on standard output
  use strict arg doc, q, choices
  cmd = self~setting("command")
  self~needsPrograms
  if cmd == "" then raise syntax 93.900 array("no model command is set")
  prompt = .array~new
  prompt~append("Answer the question from the document only.")
  prompt~append("If the document does not support one answer, say CANNOT TELL.")
  prompt~append("")
  prompt~append("Document:")
  do l over doc~makeArray("0a"x); prompt~append(l); end
  prompt~append("")
  prompt~append("Question:" q)
  if choices~items > 0 then do
    prompt~append("Choices:")
    do c over choices; prompt~append("-" c); end
  end
  out = .array~new; err = .array~new
  address system cmd with input using (prompt) output using (out) error using (err)
  if rc \= 0 then raise syntax 93.900 array("the model command ended with" rc":" err~makeString("L", " / ")~left(200))
  return out~makeString("L", "0a"x)~strip

::method needsPrograms private              -- (v0.81) in a browser there are none: said, not a missing setting
  if wordPos(.RexxInfo~platform~upper, "EMSCRIPTEN NODE BROWSER") > 0 then if \SysFileExists("/bin/sh") then -
    raise syntax 93.900 array("the reader runs a program on this computer, which a browser does not allow: run the form outside a browser")
  return

::method estate private
  use strict arg pkg
  return self~estateRoot"/packages/"pkg
::method estateRoot private               -- the estate checkout (ESTATE_PACKAGES is its packages folder)
  self~needsPrograms
  e = value("ESTATE_PACKAGES", , "ENVIRONMENT")
  if e == "" then raise syntax 93.900 array("ESTATE_PACKAGES is not set: the SLAM reader is needed")
  e = e~strip("T", "/")
  if e~right(9) \== "/packages" then raise syntax 93.900 array("ESTATE_PACKAGES is not an estate's packages folder:" e)
  return e~left(e~length - 9)

::method tempRoot private
  t = value("TMPDIR", , "ENVIRONMENT")
  if t == "" then t = "/tmp"
  return t~strip("T", "/")
::method scratch private
  use strict arg stem
  d = SysTempFileName(self~tempRoot"/"stem"-?????")
  call SysMkDir d
  return d
::method drop private
  use strict arg dir
  call SysFileTree dir"/*", "f.", "FOS"
  do i = 1 to f.0; call SysFileDelete f.i; end
  call SysFileTree dir"/*", "f.", "DOS"
  do i = f.0 to 1 by -1; call SysRmDir f.i; end
  call SysRmDir dir

::routine put
  use strict arg f, t
  s = .stream~new(f); s~open("write replace"); s~charOut(t); s~close
  return
::routine get
  use strict arg f
  s = .stream~new(f)
  if s~query("exists") == "" then raise syntax 93.900 array("no file" f)
  s~open("read"); t = s~charIn(1, s~chars); s~close
  return t

::requires "OodComponent.cls"
