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

/* OodEditAssist.cls -- code assist for OodRichEdit: providers propose, the
   guards vet every proposal before anyone sees it, and only a person's
   accept puts one into the text, marked with the provider as its origin.
   An LLM is one provider among others (OodCallbackProvider).
   Design: docs/RICHEDIT.md ("Assist").  Architecture: Tom Dyer.
   Code: Claude (Opus 5.5).                                                  */

/* OodProposal: replace the text from offset replaceStart to replaceEnd (not
   included) with text.  source: the provider's id.  findings: what the
   guards said at PROPOSE. */
::class OodProposal public
::attribute text
::attribute replaceStart
::attribute replaceEnd
::attribute label
::attribute source
::attribute findings
::method init
  expose text replaceStart replaceEnd label source findings
  use strict arg text, replaceStart, replaceEnd, label = (text), source = ""
  findings = .array~new
::method string
  expose text source
  return source":" text

/* An assist request: what a provider may see.  The text of this field only,
   the caret, the word before it, the language's name and the field's
   purpose and audience (OodFieldContext~forAssist), never the actor. */
::class OodAssistRequest public
::attribute text
::attribute caret
::attribute prefix
::attribute prefixStart
::attribute language
::attribute field
::method init
  expose text caret prefix prefixStart language field
  use strict arg text, caret, prefix, prefixStart, language, field

/* OodAssistProvider: the interface.  id; propose(request) -> an Array of
   OodProposal. */
::class OodAssistProvider public
::method id
  return self~class~id~lower
::method propose
  use strict arg request
  return .array~new

/* OodWordProvider: words already in the text that start with the prefix. */
::class OodWordProvider public subclass OodAssistProvider
::method id
  return "words"
::method propose
  use strict arg request
  out = .array~new
  p = request~prefix
  if p~length < 2 then return out
  seen = .set~new
  seen~put(p~lower)
  text = request~text
  i = 1; n = text~length
  word = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"
  do while i <= n
    a = text~verify(word, "M", i)
    if a = 0 then leave
    b = text~verify(word, "N", a)
    if b = 0 then b = n + 1
    w = text~substr(a, b - a)
    if a \= request~prefixStart then if w~length > p~length then
      if w~left(p~length)~caselessEquals(p) then if \seen~hasItem(w~lower) then do
        seen~put(w~lower)
        out~append(.OodProposal~new(w, request~prefixStart, request~caret, w, self~id))
      end
    i = b
  end
  return out

/* OodKeywordProvider: the language's keywords that start with the prefix. */
::class OodKeywordProvider public subclass OodAssistProvider
::attribute language
::method init
  expose language
  use strict arg language
::method id
  return "keywords"
::method propose
  expose language
  use strict arg request
  out = .array~new
  p = request~prefix
  if p == "" then return out
  do k over language~keywords
    if k~length > p~length & k~left(p~length)~caselessEquals(p) then
      out~append(.OodProposal~new(k, request~prefixStart, request~caret, k, self~id))
  end
  return out

/* OodCallbackProvider: any object with complete(request), answering an
   Array of strings or of OodProposal.  This is where an LLM bridge goes:
   the host owns the model, its timeout, and what it may see.  A string
   answer is inserted at the caret. */
::class OodCallbackProvider public subclass OodAssistProvider
::attribute target
::method init
  expose target name
  use strict arg target, name = "llm"
::method id
  expose name
  return name
::method propose
  expose target
  use strict arg request
  out = .array~new
  answer = target~complete(request)
  if answer == .nil then return out
  if \answer~isA(.array) then answer = .array~of(answer)
  do a over answer
    if a~isA(.OodProposal) then do
      a~source = self~id
      out~append(a)
    end
    else out~append(.OodProposal~new(a~string, request~caret, request~caret, a~string, self~id))
  end
  return out

/* OodAssistBroker: asks every provider, vets every proposal with the guards
   at PROPOSE (on the whole text as it would read), drops the BLOCKed ones,
   keeps the others' findings, and applies an accepted one with its origin.
   A provider that fails is left out, and its error kept in lastErrors. */
::class OodAssistBroker public
::attribute guards
::attribute field
::attribute lastErrors
::attribute lastDropped
::method init
  expose providers guards field lastErrors lastDropped
  use strict arg guards = (.OodGuardChain~new), field = (.OodFieldContext~new)
  providers = .array~new
  lastErrors = .array~new
  lastDropped = .array~new
::method add
  expose providers
  use strict arg provider
  providers~append(provider)
  return self
::method providers
  expose providers
  return providers~copy
::method request                        -- the request for a buffer, a caret and a language
  expose field
  use strict arg buf, caret, lang
  text = buf~text
  a = caret
  do while a > 1
    if \lang~isWordChar(text~substr(a - 1, 1)) then leave
    a -= 1
  end
  return .OodAssistRequest~new(text, caret, text~substr(a, caret - a), a, lang~name, field~forAssist)
::method propose
  expose providers guards field lastErrors lastDropped
  use strict arg request
  lastErrors = .array~new
  lastDropped = .array~new
  out = .array~new
  do p over providers
    got = self~ask(p, request)
    if got == .nil then iterate
    do prop over got
      after = request~text~left(prop~replaceStart - 1) || prop~text || request~text~substr(prop~replaceEnd)
      v = guards~verdict("PROPOSE", after, field)
      mine = .array~new                -- the findings that touch the proposal's own text
      a = prop~replaceStart; b = a + prop~text~length
      do f over v~findings
        if f~start < b & f~start + f~length > a then mine~append(f)
      end
      prop~findings = mine
      if .OodVerdict~new("PROPOSE", mine)~decision == "BLOCK" then lastDropped~append(prop)
      else out~append(prop)
    end
  end
  return out
::method ask private                    -- one provider's proposals; .nil, and the error kept, if it fails
  expose lastErrors
  use strict arg p, request
  signal on syntax name failed
  return p~propose(request)
failed:
  lastErrors~append(p~id":" condition("O")["MESSAGE"])
  return .nil
::method accept                         -- puts a proposal into the buffer; answers the OodTextChange
  use strict arg buf, proposal
  return buf~replace(proposal~replaceStart, proposal~replaceEnd, proposal~text, "ASSIST:"proposal~source)

::requires "OodEditModel.cls"
::requires "OodEditGuard.cls"
