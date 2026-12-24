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

/* OodLogonComponent.cls -- the logon panel's runtime (docs/PREPACKAGED.md),
   shipped beside a program that has one.  Log on checks the user's name and
   password, then drops the password from the field and from itself:
     source=ldap  a simple bind to the directory at endpoint (ldaps://host:636,
                  or ldap://... with plain=test), as the DN template dn with
                  %u for the user: the estate's Identity Directory client
                  (oorexx_ldap_identity), loaded from ESTATE_PACKAGES when
                  first needed.  Native ooRexx (sockets), not ooDialog/WASM.
     source=file  a users file (users, beside the program): one line a user,
                  user:1:salt:HMAC-SHA-512(salt, password), made by
                  tools/oodusers.rex.  For development and demonstrations:
                  a production logon goes to a directory.
   A refusal says only that it was refused; why goes to the operator's log.
   After tries refusals the panel stays shut until the program starts again.
   Events: LOGGEDON(user), REFUSED, LOCKED.
   credentials(): the user and password of the last good logon, for one
   other component on the same form (a mainframe sign-on); handed over once.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).  The LDAP client:
   ChatGPT (oorexx_ldap_identity).  HMAC-SHA-512: oorexx_crypto.            */

::class OodLogonComponent public subclass OodComponent
::attribute user get                      -- who is logged on ("" before)

::method module_version class
  return "0.1.0"

::method init
  expose tries locked user handOver
  forward class (super) continue
  tries = 0; locked = .false; user = ""; handOver = .nil

::method logon unguarded                  -- the Log on button
  expose tries locked user handOver
  if locked then do
    self~show("message", self~setting("lockedText", "Logon is closed: start the program again."))
    return self~fire("LOCKED")
  end
  u = self~text("user")~strip
  p = self~text("password")
  self~show("password", "")               -- dropped from the field at once
  ok = .false
  if u \== "" & p \== "" then do
    signal on syntax name failed
    ok = self~check(u, p)
    signal off syntax
  end
  if ok then do
    user = u
    handOver = .array~of(u, p)
    p = ""
    tries = 0
    self~show("message", self~setting("welcomeText", "Logged on."))
    self~log("logged on:" u)
    return self~fire("LOGGEDON", u)
  end
refuse:
  p = ""
  tries += 1
  if tries >= self~setting("tries", 3) then do
    locked = .true
    self~show("message", self~setting("lockedText", "Logon is closed: start the program again."))
    self~log("closed after" tries "refusals")
    return self~fire("LOCKED")
  end
  self~show("message", self~setting("refusedText", "Refused."))
  return self~fire("REFUSED")
failed:
  self~log("refused:" condition("O")~message)
  signal refuse

::method credentials unguarded            -- the last good logon's user and password, once: .array or .nil
  expose handOver
  h = handOver
  handOver = .nil
  return h

::method check private                    -- .true when the source accepts the user and password
  use strict arg u, p
  select
    when self~setting("source")~caselessEquals("ldap") then return self~checkLdap(u, p)
    when self~setting("source")~caselessEquals("file") then return self~checkFile(u, p)
    otherwise raise syntax 93.900 array("unknown source" self~setting("source"))
  end

::method checkFile private
  use strict arg u, p
  f = self~beside(self~setting("users", "users.txt"))
  s = .stream~new(f)
  if s~query("exists") == "" then raise syntax 93.900 array("no users file" f)
  s~open("read")
  lines = s~charIn(1, s~chars)~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
  s~close
  self~need("crypto.cls", "oorexx_crypto_v0.1/src")
  do l over lines
    parse var l who ":" n ":" salt ":" tag
    if \who~caselessEquals(u) then iterate
    if n \= 1 then raise syntax 93.900 array("users file: unknown form for" u)
    return .HMACSHA512~verify(salt, p, tag)
  end
  return .false

::method checkLdap private
  use strict arg u, p
  if u~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-") > 0 then
    raise syntax 93.900 array("a user name with characters a DN would need escaped")
  e = self~setting("endpoint")
  host = oodEndpointHost(e)
  rest = e~substr(e~pos(host) + length(host))
  port = 389
  if oodEndpointScheme(e) == "ldaps" then port = 636
  if rest~left(1) == ":" then port = rest~substr(2)~strip("T", "/")
  root = self~estate("oorexx_ldap_identity_v0.1-dev9")
  self~addPath(root)
  self~need("crypto.cls", "oorexx_crypto_v0.8.3/src")
  pkg = .context~package~loadPackage(root"/src/LdapWireClient.cls")
  client = pkg~findClass("LdapWireClient")~new(host, port)
  if oodEndpointScheme(e) == "ldaps" then do
    tls = self~tlsProvider(pkg)
    r = client~connectTls(tls)
  end
  else r = client~connect
  if \r~ok then raise syntax 93.900 array("directory not reached:" r~code)
  r = client~bind(self~setting("dn")~changeStr("%u", u), p)
  signal on syntax name closed
  client~unbind
closed:
  return r~ok

::method tlsProvider private              -- the estate's OpenSSL client provider, when the runtime has it
  use strict arg pkg
  p = pkg~findClass("LdapOpenSslClientTls")
  if p == .nil then do
    root = self~estate("oorexx_ldap_identity_v0.1-dev9")
    p = .context~package~loadPackage(root"/src/LdapOpenSslClientTls.cls")~findClass("LdapOpenSslClientTls")
  end
  return p~new

::method beside private                   -- a file named in the settings: beside the program unless absolute
  use strict arg f
  if f~left(1) == "/" | f~pos(":\") = 2 then return f
  here = .context~package~name
  return here~left(here~lastPos(.File~separator)) || f

::method estate private                   -- a package folder of the Alchemy estate (ESTATE_PACKAGES)
  use strict arg pkg
  e = value("ESTATE_PACKAGES", , "ENVIRONMENT")
  if e == "" then raise syntax 93.900 array("ESTATE_PACKAGES is not set: the" pkg "package is needed")
  return e"/"pkg

::method addPath private
  use strict arg dir
  sep = ":"
  if .File~separator == "\" then sep = ";"
  old = value("REXX_PATH", , "ENVIRONMENT")
  if (sep || old || sep)~pos(sep || dir || sep) = 0 then call value "REXX_PATH", dir || sep || old, "ENVIRONMENT"

::method need private                     -- a file found on REXX_PATH, else from the estate
  use strict arg file, estateDir
  if .context~package~findProgram(file) \== .nil then do
    .context~package~loadPackage(file)
    return
  end
  d = self~estate(estateDir)
  self~addPath(d)
  .context~package~loadPackage(d"/"file)

::requires "OodComponent.cls"
