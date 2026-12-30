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

/* OodLogonSettings.cls -- the logon panel's settings, taken from a builder
   (the studio's dialog, or the page's form drawn from logon-component.txt):
     SOURCE    file or ldap
     USERS     the users file (source=file), beside the program
     ENDPOINT  the directory (source=ldap): ldaps://host:636, or ldap://...
               with PLAIN=test
     DN        the DN template, %u for the user
     RESIDENCY where the directory is (source=file: LOCAL)
     PLAIN     test, or nothing
     TRIES     refusals before the panel shuts
   apply returns "" when the settings are the component's, else why not.
   No ooDialog here: the page's designer uses it too.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                          */

::class OodLogonSettings public
::method apply class
  use strict arg d, name, v
  text = d~getProp(name, "settings")
  ldap = oodAt(v, "SOURCE")~caselessEquals("ldap")
  users = oodAt(v, "USERS")~strip
  if users == "" then users = "users.txt"
  ep = oodAt(v, "ENDPOINT")~strip
  res = oodAt(v, "RESIDENCY")~strip~upper
  plain = ""
  if oodAt(v, "PLAIN")~caselessEquals("test") then plain = "test"
  if ldap then do
    if ep == "" | ep~left(5) == "file:" then return oodT("comp.logon.needEndpoint")
    text = oodSettingsAdd(text, "source", "ldap")
  end
  else do
    ep = "file:"users; res = "LOCAL"; plain = ""
    text = oodSettingsAdd(text, "source", "file")
  end
  why = oodEndpointProblem(ep, res, d~getProp("form", "residency"), plain)
  if why \== "" then return why
  n = oodAt(v, "TRIES")~strip
  if \datatype(n, "W") then n = 3
  text = oodSettingsAdd(text, "endpoint", ep)
  text = oodSettingsAdd(text, "users", users)
  if v~hasIndex("DN") then text = oodSettingsAdd(text, "dn", v["DN"]~strip)
  text = oodSettingsAdd(text, "residency", res)
  text = oodSettingsAdd(text, "plain", plain)
  text = oodSettingsAdd(text, "tries", max(1, n))
  d~setProp(name, "settings", text)
  return ""

::method userLine class                  -- a users file's line for a user and password (the page's "Add a user"):
  use strict arg shelf, user, pw          -- user:1:salt:HMAC-SHA-512(salt, password); the password is not kept
  if user~strip == "" | user~pos(":") > 0 | pw == "" then return ""
  crypto = shelf~localFile("estate/oorexx_crypto_v0.1/src/crypto.cls")      -- the page's plugins/estate
  if \SysFileExists(crypto) then crypto = value("ESTATE_PACKAGES", , "ENVIRONMENT")"/oorexx_crypto_v0.1/src/crypto.cls"   -- natively
  .context~package~loadPackage(crypto)
  salt = oodRandomHex(16)
  return user~strip":1:"salt":".HMACSHA512~digest(salt, pw)

::routine oodRandomHex                    -- n random bytes as hex: the system's source where it has one
  use strict arg n
  r = .stream~new("/dev/urandom")
  if r~query("exists") \== "" then do
    r~open("read")
    b = r~charIn(1, n)
    r~close
    if b~length == n then return b~c2x~lower
  end
  out = ""
  do n
    out = out || d2x((random(0, 255) + time("S") + date("B")) // 256, 2)
  end
  return out~lower

::requires "OodComponents.cls"
