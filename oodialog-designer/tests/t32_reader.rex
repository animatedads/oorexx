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

/* t32_reader.rex -- the evidence reader component (v0.58), without a dialog:
   placed on a design; its SLAM endpoint is LOCAL and passes a UK form; a
   model command's endpoint in the US is refused under a UK form, both when
   the program is made and when the component starts; the SLAM reader
   (Boston Crab, the estate's) answers what a story supports and says CANNOT
   TELL where it does not; a model command (a stand-in) is given the
   question on standard input; the answer is shown and ANSWERED fired.
   The SLAM and command checks need a child process (native ooRexx): under
   ooRexx/WASM they are skipped and said so.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t32_reader.rex PLUGINS     (ESTATE_PACKAGES set)              */
parse arg plugins
checks = 0; fails = 0; skipped = 0
here = filespec("location", .context~package~name)
if plugins == "" then plugins = here"../plugins"

shelf = .OodComponentShelf~new(plugins)
d = .OodDesign~new("Reader")
d~setProp("form", "residency", "UK")
r = shelf~place(d, "reader", 10, 10)
call check "a reader placed: its eight members and its object", r == "reader1" & words(d~controlNames) == 9
call check "  its SLAM endpoint is local, LOCAL in the data map", d~dataMap[1]["PROTECTION"] == "LOCAL" & d~dataMap[1]["PROBLEM"] == ""
call check "  the program is made under a UK residency", d~generate~pos("OodReaderComponent~new") > 0
d~setProp(r, "settings", "engine=command;command=claude -p;endpoint=https://api.anthropic.com;residency=US")
call check "a model command sending to the US: refused under a UK form", refused("d~generate", "residency is UK")
call check "  and when the component starts", refused(".OodReaderComponent~new(.StubDialog~new, 'r', 'engine=command;endpoint=https://api.anthropic.com;residency=US', '', 'UK')", "residency is UK")
d~setProp("form", "residency", "ANY")
call check "  made when the form allows anywhere, shown TLS", d~generate~pos("OodReaderComponent~new") > 0 & d~dataMap[1]["PROTECTION"] == "TLS"

native = .true
signal on syntax name noShell
o = .array~new
address system "true" with output using (o)
if rc \= 0 then native = .false
signal off syntax
signal shellKnown
noShell:
native = .false
shellKnown:

dlg = .StubDialog~new
do n over .array~of("rDoc", "rQ", "rChoices", "rAnswer")
  dlg~add(n)
end
members = "document=rDoc question=rQ choices=rChoices answer=rAnswer"
story = "Pip walked to the hedge." || "0a"x || "Suddenly, the hedge began to shake." || "0a"x || "A small ear appeared." || "0a"x || "It was Tim the rabbit."
if native & value("ESTATE_PACKAGES", , "ENVIRONMENT") \== "" then do
  s = .OodReaderComponent~new(dlg, "r", "engine=slam;slam=oorexx_slam_bostoncrab_v0.61;endpoint=local:boston-crab;residency=LOCAL", members, "UK")
  dlg~ctl("rDoc")~setText(story)
  dlg~ctl("rQ")~setText("Who did Pip find in the hedge?")
  dlg~ctl("rChoices")~setText("A fox" || "0d0a"x || "Tim the rabbit")
  s~ask
  call check "the SLAM reader: the answer the story supports", s~answer~word(1) == "Tim" & dlg~fired~word(1) == "ANSWERED"
  call check "  shown in the answer member", dlg~ctl("rAnswer")~getText~pos("Tim the rabbit") > 0
  dlg~ctl("rDoc")~setText("Pip walked to the bush." || "0a"x || "Pip shook the bush." || "0a"x || "A little nose appeared." || "0a"x || "It was Molly the mouse.")
  dlg~ctl("rQ")~setText("Who did Pip find in the bush?")
  dlg~ctl("rChoices")~setText("Molly the mouse" || "0a"x || "A fox")
  s~ask
  call check "  CANNOT TELL where the story does not say it was found there", s~answer~left(11) == "CANNOT TELL"
  call check "  with each choice's standing", s~answer~pos("Molly the mouse") > 0 & s~answer~pos("A fox") > 0
  dlg~ctl("rChoices")~setText("Molly the mouse")
  s~ask
  call check "  one choice is not enough: an ERROR, said", dlg~fired~word(1) == "ERROR" & dlg~ctl("rAnswer")~getText~pos("two choices") > 0
end
else do; say "  skip the SLAM reader (no child process, or no ESTATE_PACKAGES)"; skipped += 4; end
if native then do
  m = .OodReaderComponent~new(dlg, "m", "engine=command;command=rexx '"here"data/fakemodel.rex';endpoint=https://model.example.com;residency=UK", members, "UK")
  dlg~ctl("rDoc")~setText(story); dlg~ctl("rQ")~setText("Who?"); dlg~ctl("rChoices")~setText("A fox" || "0a"x || "Tim the rabbit")
  m~ask
  call check "a model command: given the choices on standard input, its answer shown", m~answer == "Tim the rabbit" & dlg~ctl("rAnswer")~getText == "Tim the rabbit"
end
else do; say "  skip the model command (no child process)"; skipped += 1; end
dlg~ctl("rQ")~setText("")
.OodReaderComponent~new(dlg, "e", "engine=slam;endpoint=local:boston-crab;residency=LOCAL", members, "UK")~ask
call check "no question: asked for one, nothing run", dlg~ctl("rAnswer")~getText~pos("question") > 0

say "t32_reader:" checks - fails "of" checks "checks passed" || copies(" ("skipped "skipped: native only)", skipped > 0)
if fails > 0 then return 1
return 0

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do; say "  FAIL" label; fails += 1; end
  return

refused: procedure expose d
  use arg code, want
  signal on syntax name no
  interpret "probe =" code
  return .false
no:
  m = condition("O")~at("ADDITIONAL")
  if m == .nil then return .false
  return m~makeString("L", " ")~pos(want) > 0

::class StubDialog
::attribute fired
::method init
  expose ctls
  ctls = .directory~new
  self~fired = ""
::method add
  expose ctls
  use strict arg n
  ctls[n~upper] = .StubControl~new
::method ctl
  expose ctls
  use strict arg n
  return ctls[n~upper]
::method hasMethod
  expose ctls
  use strict arg n
  return ctls~hasIndex(n~upper) | n~upper~left(3) == "ON_"
::method unknown
  expose ctls
  use arg n, args
  if ctls~hasIndex(n) then return ctls[n]
  if n~left(3) == "ON_" then do
    parse var n "ON_" . "_" ev
    a = ""
    if args~items > 0 then a = args[1]
    self~fired = (ev a)~strip
    return 0
  end
  raise syntax 97.1 array(self, n)

::class StubControl
::method init
  expose t
  t = ""
::method getText
  expose t
  return t
::method setText
  expose t
  use strict arg t

::requires "OodComponents.cls"
::requires "OodReaderComponent.cls"
