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

/* t31_components.rex -- components (v0.57, docs/PREPACKAGED.md), without a
   dialog: the shelf reads the plugins' descriptors; a logon panel and a
   mainframe screen placed on a design (members, the object, its settings);
   a rename followed; the program made (requires, the object made in
   initDialog, handled member events forwarding to the user's code); the
   rules: a secret refused in a setting, an endpoint refused by the form's
   residency and by the TLS rule, the data map; the design read back; the
   logon panel's runtime against a users file (refusals, the panel shut,
   the password never kept, the credentials handed over once); the
   mainframe screen's runtime against the demonstration bank's recorded
   screens (sign-on with the logon panel's user, the screen map read, a
   command, PF3); the mainframe builder's screen map onto the form.
   The runtimes run against a stand-in dialog.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).  The TN3270 wire:
   ChatGPT (Terminal Machine).

   usage: rexx t31_components.rex PLUGINS     (ESTATE_PACKAGES set)         */
parse arg plugins
checks = 0; fails = 0
here = filespec("location", .context~package~name)
root = here".."
if plugins == "" then plugins = root"/plugins"
tmp = SysTempFileName(directory()"/t31_?????")
call SysMkDir tmp

-- the shelf
shelf = .OodComponentShelf~new(plugins)
ids = ""
do e over shelf~entries; ids = ids e["ID"]; end
call check "the shelf has the logon panel and the mainframe screen", wordpos("logon", ids) > 0 & wordpos("mainframe", ids) > 0
call check "  their labels in the designer's language", shelf~label("logon", "de") == "Anmeldefeld" & shelf~label("mainframe") == "Mainframe screen (3270)"

-- placed on a design
d = .OodDesign~new("Bank")
lp = shelf~place(d, "logon", 10, 10)
call check "a logon panel placed: logon1, its six members and its object", lp == "logon1" & words(d~controlNames) == 7
call check "  its members by role", d~getProp(lp, "members")~pos("password=logon1Password") > 0
call check "  the password field hides what is typed", d~getProp("logon1Password", "opts") == "PASSWORD"
call check "  its events are the component's", d~eventNames(lp) == "LOGGEDON REFUSED LOCKED"
mf = shelf~place(d, "mainframe", 10, 80)
call check "a mainframe screen placed: mainframe1", mf == "mainframe1" & d~hasControl("mainframe1Screen")
d~setProp("logon1Logon", "name", "btnLogOn")
call check "a member renamed: the component follows it", d~getProp(lp, "members")~pos("logon=btnLogOn") > 0

-- the program
d~setEventCode(lp, "LOGGEDON", "use arg who" || "0a"x || "say 'welcome' who")
d~setEventCode("btnLogOn", "CLICKED", "say 'clicked'")
src = d~generate
call check "the program requires the base and both runtimes", src~pos('::requires "OodComponent.cls"') > 0 & src~pos('::requires "OodLogonComponent.cls"') > 0 & src~pos('::requires "OodMainframeComponent.cls"') > 0
call check "  each component made in initDialog", src~pos("self~logon1 = .OodLogonComponent~new(self, ""logon1""") > 0
call check "  the handled button connected to the component's method", src~pos('self~connectButtonEvent(104, "CLICKED", "logon1_logon_clicked")') > 0
call check "  not twice to the user's", src~pos('"CLICKED", "on_btnLogOn_clicked")') = 0
call check "  which calls the component, then forwards to the user's code", src~pos("self~logon1~logon") > 0 & src~pos('forward message ("on_btnLogOn_clicked")') > 0
call check "  the component's event is the user's method", src~pos("::method on_logon1_loggedon") > 0
d2 = .OodDesign~fromSource(src)
call check "the design read back: the same controls and settings", d2~controlNames == d~controlNames & d2~getProp(mf, "settings") == d~getProp(mf, "settings")

-- the rules
call refuses "a password in a setting is refused", "d~setProp(lp, 'settings', 'source=ldap;password=hunter2')", "secret"
call check "  a Secret Broker reference is not", setOk(d, lp, "source=file;users=users.txt;endpoint=file:users.txt;residency=LOCAL;tries=3;bindPassword=secret://ldap/bind")
d~setProp(lp, "settings", "source=file;users=users.txt;endpoint=file:users.txt;residency=LOCAL;tries=3")
d~setProp("form", "residency", "UK")
call check "the form's residency kept and read back", .OodDesign~fromSource(d~generate)~getProp("form", "residency") == "UK"
d~setProp(mf, "settings", "endpoint=tn3270s://mvs.example.com:992;residency=US")
call refuses "an endpoint outside the form's residency: no program", "d~generate", "residency is UK"
d~setProp(mf, "settings", "endpoint=mvs.example.com:23;residency=UK")
call refuses "a plain connection to another host: no program", "d~generate", "plain connection"
d~setProp(mf, "settings", "endpoint=mvs.example.com:23;residency=UK;plain=test")
map = d~dataMap
call check "plain=test allowed, and shown in the data map as PLAIN", map~items == 2 & map[2]["PROTECTION"] == "PLAIN" & map[2]["PROBLEM"] == ""
call check "  the logon panel's users file is LOCAL", map[1]["PROTECTION"] == "LOCAL" & map[1]["PROBLEM"] == ""
d~setProp(mf, "settings", "endpoint=tn3270s://mvs.example.com:992;residency=UK")
call check "  TLS to a host in the form's residency: made", d~generate~pos("OodMainframeComponent~new") > 0
call refuses "the residency is one word", "d~setProp('form', 'residency', 'UK EU')", "one word"

-- the logon panel's runtime, against a users file
users = tmp"/users.txt"
call addUser users, "TOM", "demo"
call addUser users, "ANNE", "other"
dlg = .StubDialog~new
dlg~add("logon1User"); dlg~add("logon1Password"); dlg~add("logon1Message"); dlg~add("btnLogOn")
members = "user=logon1User password=logon1Password message=logon1Message logon=btnLogOn"
p = .OodLogonComponent~new(dlg, "logon1", "source=file;users="users";endpoint=file:users.txt;residency=LOCAL;tries=3", members, "UK")
dlg~ctl("logon1User")~setText("TOM"); dlg~ctl("logon1Password")~setText("wrong")
p~logon
call check "a wrong password: REFUSED, and only 'Refused.' shown", dlg~fired == "REFUSED" & dlg~ctl("logon1Message")~getText == "Refused."
call check "  the password field emptied", dlg~ctl("logon1Password")~getText == ""
dlg~ctl("logon1User")~setText("TOM"); dlg~ctl("logon1Password")~setText("demo")
p~logon
call check "the right one: LOGGEDON with the user", dlg~fired == "LOGGEDON TOM" & p~user == "TOM"
call check "  the password field emptied", dlg~ctl("logon1Password")~getText == ""
c = p~credentials
call check "  its credentials handed over once", c \== .nil & c[1] == "TOM" & c[2] == "demo" & p~credentials == .nil
dlg~ctl("logon1User")~setText("ANNE"); dlg~ctl("logon1Password")~setText("x"); p~logon
dlg~ctl("logon1Password")~setText("y"); p~logon
dlg~ctl("logon1Password")~setText("z"); p~logon
call check "three refusals: LOCKED", dlg~fired == "LOCKED"
dlg~ctl("logon1Password")~setText("other"); p~logon
call check "  and the right password no longer opens it", dlg~fired == "LOCKED" & p~user == "TOM"
call refusesNew "a plain LDAP endpoint to another host is refused when it runs", dlg, "source=ldap;endpoint=ldap://dir.example.com:389;residency=UK", "plain connection"

-- the mainframe screen's runtime, against the demonstration bank
call copyFile root"/examples/components/bank-screens.txt", tmp"/bank-screens.txt"
dlg2 = .StubDialog~new
do n over .array~of("lp1User", "lp1Password", "lp1Message", "lp1Logon", "mfScreen", "mfCommand", "mfStatus", "mfAccount", "mfBalance")
  dlg2~add(n)
end
lp1 = .OodLogonComponent~new(dlg2, "lp1", "source=file;users="users";endpoint=file:users.txt;residency=LOCAL", "user=lp1User password=lp1Password message=lp1Message", "UK")
dlg2~addComponent("lp1", lp1)
dlg2~ctl("lp1User")~setText("TOM"); dlg2~ctl("lp1Password")~setText("demo"); lp1~logon
set = "endpoint=scripted:"tmp"/bank-screens.txt;residency=LOCAL;signon=lp1;navigate=wait:USERID|field:1=%u|field:2=%p|enter|wait:ACCOUNT SUMMARY;fields=ACCOUNT@4,20,8 BALANCE@6,20,14"
m = .OodMainframeComponent~new(dlg2, "mf", set, "screen=mfScreen command=mfCommand status=mfStatus field.ACCOUNT=mfAccount field.BALANCE=mfBalance", "UK")
m~connect
call check "connected and signed on with the logon panel's user: the account screen", m~connected & m~screenText~pos("ACCOUNT SUMMARY") > 0
call check "  the screen map read into the object", m~field("ACCOUNT") == "00012345" & m~field("BALANCE") == "GBP 1,234.56"
call check "  and shown in its members", dlg2~ctl("mfBalance")~getText == "GBP 1,234.56" & dlg2~ctl("mfScreen")~items == 24
call check "  SCREEN fired with the first row", dlg2~fired == "SCREEN ACCOUNT SUMMARY"
call check "  the logon panel's credentials were used once, and are gone", lp1~credentials == .nil
dlg2~ctl("mfCommand")~setText("HIST"); m~enter
call check "a command typed and entered: the history screen", m~screenText~pos("RECENT TRANSACTIONS") > 0 & dlg2~ctl("mfCommand")~getText == ""
call check "  the screen map read again from the new screen", m~field("ACCOUNT") \== "00012345"
m~pf3
call check "PF3: back to the account", m~screenText~pos("ACCOUNT SUMMARY") > 0
m~close
m2 = .OodMainframeComponent~new(dlg2, "mf2", "endpoint=scripted:"tmp"/bank-screens.txt;residency=LOCAL;signon=lp1;navigate=wait:USERID|field:1=%u|field:2=%p|enter", "status=mfStatus", "UK")
m2~connect
call check "nobody logged on in the panel any more: refused, ERROR", \m2~connected & dlg2~fired~word(1) == "ERROR" & dlg2~ctl("mfStatus")~getText~pos("nobody has logged on") > 0

-- a builder drawn from the descriptor (the page's), through the settings classes
d4 = .OodDesign~new("Drawn")
d4~setProp("form", "residency", "UK")
l4 = shelf~place(d4, "logon", 10, 10)
m4 = shelf~place(d4, "mainframe", 10, 80)
lines = shelf~settingLines(d4, l4, "de")
call check "the logon panel's settings for a drawn builder, in the designer's language", lines~pos("source" || "09"x || "choice" || "09"x || "Geprüft gegen") = 1
call check "  the mainframe's sign-on offers the form's logon panels", shelf~settingLines(d4, m4)~pos("signon" || "09"x || "panel") > 0 & shelf~settingLines(d4, m4)~pos("|logon1") > 0
tb = "09"x; nl = "0a"x
call check "a directory without an endpoint: refused, said why", shelf~configure(d4, l4, "source"tb"ldap"nl"endpoint"tb) \== ""
call check "  ldaps in the form's residency: taken", shelf~configure(d4, l4, "source"tb"ldap"nl"endpoint"tb"ldaps://dir.example.co.uk:636"nl"residency"tb"UK") == "" & d4~getProp(l4, "settings")~pos("endpoint=ldaps://dir.example.co.uk:636") > 0
call check "  a US directory under a UK form: refused", shelf~configure(d4, l4, "source"tb"ldap"nl"endpoint"tb"ldaps://dir.example.com:636"nl"residency"tb"US")~pos("residency is UK") > 0
call check "the mainframe's settings: a bad screen map entry refused", shelf~configure(d4, m4, "endpoint"tb"scripted:bank-screens.txt"nl"fields"tb"BALANCE@six,20,14")~pos("NAME@row") > 0
call check "  taken: its sign-on, its screen map's members placed", shelf~configure(d4, m4, "endpoint"tb"scripted:bank-screens.txt"nl"signon"tb"logon1"nl"fields"tb"BALANCE@6,20,14") == "" & d4~hasControl("mainframe1Balance")
call check "  a sign-on panel the form has not: refused", shelf~configure(d4, m4, "endpoint"tb"scripted:bank-screens.txt"nl"signon"tb"logon9")~pos("logon9") > 0

-- the page's "Add a user": a users file's line, the password not kept
ul = shelf~settingsClass(shelf~entry("logon"))~userLine(shelf, "TOM", "demo")
parse var ul ulUser ":" ulV ":" ulSalt ":" ulTag
call check "a user added: user:1:salt:tag, no password in it", ulUser == "TOM" & ulV == 1 & ulSalt~length == 32 & ulTag~length == 128 & ul~pos("demo") = 0
call check "  the tag is HMAC-SHA-512 of the password under its salt", ulTag == .HMACSHA512~digest(ulSalt, "demo")
call check "  a name with a colon, or no password: refused", shelf~settingsClass(shelf~entry("logon"))~userLine(shelf, "T:M", "demo") == "" & shelf~settingsClass(shelf~entry("logon"))~userLine(shelf, "TOM", "") == ""

-- the mainframe builder's screen map onto the form
mp = .OodMainframeMap
d3 = .OodDesign~new("Map")
mf3 = shelf~place(d3, "mainframe", 10, 10)
mp~mapFields(d3, mf3, "ACCOUNT@4,20,8 BALANCE@6,20,14")
call check "the screen map: a label and a value each, as members", d3~getProp(mf3, "members")~pos("field.BALANCE=mainframe1Balance") > 0 & d3~hasControl("mainframe1Account")
call check "  the values read only", d3~getProp("mainframe1Balance", "opts") == "READONLY"
mp~mapFields(d3, mf3, "BALANCE@6,20,14")
call check "  a field no longer mapped loses its two", \d3~hasControl("mainframe1Account") & d3~hasControl("mainframe1Balance")

call cleanUp tmp
say "t31_components:" checks - fails "of" checks "checks passed"
if fails > 0 then return 1
return 0

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do; say "  FAIL" label; fails += 1; end
  return
refuses:
  use arg label, code, want
  checks += 1
  signal on syntax name refused
  interpret "probe =" code
  say "  FAIL" label "(not refused)"; fails += 1
  return
refused:
  m = condition("O")~at("ADDITIONAL")
  got = ""
  if m \== .nil then got = m~makeString("L", " ")
  if got~pos(want) > 0 then say "  ok  " label
  else do; say "  FAIL" label "(" got condition("O")~at("MESSAGE") ")"; fails += 1; end
  return
refusesNew:
  use arg label, rdlg, rset, want
  checks += 1
  signal on syntax name refusedNew
  probe = .OodLogonComponent~new(rdlg, "x", rset, "", "UK")
  say "  FAIL" label "(not refused)"; fails += 1
  return
refusedNew:
  m = condition("O")~at("ADDITIONAL")
  got = ""
  if m \== .nil then got = m~makeString("L", " ")
  if got~pos(want) > 0 then say "  ok  " label
  else do; say "  FAIL" label "(" got ")"; fails += 1; end
  return

setOk: procedure
  use arg sd, sn, sv
  signal on syntax name no
  sd~setProp(sn, "settings", sv)
  return .true
no:
  return .false

addUser: procedure                          -- as tools/oodusers.rex writes a line
  use arg f, u, pw
  salt = "00112233445566778899aabbccddeeff"
  s = .stream~new(f); s~open("write append"); s~lineout(u":1:"salt":".HMACSHA512~digest(salt, pw)); s~close
  return

writeFile: procedure
  use arg f, t
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(t); s~close
  return

copyFile: procedure
  use arg a, b
  s = .stream~new(a); s~open("read"); t = s~charIn(1, s~chars); s~close
  call writeFile b, t
  return

cleanUp: procedure
  use arg dir
  call SysFileTree dir"/*", "f.", "FO"
  do i = 1 to f.0; call SysFileDelete f.i; end
  call SysRmDir dir
  return

/* a dialog for the runtimes: its controls by name, the events they fire */
::class StubDialog
::attribute fired                         -- the last event: "NAME arg"
::method init
  expose ctls comps
  ctls = .directory~new; comps = .directory~new
  self~fired = ""
::method add
  expose ctls
  use strict arg n
  ctls[n~upper] = .StubControl~new
::method addComponent
  expose comps
  use strict arg n, c
  comps[n~upper] = c
::method ctl
  expose ctls
  use strict arg n
  return ctls[n~upper]
::method hasMethod
  expose ctls comps
  use strict arg n
  if ctls~hasIndex(n~upper) | comps~hasIndex(n~upper) then return .true
  return n~upper~left(3) == "ON_"
::method unknown
  expose ctls comps
  use arg n, args
  if ctls~hasIndex(n) then return ctls[n]
  if comps~hasIndex(n) then return comps[n]
  if n~left(3) == "ON_" then do
    parse var n "ON_" . "_" ev
    a = ""
    if args~items > 0 then a = args[1]
    self~fired = (ev a)~strip
    return 0
  end
  raise syntax 97.1 array(self, n)

::class StubControl
::attribute rows
::method init
  expose t
  t = ""; self~rows = .array~new
::method getText
  expose t
  return t
::method setText
  expose t
  use strict arg t
::method deleteAll
  self~rows = .array~new
::method add
  use strict arg r
  self~rows~append(r)
::method items
  return self~rows~items

::requires "OodComponents.cls"
::requires "OodLogonComponent.cls"
::requires "OodMainframeComponent.cls"
::requires "OodMainframeMap.cls"
::requires "crypto.cls"
