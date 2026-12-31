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

/* wiretree.rex -- one folder holding what a Wire or database dialog test
   needs on the page or the Qt runner (their --tree): the designer's src,
   the wire plugin, Wire's own ooRexx runtime from the estate, the
   examples' classes; and, given the laid-out plugins (tools/plugins.rex),
   the database plugin with its estate files (v0.51), all in one folder as
   the page's /home/rexx is; and the plugins themselves in plugins/ (v0.54).  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx tools/wiretree.rex DESIGNER_ROOT ESTATE_PACKAGES_DIR OUT_DIR [PLUGINS_DIR]
   then, from tests/ood:
     python3 oodtest.py --tree OUT_DIR wi01_mailreader.rex wi02_greeter.rex   */
parse arg root estate dst plugins .
if dst == "" then do
  say "usage: rexx tools/wiretree.rex DESIGNER_ROOT ESTATE_PACKAGES_DIR OUT_DIR"
  return 1
end
call SysMkDir dst
n = 0
do from over .array~of(root"/src/*", root"/layouts/*.layout.txt", root"/plugins/wire/*.cls", estate"/wire_direct_linux_v0.1-dev45/rexx/*.cls", -
    root"/examples/wire/mailreader/*.cls", root"/examples/wire/greeter/*.cls")
  call SysFileTree from, "f.", "FO"
  do i = 1 to f.0
    name = f.i~substr(f.i~lastPos("/") + 1)
    if SysFileCopy(f.i, dst"/"name) \= 0 then do
      say "wiretree: could not copy" f.i
      return 1
    end
    n += 1
  end
end
do f over .array~of("LibraryProviders.cls", "ObjectEditor.cls", "OxUi.cls")   -- the Libraries shelf (v0.56): the
  from = root"/site/"f                            -- Object Editor's, built into site/, else beside it in the branch
  if \SysFileExists(from) then from = root"/../object-editor/src/"f
  if \SysFileExists(from) then do; say "wiretree: no" f "(Tools, Libraries will say so)"; iterate; end
  if SysFileCopy(from, dst"/"f) = 0 then n += 1
end
call SysFileTree estate"/oorexx_android_v*", "a.", "DO"   -- (v0.95) the Android app's own android.cls, the newest: the emulated
best = ""; bestN = -1                              -- phone runs it on OodAndroidWire.cls.  Copied into the built tree only.
do i = 1 to a.0
  parse value a.i~substr(a.i~lastPos("-dev") + 4) with v "-" .
  if v~dataType("W") then if v > bestN then if SysFileExists(a.i"/assets/rexx/android.cls") then do; best = a.i; bestN = v; end
end
if best == "" then say "wiretree: no oorexx_android in the estate (a screen for Android runs on the designer's own .Android of 0.1-dev14)"
else if SysFileCopy(best"/assets/rexx/android.cls", dst"/android.cls") = 0 then do
  n += 1
  say "wiretree: android.cls from" best~substr(best~lastPos("/") + 1)
end
call SysMkDir dst"/examples"                      -- the components' example screens (v0.57)
call SysMkDir dst"/examples/components"
call SysFileTree root"/site/examples/*.rex", "f.", "FO"   -- File, Open an example (v0.81: before, none could be opened)
if f.0 = 0 then say "wiretree: no examples in site/examples; build the site first (rexx tools/build.rex), or File, Open an example has none"
do i = 1 to f.0
  if SysFileCopy(f.i, dst"/examples/"filespec("name", f.i)) = 0 then n += 1
end
call SysFileTree root"/data/*", "f.", "FO"                 -- what the bound example runs with
do i = 1 to f.0
  if SysFileCopy(f.i, dst"/examples/"filespec("name", f.i)) = 0 then n += 1
end
if SysFileCopy(root"/examples/components/bank-screens.txt", dst"/examples/components/bank-screens.txt") = 0 then n += 1
call SysMkDir dst"/catalogue"                     -- the Alchemy catalogue's index, for the shelf (v0.56)
if SysFileCopy(root"/site/catalogue/alchemy.idx", dst"/catalogue/alchemy.idx") = 0 then n += 1
call SysFileTree root"/src/*", "d.", "DO"         -- src's folders (icons)
do i = 1 to d.0
  name = d.i~substr(d.i~lastPos("/") + 1)
  call SysMkDir dst"/"name
  call SysFileTree d.i"/*", "g.", "FO"
  do j = 1 to g.0
    call SysFileCopy g.j, dst"/"name"/"g.j~substr(g.j~lastPos("/") + 1)
    n += 1
  end
end
if plugins \== "" then do                -- the database plugin and its files, flat
  do f over .stream~new(plugins"/database/files.txt")~arrayIn
    if f~strip == "" then iterate
    name = f~substr(f~lastPos("/") + 1)
    if SysFileCopy(plugins"/"f, dst"/"name) \= 0 then do
      say "wiretree: could not copy" plugins"/"f
      return 1
    end
    n += 1
  end
end
if plugins \== "" then do                -- and the laid-out plugins as a folder of their own, for the studio's plugin host (v0.54)
  address system 'rm -rf "'dst'/plugins"'   -- (v0.69: a second build put them in plugins/plugins as well)
  address system 'cp -R "'plugins'" "'dst'/plugins"'
  if rc \= 0 then do; say "wiretree: could not copy" plugins; return 1; end
  call SysFileDelete dst"/plugins/steelcage.data"      -- (v0.86: 6 MB that studio.html fetches only when a network is opened)
end
say "wiretree:" n "files in" dst
return 0
