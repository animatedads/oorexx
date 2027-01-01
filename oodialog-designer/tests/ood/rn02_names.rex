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
/* rn02_names.rex -- (v0.103) names in JavaScript: to the definition in a file that is
   not open, the uses, and a method renamed there and here; the file beside the open one
   is written, the open one stays an edit until it is saved.  Then Python, by a parameter.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.OodUi~use("")
nl = "0a"x
call SysMkDir "rn02"
call put "rn02/shop.js", "export const rate = 2;|export class Shop {|  constructor(items) { this.items = items; }|  total() { return this.items.length * rate; }|}"
call put "rn02/till.js", "import { Shop } from './shop.js';|const s = new Shop([1, 2]);|const total = s.total();|console.log(`${total} ${s.total()}`, other.total);"
call put "rn02/pay.py", "def pay(amount, by=1):|    return amount * by|print(f'{pay(3, by=2):>5}')"
call oodEditFiles .array~of("rn02/till.js"), "rn02/kept"
call show "rn02/shop.js"; call show "rn02/till.js"
call oodEditFiles .array~of("rn02/pay.py"), "rn02/kept2"
call show "rn02/pay.py"
say "rn02 ended"
return 0
::routine show
  use strict arg f
  say oodReadFile(f)~makeArray("0a"x)~makeString("L", "|")
::routine put
  use strict arg name, text
  s = .stream~new(name); s~open("WRITE REPLACE"); s~charout(text~changeStr("|", "0a"x) || "0a"x); s~close
::requires "OodStudio.cls"
