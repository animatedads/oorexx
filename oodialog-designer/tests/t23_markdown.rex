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

/*----------------------------------------------------------------------------*/
/* t23_markdown.rex (Muse's test_markdown.rex) -- headless tests for      */
/* OodEditMarkdown.cls.  No dialog:                                          */
/* the language is asked for its runs directly, the completion provider is  */
/* handed OodAssistRequest objects built here.                              */
/*                                                                            */
/* Run from a folder containing OodEditMarkdown.cls and the Designer        */
/* editor files it requires (OodEditLang.cls, OodEditAssist.cls,            */
/* OodEditModel.cls, OodEditGuard.cls):                                     */
/*                                                                            */
/*   rexx test_markdown.rex                                                  */
/*                                                                            */
/* Exits 0 when all checks pass, else with the number that failed.          */
/* Architecture: Tom Dyer.  Tests: Muse (Meta Muse).                        */
/*----------------------------------------------------------------------------*/
signal on syntax name onSyntax
say "Markdown editor plugin -- headless test"
say "======================================="

passed = 0
failed = 0
lf = "0a"x

/* --- language basics --- */
ml = .OodMarkdownLanguage~new
call check "markdown name", ml~name == "markdown"
call check "markdown pairs", ml~pairs == "[]()"
call check "markdown wordChars hyphen underscore", ml~isWordChar("-") & ml~isWordChar("_") & \ml~isWordChar(" ")
call check "markdown keywords empty", ml~keywords~items = 0
call check "markdown lineComment empty", ml~lineComment == ""

/* --- ATX headings --- */
line = "# Title"
r = ml~tokens(line)
call check "heading whole line directive", hasRun(r[1], 1, line~length, "directive") & r[2] == ""
call check "heading level 3", styleAt(ml~tokens("### Deep heading ###")[1], 5) == "directive"
call check "heading level 6", styleAt(ml~tokens("###### Six")[1], 8) == "directive"
call check "seven hashes not a heading", styleAt(ml~tokens("####### Seven")[1], 9) == "text"
call check "hash without blank not a heading", styleAt(ml~tokens("#nospace")[1], 2) == "text"
call check "heading indented three", styleAt(ml~tokens("   ## Indented")[1], 4) == "directive"
line = "# A **bold** title"
call check "heading markup stays directive", styleAt(ml~tokens(line)[1], line~pos("bold")) == "directive"
call check "empty heading", styleAt(ml~tokens("##")[1], 1) == "directive"

/* --- fenced code blocks --- */
r = ml~tokens("```")
call check "fence opens operator with state", styleAt(r[1], 1) == "operator" & r[2] == "fence`3"
r = ml~tokens("```rexx")
call check "fence info string operator", styleAt(r[1], 4) == "operator" & r[2] == "fence`3"
r = ml~tokens("say 'hi'", "fence`3")
call check "fence content string, state carries", hasRun(r[1], 1, 8, "string") & r[2] == "fence`3"
r = ml~tokens("```", "fence`3")
call check "fence closes operator, state clear", styleAt(r[1], 1) == "operator" & r[2] == ""
r = ml~tokens("`````", "fence`3")
call check "longer closing fence closes", r[2] == ""
r = ml~tokens("``", "fence`3")
call check "shorter run does not close", styleAt(r[1], 1) == "string" & r[2] == "fence`3"
r = ml~tokens("~~~")
call check "tilde fence opens", r[2] == "fence~3"
r = ml~tokens("~~~", "fence~3")
call check "tilde fence closes", r[2] == ""
r = ml~tokens("~~~", "fence`3")
call check "other fence character does not close", styleAt(r[1], 1) == "string" & r[2] == "fence`3"
r = ml~tokens("``` rexx", "fence`3")
call check "closing fence with info does not close", r[2] == "fence`3"
r = ml~tokens("```", "fence`3")
call check "unclosed fence state carries on", ml~tokens("more code", "fence`3")[2] == "fence`3"
line = "```a`b"
r = ml~tokens(line)
call check "backtick in info string is not a fence", r[2] == "" & styleAt(r[1], line~pos("a")) == "text"
r = ml~tokens("   ```")
call check "fence indented three opens", styleAt(r[1], 4) == "operator" & r[2] == "fence`3"
r = ml~tokens("    ```")
call check "fence indented four is indented code", styleAt(r[1], 5) == "string" & r[2] == ""
r = ml~tokens("````")
call check "four-backtick fence state", r[2] == "fence`4"
r = ml~tokens("```", "fence`4")
call check "three does not close four", r[2] == "fence`4"

/* --- indented code --- */
call check "indented code string", styleAt(ml~tokens("    code here")[1], 5) == "string"
call check "tab indented code string", styleAt(ml~tokens("09"x || "code")[1], 2) == "string"
call check "hash indented four is code", styleAt(ml~tokens("    # not a heading")[1], 5) == "string"

/* --- inline code --- */
line = "a `code` b"
r = ml~tokens(line)
call check "inline code string", styleAt(r[1], line~pos("code")) == "string" & styleAt(r[1], 1) == "text"
line = "``code ` inside``"
r = ml~tokens(line)
call check "double backtick code span", hasRun(r[1], 1, line~length, "string")
line = "a `code"
call check "unclosed backtick literal", styleAt(ml~tokens(line)[1], line~pos("code")) == "text"
line = "`*not em*`"
call check "code shields emphasis", styleAt(ml~tokens(line)[1], line~pos("not")) == "string"

/* --- emphasis --- */
call check "bold asterisks", styleAt(ml~tokens("a **bold** b")[1], 5) == "keyword"
call check "bold underscores", styleAt(ml~tokens("a __bold__ b")[1], 5) == "keyword"
call check "italic asterisk", styleAt(ml~tokens("a *italic* b")[1], 5) == "keyword"
call check "italic underscore", styleAt(ml~tokens("a _italic_ b")[1], 5) == "keyword"
call check "strikethrough", styleAt(ml~tokens("a ~~struck~~ b")[1], 5) == "keyword"
line = "a **bold *nested* end** b"
r = ml~tokens(line)
call check "bold containing italic is one run", hasRun(r[1], 3, 21, "keyword")
call check "snake_case not italic", ml~tokens("the snake_case_name here")[1]~items = 0
call check "intraword asterisk italic", styleAt(ml~tokens("a*b*c")[1], 3) == "keyword"
call check "escaped markers literal", ml~tokens("\*not em\*")[1]~items = 0
call check "unclosed emphasis literal", ml~tokens("*open ended")[1]~items = 0
call check "blanks inside markers not emphasis", ml~tokens("a * not em * b")[1]~items = 0
call check "dunder at line start bold", styleAt(ml~tokens("__init__ method")[1], 3) == "keyword"
call check "single tilde literal", ml~tokens("a ~one~ b")[1]~items = 0
call check "escaped backtick literal", ml~tokens("\`not code\`")[1]~items = 0

/* --- links --- */
line = "[text](http://example.com)"
r = ml~tokens(line)
call check "link brackets operator", styleAt(r[1], 1) == "operator" & styleAt(r[1], line~length) == "operator"
call check "link text string", styleAt(r[1], line~pos("text")) == "string"
call check "link destination number", styleAt(r[1], line~pos("http")) == "number"
call check "link runs ordered", ordered(r[1])
line = '[text](/url "the title")'
r = ml~tokens(line)
call check "link title string", styleAt(r[1], line~pos("the title")) == "string"
call check "titled link destination number", styleAt(r[1], line~pos("/url")) == "number"
line = "![alt text](/img.png)"
r = ml~tokens(line)
call check "image alt string, destination number", styleAt(r[1], line~pos("alt")) == "string" & styleAt(r[1], line~pos("/img")) == "number"
call check "image bang operator", styleAt(r[1], 1) == "operator"
line = "[text][ref]"
r = ml~tokens(line)
call check "reference link label string", styleAt(r[1], line~pos("ref")) == "string"
call check "reference link brackets operator", styleAt(r[1], line~pos("][")) == "operator"
line = "[text][]"
call check "collapsed reference", styleAt(ml~tokens(line)[1], line~pos("text")) == "string"
line = "see <https://example.com/path> now"
call check "autolink number", styleAt(ml~tokens(line)[1], line~pos("https")) == "number"
line = "mail <ada@example.com> please"
call check "email autolink number", styleAt(ml~tokens(line)[1], line~pos("ada")) == "number"
line = "see https://example.com now"
call check "bare url stays text", styleAt(ml~tokens(line)[1], line~pos("https")) == "text"
line = "[text](/url"
r = ml~tokens(line)
call check "malformed link literal", styleAt(r[1], line~pos("text")) == "text" & styleAt(r[1], line~pos("/url")) == "text"
line = "[a [b] c](/url)"
r = ml~tokens(line)
call check "nested brackets in link text", styleAt(r[1], line~pos("b")) == "string" & styleAt(r[1], line~pos("/url")) == "number"
line = "[ref] alone"
call check "shortcut reference not styled", styleAt(ml~tokens(line)[1], line~pos("ref")) == "text"
line = "[text](</my url>)"
call check "angle destination number", styleAt(ml~tokens(line)[1], line~pos("my")) == "number"
line = '[guide]: /guide.html "The Guide"'
r = ml~tokens(line)
call check "reference definition label string", styleAt(r[1], line~pos("guide")) == "string"
call check "reference definition destination number", styleAt(r[1], line~pos("/guide")) == "number"
call check "reference definition title string", styleAt(r[1], line~pos("The Guide")) == "string"

/* --- lists --- */
call check "unordered dash marker", styleAt(ml~tokens("- item")[1], 1) == "operator"
call check "unordered star marker", styleAt(ml~tokens("* item")[1], 1) == "operator"
call check "unordered plus marker", styleAt(ml~tokens("+ item")[1], 1) == "operator"
call check "ordered dot marker", styleAt(ml~tokens("1. item")[1], 2) == "operator"
call check "ordered paren marker", styleAt(ml~tokens("2) item")[1], 2) == "operator"
call check "nested list marker", styleAt(ml~tokens("  - nested")[1], 3) == "operator"
call check "deep nested list marker", styleAt(ml~tokens("    - deep")[1], 5) == "operator"
line = "- [ ] todo"
r = ml~tokens(line)
call check "task checkbox operator", styleAt(r[1], line~pos("[")) == "operator" & styleAt(r[1], line~pos("todo")) == "text"
line = "- [x] done"
call check "done checkbox operator", styleAt(ml~tokens(line)[1], line~pos("[x]")) == "operator"
call check "dash without blank not a list", styleAt(ml~tokens("-foo bar")[1], 1) == "text"
call check "version number not a list", styleAt(ml~tokens("1.5 is a version")[1], 1) == "text"
line = "- **bold** item"
r = ml~tokens(line)
call check "list item inline styling", styleAt(r[1], 1) == "operator" & styleAt(r[1], line~pos("bold")) == "keyword"

/* --- blockquotes --- */
line = "> quoted **bold**"
r = ml~tokens(line)
call check "quote marker comment", styleAt(r[1], 1) == "comment"
call check "quote text inline styled", styleAt(r[1], line~pos("quoted")) == "text" & styleAt(r[1], line~pos("bold")) == "keyword"
call check "nested quote markers comment", styleAt(ml~tokens(">> nested")[1], 2) == "comment"
line = "> > spaced"
call check "spaced nested quote markers", styleAt(ml~tokens(line)[1], line~pos(">", 2)) == "comment"
call check "heading in quote not directive", styleAt(ml~tokens("># not heading")[1], 2) == "text"

/* --- rules, setext, tables --- */
call check "rule dashes", hasRun(ml~tokens("---")[1], 1, 3, "operator")
call check "rule stars", styleAt(ml~tokens("***")[1], 2) == "operator"
call check "rule spaced dashes", styleAt(ml~tokens("- - -")[1], 3) == "operator"
call check "rule underscores", styleAt(ml~tokens("___")[1], 2) == "operator"
call check "two dashes not a rule", styleAt(ml~tokens("--")[1], 1) == "text"
call check "setext equals operator", hasRun(ml~tokens("===")[1], 1, 3, "operator")
call check "table delimiter row operator", styleAt(ml~tokens("| --- | :---: |")[1], 5) == "operator"
line = "| a | **b** |"
r = ml~tokens(line)
call check "table pipes operator, cell styled", styleAt(r[1], 1) == "operator" & styleAt(r[1], line~pos("b")) == "keyword" & styleAt(r[1], line~length) == "operator"
line = "`a|b`"
call check "pipe in code span is string", styleAt(ml~tokens(line)[1], line~pos("|")) == "string"

/* --- HTML --- */
line = "a <!-- note --> b"
r = ml~tokens(line)
call check "html comment inline", styleAt(r[1], line~pos("note")) == "comment" & styleAt(r[1], line~length) == "text" & r[2] == ""
r = ml~tokens("start <!-- open")
call check "html comment opens state", r[2] == "comment" & styleAt(r[1], 13) == "comment"
r = ml~tokens("still comment", "comment")
call check "html comment carries", hasRun(r[1], 1, 13, "comment") & r[2] == "comment"
line = "end --> after"
r = ml~tokens(line, "comment")
call check "html comment closes, text after plain", styleAt(r[1], 1) == "comment" & styleAt(r[1], line~pos("after")) == "text" & r[2] == ""
line = "a <b>bold</b> c"
r = ml~tokens(line)
call check "inline html tags keyword", styleAt(r[1], line~pos("<b>")) == "keyword" & styleAt(r[1], line~pos("</b>")) == "keyword"
call check "html content plain", styleAt(r[1], line~pos("bold")) == "text"
call check "comparison not a tag", ml~tokens("a < b and c > d")[1]~items = 0
line = '<a href="/x">link</a>'
r = ml~tokens(line)
call check "html tag with attribute keyword", styleAt(r[1], line~pos("href")) == "keyword" & styleAt(r[1], line~pos("link")) == "text"
call check "processing instruction keyword", styleAt(ml~tokens("<?xml version='1.0'?>")[1], 3) == "keyword"
call check "doctype keyword", styleAt(ml~tokens("<!DOCTYPE html>")[1], 3) == "keyword"

/* --- indentAfter --- */
call check "indent after list item", ml~indentAfter("- item") == "  "
call check "indent after ordered item", ml~indentAfter("1. item") == "   "
call check "indent after two-digit item", ml~indentAfter("10. item") == "    "
call check "indent after nested item", ml~indentAfter("  - nested") == "    "
call check "indent after task item", ml~indentAfter("- [ ] task") == "  "
call check "indent after empty item ends list", ml~indentAfter("- ") == ""
call check "indent after quote keeps marker", ml~indentAfter("> quoted") == "> "
call check "indent after nested quote keeps markers", ml~indentAfter(">> nested") == ">> "
call check "indent after empty quote ends it", ml~indentAfter("> ") == ""
call check "indent after plain line", ml~indentAfter("plain") == ""
call check "indent after indented plain line", ml~indentAfter("  plain") == "  "

/* --- completion: anchors --- */
mp = .OodMarkdownCompletion~new
call check "provider id", mp~id == "markdown"
call check "provider trigger hash", mp~triggers == "#"
call check "provider minPrefix zero", mp~minPrefix = 0

doc = "# Introduction" || lf || "text" || lf || "## Getting Started" || lf || "[see](#"
props = mp~propose(makeReq(doc, doc~length + 1, "", "markdown"))
call check "anchors harvested", hasText(props, "introduction") & hasText(props, "getting-started")
call check "anchor detail is heading text", detailOf(props, "getting-started") == "Getting Started"
call check "anchor kind word", kindOf(props, "introduction") == "WORD"
call check "anchor replace range is prefix", props[1]~replaceStart = doc~length + 1 & props[1]~replaceEnd = doc~length + 1

doc = "# Introduction" || lf || "## Getting Started" || lf || "[see](#get"
props = mp~propose(makeReq(doc, doc~length + 1, "get", "markdown"))
call check "anchor prefix filter", props~items = 1 & hasText(props, "getting-started")

doc = "## What's new: v2.0!" || lf || "[see](#"
props = mp~propose(makeReq(doc, doc~length + 1, "", "markdown"))
call check "slug drops punctuation", hasText(props, "whats-new-v20")

doc = "# Intro" || lf || "# Intro" || lf || "# Intro" || lf || "[see](#"
props = mp~propose(makeReq(doc, doc~length + 1, "", "markdown"))
call check "duplicate heading suffixes", hasText(props, "intro") & hasText(props, "intro-1") & hasText(props, "intro-2")

doc = "```" || lf || "# Not A Heading" || lf || "```" || lf || "# Real" || lf || "[see](#"
props = mp~propose(makeReq(doc, doc~length + 1, "", "markdown"))
call check "fenced heading not harvested", hasText(props, "real") & \hasText(props, "not-a-heading")

doc = "<!--" || lf || "# Hidden" || lf || "-->" || lf || "# Shown" || lf || "[see](#"
props = mp~propose(makeReq(doc, doc~length + 1, "", "markdown"))
call check "commented heading not harvested", hasText(props, "shown") & \hasText(props, "hidden")

doc = "## snake_case names" || lf || "[see](#"
props = mp~propose(makeReq(doc, doc~length + 1, "", "markdown"))
call check "slug keeps underscores", hasText(props, "snake_case-names")

doc = "## The **bold** [guide](g.md)" || lf || "[see](#"
props = mp~propose(makeReq(doc, doc~length + 1, "", "markdown"))
call check "slug from rendered heading text", hasText(props, "the-bold-guide")

doc = "# Introduction" || lf || "[see](#introduction"
props = mp~propose(makeReq(doc, doc~length + 1, "introduction", "markdown"))
call check "anchor as typed not proposed", props~items = 0

doc = "# Real" || lf || "```" || lf || "[x](#"
props = mp~propose(makeReq(doc, doc~length + 1, "", "markdown"))
call check "no anchors inside fence", props~items = 0

doc = "# Introduction" || lf || "[see](http"
props = mp~propose(makeReq(doc, doc~length + 1, "http", "markdown"))
call check "no anchors in plain destination", props~items = 0

props = mp~propose(makeReq("# Introduction" || lf || "[see](#", 22, "", "json"))
call check "silent for other language", props~items = 0

props = mp~propose(makeReq("[see](#", 8, "", "markdown"))
call check "no headings no anchors, no throw", props~items = 0
props = mp~propose(makeReq("", 1, "", "markdown"))
call check "empty document no throw", props~items = 0

/* --- completion: reference labels --- */
doc = "[alpha]: /a.html" || lf || '[beta]: /b.html "Bee"' || lf || "see [text]["
props = mp~propose(makeReq(doc, doc~length + 1, "", "markdown"))
call check "reference labels harvested", hasText(props, "alpha") & hasText(props, "beta")
call check "reference detail is destination", detailOf(props, "beta") == "/b.html"

doc = "[alpha]: /a.html" || lf || "[beta]: /b.html" || lf || "see [text][al"
props = mp~propose(makeReq(doc, doc~length + 1, "al", "markdown"))
call check "reference prefix filter", props~items = 1 & hasText(props, "alpha")

doc = "[alpha]: /a.html" || lf || "see [al"
props = mp~propose(makeReq(doc, doc~length + 1, "al", "markdown"))
call check "shortcut reference labels", hasText(props, "alpha")

doc = "[alpha]: /a.html" || lf || "see ![al"
props = mp~propose(makeReq(doc, doc~length + 1, "al", "markdown"))
call check "no labels in image alt", props~items = 0

doc = "[x]: /first" || lf || "[x]: /second" || lf || "[text]["
props = mp~propose(makeReq(doc, doc~length + 1, "", "markdown"))
call check "first definition wins", props~items = 1 & detailOf(props, "x") == "/first"

doc = "[Alpha]: /a.html" || lf || "see [text][al"
props = mp~propose(makeReq(doc, doc~length + 1, "al", "markdown"))
call check "label match caseless, spelling kept", hasText(props, "Alpha")

doc = "```" || lf || "[hidden]: /h.html" || lf || "```" || lf || "[text]["
props = mp~propose(makeReq(doc, doc~length + 1, "", "markdown"))
call check "fenced definition not harvested", props~items = 0

/* --- wiring --- */
editor = .FakeEditor~new
lang = oodUseMarkdown(editor)
call check "oodUseMarkdown answers language", lang~name == "markdown" & editor~lang == lang
call check "oodUseMarkdown provider first", editor~broker~first~id == "markdown"

say ""
say "======================================="
say "passed:" passed "  failed:" failed
if failed = 0 then say "RESULT: PASS"
else say "RESULT: FAIL"
exit failed

check: procedure expose passed failed
  use strict arg label, ok
  if ok then do
    passed = passed + 1
    say "  PASS  " label
  end
  else do
    failed = failed + 1
    say "  FAIL  " label
  end
  return

onSyntax:
  say "SYNTAX ERROR at line" sigl":" condition("D")
  exit 99

::routine styleAt                     -- the style covering a column, "text" for a gap
  use strict arg runs, col
  do r over runs
    if col >= r[1] & col < r[1] + r[2] then return r[3]
  end
  return "text"

::routine hasRun
  use strict arg runs, start, length, style
  do r over runs
    if r[1] = start & r[2] = length & r[3] == style then return .true
  end
  return .false

::routine ordered                     -- runs in order, none overlapping, none empty
  use strict arg runs
  at = 1
  do r over runs
    if r[1] < at | r[2] <= 0 then return .false
    at = r[1] + r[2]
  end
  return .true

::routine hasText
  use strict arg proposals, text
  do p over proposals
    if p~text == text then return .true
  end
  return .false

::routine detailOf
  use strict arg proposals, text
  do p over proposals
    if p~text == text then return p~detail
  end
  return ""

::routine kindOf
  use strict arg proposals, text
  do p over proposals
    if p~text == text then return p~kind
  end
  return ""

::routine makeReq                     -- a request with the caret after the prefix
  use strict arg text, caret, prefix, language
  return .OodAssistRequest~new(text, caret, prefix, caret - prefix~length, language, .nil, .true, "")

::class FakeBroker
::attribute first
::method addFirst
  expose first
  use strict arg provider
  first = provider
  return self

::class FakeEditor
::attribute lang
::attribute broker
::method init
  expose broker
  broker = .FakeBroker~new

::requires "OodEditMarkdown.cls"
