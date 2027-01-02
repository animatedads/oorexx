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
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodProposal public
::attribute text
::attribute replaceStart
::attribute replaceEnd
::attribute label
::attribute source
::attribute findings
::attribute kind                       -- CLASS METHOD VARIABLE KEYWORD WORD TEXT: the popup's letter
::attribute detail                     -- one line beside it: a signature, "built-in class"
::attribute doc                        -- longer text, for the tooltip of the item chosen
::method init
  expose text replaceStart replaceEnd label source findings kind detail doc
  use strict arg text, replaceStart, replaceEnd, label = (text), source = "", kind = "TEXT", detail = "", doc = ""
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
::attribute asked                      -- .true: Ctrl+Space, or the list already open; .false: typing may open it
::attribute typed                      -- the character just typed ("" if none)
::method init
  expose text caret prefix prefixStart language field asked typed
  use strict arg text, caret, prefix, prefixStart, language, field, asked = .true, typed = ""
::method before                        -- the text of the caret's line before the caret
  expose text caret
  head = text~left(caret - 1)
  p = head~lastPos("0a"x)
  return head~substr(p + 1)

/* OodAssistProvider: the interface.  id; propose(request) -> an Array of
   OodProposal. */
::class OodAssistProvider public
::method id
  return self~class~id~lower
::method propose
  use strict arg request
  return .array~new
-- when typing may open the list without Ctrl+Space: a trigger character just
-- typed, or a prefix at least minPrefix long (0: never by length)
::method triggers
  return ""
::method minPrefix
  return 0
::method autoFor
  use strict arg request
  if request~asked then return .true
  t = request~typed
  if t \== "" & self~triggers~pos(t) > 0 then return .true
  return self~minPrefix > 0 & request~prefix~length >= self~minPrefix & t \== ""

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
        out~append(.OodProposal~new(w, request~prefixStart, request~caret, w, self~id, "WORD", "in the text"))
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
      out~append(.OodProposal~new(k, request~prefixStart, request~caret, k, self~id, "KEYWORD", "keyword"))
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
::method addFirst                       -- a provider asked before the others (its proposals listed first)
  expose providers
  use strict arg provider
  providers~insert(provider, .nil)
  return self
::method providers
  expose providers
  return providers~copy
::method request                        -- the request for a buffer, a caret and a language
  expose field
  use strict arg buf, caret, lang, asked = .true, typed = ""
  text = buf~text
  a = caret
  do while a > 1
    if \lang~isWordChar(text~substr(a - 1, 1)) then leave
    a -= 1
  end
  return .OodAssistRequest~new(text, caret, text~substr(a, caret - a), a, lang~name, field~forAssist, asked, typed)
::method propose
  expose providers guards field lastErrors lastDropped
  use strict arg request
  lastErrors = .array~new
  lastDropped = .array~new
  out = .array~new
  seen = .set~new                        -- the first provider to propose a text wins
  do p over providers
    if \p~autoFor(request) then iterate
    got = self~ask(p, request)
    if got == .nil then iterate
    do prop over got
      if seen~hasItem(prop~text) then iterate
      seen~put(prop~text)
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

/* Hover: what a tooltip says about a place in the text.  A provider answers
   an OodHover or .nil; the broker joins every provider's answer.  Pluggable
   as completion is: hand the editor's hovers any OodHoverProvider. */
::class OodHover public
::attribute text                       -- lines, "0a"x between
::attribute start
::attribute length
::attribute source
::method init
  expose text start length source
  use strict arg text, start, length, source = ""

/* OodHoverRequest: the text, the offset pointed at, the word there and where
   it starts, the language's name, and the editor's current findings. */
::class OodHoverRequest public
::attribute text
::attribute offset
::attribute word
::attribute wordStart
::attribute language
::attribute findings
::method init
  expose text offset word wordStart language findings
  use strict arg text, offset, word, wordStart, language, findings = (.array~new)

::class OodHoverProvider public
::method id
  return self~class~id~lower
::method hover
  use strict arg request
  return .nil

/* OodFindingHover: the messages of the guards' findings under the pointer. */
::class OodFindingHover public subclass OodHoverProvider
::method id
  return "findings"
::method hover
  use strict arg request
  out = .array~new
  a = 0; b = 0
  do f over request~findings
    if request~offset < f~start | request~offset >= f~start + f~length then iterate
    out~append(f~severity":" f~message)
    if a = 0 then do; a = f~start; b = f~start + f~length; end
  end
  if out~items = 0 then return .nil
  return .OodHover~new(out~makeString("L", "0a"x), a, b - a, self~id)

/* OodHoverBroker: asks each provider; the answers, in provider order, joined. */
::class OodHoverBroker public
::method init
  expose providers
  providers = .array~new
::method add
  expose providers
  use strict arg provider
  providers~append(provider)
  return self
::method providers
  expose providers
  return providers~copy
::method request                        -- the request for an offset in a buffer
  use strict arg buf, offset, lang, findings = (.array~new)
  text = buf~text
  a = offset; b = offset
  do while a > 1; if \lang~isWordChar(text~substr(a - 1, 1)) then leave; a -= 1; end
  do while b <= text~length; if \lang~isWordChar(text~substr(b, 1)) then leave; b += 1; end
  return .OodHoverRequest~new(text, offset, text~substr(a, b - a), a, lang~name, findings)
::method hover
  expose providers
  use strict arg request
  lines = .array~new; first = .nil
  do p over providers
    h = self~ask(p, request)
    if h == .nil then iterate
    if first == .nil then first = h
    lines~append(h~text)
  end
  if first == .nil then return .nil
  return .OodHover~new(lines~makeString("L", "0a"x), first~start, first~length, first~source)
::method ask private                    -- a provider that fails says nothing
  use strict arg p, request
  signal on syntax name failed
  return p~hover(request)
failed:
  return .nil

::requires "OodEditModel.cls"
::requires "OodEditGuard.cls"
