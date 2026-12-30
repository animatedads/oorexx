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

/* t20_classes.rex -- the class explorer with no dialog (OodClassExplorer):
   the form's classes from its generated program, a library's classes, and
   ooRexx's own, each class's own methods with their signatures.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t20_classes.rex        (REXX_PATH: src and tests)             */
checks = 0
fails = 0
.OodUi~use("")
nl = "0a"x
d = .OodDesign~new("Order")
b = d~addControl("PUSHBUTTON", 10, 10)
d~setEventCode(b, "CLICKED", "say 1")
d~setMethod("total", "use arg a, b" || nl || "return a + b")
x = .OodClassExplorer~new
x~readForm(d~generate)
x~addLibrary(.context~package)   -- its classes are written quoted, so they keep their spelling, as ooDialog.cls writes its own
gs = x~groups
call check "three groups: this form, the library, ooRexx", gs~items = 3 & gs[1]["KEY"] == "FORM" & gs[1]["LABEL"] == "This form" & gs[2]["LABEL"] == "t20_classes.rex" & gs[3]["LABEL"] == "ooRexx"
call check "this form: the program's class", gs[1]["CLASSES"]~items = 1 & gs[1]["CLASSES"][1] == "Order"
lib = gs[2]["CLASSES"]~makeString("L", " ")
call check "the library: its public classes and those it imports, sorted", lib~wordPos("Helper") > 0 & lib~wordPos("Mixer") = lib~wordPos("Helper") + 1 & lib~wordPos("Other") > 0 & lib~wordPos("Hidden") = 0 & lib~words > 10
call check "ooRexx: its own classes, not those of the form or a library", gs[3]["CLASSES"]~hasItem("String") & gs[3]["CLASSES"]~hasItem("Array") & \gs[3]["CLASSES"]~hasItem("Helper")
i = x~classInfo("Order")
call check "a form class: where and how it is declared", i["TEXT"] == "class Order subclass UserDialog" & i["FROM"] == "This form" & i["LINE"] > 0
ms = x~methodsOf("Order")
call check "  its own methods, sorted, with lines", names(ms)~wordPos("on_btn1_clicked") > 0 & names(ms)~wordPos("defineDialog") > 0 & ms[1]["LINE"] > 0
m = find(ms, "total")
call check "  a method's signature from its use arg line", m["SIG"] == "total(a, b)" & m["KIND"] == "METHOD"
i = x~classInfo("Helper")
call check "a library class: its superclass, inherit, and library", i["TEXT"] == "class Helper subclass Object inherit Mixer" & i["FROM"] == "t20_classes.rex"
ms = x~methodsOf("Helper")
call check "  its own methods (not Object's), class methods last", names(ms) == "add makeOne size make" & find(ms, "make")["KIND"] == "CLASS"
call check "  signatures from the source", find(ms, "add")["SIG"] == "add(a, b = 1)" & find(ms, "size")["SIG"] == "size"
call check "  names spelt as the library's source writes them", find(ms, "makeOne")["NAME"] == "makeOne"
i = x~classInfo("String")
call check "an ooRexx class: from ooRexx", i["FROM"] == "ooRexx" & i["SUPER"] == "Object"
ms = x~methodsOf("String")
call check "  signatures from the reference table", find(ms, "left")["SIG"] == "left(length [, pad])" & find(ms, "subWord")\== .nil
call check "  no operators or setters", names(ms)~pos("=") = 0 & names(ms)~pos("+") = 0
call check "an unknown class: .nil and no methods", x~classInfo("NoSuch") == .nil & x~methodsOf("NoSuch")~items = 0
.OodUi~use("de")
call check "the group names in German", .OodClassExplorer~new~groups[1]["LABEL"] == "Dieses Formular"
.OodUi~use("")

say "t20_classes:" checks - fails "of" checks "checks passed"
return fails <> 0

names: procedure
  use arg ms
  out = ""
  do m over ms; out = out m["NAME"]; end
  return out~strip
find: procedure
  use arg ms, n
  do m over ms
    if m["NAME"]~caselessEquals(n) then return m
  end
  return .nil

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do
    say "  FAIL" label
    fails += 1
  end
  return

::class 'Mixer' mixinclass Object public
::method mix
::class 'Helper' public inherit Mixer
::method add
  use strict arg a, b = 1
::method size
  return 0
::method make class
  return self~new
::method makeOne
::class 'Other' public
::class 'Hidden'

::requires "OodClassExplorer.cls"
::requires "OodDesigner.cls"
