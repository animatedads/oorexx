#!/usr/bin/env rexx
/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.                */
/* All rights reserved.                                                       */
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
/* Neither the name of Rexx Language Association nor the names                */
/* of its contributors may be used to endorse or promote products             */
/* derived from this software without specific prior written permission.      */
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
/* oodrun.rex -- run an ooDialog program natively on Linux, with the kit's Qt6 renderer.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-11-23.
 *
 *   rexx tools/oodrun.rex [--here] [--offscreen] [--steps FILE] PROGRAM.rex
 *
 * The program runs on your desktop, in a fresh directory under TMPDIR (as the Designer page runs it
 * in a fresh /home/rexx); a program the Designer bound to its example database gets a fresh copy of
 * that database.  --here runs it in its own directory instead.  --offscreen runs it with no window
 * (for scripts; give --steps).  --steps FILE plays a steps file against it (the Qt player's dialect,
 * as in the kit's tests).  The exit code is the program's.
 */
parse arg argline
here = .false
platform = ""
steps = ""
program = ""
do while argline \= ""
  argline = argline~strip
  if argline~left(1) == '"' then parse var argline '"' word '"' argline
  else parse var argline word argline
  select
    when word == "--here" then here = .true
    when word == "--offscreen" then platform = "offscreen"
    when word == "--steps" then parse var argline steps argline
    otherwise program = word
  end
end
if program == "" then do
  .error~lineout("usage: rexx tools/oodrun.rex [--here] [--offscreen] [--steps FILE] PROGRAM.rex")
  exit 2
end
trace off                               -- failing commands are reported, not traced
kit = filespec("location", .context~package~name)~strip("T", "/")
kit = kit~left(kit~lastPos("/") - 1)
runner = .OodRun~new(kit)
progress = .ToolProgress~new("oodrun", runner, "RUN")
runner~useLogger(progress~logger)
log = progress~logger
if platform == "" & value("DISPLAY",, "ENVIRONMENT") == "" & value("WAYLAND_DISPLAY",, "ENVIRONMENT") == "" then do
  log~log(.Log~ERROR, "no desktop here (neither DISPLAY nor WAYLAND_DISPLAY is set): run it from a desktop terminal, or give --offscreen with --steps")
  exit 2
end
if steps \== "" then steps = qualify(steps)
outcome = runner~run(program, here, platform, steps)
do line over runner~interesting(outcome["STDERR"])
  .error~lineout(line)
end
if outcome["ERROR"] \== "" then log~log(.Log~ERROR, outcome["ERROR"])
if outcome["STOPPED"] then log~log(.Log~INFO, "stopped by Ctrl+C")
else log~log(.Log~INFO, "ended with" outcome["CODE"])
if \here then address system 'rm -rf "'runner~work'"'
exit outcome["CODE"]

::requires "OodRun.cls"
