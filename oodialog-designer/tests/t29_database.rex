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

/* t29_database.rex -- the database plugin, with no dialog: a FILE database
   made from an SQL file; a bound design made ready to run (its object class
   beside it, its database made from <name>.sql beside it, refusals when
   either is missing); a Wire list source over a table (count, pages in key
   order, stable identities table:key), and a Wire application whose list
   is that table, through Wire's own runtime on a recording renderer.
   Architecture: Tom Dyer.  NoSQLServer, the Database Lab: ChatGPT and the
   estate.  This test: Claude (Opus 5.5).

   usage: rexx t29_database.rex PLUGINS                                    */
checks = 0; fails = 0
nl = "0a"x
here = filespec("location", .context~package~name)
root = here".."
p = .DatabasePlugin~new("database")
call check "the plugin provides database", p~provides == "database"
tmp = SysTempFileName(here"t29_?????")
call SysMkDir tmp
-- seeding
call check "a database made from an SQL file", p~seed(tmp"/ent", root"/data/ent.sql") == "" & SysIsFileDirectory(tmp"/ent")
call check "  and not made again", p~seed(tmp"/ent", "nothing.sql") == ""
call check "  refused: no SQL file to make it from", p~seed(tmp"/none", tmp"/none.sql")~pos("none.sql") > 0
call writeFile tmp"/bad.sql", "CREATE TABLE t (a INTEGER PRIMARY KEY)" || nl || "INSERT INTO nowhere VALUES (1)" || nl
call check "  refused: a statement the database refuses, by its number", p~seed(tmp"/bad", tmp"/bad.sql")~pos("statement 2") > 0
-- a bound design
d = .peopleDesign~build
run = tmp"/run"
call SysMkDir run
call check "a bound design refused: its class file is not beside it", p~prepareBound(d, run)~pos("People.cls") > 0
call SysFileCopy root"/data/People.cls", run"/People.cls"
call check "  refused: no database and nothing to make it from", p~prepareBound(d, run)~pos("ent.sql") > 0
call SysFileCopy root"/data/ent.sql", run"/ent.sql"
call check "  ready: the database made from ent.sql beside it", p~prepareBound(d, run) == "" & SysIsFileDirectory(run"/ent")
-- a Wire list over a table
src = p~tableSource(tmp"/ent", "per", "per_id", "per_name")
call check "a table source counts the table's rows", src~count = 2
r = src~range(0, 10)
call check "  a page in key order, stable identities", r~items = 2 & r[1]["STABLE"] == "per:1" & r[1]["SUBJECT"] == "Tom Dyer" & r[2]["IDENTITY"] = 1
r = src~range(1, 1)
call check "  a later page", r~items = 1 & r[1]["STABLE"] == "per:2" & r[1]["SUBJECT"] == "Rony Flatscher"
call refuses "  refused: a name that is not a column name", "p~tableSource('"tmp"/ent', 'per; DROP', 'per_id', 'per_name')", "WIRE_DB_NAME_INVALID"
call refuses "  refused: no database there", "p~tableSource('"tmp"/nowhere', 'per', 'per_id', 'per_name')", "WIRE_DB_MISSING"
-- through Wire's runtime
def = .OodWireDefinition~fromText("Window w" || nl || "  Split s" || nl || "    VirtualList people source=people count=10" || nl || "    Document detail value=""""" || nl)
sources = .directory~new
sources["people"] = src
rec = .Recorder~new
app = .OodWireApp~new(def, sources, rec)
app~load
call check "a Wire list over the table: bound and shown", rec~lists~hasItem("bind 3") & rec~lists~hasItem("show 3 0 10")
call check "  its rows are the table's", src~range(0, 10)[2]["STABLE"] == "per:2"
-- the Wire studio's design: a list fed from a table
wd = tmp"/wire"
call SysMkDir wd
do f over .array~of("people.wire", "people_behaviour.cls", "ent.sql")
  call SysFileCopy root"/examples/wire/people/"f, wd"/"f
end
dd = .OodWireDesign~fromFile(wd"/people.wire")
call check "a Wire design read with its feed: people from ent.per", dd~feeds~items = 1 & dd~feeds[1][3] == "per" & dd~dataOf("people")[2][2] == "per"
call check "  setData refuses what is not a column name", dd~setData("people", "subject", "per name")~pos("column") > 0
call check "  and a feed on what is not a list", dd~setData("chosen", "table", "per")~pos("not a list") > 0
ps = dd~previewSources
call check "  its database made from ent.sql beside it; the list is the table", SysIsFileDirectory(wd"/ent") & ps["people"]~isA(.OodWireTableSource) & ps["people"]~count = 2
call check "  set and saved: the feed's line in the behaviour file", dd~setData("people", "from", "per_active") == "" & dd~behaviourSource~pos("-- wire.source people ent per per_id per_name per_active -") > 0
rec2 = .Recorder~new
app2 = dd~application(rec2)
res = app2~wireEvent("people", "SelectionChanged", "identity", "per:2")
call check "  run: a selection by the row's identity reaches the committed behaviour", res~items = 1 & app2~model~elementProperty("chosen", "text") == "Chosen per:2"
call SysFileTree tmp, "x.", "DO"
address system 'rm -rf "'tmp'"'

say "t29_database:" checks - fails "of" checks "checks passed"
return fails <> 0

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
writeFile: procedure
  use arg f, t
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(t); s~close
  return

::class Recorder
::attribute lists
::method init
  self~lists = .array~new
::method create
  return ""
::method setProperty
  return ""
::method setDispatch
  return ""
::method bindList
  use arg h, src
  self~lists~append("bind" h)
  return ""
::method showListRange
  use arg h, start, count
  self~lists~append("show" h start count)
  return ""

::requires "DatabasePlugin.cls"
::requires "OodWireDesign.cls"
::requires "OodWireApp.cls"
::requires "people.rex"
