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

/* OodAndroidPreview.cls -- .Android as the oorexx_android app had it at
   0.1-dev14, on the emulated phone (OodPhoneModel.cls): for a program made
   for a phone when that package's android.cls is not at hand.  With it at
   hand the studio runs the real android.cls on OodAndroidWire.cls instead,
   and that has everything the package has.
   Design: docs/ANDROID.md.  Architecture: Tom Dyer.  Code: Claude (Fable 5.2). */

::class Android public
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-31"
::method unknown class                    -- every message is the phone's
  use arg name, args
  forward to (.OodPhone) message (name) arguments (args)
::method toast class;   forward to (.OodPhone)
::method title class;   forward to (.OodPhone)
::method view class;    forward to (.OodPhone)
::method flush class;   .OodPhone~flush; return self
::method post class;    return self      -- (no wire here)
::method pump class;    forward to (.OodPhone)
::method stop class;    forward to (.OodPhone)
::method clear class;   forward to (.OodPhone)
::method reset class;   forward to (.OodPhone)

::class AndroidEvent public                -- (there for a program that names the class)
::attribute view get
::attribute name get
::attribute extra get
::method init
  expose view name extra
  use strict arg view, name, extra
::method dispatch
  expose view name extra
  return .OodPhone~fire(view, name, extra)

::requires "OodPhoneModel.cls"
