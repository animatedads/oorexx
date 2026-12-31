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

/* OodLanguages.cls -- which language an OodRichEdit document gets, by its
   file type, and the routine that makes an editor one.  A language
   package is loaded only when it is first used.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   .OodLanguages~register(name, file, routine, types)
                     a language: its name, the package that has it, the
                     routine that makes an editor one (oodUseRexx), and its
                     file types ("rex rexx cls").  A later register of the
                     same name or type replaces the earlier.
   .OodLanguages~forFile(fileName)   the language's name for a file, or "plain"
   .OodLanguages~use(editor, name)   the editor made one; answers what the
                     routine answers (oodUseRexx: its scope), or .nil for
                     plain text or a language that cannot be loaded (the
                     editor is then plain)
   .OodLanguages~names               the registered names, sorted
   Registered from the start: rexx (OodEditRexx.cls), json (OodEditJson.cls),
   xml (OodEditXml.cls) and markdown (OodEditMarkdown.cls), these three
   Muse's; c, java, javascript, css, sql, cobol, jcl and python
   (OodEditCode.cls, v0.93).             */

::class OodLanguages public
::method init class
  expose byName byType
  byName = .directory~new                  -- name -> .array(file, routine)
  byType = .directory~new                  -- type -> name
  self~register("rexx", "OodEditRexx.cls", "oodUseRexx", "rex rexx cls rxj orx")
  self~register("json", "OodEditJson.cls", "oodUseJson", "json")
  self~register("xml",  "OodEditXml.cls",  "oodUseXml",  "xml xsd xsl xslt svg xhtml rss html htm")
  self~register("markdown", "OodEditMarkdown.cls", "oodUseMarkdown", "md markdown mkd")
  self~register("c", "OodEditCode.cls", "oodUseC", "c h cc cpp cxx hpp hxx inl")
  self~register("java", "OodEditCode.cls", "oodUseJava", "java")
  self~register("javascript", "OodEditCode.cls", "oodUseJavaScript", "js mjs cjs ts jsx tsx")
  self~register("css", "OodEditCode.cls", "oodUseCss", "css scss less")
  self~register("sql", "OodEditCode.cls", "oodUseSql", "sql ddl db2")
  self~register("cobol", "OodEditCode.cls", "oodUseCobol", "cbl cob cpy cobol cblle")
  self~register("jcl", "OodEditCode.cls", "oodUseJcl", "jcl proc prc")
  self~register("python", "OodEditCode.cls", "oodUsePython", "py pyw")
::method register class
  expose byName byType
  use strict arg name, file, routine, types
  byName[name~lower] = .array~of(file, routine)
  do t over types~lower~makeArray(" ")
    if t \== "" then byType[t] = name~lower
  end
::method names class
  expose byName
  return byName~allIndexes~sort
::method forFile class
  expose byType
  use strict arg fileName
  name = filespec("NAME", fileName)
  if name~pos(".") = 0 then return "plain"
  t = name~substr(name~lastPos(".") + 1)~lower
  if byType~hasIndex(t) then return byType[t]
  return "plain"
::method use class
  expose byName
  use strict arg editor, name
  e = byName[name~lower]
  if e == .nil then do
    editor~lang = .OodPlainLanguage~new
    return .nil
  end
  signal on syntax name unusable
  pkg = .context~package~loadPackage(e[1])
  r = pkg~findPublicRoutine(e[2])
  if r == .nil then signal unusable
  return r~call(editor)
unusable:
  editor~lang = .OodPlainLanguage~new
  return .nil

::requires "OodEditLang.cls"
