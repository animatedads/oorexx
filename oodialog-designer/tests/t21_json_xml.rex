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
/* t21_json_xml.rex (Muse's test_json_xml.rex) -- headless tests for       */
/* OodEditJson.cls and                                                     */
/* OodEditXml.cls.  No dialog: languages are asked for their runs directly,  */
/* completion providers are handed OodAssistRequest objects built here.     */
/*                                                                            */
/* Run from a folder containing OodEditJson.cls, OodEditXml.cls and the      */
/* Designer editor files they require (OodEditLang.cls, OodEditAssist.cls,   */
/* OodEditModel.cls, OodEditGuard.cls):                                      */
/*                                                                            */
/*   rexx test_json_xml.rex                                                  */
/*                                                                            */
/* Exits 0 when all checks pass, else with the number that failed.          */
/* Architecture: Tom Dyer.  Tests: Muse (Meta Muse).                        */
/*----------------------------------------------------------------------------*/
signal on syntax name onSyntax
say "JSON/XML editor plugin -- headless test"
say "========================================"

passed = 0
failed = 0

/* --- JSON language --- */
jl = .OodJsonLanguage~new
call check "json name", jl~name == "json"
line = '{"name": "Ada", "age": 36, "admin": true, "nick": null, "ratio": -1.5e+2, "ok": false}'
r = jl~tokens(line)
call check "json state out is empty", r[2] == ""
call check "json key is directive", styleAt(r[1], line~pos('"name"')) == "directive"
call check "json string value is string", styleAt(r[1], line~pos('"Ada"')) == "string"
call check "json second key is directive", styleAt(r[1], line~pos('"age"')) == "directive"
call check "json number is number", styleAt(r[1], line~pos("36")) == "number"
call check "json true is keyword", styleAt(r[1], line~pos("true")) == "keyword"
call check "json null is keyword", styleAt(r[1], line~pos("null")) == "keyword"
call check "json false is keyword", styleAt(r[1], line~pos("false")) == "keyword"
call check "json signed exponent number", styleAt(r[1], line~pos("-1.5e+2")) == "number"
call check "json brace is operator", styleAt(r[1], 1) == "operator"
call check "json colon is operator", styleAt(r[1], line~pos('"name"') + 6) == "operator"
call check "json comma is operator", styleAt(r[1], line~pos(",")) == "operator"
call check "json runs are in order", ordered(r[1])

line = '{"a\"b": "x\"y"}'
r = jl~tokens(line)
call check "json escaped quote in key", styleAt(r[1], line~pos("b")) == "directive" & r[2] == ""
call check "json escaped quote in value", styleAt(r[1], line~pos("y")) == "string"

r = jl~tokens('{"name": "Ada')
call check "json unterminated string carries state", r[2] == "string"
line = ' Lovelace", "age": 36}'
r = jl~tokens(line, "string")
call check "json string resumes next line", hasRun(r[1], 1, 10, "string")
call check "json after resumed string, key is directive", styleAt(r[1], line~pos('"age"')) == "directive"
call check "json after resumed string, state clear", r[2] == ""

call check "json indent after {", jl~indentAfter('  "a": {') == "    "
call check "json indent after [", jl~indentAfter("  [") == "    "
call check "json indent after plain line", jl~indentAfter('  "a": 1,') == "  "
call check "json indent after closer", jl~indentAfter("}") == ""
call check "json keywords", jl~keywords~items = 3 & jl~keywords~hasItem("true") & jl~keywords~hasItem("null")
call check "json pairs", jl~pairs == "{}[]"
call check "json wordChars hyphen underscore", jl~isWordChar("-") & jl~isWordChar("_") & \jl~isWordChar(" ")
call check "json lineComment empty", jl~lineComment == ""

/* --- XML language --- */
xl = .OodXmlLanguage~new
call check "xml name", xl~name == "xml"
line = '<div class="box" id=''main''>text</div>'
r = xl~tokens(line)
call check "xml state out is empty", r[2] == ""
call check "xml tag name is keyword", styleAt(r[1], 1) == "keyword" & styleAt(r[1], 4) == "keyword"
call check "xml attribute name is directive", styleAt(r[1], line~pos("class")) == "directive"
call check "xml attribute value is string", styleAt(r[1], line~pos('"box"')) == "string"
call check "xml single-quoted value is string", styleAt(r[1], line~pos("main")) == "string"
call check "xml closing bracket is keyword", styleAt(r[1], line~pos(">text")) == "keyword"
call check "xml text content is a gap", styleAt(r[1], line~pos("text")) == "text"
call check "xml end tag is keyword", styleAt(r[1], line~pos("</div>")) == "keyword"
call check "xml runs are in order", ordered(r[1])

r = xl~tokens("<br/>")
call check "xml self-closing tag", styleAt(r[1], 1) == "keyword" & styleAt(r[1], 4) == "keyword" & r[2] == ""

r = xl~tokens("<!-- a comment")
call check "xml comment carries state", r[2] == "comment" & styleAt(r[1], 1) == "comment"
line = "still --> <p>x</p>"
r = xl~tokens(line, "comment")
call check "xml comment resumes and ends", hasRun(r[1], 1, 9, "comment") & r[2] == ""
call check "xml tag after resumed comment", styleAt(r[1], line~pos("<p>")) == "keyword"

r = xl~tokens("<![CDATA[ <notatag> ")
call check "xml cdata carries state", r[2] == "cdata" & styleAt(r[1], 12) == "string"
line = "still ]]> after"
r = xl~tokens(line, "cdata")
call check "xml cdata resumes and ends", hasRun(r[1], 1, 9, "string") & r[2] == ""
call check "xml text after cdata is a gap", styleAt(r[1], line~pos("after")) == "text"

line = '<?xml version="1.0"?>'
r = xl~tokens(line)
call check "xml processing instruction", hasRun(r[1], 1, line~length, "directive") & r[2] == ""
r = xl~tokens("<?pi some data")
call check "xml pi carries state", r[2] == "pi"
r = xl~tokens("more?>", "pi")
call check "xml pi resumes and ends", hasRun(r[1], 1, 6, "directive") & r[2] == ""

line = "<!DOCTYPE greeting>"
r = xl~tokens(line)
call check "xml doctype is directive", hasRun(r[1], 1, line~length, "directive") & r[2] == ""

line = "fish &amp; chips &#65; &#x41; &bogus here"
r = xl~tokens(line)
call check "xml entity is number", styleAt(r[1], line~pos("&amp;")) == "number"
call check "xml character reference is number", styleAt(r[1], line~pos("&#65;")) == "number"
call check "xml hex reference is number", styleAt(r[1], line~pos("&#x41;")) == "number"
call check "xml bare ampersand is text", styleAt(r[1], line~pos("&bogus")) == "text"

r = xl~tokens("hello world")
call check "xml plain text has no runs", r[1]~items = 0 & r[2] == ""

line = '<a title="it''s fine">x</a>'
r = xl~tokens(line)
call check "xml apostrophe inside double quotes", styleAt(r[1], line~pos("fine")) == "string" & r[2] == ""
line = '<a title=''say "hi" there''>x</a>'
r = xl~tokens(line)
call check "xml quotes inside single quotes", styleAt(r[1], line~pos("hi")) == "string" & r[2] == ""

r = xl~tokens('<a title="one')
call check "xml attribute value carries quote state", r[2] == 'tag"'
line = 'two">x</a>'
r = xl~tokens(line, 'tag"')
call check "xml attribute value resumes", hasRun(r[1], 1, 4, "string") & r[2] == ""
call check "xml bracket after resumed value", styleAt(r[1], 5) == "keyword"

r = xl~tokens("<div")
call check "xml open tag carries state", r[2] == "tag"
line = ' class="x">y'
r = xl~tokens(line, "tag")
call check "xml tag resumes with attribute", styleAt(r[1], line~pos("class")) == "directive" & r[2] == ""

call check "xml indent after opening tag", xl~indentAfter("<div>") == "  "
call check "xml indent keeps base", xl~indentAfter("  <div>") == "    "
call check "xml no indent when closed on line", xl~indentAfter("<div>text</div>") == ""
call check "xml no indent after self-close", xl~indentAfter("<br/>") == ""
call check "xml no indent after end tag", xl~indentAfter("</div>") == ""
call check "xml indent when outer left open", xl~indentAfter("<div><span></span>") == "  "
call check "xml keywords empty", xl~keywords~items = 0
call check "xml pairs", xl~pairs == "<>"
call check "xml wordChars colon dot hyphen", xl~isWordChar(":") & xl~isWordChar(".") & xl~isWordChar("-")
call check "xml lineComment empty", xl~lineComment == ""

/* --- JSON completion --- */
jc = .OodJsonCompletion~new
call check "json provider id and trigger", jc~id == "json" & jc~triggers == '"' & jc~minPrefix = 0

doc = '{"name": "Ada", "names": [], "age": 36, "na'
props = jc~propose(makeReq(doc, doc~length + 1, "na", "json"))
call check "json keys harvested by prefix", hasText(props, "name") & hasText(props, "names")
call check "json keys filtered by prefix", \hasText(props, "age")
call check "json key proposal shape", props[1]~kind == "WORD" & props[1]~detail == "key in the text" -
  & props[1]~replaceStart = doc~length - 1 & props[1]~replaceEnd = doc~length + 1

doc = '{"name": 1, "age": 2, "'
props = jc~propose(makeReq(doc, doc~length + 1, "", "json"))
call check "json all keys on empty prefix in string", hasText(props, "name") & hasText(props, "age")

doc = '{"name": 1}'
props = jc~propose(makeReq(doc, 5, "na", "json"))
call check "json key not proposed to itself", props~items = 0

doc = '{"a": tr'
props = jc~propose(makeReq(doc, doc~length + 1, "tr", "json"))
call check "json true outside string", hasText(props, "true") & props~items = 1 & props[1]~kind == "KEYWORD"

doc = '{"a": '
props = jc~propose(makeReq(doc, doc~length + 1, "", "json"))
call check "json literals on empty prefix outside string", -
  hasText(props, "true") & hasText(props, "false") & hasText(props, "null")

doc = '{"a": "tr'
props = jc~propose(makeReq(doc, doc~length + 1, "tr", "json"))
call check "json no literals inside string", \hasText(props, "true")

doc = '{"name": "na'
props = jc~propose(makeReq(doc, doc~length + 1, "na", "xml"))
call check "json provider silent for xml", props~items = 0

/* --- XML completion --- */
xc = .OodXmlCompletion~new
call check "xml provider id and trigger", xc~id == "xml" & xc~triggers == "<" & xc~minPrefix = 0

doc = "<div><span>hi</span><"
props = xc~propose(makeReq(doc, doc~length + 1, "", "xml"))
call check "xml tag names after <", hasText(props, "div") & hasText(props, "span")
call check "xml closing form for innermost", hasText(props, "/div>") & props[1]~text == "/div>"

doc = "<div><span></span><di"
props = xc~propose(makeReq(doc, doc~length + 1, "di", "xml"))
call check "xml tags filtered by prefix", hasText(props, "div") & \hasText(props, "span")
call check "xml closing form filtered by prefix", hasText(props, "/div>")

doc = "<a><b>text<"
props = xc~propose(makeReq(doc, doc~length + 1, "", "xml"))
call check "xml innermost is the deepest open", hasText(props, "/b>") & \hasText(props, "/a>")

doc = "<div><br/><"
props = xc~propose(makeReq(doc, doc~length + 1, "", "xml"))
call check "xml self-closing opens nothing", hasText(props, "/div>") & \hasText(props, "/br>")

doc = "<div><!-- </div> --><"
props = xc~propose(makeReq(doc, doc~length + 1, "", "xml"))
call check "xml comment does not close elements", hasText(props, "/div>")

doc = "<div><span></sp"
props = xc~propose(makeReq(doc, doc~length + 1, "sp", "xml"))
call check "xml end-tag completion", hasText(props, "span>")

doc = "<div></"
props = xc~propose(makeReq(doc, doc~length + 1, "", "xml"))
call check "xml end-tag completion on empty prefix", hasText(props, "div>")

doc = '<div class="x" id="y"><span '
props = xc~propose(makeReq(doc, doc~length + 1, "", "xml"))
call check "xml attributes inside a tag", hasText(props, "class") & hasText(props, "id")
call check "xml attribute proposal shape", props[1]~kind == "WORD" & props[1]~detail == "attribute in the text"

doc = '<div class="x"><span cl'
props = xc~propose(makeReq(doc, doc~length + 1, "cl", "xml"))
call check "xml attributes filtered by prefix", hasText(props, "class") & props~items = 1

doc = '<div class="x" '
props = xc~propose(makeReq(doc, doc~length + 1, "", "xml"))
call check "xml attribute not proposed twice in one tag", \hasText(props, "class")

doc = '<div class="x"><span class="'
props = xc~propose(makeReq(doc, doc~length + 1, "", "xml"))
call check "xml no attributes inside a value", props~items = 0

doc = "<div><"
props = xc~propose(makeReq(doc, doc~length + 1, "", "json"))
call check "xml provider silent for json", props~items = 0

doc = '<div <><<a b="unterminated'
props = xc~propose(makeReq(doc, doc~length + 1, "", "xml"))
call check "xml provider survives malformed text", props~isA(.array)
props = xc~propose(makeReq("<", 2, "", "xml"))
call check "xml provider survives a lone <", props~isA(.array)

/* --- wiring --- */
ed = .FakeEditor~new
lang = oodUseJson(ed)
call check "oodUseJson wires language and provider", lang~name == "json" & ed~lang~name == "json" -
  & ed~broker~first~id == "json"
ed = .FakeEditor~new
lang = oodUseXml(ed)
call check "oodUseXml wires language and provider", lang~name == "xml" & ed~lang~name == "xml" -
  & ed~broker~first~id == "xml"

r = xl~tokens('<!DOCTYPE greeting SYSTEM "hello.dtd"')
call check "xml declaration carries state", r[2] == "decl"
r = xl~tokens(">", "decl")
call check "xml declaration resumes and ends", hasRun(r[1], 1, 1, "directive") & r[2] == ""

say ""
say "========================================"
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

::requires "OodEditJson.cls"
::requires "OodEditXml.cls"
