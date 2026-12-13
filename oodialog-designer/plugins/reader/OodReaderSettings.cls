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

/* OodReaderSettings.cls -- the evidence reader's settings, taken from a
   builder (the studio's dialog, or the page's form):
     ENGINE     slam (the SLAM reader on this computer) or command
     SLAM       the SLAM reader's package
     COMMAND    the model command (engine=command)
     ENDPOINT   where the command sends (engine=command)
     RESIDENCY  where that is (engine=slam: LOCAL)
   apply returns "" when the settings are the component's, else why not.
   No ooDialog here.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).     */

::class OodReaderSettings public
::method apply class
  use strict arg d, name, v
  text = d~getProp(name, "settings")
  byCommand = oodAt(v, "ENGINE")~caselessEquals("command")
  slam = oodAt(v, "SLAM")~strip
  if slam == "" then slam = "oorexx_slam_bostoncrab_v0.61"
  cmd = oodAt(v, "COMMAND")~strip
  ep = oodAt(v, "ENDPOINT")~strip
  res = oodAt(v, "RESIDENCY")~strip~upper
  if byCommand then do
    if cmd == "" then return oodT("comp.reader.needCommand")
    if ep == "" | ep~left(6) == "local:" | res == "" | res == "LOCAL" then return oodT("comp.reader.needEndpoint")
    text = oodSettingsAdd(text, "engine", "command")
  end
  else do
    ep = "local:boston-crab"; res = "LOCAL"
    text = oodSettingsAdd(text, "engine", "slam")
  end
  why = oodEndpointProblem(ep, res, d~getProp("form", "residency"))
  if why \== "" then return why
  text = oodSettingsAdd(text, "slam", slam)
  text = oodSettingsAdd(text, "command", cmd)
  text = oodSettingsAdd(text, "endpoint", ep)
  text = oodSettingsAdd(text, "residency", res)
  d~setProp(name, "settings", text)
  return ""

::requires "OodComponents.cls"
