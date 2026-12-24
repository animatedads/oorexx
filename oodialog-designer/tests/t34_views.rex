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

/* t34_views.rex -- plugin views (v0.62): a plugin's own kind of tab, drawn
   from data.  The Queue Fabric view: a queue made, text put, the rows' depths,
   a queue's packages and traffic in the detail, a program's own put on the
   same manager redraws the tab (its trigger), get, delete, refusals.  The
   Storage Fabric view: a file added at a virtual path, its row and detail,
   Find, Unpublish (the object stays).  The Inspector Clouseau view: a
   snapshot of the design and of an object in .local, an object's class and
   methods.  Run with the plugins laid out (tools/plugins.rex): the views load
   the estate's packages from there.  The Storage Fabric's SHA-256 is the
   system's, or the plugin's own where there is none (v0.81): checked here
   against the standard's examples.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t34_views.rex PLUGINS_LAID_OUT                               */
parse arg plugins
checks = 0; fails = 0; skipped = 0
.OodUi~use("en")
if plugins == "" then plugins = filespec("location", .context~package~name)"../site/plugins"
host = .OodPluginHost~new(plugins)
tmp = value("TMPDIR", , "ENVIRONMENT"); if tmp == "" then tmp = "/tmp"
dir = tmp"/ood-t34-"random(1, 99999)
call SysMkDir dir
ctx = .TestContext~new(.OodDesign~new("Shop"), dir)

-- the base
v = .OodPluginView~new(ctx)
call check "a plugin view: no rows, no actions, not dirty, its context", v~rows~items = 0 & v~actions~items = 0 & \v~dirty & v~context == ctx

-- the Queue Fabric
p = host~enable("queues")
call check "the queues plugin offers a view", p~provides == "view" & p~views[1][1] == "queues" & p~views[1][2] == "Queue Fabric"
.local~remove("OOD.QUEUE.MANAGER")
q = p~openView("queues", ctx)
call check "  its manager made in memory, put in .local for a program", q~why == "" & q~manager \== .nil & .local["OOD.QUEUE.MANAGER"] == q~manager
heard = .Heard~new
q~listener = heard
call check "  a queue needs a name", q~act("new", 0, "")~pos("name") > 0
call check "  New queue", q~act("new", 0, "WORK") == "Queue WORK made."
call check "  Put needs a queue chosen", q~act("put", 0, "hello")~pos("Choose a queue") > 0
r = q~act("put", 1, "hello")
call check "  Put: the package named", r~left(12) == "Put on WORK:"
rows = q~rows
call check "  its row: WORK, TEMPORARY, ready 1, total 1, no capacity", rows~items == 1 & rows[1][1] == "WORK" & rows[1][2] == "TEMPORARY" & rows[1][3] == 1 & rows[1][5] == 1 & rows[1][6] == "-"
d = q~detail(1)
call check "  its detail: the package, and the PUT in its traffic", d~pos("hello") > 0 & d~pos("PUT") > 0
n = heard~count
q~manager~put("WORK", "from the program", .nil, "admin")
call check "  a program's own put on the same manager: the tab told (the queue's trigger)", heard~count > n & q~rows[1][3] == 2
r = q~act("get", 1, "")
call check "  Get: the first put, first", r~pos("hello") > 0 & q~rows[1][3] == 1
call check "  Delete queue with a package in it: refused, said why", q~act("delete", 1, "")~pos("QUEUE_NOT_EMPTY") > 0
call check "  Get the program's; then Delete queue", q~act("get", 1, "")~pos("from the program") > 0 & q~act("delete", 1, "") == "Queue WORK deleted." & q~rows~items == 0

-- the Storage Fabric
call value "STORAGE_CLI_STATE_ROOT", dir"/storage", "ENVIRONMENT"
s = host~enable("storage")~openView("storage", ctx)
call check "the storage view: its service, in .local for a program", s~why == "" & s~service \== .nil & .local["OOD.STORAGE.SERVICE"] == s~service & SysIsFileDirectory(dir"/storage")
f = dir"/clip.txt"
call charout f, "a test clip"; call charout f
call check "  Add a file needs one", s~act("add", 0, dir"/none.txt")~pos("There is no file") > 0
call check "  Add a file: at /designer/clip.txt", s~act("add", 0, f) == "clip.txt added, at /designer/clip.txt."
rows = s~rows
call check "  its row: name, size, path, one copy", rows~items == 1 & rows[1][1] == "clip.txt" & rows[1][2] == 11 & rows[1][3] == "media:/designer/clip.txt" & rows[1][4] == 1
call check "  its detail: digest and copy", s~detail(1)~pos("sha256:") > 0 & s~detail(1)~pos("DISPOSABLE") > 0
call check "  Find: none for other words, one for its name", s~act("find", 0, "nothing-like-it")~pos("0 object") = 1 & s~act("find", 0, "clip")~pos("1 object") = 1
call check "  Unpublish: the path gone, the object kept", s~act("unpublish", 1, "")~pos("unpublished") > 0 & s~rows~items == 1 & s~rows[1][3] == ""
sha = .context~package~loadPackage(host~folder"/storage/StoragePlugin.cls")~findClass("OodSha256")~new
do v over .array~of(.array~of("", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"), .array~of("abc", "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"), -
    .array~of("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq", "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"))
  t = .stream~new(dir"/sha.txt"); t~open("WRITE REPLACE"); t~charOut(v[1]); t~close
  call check "the plugin's own SHA-256, of" v[1]~length "bytes", sha~file(dir"/sha.txt") == v[2]
end

-- Inspector Clouseau
c = host~enable("clouseau")~openView("clouseau", ctx)
call check "the Clouseau view: nothing yet, says how", c~why == "" & c~rows~items == 0 & c~detail(0)~pos("Take a snapshot") > 0
call check "  The run, with none running: said", c~act("run", 0, "")~pos("No program is running") > 0
.local~remove("OOD.RUN.DIALOG")
r = c~act("design", 0, "")
call check "  The design: a snapshot of it", r~pos("Snapshot of design") = 1 & c~rows~items >= 1 & c~rows[1][2] == "OODDESIGN"
d = c~detail(1)
call check "  its class and methods", d~pos("Class OODDESIGN") > 0 & d~pos("SETPROP") > 0
.local["T34.THING"] = .Thing~new
call check "  From .local: needs a name, refuses one not there", c~act("local", 0, "")~pos("Type the") > 0 & c~act("local", 0, "T34.NONE")~pos("no T34.NONE") > 0
call check "  From .local: the object", c~act("local", 0, "T34.THING")~pos("Snapshot of T34.THING") = 1 & c~rows[1][2] == "THING"

call SysFileTree dir"/*", "f.", "FOS"
do i = 1 to f.0; call SysFileDelete f.i; end
say "t34_views:" checks - fails "of" checks "checks passed;" skipped "skipped"
if fails > 0 then return 1
return 0

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do; say "  FAIL" label; fails += 1; end
  return

::class TestContext
::attribute design
::attribute runFolder
::method init
  use strict arg d, f
  self~design = d; self~runFolder = f
::method project; return .nil
::method runDialog; return .local["OOD.RUN.DIALOG"]
::method language; return "en"
::class Heard
::attribute count
::method init; self~count = 0
::method pluginViewChanged
  use arg v
  self~count += 1
::class Thing
::attribute size
::method init; self~size = 3

::requires "OodPlugins.cls"
::requires "OodPluginViews.cls"
::requires "OodDesigner.cls"
