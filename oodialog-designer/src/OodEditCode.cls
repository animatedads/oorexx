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

/* OodEditCode.cls -- colours and outlines for languages other than Rexx: C and
   C++, Java, JavaScript, CSS, SQL, COBOL, JCL, Python.  One class, told what
   the language has: comments, strings, words.  No completion.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */

::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodCodeLanguage public subclass OodLanguage
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-31"
::method init
  expose name words comment open close quotes caseless extra
  use strict arg name
  comment = "//"; open = "/*"; close = "*/"; quotes = '"' || "'"; caseless = .false; extra = ""
  c = "break case char const continue default do double else enum extern float for goto if inline int long register return short signed sizeof static struct switch typedef union unsigned void volatile while"
  cpp = "auto bool catch class constexpr delete explicit false friend mutable namespace new noexcept nullptr operator override private protected public template this throw true try typename using virtual"
  select case name
    when "c" then words = c cpp
    when "java" then words = c "abstract assert boolean byte catch class extends false final finally implements import instanceof interface native new null package private protected public record strictfp super synchronized this throw throws transient true try var"
    when "javascript" then do
      words = "async await break case catch class const continue debugger default delete do else export extends false finally for from function if import in instanceof let new null of return static super switch this throw true try typeof undefined var void while with yield"
      quotes = quotes || "`"; extra = "$"
    end
    when "css" then do; words = "important media import supports keyframes from to"; comment = ""; extra = "-" ; end
    when "sql" then do
      words = "ADD ALL ALTER AND AS ASC BEGIN BETWEEN BY CASE CHAR CHECK COMMIT CONSTRAINT CREATE CURSOR DATE DECIMAL DECLARE DEFAULT DELETE DESC DISTINCT DROP ELSE END EXISTS FETCH FOREIGN FROM FULL GRANT GROUP HAVING IN INDEX INNER INSERT INTEGER INTO IS JOIN KEY LEFT LIKE NOT NULL ON OR ORDER OUTER PRIMARY REFERENCES RIGHT ROLLBACK SELECT SET SMALLINT TABLE THEN TIMESTAMP UNION UNIQUE UPDATE VALUES VARCHAR VIEW WHEN WHERE WITH"
      comment = "--"; caseless = .true
    end
    when "cobol" then do
      words = "ACCEPT ADD AND BINARY BY CALL CLOSE COMP COMP-3 COMPUTE CONFIGURATION CONTINUE COPY DATA DELETE DISPLAY DIVIDE DIVISION ELSE END-CALL END-EVALUATE END-EXEC END-IF END-PERFORM END-READ ENVIRONMENT EVALUATE EXEC EXIT FD FILE FROM GIVING GO GOBACK IDENTIFICATION IF INITIALIZE INPUT INTO IS LINKAGE MOVE MULTIPLY NOT OCCURS OF OPEN OR OTHER OUTPUT PERFORM PIC PICTURE PROCEDURE PROGRAM-ID READ REDEFINES REWRITE RUN SECTION SELECT SET SPACES STOP STRING SUBTRACT THEN THRU TIMES TO UNTIL USING VALUE VARYING WHEN WORKING-STORAGE WRITE ZERO ZEROS"
      comment = "*>"; open = ""; caseless = .true; extra = "-"
    end
    when "jcl" then do; words = "JOB EXEC DD PROC PEND SET IF THEN ELSE ENDIF INCLUDE JCLLIB OUTPUT PGM DSN DISP UNIT SPACE DCB SYSOUT CLASS MSGCLASS PARM COND REGION VOL"; comment = ""; open = ""; quotes = "'"; end
    when "python" then do
      words = "False None True and as assert async await break class continue def del elif else except finally for from global if import in is lambda nonlocal not or pass raise return try while with yield"
      comment = "#"; open = ""
    end
    otherwise raise syntax 93.900 array("no language of that name:" name)
  end
::method name
  expose name
  return name
::method keywords
  expose words
  return words~makeArray(" ")
::method lineComment
  expose name comment
  if name == "jcl" then return "//*"
  return comment
::method pairs
  return "()[]{}"
::method wordChars
  expose extra
  return "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"extra
::method tokens                           -- .array~of(runs, state after); a state is what a line starts in: "" or what ends it
  expose name words comment open close caseless quotes
  use strict arg text, state = ""
  runs = .array~new; n = text~length; i = 1; chars = self~wordChars
  if name == "cobol" & state == "" then if text~length >= 7 & (text~left(6)~strip == "" | text~left(6)~dataType("W")) then do
    if "*/"~pos(text~substr(7, 1)) > 0 then return .array~of(.array~of(.array~of(1, n, "comment")), "")
    runs~append(.array~of(1, 6, "ghost")); i = 7
    if n > 72 then n = 72
  end
  if name == "jcl" then do
    if text~left(3) == "//*" then return .array~of(.array~of(.array~of(1, n, "comment")), "")
    if text~left(2) \== "//" & text~left(2) \== "/*" then return .array~of(.array~of(.array~of(1, n, "string")), "")
  end
  if (name == "c") & state == "" then if text~strip~left(1) == "#" then do
    a = text~pos("#"); e = text~verify(chars, "N", a + 1); if e = 0 then e = n + 1
    runs~append(.array~of(a, e - a, "directive")); i = e
  end
  do while i <= n
    if state \== "" then do                -- in a comment, or a string of several lines
      e = text~pos(state, i)
      style = "string"; if state == close then style = "comment"
      if e = 0 then do; runs~append(.array~of(i, n - i + 1, style)); return .array~of(runs, state); end
      runs~append(.array~of(i, e + state~length - i, style))
      i = e + state~length; state = ""
      iterate
    end
    c = text~substr(i, 1)
    if c == " " | c == "09"x then do; i = text~verify(" " || "09"x, "N", i); if i = 0 then leave; iterate; end
    if comment \== "" then if text~substr(i, comment~length) == comment then do; runs~append(.array~of(i, n - i + 1, "comment")); leave; end
    if open \== "" then if text~substr(i, 2) == open then do
      e = text~pos(close, i + 2)
      if e = 0 then do; runs~append(.array~of(i, n - i + 1, "comment")); return .array~of(runs, close); end
      runs~append(.array~of(i, e + 2 - i, "comment")); i = e + 2
      iterate
    end
    if quotes~pos(c) > 0 then do
      three = copies(c, 3)
      if name == "python" & text~substr(i, 3) == three then do
        runs~append(.array~of(i, 3, "string")); i += 3; state = three
        if i > n then return .array~of(runs, state)
        iterate
      end
      e = i + 1
      do while e <= n
        x = text~substr(e, 1)
        if x == "\" & wordPos(name, "sql cobol jcl") = 0 then e += 1
        else if x == c then leave
        e += 1
      end
      if e > n & c == "`" then do; runs~append(.array~of(i, n - i + 1, "string")); return .array~of(runs, c); end
      runs~append(.array~of(i, min(e, n) - i + 1, "string")); i = e + 1
      iterate
    end
    if chars~pos(c) > 0 then do
      e = text~verify(chars, "N", i); if e = 0 | e > n then e = n + 1
      w = text~substr(i, e - i)
      style = ""
      if c~dataType("W") then style = "number"
      else if caseless then do; if words~caselessWordPos(w) > 0 then style = "keyword"; end
      else if words~wordPos(w) > 0 then style = "keyword"
      if style \== "" then runs~append(.array~of(i, e - i, style))
      i = e
      iterate
    end
    runs~append(.array~of(i, 1, "operator")); i += 1
  end
  if name == "cobol" & text~length > 72 then runs~append(.array~of(73, text~length - 72, "ghost"))
  return .array~of(runs, state)
::method indentAfter                      -- as the line; deeper after { or, in Python, a :
  expose name
  use strict arg line
  a = line~verify(" "); if a = 0 then a = line~length + 1
  indent = line~left(a - 1)
  t = line~strip
  if name == "python" & t~right(1) == ":" then return indent"    "
  if t~right(1) == "{" then return indent"  "
  return indent
/* a line that starts something with a name: .array~of(name, what it is), or .nil */
::method named
  expose name
  use strict arg l
  t = l~strip
  select case name
    when "python" then do
      parse var t w n rest
      if w == "async" then parse var rest . n
      if w == "def" | w == "class" | w == "async" then return .array~of(firstWord(n), w)
    end
    when "javascript" then do
      parse var t w n rest
      do while wordPos(w, "export default async") > 0; parse var rest x rest; w = n; n = x; end
      if (w == "function" | w == "class" | w == "function*") & n \== "" then return .array~of(firstWord(n), w)
      if wordPos(w, "const let var") > 0 & (rest~contains("=>") | rest~contains("function")) then return .array~of(firstWord(n), "function")
    end
    when "sql" then do
      parse upper var t w k .
      if w == "CREATE" & wordPos(k, "TABLE VIEW INDEX PROCEDURE FUNCTION TRIGGER") > 0 then return .array~of(firstWord(t~word(3)), k~lower)
    end
    when "jcl" then do
      parse var l "//" n op rest
      if l~left(2) == "//" & l~left(3) \== "//*" & (op == "EXEC" | op == "JOB" | op == "PROC") then return .array~of(n, op)
    end
    when "cobol" then do
      if l~length < 8 | "*/"~pos(l~substr(7, 1)) > 0 then return .nil
      b = l~substr(8, min(65, l~length - 7))~strip("T")
      if b~left(1) == " " | b~right(1) \== "." then return .nil
      parse upper value b~strip("T", ".") with n k .
      if k == "" then k = "paragraph"
      return .array~of(n, k~lower)
    end
    when "css" then if t~right(1) == "{" then return .array~of(t~left(t~length - 1)~strip, "rule")
    when "c", "java" then do
      if name == "c" & l~left(1) == " " then return .nil
      if name == "java" & l~verify(" ") > 5 then return .nil
      do k over .array~of("class", "struct", "namespace", "interface", "enum", "record")
        p = t~wordPos(k); if p > 0 & p < 4 & t~right(1) \== ";" then return .array~of(firstWord(t~word(p + 1)), k)
      end
      p = t~pos("(")
      if p < 2 | t~right(1) == ";" | t~left(1) == "#" | t~left(1) == "/" | t~left(1) == "*" | t~left(1) == "}" then return .nil
      n = t~left(p - 1)~strip
      if n~words < 2 & \n~contains("::") then return .nil
      if n~contains("=") | wordPos(n~word(1), "return else if for while switch") > 0 then return .nil
      return .array~of(n~word(n~words)~strip("L", "*")~strip("L", "&"), "function")
    end
    otherwise nop
  end
  return .nil
::routine firstWord
  use strict arg t
  e = t~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_$.")
  if e = 0 then return t
  return t~left(e - 1)

::routine oodUseC public;          use strict arg ed; return used(ed, "c")
::routine oodUseJava public;       use strict arg ed; return used(ed, "java")
::routine oodUseJavaScript public; use strict arg ed; return used(ed, "javascript")
::routine oodUseCss public;        use strict arg ed; return used(ed, "css")
::routine oodUseSql public;        use strict arg ed; return used(ed, "sql")
::routine oodUseCobol public;      use strict arg ed; return used(ed, "cobol")
::routine oodUseJcl public;        use strict arg ed; return used(ed, "jcl")
::routine oodUsePython public;     use strict arg ed; return used(ed, "python")
::routine used
  use strict arg ed, name
  ed~lang = .OodCodeLanguage~new(name)
  ed~broker~add(.OodKeywordProvider~new(ed~lang))
  return ed~lang

::requires "OodEditLang.cls"
::requires "OodEditAssist.cls"
