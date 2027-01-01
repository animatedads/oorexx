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

/* t63_spell.rex -- (v0.104) spelling (OodSpell.cls): a small dictionary made here, which
   words of a text are looked at, suggestions, words changed.
   Against spylls (Hunspell in Python) with six dictionaries: docs/EDITOR.md.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
.OodUi~use("")
nl = "0a"x
dir = .File~new(.File~temporaryPath~string || "/t63" || random(1, 999999))~absolutePath; .File~new(dir"/dictionaries")~makeDirs
call put dir"/dictionaries/tiny.aff", "SET UTF-8|TRY esianrtolcdugmfphbyvkwjqxz|REP 1|REP ei ie|FORBIDDENWORD !|NEEDAFFIX h|NOSUGGEST ?||PFX U Y 1|PFX U 0 un .||SFX S Y 3|SFX S 0 s [^sy]|SFX S y ies [^aeiou]y|SFX S 0 es s||SFX G Y 2|SFX G e ing e|SFX G 0 ing [^e]||SFX A Y 1|SFX A 0 able/S ."
call put dir"/dictionaries/tiny.dic", "16|house/SG|city/S|bus/S|open/UGA|make/G|receive/G|the|lot/S|a|Paris|stem/hS|sheep|sheeps/!|damn/?|café/S|this"
all = .OodDictionaries~all(dir)
call ok "a dictionary in the person's folder comes first", all[1][1], "tiny"
s = .OodSpeller~new(all[1][2])
call ok "a word, with its endings", known(s, "house houses housing housed city cities citys bus buses buss"), "1 1 1 0 1 1 0 1 1 0"
call ok "a beginning, both, an ending on an ending", known(s, "unopen unopening opening openable openables unhouse"), "1 1 1 1 1 0"
call ok "a capital at the start, all in capitals; a name keeps its own", known(s, "House HOUSES hOuse Paris PARIS paris"), "1 1 0 1 1 0"
call ok "a stem that is no word, a word that is forbidden", known(s, "stem stems sheep sheeps"), "0 1 1 0"
call ok "letters with accents", known(s, "café cafés CAFÉ cafe"), "1 1 1 0"
call ok "suggested: the rule's, two changed round, one too many, missing, wrong, two words, a name", -
  s~suggest("recieve")[1] s~suggest("huose")[1] s~suggest("houuse")[1] s~suggest("hous")[1] s~suggest("hpuse")[1] "/" s~suggest("alot")~hasItem("a lot") s~suggest("paris")[1] s~suggest("Hosue")[1], "receive house house house house / 1 Paris House"
call ok "  not one that the dictionary does not want to suggest", s~suggest("dmn")~items, 0
s~add("Rexx"); call ok "a word of the person's own, also with 's", known(s, "Rexx Rexx's rexx"), "1 1 0"
latin = .File~new(dir"/latin.dic")~absolutePath
call put dir"/latin.aff", "SET ISO8859-1|FLAG num|SFX 12 Y 1|SFX 12 0 s .|SFX 112 Y 1|SFX 112 0 x ."
call put dir"/latin.dic", "1|caf" || "E9"x || "/12,7"
s2 = .OodSpeller~new(latin); call ok "ISO 8859-1, and flags that are numbers", known(s2, "café cafés caféx"), "1 1 0"

plain = .OodPlainLanguage~new; rexx = .OodRexxLanguage~new; md = .OodMarkdownLanguage~new
call ok "a document: not addresses, paths, numbers, signs, capitals inside, two letters", found(plain, "Teh house, it's 'quoted' at www.a.org/x.html ab12 self~say camelCase HTTP in a_b well-known (word)|and/or e.g. file.txt"), "Teh house it's quoted well known word and"
call ok "Markdown: not its code, nor where a link goes", found(md, "see `codde` and [the link](http://hosue.org) here|```|inhere|```|    indented|after"), "see and the link here after"
call ok "a program: comments and strings, not its own names", found(rexx, "countt = 1 -- the countt of wrods|say 'a strnig' x.hosue /* more|lines */ nothing"), "the wrods strnig more lines"
call ok "  where", spots(rexx, "x = 1 -- wrods here|  say 'strnig'"), "1:10 1:16 2:8"
t = "teh a teh" || "0d0a"x || "teh"
call ok "changed at its places, line ends as they are", oodSpellChanged(t, oodSpellWords(t~changeStr("0d"x, "")~makeArray(nl), plain), "the"), "the a the" || "0d0a"x || "the"
call ok "  not where the text is another one", oodSpellChanged("xx", oodSpellWords(.array~of("teh"), plain), "the") == .nil, 1
k = .OodSpellKept~new(dir"/words.txt"); k~dictionary = "tiny"; k~add("Alchemy"); k~add("Alchemy")
k = .OodSpellKept~new(dir"/words.txt"); call ok "what is kept", k~dictionary k~words~makeString("L", ","), "tiny Alchemy"
bad = 0; call random 1, 2, 9                 -- every word that is suggested is one
do 60; w = word("house city opening receive buses", random(1, 5)); i = random(1, w~length); w = w~left(i - 1) || "esaz"~substr(random(1, 4), 1) || w~substr(i + random(0, 1))
  do x over s~suggest(w); do part over x~makeArray(" "); if \s~known(part) then bad += 1; end; end
end
call ok "what is suggested is in the dictionary", bad, 0
say "t63_spell:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0

::routine known
  use strict arg s, list
  o = ""; do w over list~makeArray(" "); o = o s~known(w); end
  return o~strip
::routine found
  use strict arg lang, t
  o = ""; do w over oodSpellWords(t~makeArray("|"), lang); o = o w~word; end
  return o~strip
::routine spots
  use strict arg lang, t
  o = ""; do w over oodSpellWords(t~makeArray("|"), lang); o = o w~line":"w~column; end
  return o~strip
::routine put
  use strict arg f, t
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(t~changeStr("|", "0a"x) || "0a"x); s~close
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad = .t.bad + 1
  say "  FAIL" what; say "       got: " got; say "       want:" want
::requires "OodSpell.cls"
::requires "OodEditLang.cls"
::requires "OodEditMarkdown.cls"
