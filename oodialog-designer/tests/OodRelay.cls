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

/* OodRelay.cls -- a Rexx program written anew in a random layout, from nothing
   but the keys of its tokens (OodSource.cls): other line breaks, indenting,
   blanks, case, quotes, statement ends and comments.  What the reader leaves
   out is not in the new text; so if a program written this way still
   works, what was left out was layout.  tests/relay.sh does it to every file
   in src and runs the tests on the result.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
::routine oodRelay public
  use strict arg text, seed
  call random 1, 2, seed
  return relaid(oodSourceOf("rexx", text))
::routine relaid
  use strict arg s
  out=.mutableBuffer~new; prev=""; lastq=""; clause=0; operand=.false; dir=.false; start=.true; res=.false
  do i=1 to s~key~items
  k=s~key[i]; abut=.false
  if k~left(1)=="+" & k\=="+" then do; abut=.true; k=k~substr(2); end
  a=k~left(1); body=k~substr(2)
  if a=="R" then do
    if \start then out~append("0a"x)
    if body=="end" & s~lines[s~line[i]]\==body then body=s~lines[s~line[i]]
    out~append(body,"0a"x); start=.true; operand=.false; prev=""; dir=.false; iterate; end
  if k==";" then do
    if dir then out~append("0a"x)
    else if random(1,5)=1 then out~append(copies(" ",random(0,2))";"copies(" ",random(0,2)), copies("0a"x,random(0,1)))
    else out~append(copies("0a"x,random(1,2)),copies(" ",random(0,9)))
    if dir & \res then out~append(copies("0a"x,random(0,2)))
    res=.false
    start=.true; operand=.false; prev=";"; dir=.false; iterate; end
  begins = a=="W"|a=="S"|a=="X"|a=="B"|k=="O("|k=="O["
  if k=="O::" & start then do; dir=.true; res=(s~key[i+1]=="WRESOURCE"); if out~length>0 then if out~subchar(out~length)\=="0a"x then out~append("0a"x); end
  gap=""
  if \start & \abut then do
    if (operand & begins) | (a=="O" & prev~left(1)=="O") then gap=copies(" ",random(1,3))
    else gap=copies(" ",random(0,1))
    if \dir then if random(1,12)=1 then gap=" ,"copies(" ",random(0,2))||"0a"x||copies(" ",random(1,20))
    if \dir then if random(1,40)=1 then gap=gap" /* a note; then 'one' */ "
  end
  out~append(gap)
  select
    when a=="W" then if random(0,1) then out~append(body~lower); else out~append(body)
    when a=="S" then do; q=word("' """,random(1,2)); if abut & lastq\=="" then q=translate(lastq,"""'","'"""); lastq=q; out~append(q,body~changeStr(q,q||q),q); end
    when a=="X"|a=="B" then do; q="'"; if abut & lastq=="'" then q='"'; out~append(q,body,q,a); end
    when k=="O\=" then out~append(word("\= <> ><",random(1,3)))
    otherwise out~append(body)
  end
  if a\=="S" then lastq=""
  operand = a=="W"|a=="S"|a=="X"|a=="B"|k=="O)"|k=="O]"
  start=.false; prev=k
  if (k=="WTHEN" & \dir) then if random(0,1) then do; out~append(" ;"~right(random(1,2)),"0a"x); end
  end
  return out~string

::requires "OodSource.cls"
