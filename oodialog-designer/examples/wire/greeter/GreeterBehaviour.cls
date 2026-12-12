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

/* GreeterBehaviour.cls -- the Greeter's behaviour, ordinary ooRexx Wire
   behaviour: it reads the text input and answers through event~ui only.
   Architecture: Tom Dyer.  Wire's runtime: ChatGPT.  This behaviour and
   the Greeter: Claude (Opus 5.5).                                           */
::class GreeterBehaviour public
::method init
  expose count
  count = 0
::method greet
  expose count
  use strict arg event
  ui = event~ui
  name = ui~byId("name")~value
  if name == .nil then name = ""
  name = name~strip
  count += 1
  if name == "" then answer = "Hello, whoever you are."
  else answer = "Hello," name"."
  ui~byId("answer")~text = answer
  log = ui~byId("log")~value
  if log == .nil then log = ""
  ui~byId("log")~value = log || count":" answer || "0a"x
  return answer

::routine greeter public                   -- the Greeter's composition, as the Builder binds it
  use strict arg file, renderer
  here = filespec("location", .context~package~name)
  if \SysFileExists(file) then file = here || file
  app = .OodWireApp~new(.OodWireDefinition~fromFile(file), .directory~new, renderer)
  app~behaviour("greeter", .GreeterBehaviour~new)
  app~load
  app~bind("greet-click", "greet", "Click", "greeter", "greet")
  return app

::requires "OodWireApp.cls"
