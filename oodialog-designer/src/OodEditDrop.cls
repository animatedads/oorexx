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

/* OodEditDrop.cls -- what OodRichEdit does with something dropped on it.
   A drop is an OodDropPayload; the editor asks its drop handlers in order,
   and the first that accepts it decides what happens.  Pluggable: hand the
   editor's dropHandlers another OodDropHandler (first, to be asked first).
   Text a handler puts in carries the origin DROP:<handler>, so the guards
   see it as they see typing, and provenance says where it came from.
   Where drops come from: the editor's own selection dragged (moved, or
   copied with Ctrl), another editor in the dialog, or any control whose
   drag the program runs the way upstream's dragNdrop sample does
   (OodRichEditHost~richEditDropAt).  Upstream ooDialog has no drop from
   outside the program (files from the desktop): see docs/RICHEDIT.md.
   Design: docs/RICHEDIT.md ("Drop").  Architecture: Tom Dyer.
   Code: Claude (Opus 5.5).                                                  */

/* OodDropPayload: kind TEXT (data: a string), FILES (data: an Array of
   file names) or OBJECT (data: any object; dropText or string makes it
   text).  source: a few words on where it came from.  sourceEditor and
   sourceRange: an editor's own selection being dragged.  copy: .true to
   copy, .false to move (only an editor's text can move). */
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodDropPayload public
::attribute kind
::attribute data
::attribute source
::attribute sourceEditor
::attribute sourceRange
::attribute copy
::method init
  expose kind data source sourceEditor sourceRange copy
  use strict arg kind, data, source = "", sourceEditor = .nil, sourceRange = .nil, copy = .true
::method text                           -- the payload as text, whatever its kind
  expose kind data
  if kind == "FILES" then return data~makeString("L", "0a"x)
  if kind == "OBJECT" then do
    if data~hasMethod("DROPTEXT") then return data~dropText
    return data~string
  end
  return data

/* OodDropHandler: the interface.  id; accepts(editor, payload, offset);
   drop(editor, payload, offset) -> .true if it did something. */
::class OodDropHandler public
::method id
  return self~class~id~lower
::method accepts
  use strict arg editor, payload, offset
  return .false
::method drop
  use strict arg editor, payload, offset
  return .false

/* OodTextDrop: TEXT is put in at the drop point.  The editor's own
   selection dropped on itself moves (one undo step), or copies with Ctrl;
   dropped inside itself it stays where it is. */
::class OodTextDrop public subclass OodDropHandler
::method id
  return "text"
::method accepts
  use strict arg editor, payload, offset
  return payload~kind == "TEXT"
::method drop
  use strict arg editor, payload, offset
  text = payload~data
  r = payload~sourceRange
  if payload~sourceEditor == editor & r \== .nil then do
    if offset >= r[1] & offset <= r[2] then return .true      -- dropped on itself
    if \payload~copy then do                                  -- a move: out from there, in here, one step
      editor~undoStack~openGroup(editor~sel)
      if offset > r[2] then do
        editor~edit(r[1], r[2], "", "USER")
        offset -= r[2] - r[1]
      end
      else editor~edit(r[1], r[2], "", "USER")
      editor~edit(offset, offset, text, "USER")
      editor~undoStack~closeGroup
      editor~select(offset, offset + text~length)
      return .true
    end
  end
  editor~edit(offset, offset, text, "DROP:"self~id)
  editor~select(offset, offset + text~length)
  return .true

/* OodFileDrop: FILES: their names, one to a line. */
::class OodFileDrop public subclass OodDropHandler
::method id
  return "files"
::method accepts
  use strict arg editor, payload, offset
  return payload~kind == "FILES"
::method drop
  use strict arg editor, payload, offset
  text = payload~text
  editor~edit(offset, offset, text, "DROP:"self~id)
  editor~select(offset, offset + text~length)
  return .true

/* OodObjectDrop: OBJECT: its dropText (or string) put in. */
::class OodObjectDrop public subclass OodDropHandler
::method id
  return "object"
::method accepts
  use strict arg editor, payload, offset
  return payload~kind == "OBJECT"
::method drop
  use strict arg editor, payload, offset
  text = payload~text
  editor~edit(offset, offset, text, "DROP:"self~id)
  editor~select(offset, offset + text~length)
  return .true
