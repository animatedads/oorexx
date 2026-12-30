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

/* cm04_code.rex -- two programmers' layouts of one method, compared line by
   line and as code; the choice stays for the next window; two folders whose
   files differ in layout only.  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */
.OodUi~use("")
nl = "0a"x
a = .array~of("/* add up what was sold */", "::method total", "  expose lines rate", "  use strict arg from, to = (lines~items)", "  sum = 0", "  do i = from to to", -
              "    if lines[i]~count = 0 then iterate", "    sum = sum + lines[i]~price * lines[i]~count", "  end", "  if sum > 100 then sum = sum * 0.9", "  else sum = sum + 5", -
              "  say 'the total is' sum", "  return sum * (1 + rate)")
b = .array~of("/**************************************", " * add up what was sold", " **************************************/", "", "::METHOD total", "    EXPOSE lines rate", -
              "    USE STRICT ARG from,,", "                   to = (lines~items)", "", "    sum=0", "    DO i=from TO to", "      IF lines[i]~count=0", "        THEN ITERATE", -
              "      sum=sum+lines[i]~price*lines[i]~count", "    END", "", "    IF sum>=100", "      THEN sum=sum*0.9", "      ELSE sum=sum+5", '    SAY "the total is" sum', "    RETURN sum*(1+rate)")
left = a~makeString("L", nl) || nl; right = b~makeString("L", nl) || nl
do 2
  call oodCompareSides .OodCompareSide~new("tom/total.rex", left), .OodCompareSide~new("ann/total.rex", right)
end
call SysMkDir "cm04l"; call SysMkDir "cm04r"
call put "cm04l/one.rex", left; call put "cm04r/one.rex", right~changeStr(">=", ">")
call put "cm04l/two.c", "int f(int a) { return a; }"; call put "cm04r/two.c", "int f(int a)" || nl || "{" || nl || "    return a;" || nl || "}"
call put "cm04l/three.c", "int g;"; call put "cm04r/three.c", "int h;"
.OodFolderCompareDlg~new("cm04l", "cm04r")~execute("SHOWTOP")
say "cm04 ended"
return 0
::routine put
  use arg f, text
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(text || "0a"x); s~close
::requires "OodCompareDlg.cls"
