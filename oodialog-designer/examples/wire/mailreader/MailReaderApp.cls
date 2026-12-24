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

/* MailReaderApp.cls -- the MailReader's composition: its definition, its
   sources (12 mailboxes, 200,000 messages, synthetic as in the C demo), its
   behaviour (Wire's own WireMailReaderBehaviour for a message chosen), and
   the bindings as the Builder makes them.
   Architecture: Tom Dyer.  Wire Direct Linux: ChatGPT.  This composition:
   Claude (Opus 5.5).                                                        */
::routine mailReader public
  use strict arg file, renderer
  here = filespec("location", .context~package~name)
  if \SysFileExists(file) then file = here || file
  sources = .directory~new
  sources["folders"] = .OodWireSyntheticRows~new(12, "folder")
  sources["messages"] = .OodWireSyntheticRows~new(200000, "message")
  app = .OodWireApp~new(.OodWireDefinition~fromFile(file), sources, renderer)
  app~load
  target = .WireElementTarget~new(app~model~ui, "message")
  selection = .WireSelectionProjection~new(.MailReaderDemoResolver~new, target, "value")
  app~behaviour("mailreader", .WireMailReaderBehaviour~new(.WireEventSubjectProjection~new("identity"), selection))
  app~behaviour("mail", .MailReaderBehaviour~new)
  app~bind("show-message", "messages", "SelectionChanged", "mailreader", "selectionChanged")
  app~bind("show-mailbox", "folders", "SelectionChanged", "mail", "showMailbox")
  return app

::requires "OodWireApp.cls"
::requires "MailReaderBehaviour.cls"
::requires "WireMailReaderBehaviour.cls"
::requires "WireSelectionProjection.cls"
::requires "WireEventSubjectProjection.cls"
::requires "WireElementTarget.cls"
