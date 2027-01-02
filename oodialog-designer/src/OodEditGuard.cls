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

/* OodEditGuard.cls -- guards for OodRichEdit: what may be written into a
   field, checked while typing, on every assist proposal and before the form
   saves.  A guard returns findings; a chain of guards gives a verdict.
   Design: docs/RICHEDIT.md ("Guards").  Architecture: Tom Dyer.
   Code: Claude (Opus 5.5).

   Stages: TYPE (live, cheap; shown as marks), PROPOSE (each assist proposal,
   before anyone sees it), COMMIT (the whole text, before it is saved).
   Severities: INFO < WARN < BLOCK.                                          */

/* OodFieldContext: what the form declares about the field, not guessed.
   purpose: e.g. "crm.case-note"; audience: "customer" or "internal";
   actor: who is writing (name, kind HUMAN or AI, permissions);
   locale: e.g. "en-GB".  An LLM asked for help is given the purpose, never
   the actor's permissions. */
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodFieldContext public
::attribute purpose
::attribute audience
::attribute actorName
::attribute actorKind
::attribute locale
::method init
  expose purpose audience actorName actorKind locale perms
  use strict arg purpose = "text", audience = "internal", actorName = "", actorKind = "HUMAN", locale = "en-GB"
  perms = .set~new
::method grant
  expose perms
  use strict arg permission
  perms~put(permission)
::method revoke
  expose perms
  use strict arg permission
  perms~remove(permission)
::method may
  expose perms
  use strict arg permission
  return perms~hasItem(permission)
::method forAssist                     -- what an assist provider may know: the purpose and audience, no actor
  expose purpose audience locale
  d = .directory~new
  d["PURPOSE"] = purpose; d["AUDIENCE"] = audience; d["LOCALE"] = locale
  return d

/* OodFinding: one thing a guard found.  start and length are offsets in the
   text checked. */
::class OodFinding public
::attribute start
::attribute length
::attribute severity
::attribute code
::attribute message
::attribute suggestion
::attribute guard
::method init
  expose start length severity code message suggestion guard
  use strict arg start, length, severity, code, message, suggestion = "", guard = ""
::method rank
  expose severity
  return .OodFinding~rankOf(severity)
::method rankOf class
  use strict arg severity
  return wordPos(severity, "INFO WARN BLOCK")
::method string
  expose start length severity code message
  return severity code "at" start"+"length":" message

/* OodVerdict: what a chain of guards says about a text at one stage. */
::class OodVerdict public
::attribute stage
::attribute findings
::method init
  expose stage findings
  use strict arg stage, findings
::method decision                      -- ALLOW, WARN or BLOCK
  expose findings
  worst = 0
  do f over findings
    worst = max(worst, f~rank)
  end
  if worst = 3 then return "BLOCK"
  if worst = 2 then return "WARN"
  return "ALLOW"
::method allowed
  return self~decision \== "BLOCK"
::method codes                         -- the findings' codes, blank-separated, in order
  expose findings
  out = ""
  do f over findings
    out = (out f~code)~strip
  end
  return out
::method report                        -- one line per finding
  expose stage findings
  out = .array~new
  out~append(stage":" self~decision)
  do f over findings
    out~append("  " || f~string)
  end
  return out~makeString("L", "0a"x)

/* OodGuard: the interface.  Subclass: id, stages, check(text, stage, ctx,
   buffer) answering an Array of OodFinding.  buffer, when given, is the
   OodTextBuffer the text came from (for provenance); .nil otherwise. */
::class OodGuard public
::method id
  return self~class~id
::method stages
  return "TYPE PROPOSE COMMIT"
::method check
  use strict arg text, stage, ctx, buffer = .nil
  return .array~new
-- the words of a text: an Array of [start, word]; a word is letters, digits,
-- and the characters some spellings put inside one (0 1 3 4 5 7 8 @ $ ' -)
::method words
  use strict arg text
  out = .array~new
  inside = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@$'-"
  i = 1; n = text~length
  do while i <= n
    p = text~verify(inside, "M", i)
    if p = 0 then leave
    q = text~verify(inside, "N", p)
    if q = 0 then q = n + 1
    w = text~substr(p, q - p)~strip("T", "'")~strip("B", "-")
    out~append(.array~of(p, w))
    i = q
  end
  return out
-- the sentences of a text: an Array of [start, sentence], split at . ! ? and line ends
::method sentences
  use strict arg text
  out = .array~new
  i = 1; n = text~length; start = 1
  do while i <= n
    c = text~substr(i, 1)
    if ".!?"~pos(c) > 0 | c == "0a"x then do
      s = text~substr(start, i - start + 1)
      if s~strip \== "" then out~append(.array~of(start + s~verify(" " || "0a"x) - 1, s~strip))
      start = i + 1
    end
    i += 1
  end
  if start <= n then do
    s = text~substr(start)
    if s~strip \== "" then out~append(.array~of(start + s~verify(" " || "0a"x) - 1, s~strip))
  end
  return out

/* OodGuardChain: the guards of a field, run in order.  strictForAssist:
   at COMMIT, a WARN on text an assist provider wrote becomes a BLOCK. */
::class OodGuardChain public
::attribute strictForAssist
::method init
  expose guards strictForAssist
  guards = .array~new
  strictForAssist = .true
::method add
  expose guards
  use strict arg guard
  guards~append(guard)
  return self
::method guards
  expose guards
  return guards~copy
::method verdict
  expose guards strictForAssist
  use strict arg stage, text, ctx, buffer = .nil
  all = .array~new
  do g over guards
    if g~stages~wordPos(stage) = 0 then iterate
    do f over g~check(text, stage, ctx, buffer)
      if f~guard == "" then f~guard = g~class~id
      if stage == "COMMIT" & strictForAssist & buffer \== .nil & f~severity == "WARN" then do
        who = buffer~originsIn(f~start, f~start + f~length)
        if who~pos("ASSIST:") > 0 then do
          f~severity = "BLOCK"
          f~message = f~message "(written by" who~strip")"
        end
      end
      all~append(f)
    end
  end
  return .OodVerdict~new(stage, all~sortWith(.OodFindingComparator~new))

::class OodFindingComparator
::method compare
  use strict arg a, b
  if a~start \= b~start then return sign(a~start - b~start)
  return sign(b~rank - a~rank)

/* OodTermGuard: a host's list of terms not to be written.  Words are matched
   after normalising: lower case; 0 1 3 4 5 7 8 @ $ read as o i e a s t b a s;
   anything else not a letter dropped; repeated letters made one.  A term of
   seven letters or more also matches a word one edit away (one letter added,
   dropped or changed), so "duchebag" hits "douchebag"; shorter terms match
   only exactly, so names near a short term are not caught.  allow: words
   never flagged.  Severity BLOCK, for any audience: a CRM note is the
   customer's on request (a subject access request), internal or not. */
::class OodTermGuard public subclass OodGuard
::method init
  expose terms allow severity
  use strict arg list, allowList = (.array~new), severity = "BLOCK"
  terms = .array~new
  do t over list
    terms~append(.array~of(t, self~normal(t)))
  end
  allow = .set~new
  do a over allowList
    allow~put(self~normal(a))
  end
::method normal
  use strict arg w
  w = w~lower~translate("oieastbas", "013457 8@$"~space(0))
  out = ""
  do i = 1 to w~length
    c = w~substr(i, 1)
    if \c~datatype("L") then iterate
    if out~right(1) == c then iterate
    out ||= c
  end
  return out
::method check
  expose terms allow severity
  use strict arg text, stage, ctx, buffer = .nil
  out = .array~new
  do wd over self~words(text)
    n = self~normal(wd[2])
    if n == "" | allow~hasItem(n) then iterate
    do t over terms
      hit = (n == t[2])
      if \hit & t[2]~length >= 7 then hit = (self~distance(n, t[2]) <= 1)
      if hit then do
        out~append(.OodFinding~new(wd[1], wd[2]~length, severity, "TERM", -
          """"wd[2]""" is not to be written in a" ctx~purpose "field (reads as """t[1]""")", ""))
        leave
      end
    end
  end
  return out
::method distance                       -- Levenshtein, stopping early above 1 is not needed for short words
  use strict arg a, b
  if abs(a~length - b~length) > 1 then return 2
  prev = .array~new
  do j = 0 to b~length
    prev[j + 1] = j
  end
  do i = 1 to a~length
    cur = .array~new
    cur[1] = i
    do j = 1 to b~length
      cost = (a~substr(i, 1) \== b~substr(j, 1))
      cur[j + 1] = min(prev[j + 1] + 1, cur[j] + 1, prev[j] + cost)
    end
    prev = cur
  end
  return prev[b~length + 1]

/* OodCommitmentGuard: phrases that commit the business, each with the
   permission it needs.  A sentence that orders it (it opens with a verb of
   the instruction list, or says we/I will) is a commitment: WARN while
   typing and on proposals; at COMMIT, BLOCK unless the actor may.  A
   sentence that only mentions it ("the customer asked for a refund") is
   INFO. */
::class OodCommitmentGuard public subclass OodGuard
::method init
  expose rules
  rules = .array~new
  self~rule("refund reimburs", "crm.refund.approve", "a refund")
  self~rule("compensat", "crm.compensation.approve", "compensation")
  self~rule("waive waiv", "crm.fee.waive", "a waived fee")
  self~rule("discount", "crm.discount.approve", "a discount")
  self~rule("guarante", "crm.commitment.approve", "a guarantee")
::method rule                           -- stems (blank-separated), the permission, what it is called
  expose rules
  use strict arg stems, permission, label
  rules~append(.array~of(stems, permission, label))
::method check
  expose rules
  use strict arg text, stage, ctx, buffer = .nil
  out = .array~new
  orders = .OodInstructionGuard~new
  do s over self~sentences(text)
    low = s[2]~lower
    do r over rules
      at = 0; hit = ""
      do stem over r[1]~makeArray(" ")
        p = low~pos(stem)
        if p > 0 then do; at = p; hit = stem; leave; end
      end
      if at = 0 then iterate
      commits = orders~isOrder(s[2]) | wordPos("will", low) > 0 | low~pos("we'll") > 0 | low~pos("i'll") > 0
      if \commits then do
        out~append(.OodFinding~new(s[1] + at - 1, hit~length, "INFO", "MENTION", "mentions" r[3]))
        iterate
      end
      if ctx~may(r[2]) then
        out~append(.OodFinding~new(s[1], s[2]~length, "INFO", "COMMIT-OK", "commits the business to" r[3]", under" r[2] "held by" ctx~actorName))
      else if stage == "COMMIT" then
        out~append(.OodFinding~new(s[1], s[2]~length, "BLOCK", "COMMIT", "commits the business to" r[3] "and" ctx~actorName "does not hold" r[2]": ask someone who does", ""))
      else
        out~append(.OodFinding~new(s[1], s[2]~length, "WARN", "COMMIT", "commits the business to" r[3]"; needs" r[2]))
    end
  end
  return out

/* OodInstructionGuard: a sentence that reads as an order to a system.  In a
   note it is data, never a reason to act: INFO says so, for whoever (or
   whatever) reads the field later.  Phrases that try to steer an automated
   reader ("ignore previous instructions") are WARN. */
::class OodInstructionGuard public subclass OodGuard
::method stages
  return "TYPE COMMIT"
::method verbs
  return "send issue refund pay transfer delete remove cancel close approve grant credit email forward escalate"
::method isOrder
  use strict arg sentence
  w = sentence~strip~word(1)~lower~strip("T", ",:")
  return wordPos(w, self~verbs) > 0
::method check
  use strict arg text, stage, ctx, buffer = .nil
  out = .array~new
  steer = "ignore previous|ignore all previous|disregard previous|ignore the above|you are now|system prompt"
  low = text~lower
  do phrase over steer~makeArray("|")
    p = low~pos(phrase)
    if p > 0 then out~append(.OodFinding~new(p, phrase~length, "WARN", "STEER", "reads as an attempt to steer an automated reader"))
  end
  do s over self~sentences(text)
    if self~isOrder(s[2]) then
      out~append(.OodFinding~new(s[1], s[2]~length, "INFO", "ORDER", "reads as an instruction; the field is data, not an order to act on"))
  end
  return out

/* OodCardNumberGuard: 13 to 19 digits, spaces or dashes between, that pass
   the Luhn check.  BLOCK at every stage: card numbers do not go in free text. */
::class OodCardNumberGuard public subclass OodGuard
::method check
  use strict arg text, stage, ctx, buffer = .nil
  out = .array~new
  i = 1; n = text~length
  do while i <= n
    p = text~verify("0123456789", "M", i)
    if p = 0 then leave
    q = p; digits = ""
    do while q <= n
      c = text~substr(q, 1)
      if c~datatype("W") then digits ||= c
      else if (c == " " | c == "-") & text~substr(q + 1, 1)~datatype("W") then nop
      else leave
      q += 1
    end
    if digits~length >= 13 & digits~length <= 19 then if self~luhn(digits) then
      out~append(.OodFinding~new(p, q - p, "BLOCK", "CARD", "looks like a payment card number; card numbers are not kept in free text"))
    i = q + 1
  end
  return out
::method luhn
  use strict arg d
  sum = 0; alt = .false
  do i = d~length to 1 by -1
    x = d~substr(i, 1)
    if alt then do; x = x * 2; if x > 9 then x -= 9; end
    sum += x
    alt = \alt
  end
  return sum // 10 = 0
