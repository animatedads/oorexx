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

/* OodTemplates.cls -- pieces of text by name, with places to fill in.
   Typing the name and Tab puts one in; Tab goes to its next place, Shift+Tab
   back; Ctrl+Space lists those that start with what was typed.  As text, so that a
   person can write their own:

     == if : if ... then do ... end
     if ${1:condition} then do
       ${0}
     end

   "== name [language] : what it is", then its lines up to the next "==".
   ${1:text} is a place, filled in in this order; the same number twice is the
   same words twice; ${0} is where the caret is left.
   Design: docs/EDITOR.md.  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodTemplate public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-31"
::attribute name
::attribute lang                          -- a language's name, or "": any
::attribute about
::attribute body                          -- its lines
::method init
  expose name lang about body
  use strict arg name, lang, about, body
/* filled: .array~of(the text, its places as .array~of(number, start, length));
   lines after the first stand under the indent */
::method filled
  expose body
  use strict arg indent = ""
  out = .mutableBuffer~new; places = .array~new
  first = .true; given = .directory~new
  do l over body
    if \first then do; out~append("0a"x); if l \== "" then out~append(indent); end
    first = .false
    do forever
      p = l~pos("${")
      if p = 0 then leave
      e = l~pos("}", p)
      if e = 0 then leave
      parse value l~substr(p + 2, e - p - 2) with n ":" words
      if \n~dataType("W") then do; out~append(l~left(p + 1)); l = l~substr(p + 2); iterate; end
      out~append(l~left(p - 1))
      n = n + 0
      if words \== "" then given[n] = words
      else if given~hasIndex(n) then words = given[n]
      places~append(.array~of(n, out~length + 1, words~length))
      out~append(words)
      l = l~substr(e + 1)
    end
    out~append(l)
  end
  return .array~of(out~string, places)

::class OodTemplates public
::attribute items get
::method init
  expose items
  use strict arg text = (.resources~TEMPLATES~makeString("L", "0a"x))
  items = .array~new
  self~read(text)
::method read                             -- more of them; one with a name and language that is there already replaces it
  expose items
  use strict arg text
  now = .nil
  do l over text~changeStr("0d"x, "")~makeArray("0a"x)
    if l~left(3) == "== " then do
      parse var l "== " what ":" about
      parse var what name "[" lang "]" .
      if what~pos("[") = 0 then name = what
      now = .OodTemplate~new(name~strip, lang~strip~lower, about~strip, .array~new)
      do i = 1 to items~items
        if items[i]~name == now~name & items[i]~lang == now~lang then do; items~delete(i); leave; end
      end
      items~append(now)
    end
    else if now \== .nil then now~body~append(l)
  end
  do t over items                         -- (empty lines between them are nobody's)
    do while t~body~items > 0; if t~body[t~body~items]~strip \== "" then leave; t~body~delete(t~body~items); end
  end
::method for                              -- those for a language, by name
  expose items
  use strict arg lang
  d = .directory~new
  do t over items; if t~lang == "" then d["n"t~name] = t; end
  do t over items; if t~lang == lang~lower then d["n"t~name] = t; end
  out = .array~new
  do n over d~allIndexes~sort; out~append(d[n]); end
  return out
::method named                            -- by name, for a language; .nil
  use strict arg name, lang = ""
  do t over self~for(lang); if t~name == name then return t; end
  return .nil

/* In the list of proposals, after everything else. */
::class OodTemplateProvider public subclass OodAssistProvider
::method init
  expose ed
  use strict arg ed
::method id
  return "templates"
::method propose
  expose ed
  use strict arg request
  out = .array~new
  if ed~templates == .nil then return out
  if request~before~strip \== request~prefix then return out   -- (at the start of a line)
  do t over ed~templates~for(request~language)
    if \t~name~caselessStartsWith(request~prefix) & request~prefix \== "" then iterate
    out~append(.OodProposal~new(t~name, request~prefixStart, request~caret, t~name, self~id, "TEMPLATE", t~about))
  end
  return out

::requires "OodEditAssist.cls"

::resource TEMPLATES
== if [rexx] : if ... then do ... end
if ${1:condition} then do
  ${0}
end
== ife [rexx] : if ... then do ... end else do ... end
if ${1:condition} then do
  ${2}
end
else do
  ${0}
end
== do [rexx] : do i = 1 to n
do ${1:i} = 1 to ${2:n}
  ${0}
end
== over [rexx] : do item over a collection
do ${1:item} over ${2:list}
  ${0}
end
== while [rexx] : do while
do while ${1:condition}
  ${0}
end
== select [rexx] : select ... when ... otherwise
select
  when ${1:condition} then ${2:nop}
  otherwise ${0:nop}
end
== case [rexx] : select case
select case ${1:value}
  when ${2:1} then ${3:nop}
  otherwise ${0:nop}
end
== class [rexx] : a class with an init
::class ${1:Name} public
::attribute ${2:value} get
::method init
  expose ${2}
  use strict arg ${2}
  ${0}
== method [rexx] : ::method
::method ${1:name}
  expose ${2:value}
  use strict arg ${3:x}
  return ${0:.nil}
== routine [rexx] : ::routine
::routine ${1:name} public
  use strict arg ${2:x}
  return ${0:x}
== trap [rexx] : signal on syntax
signal on syntax name ${1:refused}
${2:nop}
return .true
${1}:
  say condition("O")~message
  return .false
== read [rexx] : a file, line by line
s = .stream~new(${1:name})
s~open("READ")
do while s~lines > 0
  ${2:line} = s~lineIn
  ${0}
end
s~close
== dialog [rexx] : an ooDialog dialog
::class ${1:MyDialog} public subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, ${2:200}, ${3:120}, "${4:Title}", "CENTER")
::method defineDialog
  self~createPushButton(IDOK, 10, 10, 50, 14, "DEFAULT", "OK")
::method initDialog
  ${0}
== for [c] : a for loop
for (int ${1:i} = 0; ${1} < ${2:n}; ${1}++) {
  ${0}
}
== table [markdown] : a table
| ${1:Name} | ${2:Value} |
|---|---|
| ${0} | |
== code [markdown] : a piece of code
```${1:rexx}
${0}
```
::END
