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

/* OodComponents.cls -- the studio's shelf of components (docs/PREPACKAGED.md):
   the descriptors the plugins offer (plugins/index.txt "components = ...",
   plugins/<plugin>/<id>-component.txt), a component placed on a design (its
   members and its object in the tray), and its runtime files put beside a
   design so the program finds them.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                          */

::class OodComponentShelf public
::attribute base get                      -- the plugins' folder
::attribute entries get                   -- .array of .directory, one a component, in index order

::method module_version class
  return "0.1.0"

::method init
  expose base entries
  use strict arg base
  base = base~strip("T", "/")~strip("T", "\")
  entries = .array~new
  self~read

::method read private                     -- every plugin's components = ..., each one's descriptor
  expose base entries
  plugin = ""
  do l over oodShelfText(base"/index.txt")~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
    s = l~strip
    if s == "" | s~left(2) == "--" then iterate
    if s~word(1) == "plugin" then do; plugin = s~word(2); iterate; end
    parse var s key "=" value
    if key~strip~caselessEquals("components"), plugin \== "" then do
      do id over value~space~makeArray(" ")
        entries~append(self~descriptor(plugin, id))
      end
    end
  end

::method descriptor private               -- one plugins/<plugin>/<id>-component.txt
  expose base
  use strict arg plugin, id
  e = .directory~new
  e["PLUGIN"] = plugin; e["ID"] = id
  e["SETTINGS"] = .array~new; e["MEMBERS"] = .array~new; e["HANDLES"] = ""
  do l over oodShelfText(base"/"plugin"/"id"-component.txt")~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
    if l~strip == "" | l~strip~left(2) == "--" then iterate
    f = oodFields(l)
    select
      when f["*"] == "component" then do
        do k over f~allIndexes
          if k \== "*" then e[k] = f[k]
        end
      end
      when f["*"] == "setting" then e["SETTINGS"]~append(f)
      when f["*"] == "member" then e["MEMBERS"]~append(f)
      when f["*"] == "handles" then e["HANDLES"] = (e["HANDLES"] f["ROLE"]"."f["EVENT"]~upper"="f["CALL"])~strip
      otherwise raise syntax 93.900 array(oodT("comp.err.line", plugin"/"id"-component.txt", l))
    end
  end
  if oodAt(e, "CLASS") == "" | oodAt(e, "FILE") == "" then raise syntax 93.900 array(oodT("comp.err.descriptor", plugin"/"id"-component.txt"))
  return e

::method entry                            -- a component's descriptor by its id
  expose entries
  use strict arg id
  do e over entries
    if e["ID"]~caselessEquals(id) then return e
  end
  raise syntax 93.900 array(oodT("comp.err.none", id))

::method label                            -- in the designer's language
  use strict arg id, lang = "en"
  e = self~entry(id)
  t = oodAt(e, "LABEL."lang~upper)
  if t == "" then t = oodAt(e, "LABEL")
  if t == "" then t = id
  return t

::method place                            -- the component on the design at x, y: its name (e.g. logon1)
  use strict arg design, id, x, y, lang = "en"
  e = self~entry(id)
  n = 1
  do while design~hasControl(id || n)
    n += 1
  end
  name = id || n
  members = ""
  do m over e["MEMBERS"]
    role = m["ROLE"]
    who = design~addControl(m["KIND"], x + oodAt(m, "X") + 0, y + oodAt(m, "Y") + 0)
    want = name || role~left(1)~upper || role~substr(2)
    if \design~hasControl(want) then design~setProp(who, "name", want)
    else want = who
    if oodAt(m, "W") \== "" then design~setProp(want, "w", m["W"])
    if oodAt(m, "H") \== "" then design~setProp(want, "h", m["H"])
    t = oodAt(m, "TEXT."lang~upper)
    if t == "" then t = oodAt(m, "TEXT")
    if m~hasIndex("TEXT"), design~propNames(want)~wordpos("text") > 0 then design~setProp(want, "text", t)
    if oodAt(m, "OPTS") \== "" then design~setProp(want, "opts", m["OPTS"])
    members = members role"="want
  end
  c = design~addControl("COMPONENT", 0, 0)
  design~setProp(c, "name", name)
  design~setProp(name, "component", id)
  design~setProp(name, "class", e["CLASS"])
  design~setProp(name, "file", e["FILE"])
  design~setProp(name, "events", oodAt(e, "EVENTS"))
  design~setProp(name, "flows", oodAt(e, "FLOWS"))
  design~setProp(name, "handles", e["HANDLES"])
  design~setProp(name, "members", members~strip)
  st = ""
  do s over e["SETTINGS"]
    st = oodSettingsAdd(st, s["KEY"], oodAt(s, "VALUE"))
  end
  design~setProp(name, "settings", st)
  return name

::method runtimeFile                      -- where a component's runtime file is (its plugin's folder)
  expose base
  use strict arg id
  e = self~entry(id)
  return base"/"e["PLUGIN"]"/"e["FILE"]

::method prepare                          -- OodComponent.cls and each component's runtime file put beside the design: "" or why not
  use strict arg design, folder
  comps = design~components
  if comps~items = 0 then return ""
  folder = folder~strip("T", "/")
  src = .context~package~findProgram("OodComponent.cls")
  if src == .nil then return oodT("comp.err.base")
  if \oodShelfCopy(src, folder"/OodComponent.cls") then return oodT("comp.err.copy", folder"/OodComponent.cls")
  do c over comps
    signal on syntax name noEntry
    from = self~runtimeFile(c~prop("component"))
    signal off syntax
    if \SysFileExists(from) then return oodT("comp.err.runtime", c~name, from)
    if \oodShelfCopy(from, folder"/"c~prop("file")) then return oodT("comp.err.copy", folder"/"c~prop("file"))
  end
  return ""
noEntry:
  return condition("O")~message


/* a component's settings text with one key set: "key=value;key=value" */
::routine oodSettingsAdd public
  use strict arg text, key, value
  out = ""
  found = .false
  do pair over text~changeStr("\;", "00"x)~makeArray(";")
    if pair~strip == "" then iterate
    parse var pair k "=" v
    if k~strip~caselessEquals(key) then do; v = value~changeStr(";", "\;"); found = .true; end
    else v = v~changeStr("00"x, "\;")
    if out \== "" then out = out";"
    out = out || k~strip"="v
  end
  if \found then do
    if out \== "" then out = out";"
    out = out || key"="value~changeStr(";", "\;")
  end
  return out

::routine oodShelfText
  use strict arg f
  s = .stream~new(f)
  if s~query("exists") == "" then raise syntax 93.900 array(oodT("comp.err.read", f))
  s~open("read")
  t = s~charIn(1, s~chars)
  s~close
  return t

::routine oodShelfCopy                    -- .true when the file is there with the same bytes
  use strict arg from, to
  a = .stream~new(from); a~open("read"); t = a~charIn(1, a~chars); a~close
  b = .stream~new(to)
  if b~query("exists") \== "" then do
    b~open("read"); u = b~charIn(1, b~chars); b~close
    if u == t then return .true
  end
  b~open("write replace"); b~charOut(t); b~close
  return .true

::requires "OodDesigner.cls"
