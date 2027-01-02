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

/* t75_page_classes.rex -- (v0.109) the web page fetches the classes that site/designer.js names: what one of
   them requires has to be named there too, and tools/build.rex has to put it on the page.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
parse source . . me
root = filespec("location", me)".."
bad = 0
js = read(root"/site/designer.js"); build = read(root"/tools/build.rex")
parse var js "const need = [" list "]"
have = .set~new; do f over list~changeStr("'", "")~changeStr(" ", "")~makeArray(","); have~put(f~upper); end
n = 0
do f over list~changeStr("'", "")~changeStr(" ", "")~makeArray(",")
  if \SysFileExists(root"/src/"f) then iterate      -- (the object editor's own)
  n += 1
  if build~pos('"'f'"') + build~pos("src/"f) = 0 then do; bad += 1; say "NOT OK tools/build.rex does not copy" f; end
  do l over .stream~new(root"/src/"f)~arrayIn
    l = l~strip; if \l~left(10)~caselessEquals("::requires") then iterate
    r = l~word(2)~changeStr('"', "")~changeStr("'", "")~changeStr(";", "")
    if \SysFileExists(root"/src/"r) then iterate    -- (ooRexx's, the estate's)
    if \have~hasItem(r~upper) then do; bad += 1; say "NOT OK" f "requires" r", which site/designer.js does not fetch"; end
  end
end
if n < 15 then do; bad += 1; say "NOT OK only" n "classes found in site/designer.js"; end
say "t75_page_classes:" n "classes," bad "faults"
exit bad > 0
::routine read
  use strict arg f
  s = .stream~new(f); s~open("READ"); t = s~charIn(1, s~chars); s~close
  return t
