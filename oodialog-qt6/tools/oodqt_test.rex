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
/* oodqt_test.rex -- run ooDialog test programs on the Qt6 renderer, offscreen
 * by default; --platform xcb runs them on an X server (DISPLAY), e.g. under xvfb-run.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-11-14.
 *
 *   rexx tools/oodqt_test.rex [--shots DIR] [--tree DIR] test.rex [test.rex ...]
 *
 * Each program runs in a fresh directory under TMPDIR, as the page runs it in a
 * fresh /home/rexx: the program, its TEST.files/, and ooDialog.cls, oodWeb.cls and
 * ooShapes.cls.  --tree DIR adds a whole directory (upstream's samples), as the
 * browser harness's --tree does.  /home/rexx in the steps and the .expect means
 * that directory.
 *
 * The same tests as the browser harness (oodialog-wasm/tools/oodtest.py):
 * test.steps beside a test drives it (played by the renderer, OODQT_STEPS),
 * and its output must equal test.expect when that exists.  Each program runs
 * as a separate rexx process with a 90-second limit.
 * Needs on REXX_PATH: oodialog-qt6/src (js.cls), oodialog-wasm/dist
 * (ooDialog.cls, oodWeb.cls, ooShapes.cls), and the alchemy logging packages
 * (oorexx_logging_stream_target_v0.1/src) for the progress log; liboodqt.so
 * on LD_LIBRARY_PATH.  Exit 0 only if every test passes.
 */
parse arg argline
shots = ""
tree = ""
platform = "offscreen"
tests = .array~new
do while argline \= ""
  parse var argline word argline
  if word == "--shots" then parse var argline shots argline
  else if word == "--tree" then parse var argline tree argline
  else if word == "--platform" then parse var argline platform argline
  else tests~append(word)
end
if tests~items == 0 then do
  .error~lineout("usage: rexx oodqt_test.rex [--shots DIR] [--tree DIR] [--platform offscreen|xcb] test.rex [test.rex ...]")
  exit 2
end
runner = .OodQtTest~new
runner~useLogger(.ToolProgress~new("oodqt-test", runner, "RUN")~logger)
exit runner~run(tests, shots, tree, platform)

::requires "OodQtTest.cls"
