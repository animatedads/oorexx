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
/* cm05_parts.rex -- (v0.101) two programs by their parts: one method moved, one
   renamed, one changed; the changed one alone side by side, taken over and
   saved back; then to a part in both texts.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.OodUi~use("")
nl = "0a"x
add = "::method add|  expose items|  use strict arg item, price|  items~append(.array~of(item, price))|  return items~items|"~changeStr("|", nl)
sum = "::method total|  expose items|  sum = 0|  do i over items|    sum = sum + i[2]|  end|  return sum|"~changeStr("|", nl)
out = "::method show|  expose items|  do i over items|    say i[1] i[2]|  end|  say 'total' self~total|"~changeStr("|", nl)
head = "::class Shop public" || nl
.local~kept = ""
call oodCompareSides .OodCompareSide~new("old/shop.rex", head || add || sum || out), -
  .OodCompareSide~new("new/shop.rex", head || out~changeStr("method show", "method list") || add || sum~changeStr("i[2]", "i[2] * 2"), .Keeper~new)
say .kept~makeArray(nl)~makeString("L", "|")
say "cm05 ended"
return 0
::class Keeper
::method keepCompared; use arg side, text; .local~kept = text; return ""
::requires "OodCompareDlg.cls"
