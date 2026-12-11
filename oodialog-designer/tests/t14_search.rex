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

/* t14_search.rex -- OodRichEdit's search and replace, without a dialog: the
   default handler on ooRexx's own regular expressions (rxregexp.cls) and on
   pos; the find bar driven through the input proxy as a person would; an
   override handler; the toggle.  Architecture: Tom Dyer.
   Code: Claude (Opus 5.5).

   usage: rexx t14_search.rex          (REXX_PATH: src and tests)           */
checks = 0
fails = 0
nl = "0a"x
h = .OodRexxSearch~new
text = "Say hello. say HELLO again; Sayings are not said."

-- 1. the handler
o = .OodSearchOptions~new("say")
m = h~find(text, o)
call check "plain, case off: 'say' first at 1 (Say)", m~start = 1 & m~length = 3 & m~text == "Say"
call check "  all of them: Say, say, Say(ings), sa(id) no", h~findAll(text, o)~items = 3
o~matchCase = .true
call check "  case on: only 'say' at 12", h~findAll(text, o)~items = 1 & h~find(text, o)~start = 12
o~matchCase = .false; o~wholeWord = .true
call check "  whole word: Say and say, not Sayings", h~findAll(text, o)~items = 2
o = .OodSearchOptions~new("s[a-z]+d", "", .true)
call check "regex s[a-z]+d: 'said'", h~findAll(text, o)~items = 1 & h~find(text, o)~text == "said"
o = .OodSearchOptions~new("h[a-z]+o", "", .true)
call check "  case off with a regex: hello and HELLO", h~findAll(text, o)~items = 2 & h~findAll(text, o)[2]~text == "HELLO"
o = .OodSearchOptions~new("[a-", "", .true)
call check "  a bad pattern: check says why, find answers nothing", h~check(o)~pos("not a regular expression") = 1 & h~find(text, o) == .nil
o = .OodSearchOptions~new("say")
m = h~find(text, o, 20, .true)
call check "backwards from 20: the 'say' at 12", m~start = 12
call check "  backwards from 1: nothing", h~find(text, o, 1, .true) == .nil

-- 2. the editor: Ctrl+F, typing into the bar, Enter, F3, Replace All
sf = .StandInSurface~new; px = .StandInProxy~new
ed = .OodEditor~new(sf, px)
ed~setText("alpha beta" || nl || "beta gamma beta" || nl || "delta")
call check "Ctrl+F opens the find bar, its field has the keys", ed~key(70, .false, .true) & ed~findBar == "FIND" & ed~findField == "FIND"
call check "  drawn", sf~texts~hasItem("Find:")
call typeIn ed, px, "beta"
call check "  typing in the bar finds as you type: the first beta selected", ed~search~pattern == "beta" & ed~selectedText == "beta" & ed~sel~start = 7
call check "  the text did not change", ed~text == "alpha beta" || nl || "beta gamma beta" || nl || "delta"
call check "  the status: 1 of 3", ed~findStatus == "1 of 3"
call typeIn ed, px, "0a"x
call check "  Enter: the next, 2 of 3", ed~sel~start = 12 & ed~findStatus == "2 of 3"
call check "  the proxy holds the field again, no line end", px~text == "beta"
ed~key(114)
call check "  F3: 3 of 3", ed~findStatus == "3 of 3"
ed~key(114)
call check "  F3 again wraps: 1 of 3", ed~findStatus == "1 of 3"
ed~key(114, .true)
call check "  Shift+F3 back: 3 of 3", ed~findStatus == "3 of 3"
ed~key(13, .true); call typeIn ed, px, "0a"x
call check "  Shift+Enter back: 2 of 3", ed~findStatus == "2 of 3"
call check "  arrows in the bar are the field's, not the text's", \ed~key(37) & ed~sel~start = 12
ed~key(27)
call check "Esc: the bar closes, the text has the keys again", ed~findBar == "" & ed~findField == ""
-- replace
ed~key(72, .false, .true)
call check "Ctrl+H: find and replace", ed~findBar == "REPLACE" & ed~findField == "FIND"
call typeIn ed, px, "09"x
call check "  Tab: the replace field", ed~findField == "REPLACE"
call typeIn ed, px, "BETA"
call typeIn ed, px, "0a"x
call check "  Enter in replace: the selected match replaced, the next selected", ed~text~countStr("BETA") = 1 & ed~selectedText == "beta"
call check "  replace typed into the field, not into the text", ed~search~replacement == "BETA" & ed~text~countStr("BETA") = 1
ed~key(65, .false, .false, .true)
call check "  Alt+A: all replaced (case off: BETA matches too, so 3)", ed~text~countStr("beta") = 0 & ed~text~countStr("BETA") = 3 & ed~findStatus == "3 replaced"
ed~key(27)
ed~key(90, .false, .true)
call check "  Ctrl+Z undoes Replace All in one step", ed~text~countStr("BETA") = 1
-- regex from the bar, Alt+R
ed~setText("x1 = 10" || nl || "y22 = 200" || nl || "z = 3")
ed~key(70, .false, .true)
call typeIn ed, px, "[0-9]+"
call check "regex off: '[0-9]+' is plain text, no match", ed~findStatus == "no match"
ed~key(82, .false, .false, .true)
call check "  Ctrl+F selected the old pattern, so typing replaced it", ed~search~pattern == "[0-9]+"
call check "  Alt+R: regex on, 5 found (1 10 22 200 3)", ed~search~regex & ed~findStatus == "5 found"
call check "  as ooRexx's RegularExpression counts them", ed~findStatus~word(1) = .OodRexxSearch~new~findAll(ed~text, ed~search)~items
-- an override handler: how matches are found and what replaces them
ed~searcher = .UpperReplacer~new
ed~setText("make tea, then make toast")
ed~search~pattern = "make"; ed~search~regex = .false; ed~search~replacement = "?"
call check "an override handler: Replace All uses its replacementFor", ed~replaceAll = 2 & ed~text == "MAKE tea, then MAKE toast"
-- the toggle
ed~searchEnabled = .false
ed~key(27)
call check "searchEnabled off: Ctrl+F does nothing", \ed~key(70, .false, .true) & ed~findBar == ""

-- type-ahead: keys typed straight after Ctrl+H or Tab, before their CHANGEs are handled
ta2 = .OodEditor~new(.StandInSurface~new, .StandInProxy~new)
ta2~setText("one old" || "0a"x || "two old")
ta2~proxy~type("old")                     -- typed, its CHANGE not yet handled
ta2~key(72, .false, .true)                -- then the Ctrl+H handler runs
call check "type-ahead after Ctrl+H goes to the find field", ta2~search~pattern == "old" & ta2~text == "one old" || "0a"x || "two old"
ta2~proxyChanged(ta2~proxy~getText)        -- the CHANGE for "old" arrives: nothing new
call check "  its own CHANGE, late, adds nothing", ta2~search~pattern == "old"
ta2~proxy~type("new")                     -- Tab's handler runs after "new" is typed
ta2~key(9)
call check "type-ahead after Tab goes to the replace field", ta2~search~replacement == "new" & ta2~search~pattern == "old"
say "t14_search:" checks - fails "of" checks "checks passed"
return fails <> 0

typeIn: procedure
  use arg ed, px, text
  do i = 1 to text~length
    c = text~substr(i, 1)
    if c == "0a"x then c = "0d0a"x
    px~type(c)
    ed~proxyChanged(px~text)
  end
  return

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do
    say "  FAIL" label
    fails += 1
  end
  return

::requires "OodEditSearch.cls"
::requires "OodRichEdit.cls"
::requires "OodTestStandIns.cls"

-- a handler that replaces each match with the match in capitals
::class UpperReplacer subclass OodRexxSearch
::method replacementFor
  use arg match, options
  return match~text~upper
