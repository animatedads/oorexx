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

/* oodlayout.rex -- code layout from the command line (v0.63): ooRexx files
   laid out with a layout (OodLayout.cls), as the studio lays out its code.

   usage: rexx tools/oodlayout.rex [--layout ID|FILE] [--write | --check] FILE ...
     --layout   a shipped layout's id (designer oodialog capitals lowercase
                tabs endbody), one of ~/.ood-layouts, or a layout file; else
                the person's choice (OOD_LAYOUT, ~/.ood-layout), else the
                designer's own
     --write    each file replaced by its layout (unchanged ones left alone)
     --check    nothing written; exit 1 when a file is not laid out so (for a
                commit hook or a build)
     neither    the laid-out text on standard output
   A file whose layout would change what it means is refused and left as it
   is (exit 2).  Progress goes through the estate's logging framework
   (oorexx_logging_v0.7) when ESTATE_PACKAGES has it, else one line a file.
   REXX_PATH must reach the designer's src/.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */
parse arg args
mode = "show"; which = ""; files = .array~new
do while args \== ""
  parse var args a args
  select
    when a == "--write" then mode = "write"
    when a == "--check" then mode = "check"
    when a == "--layout" then parse var args which args
    otherwise files~append(a)
  end
end
if files~items = 0 then do
  .error~lineout("usage: rexx tools/oodlayout.rex [--layout ID|FILE] [--write | --check] FILE ...")
  return 2
end
log = .OodLayoutLog~new
signal on syntax name noLayout
if which == "" then layout = .OodLayout~chosen(.nil)[1]
else layout = .OodLayout~named(which)
signal off syntax
log~say("oodlayout: layout" layout~name "("mode"," files~items "file(s))")
worst = 0
do f over files
  worst = max(worst, layOutFile(f, layout, mode, log))
end
return worst
noLayout:
  .error~lineout("oodlayout:" condition("O")["ADDITIONAL"][1])
  return 2

layOutFile: procedure                     -- one file: 0 laid out (or shown), 1 not laid out (--check), 2 refused or missing
  use strict arg f, layout, mode, log
  s = .stream~new(f)
  if s~query("exists") == "" then do; log~warn("oodlayout:" f "is not there"); return 2; end
  s~open("READ"); text = s~charIn(1, s~chars); s~close
  signal on syntax name refused
  new = layout~format(text)
  signal off syntax
  select
    when mode == "show" then call charout , new
    when new == text then log~say("oodlayout:" f "laid out already")
    when mode == "check" then do; log~warn("oodlayout:" f "is not laid out as" layout~name); return 1; end
    otherwise do
      s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(new); s~close
      log~say("oodlayout:" f "laid out")
    end
  end
  return 0
refused:
  log~warn("oodlayout:" f "refused:" condition("O")["ADDITIONAL"][1])
  return 2

-- progress: the estate's logging framework when it is there, else plain lines
::class OodLayoutLog
::method init
  expose logger
  logger = .nil
  e = value("ESTATE_PACKAGES", , "ENVIRONMENT")
  if e == "" then return
  core = e"/oorexx_logging_v0.7/src/LoggingCore.cls"
  if \SysIsFile(core) then return
  signal on syntax name plain
  .context~package~addPackage(.context~package~loadPackage(core))
  service = .context~package~findClass("LogService")~new("oodlayout")
  service~addTarget(.OodLayoutStream~new)
  logC = .context~package~findClass("Log")
  service~addRule(.context~package~findClass("LogRule")~new("oodlayout-progress", "oodlayout", "OODLAYOUTLOG", "RUN", -
    logC~INTERNAL, logC~INTERNAL, logC~INFO, .nil, .array~of("progress")))
  logger = service~loggerFor(self, "RUN", .array~new, logC~INTERNAL)
plain:
  return
::method say
  expose logger
  use strict arg text
  if logger == .nil then do; .error~lineout(text); return; end
  logger~log(.context~package~findClass("Log")~INFO, text)
::method warn
  expose logger
  use strict arg text
  if logger == .nil then do; .error~lineout(text); return; end
  logger~log(.context~package~findClass("Log")~WARN, text)

::class OodLayoutStream                   -- the progress lines, on standard error
::attribute name get
::attribute scope get
::method init
  expose name scope
  name = "progress"
  scope = .context~package~findClass("Log")~normalizeScope(.context~package~findClass("Log")~INTERNAL)~disclosure
::method accept public
  use strict arg event
  p = event~payload
  if p == .nil then p = ""
  .error~lineout(event~occurredAt event~levelName~left(5) p~string)
  return .true

::requires "OodLayout.cls"
