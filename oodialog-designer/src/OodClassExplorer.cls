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

/* OodClassExplorer.cls -- the native designer's class explorer, with no
   dialog in it: the classes a form's program can use, in three groups, and
   each class's own methods with their signatures.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   It reads through OodRichEdit's OodRexxScope (OodEditRexx.cls), so the
   explorer, the editor's completion and its tooltips agree.

   .OodClassExplorer~new
     ~readForm(programText)     the form's generated program: its classes
     ~addLibrary(package)       a library the program requires (ooDialog.cls;
                                later the design's own libraries): its public
                                classes and those it imports; its methods are
                                spelt as its source writes them
     ~groups                    .array of directories KEY LABEL CLASSES:
                                FORM (this form), one per library (its file
                                name), REXX (ooRexx's own classes), each
                                CLASSES sorted, a class in one group only
     ~classInfo(name)           directory NAME SUPER INHERIT FROM LINE TEXT:
                                TEXT "class Order subclass UserDialog"
     ~methodsOf(name)           .array of directories NAME SIG KIND LINE,
                                sorted, the class's own: KIND METHOD, CLASS
                                (a class method) or ATTRIBUTE; SIG
                                "name(args)" where the reference or the
                                code says; LINE in the program, form only  */

::class OodClassExplorer public
::attribute scope get
::method init
  expose scope libs spellings
  scope = .OodRexxScope~new
  libs = .array~new                       -- .array(label, .array of classes)
  spellings = .directory~new              -- a method's name as a library writes it: upper name -> name
::method readForm
  expose scope
  use strict arg text
  scope~read(text)
::method addLibrary
  expose libs
  use strict arg pkg
  label = filespec("NAME", pkg~name)
  cs = .array~new
  seen = .set~new
  all = pkg~publicClasses~allItems
  do c over pkg~importedClasses~allItems
    all~append(c)
  end
  do c over all
    if seen~hasIndex(c) then iterate
    seen~put(c)
    cs~append(c)
    self~scope~addClass(c)
  end
  libs~append(.array~of(label, cs))
  self~readSpellings(pkg, .set~new)
::method readSpellings private            -- "::method screenSize" in a package's source (and those it requires): its spelling
  expose spellings
  use strict arg pkg, done
  if done~hasIndex(pkg) then return
  done~put(pkg)
  signal on syntax name noSource
  do line over pkg~source
    t = line~strip
    if t~left(9)~caselessEquals("::method ") | t~left(12)~caselessEquals("::attribute ") then do
      n = t~word(2)~strip("B", "'")~strip("B", '"')
      if \spellings~hasIndex(n~upper) then spellings[n~upper] = n
    end
  end
noSource:
  signal off syntax
  do p over pkg~importedPackages
    self~readSpellings(p, done)
  end
::method groups
  expose scope libs
  out = .array~new
  taken = .set~new
  names = .array~new
  do i over self~textNames
    names~append(i); taken~put(i~upper)
  end
  out~append(self~group("FORM", .OodUi~text("studio.cx.form"), names))
  do l over libs
    names = .array~new
    do c over l[2]
      if taken~hasIndex(c~id~upper) then iterate
      names~append(c~id); taken~put(c~id~upper)
    end
    out~append(self~group("LIB", l[1], names~sortWith(.OodCaselessOrder~new)))
  end
  names = .array~new
  do i over .environment~allIndexes
    c = .environment[i]
    if \c~isA(.Class) then iterate
    if taken~hasIndex(c~id~upper) then iterate
    names~append(c~id); taken~put(c~id~upper)
  end
  out~append(self~group("REXX", .OodUi~text("studio.cx.rexx"), names~sortWith(.OodCaselessOrder~new)))
  return out
::method group private
  use strict arg key, label, names
  d = .directory~new
  d["KEY"] = key; d["LABEL"] = label; d["CLASSES"] = names
  return d
::method textNames private                -- the program's own classes, in the order they are written
  expose scope
  out = .array~new
  do t over scope~classNames("")
    if scope~textClass(t[1]) \== .nil then out~append(t[1])
  end
  return out~sortWith(.OodLineOrder~new(scope))
::method classInfo
  expose scope libs
  use strict arg name
  d = .directory~new
  d["NAME"] = name; d["SUPER"] = ""; d["INHERIT"] = ""; d["FROM"] = ""; d["LINE"] = 0
  t = scope~textClass(name)
  if t \== .nil then do
    d["NAME"] = t["NAME"]; d["SUPER"] = t["SUPER"]; d["INHERIT"] = t["INHERIT"]~strip
    d["FROM"] = .OodUi~text("studio.cx.form"); d["LINE"] = t["LINE"]
  end
  else do
    c = scope~loadedClass(name)
    if c == .nil then return .nil
    d["NAME"] = c~id
    sups = c~superClasses
    if sups~items > 0 then d["SUPER"] = sups[1]~id
    more = ""
    do i = 2 to sups~items
      more = more sups[i]~id
    end
    d["INHERIT"] = more~strip
    d["FROM"] = .OodUi~text("studio.cx.rexx")
    do l over libs
      if l[2]~hasItem(c) then d["FROM"] = l[1]
    end
  end
  text = "class" d["NAME"]
  if d["SUPER"] \== "" then text = text "subclass" d["SUPER"]
  if d["INHERIT"] \== "" then text = text "inherit" d["INHERIT"]
  d["TEXT"] = text
  return d
::method methodsOf
  expose scope
  use strict arg name
  out = .array~new
  t = scope~textClass(name)
  if t \== .nil then do
    do m over t["METHODS"]~allItems
      out~append(self~entry(m["NAME"], m["SIG"], "METHOD", m["LINE"]))
    end
    do m over t["CLASSMETHODS"]~allItems
      out~append(self~entry(m["NAME"], m["SIG"], "CLASS", m["LINE"]))
    end
    return out~sortWith(.OodEntryOrder~new)
  end
  c = scope~loadedClass(name)
  if c == .nil then return out
  self~loadedMethods(c, c~methods(c), "METHOD", out)
  self~loadedMethods(c, c~instanceMethods(c), "CLASS", out)
  return out~sortWith(.OodEntryOrder~new)
::method loadedMethods private
  expose scope spellings
  use strict arg c, s, kind, out
  seen = .set~new
  do while s~available
    n = s~index
    meth = s~item
    s~next
    if n == "" | seen~hasIndex(n) then iterate
    if n~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_!?.") > 0 then iterate   -- operators and setters (name=)
    seen~put(n)
    spelt = spellings[n]
    if spelt == .nil then spelt = .OodRexxSignatures~spelling(c~id, n)
    out~append(self~entry(spelt, scope~signature(c~id, spelt, meth), kind, 0))
  end
::method entry private
  use strict arg name, sig, kind, line
  d = .directory~new
  d["NAME"] = name; d["LINE"] = line; d["KIND"] = kind
  if sig == "attribute" then do
    d["KIND"] = "ATTRIBUTE"; d["SIG"] = name
  end
  else if sig~left(name~length)~caselessEquals(name) then d["SIG"] = sig
  else d["SIG"] = name || sig
  return d

::class OodCaselessOrder
::method compare
  use strict arg a, b
  return a~caselessCompareTo(b)
::class OodEntryOrder                        -- class methods after the others, then by name
::method compare
  use strict arg a, b
  ka = (a["KIND"] == "CLASS"); kb = (b["KIND"] == "CLASS")
  if ka \= kb then return ka - kb
  return a["NAME"]~caselessCompareTo(b["NAME"])
::class OodLineOrder
::method init
  expose scope
  use strict arg scope
::method compare
  expose scope
  use strict arg a, b
  return scope~textClass(a)["LINE"] - scope~textClass(b)["LINE"]

::requires "OodEditRexx.cls"
::requires "OodUi.cls"
