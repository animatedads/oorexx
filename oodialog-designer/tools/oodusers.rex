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

/* oodusers.rex -- add or replace a user in a logon panel's users file
   (plugins/logon, source=file): user:1:salt:HMAC-SHA-512(salt, password).
   The password is read from standard input, never from the arguments, so it
   is in no shell history or process list.  A users file is for development
   and demonstrations: a production logon goes to a directory (LDAP).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx tools/oodusers.rex USERS_FILE USER      (the password on stdin)
     needs crypto.cls (oorexx_crypto) on REXX_PATH                           */
parse arg file user .
if user == "" then do
  say "usage: rexx oodusers.rex USERS_FILE USER   (the password on standard input)"
  return 2
end
pw = linein()
if pw == "" then do
  say "oodusers: no password on standard input"
  return 2
end
lines = .array~new
s = .stream~new(file)
if s~query("exists") \== "" then do
  s~open("read")
  do while s~lines > 0
    l = s~linein
    parse var l who ":" .
    if \who~caselessEquals(user), l~strip \== "" then lines~append(l)
  end
  s~close
end
salt = oodRandomHex(32)
lines~append(user":1:"salt":".HMACSHA512~digest(salt, pw))
pw = ""
s~open("write replace")
do l over lines
  s~lineout(l)
end
s~close
say "oodusers:" user "set in" file
return 0

::routine oodRandomHex                    -- n random bytes as hex: the system's source where it has one
  use strict arg n
  r = .stream~new("/dev/urandom")
  if r~query("exists") \== "" then do
    r~open("read")
    b = r~charIn(1, n)
    r~close
    if b~length == n then return b~c2x~lower
  end
  out = ""                                -- no /dev/urandom (Windows): Rexx's random, mixed with the clock
  do n
    out = out || d2x((random(0, 255) + time("S") + date("B")) // 256, 2)
  end
  return out~lower

::requires "crypto.cls"
