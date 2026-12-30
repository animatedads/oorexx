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

/* ClouseauPlugin.cls -- Inspector Clouseau on a tab of the studio (v0.62):
   a snapshot of live ooRexx objects, its objects in the list, the chosen
   one's class, its superclass, its methods and the slots Clouseau found;
   the snapshot's warnings and findings with the first row.

   What it inspects, by its buttons:
     The run        the dialog of the program running in the studio
                    (.local["OOD.RUN.DIALOG"]), while it runs;
     The design     the design open in the studio (its OodDesign);
     From .local    the object in .local named in the input line (a test
                    puts what it wants inspected there: its queue manager,
                    a component's object);
   It observes only: Clouseau's probes stay off (conservative mode), and
   ooRexx's own package is not followed.
   Inspector Clouseau: oorexx_inspector_clouseau v0.1-dev1 (authority v1.4.2).
   Architecture: Tom Dyer.  Inspector Clouseau: the estate (Alchemy
   Objects).  This plugin: Claude (Opus 5.5).                              */

::requires "OodPlugins.cls"
::requires "OodPluginViews.cls"

::class ClouseauPlugin public subclass OodPlugin
::method resources
  return .resources
::method provides
  return "view"
::method init
  use strict arg id = "clouseau"
  self~init:super(id)
  self~language("")
::method views
  return .array~of(.array~of("clouseau", self~nls("c.label")))
::method openView
  use strict arg kind, context
  return .ClouseauView~new(self, context)
::method estate
  expose loaded
  if var("LOADED") then return ""
  dir = ""
  if self~host \== .nil then dir = self~host~folder
  signal on syntax name refused
  f = oodEstateUse(dir, .array~of("oorexx_inspector_clouseau/lib"), "InspectorClouseau.cls")
  .context~package~loadPackage(f)
  loaded = .true
  return ""
refused:
  c = condition("O")
  if c["ADDITIONAL"] \== .nil then if c["ADDITIONAL"]~items > 0 then return c["ADDITIONAL"][1]
  return c["MESSAGE"]

::class ClouseauView public subclass OodPluginView
::attribute plugin
::attribute snapshot                       -- the last snapshot, as a directory (.nil: none yet)
::attribute what                           -- what it was of
::attribute why
::method init
  use strict arg plugin, context = .nil
  self~init:super(context)
  self~plugin = plugin
  self~label = plugin~nls("c.label")
  self~snapshot = .nil; self~what = ""
  self~why = plugin~estate
::method inspect                           -- a snapshot of one object: "" or why not
  use strict arg name, obj
  if self~why \== "" then return self~why
  signal on syntax name failed
  ic = .context~package~findClass("InspectorClouseau")~new
  ic~dontFollowPackage("REXX")
  ic~suppressInternalClassMethods(.true)
  ic~reportInheritanceMap(.false)
  ic~addRoot(name, obj)
  self~snapshot = ic~snapshot~asDirectory
  self~what = name
  return ""
failed:
  c = condition("O")
  if c["ADDITIONAL"] \== .nil then if c["ADDITIONAL"]~items > 0 then return c["ADDITIONAL"][1]
  return c["MESSAGE"]
::method objects private
  if self~snapshot == .nil then return .array~new
  o = self~snapshot["objects"]
  if o == .nil then return .array~new
  return o
::method columns
  p = self~plugin
  return .array~of(.array~of(p~nls("c.col.object"), 40), .array~of(p~nls("c.col.class"), 40), .array~of(p~nls("c.col.path"), 60), -
    .array~of(p~nls("c.col.depth"), 15))
::method rows
  out = .array~new
  do o over self~objects
    out~append(.array~of(oodClAt(o, "object_name"), oodClAt(o, "class"), oodClAt(o, "path"), oodClAt(o, "depth")))
  end
  return out
::method classEntry private
  use strict arg id
  do c over self~snapshot["classes"]
    if oodClAt(c, "id")~caselessEquals(id) then return c
  end
  return .nil
::method detail
  use strict arg n
  p = self~plugin
  if self~why \== "" then return p~nls("c.none", self~why)
  if self~snapshot == .nil then return p~nls("c.howTo")
  objs = self~objects
  out = .array~of(p~nls("c.snapshot", self~what, objs~items, oodClAt(self~snapshot, "generated_at")))
  if n >= 1 & n <= objs~items then do
    o = objs[n]
    out~append(p~nls("c.object", oodClAt(o, "object_name"), oodClAt(o, "oid"), oodClAt(o, "kind"), oodClAt(o, "path")))
    c = self~classEntry(oodClAt(o, "class"))
    if c \== .nil then do
      out~append(p~nls("c.class", oodClAt(c, "id"), oodClAt(c, "super_class"), oodClAt(c, "package")))
      out~append(p~nls("c.methods", oodClNames(c["methods"])))
      out~append(p~nls("c.slots", oodClNames(c["inferred_slots"])))
    end
  end
  w = self~snapshot["warnings"]
  if w \== .nil then if w~items > 0 then do
    out~append(p~nls("c.warnings", w~items))
    do x over w; out~append("   " oodClText(x)); end
  end
  f = self~snapshot["findings"]
  if f \== .nil then if f~items > 0 then do
    out~append(p~nls("c.findings", f~items))
    do x over f; out~append("   " oodClText(x)); end
  end
  return out~makeString("L", "0a"x)
::method actions
  p = self~plugin
  return .array~of(.array~of("run", p~nls("c.act.run")), .array~of("design", p~nls("c.act.design")), .array~of("local", p~nls("c.act.local")))
::method inputCue
  return self~plugin~nls("c.cue")
::method act
  use strict arg id, n, input
  p = self~plugin
  if self~why \== "" then return p~nls("c.none", self~why)
  select
    when id == "run" then do
      d = .local["OOD.RUN.DIALOG"]
      if d == .nil then return p~nls("c.noRun")
      why = self~inspect("run", d)
    end
    when id == "design" then do
      d = .nil
      if self~context \== .nil then d = self~context~design
      if d == .nil then return p~nls("c.noDesign")
      why = self~inspect("design", d)
    end
    when id == "local" then do
      k = input~strip
      if k == "" then return p~nls("c.needName")
      if \.local~hasIndex(k) then return p~nls("c.noLocal", k)
      why = self~inspect(k, .local[k])
    end
    otherwise return ""
  end
  if why \== "" then return p~nls("c.failed", why)
  if self~objects~items > 0 then self~chosenRow = 1          -- (its first object chosen: its class and methods shown)
  return p~nls("c.done", self~what, self~objects~items)

::routine oodClAt                          -- an entry's value as text ("" none)
  use strict arg d, k
  if d == .nil then return ""
  v = d[k]
  if v == .nil then return ""
  return v~string
::routine oodClNames                       -- the names in an array of names or of directories
  use strict arg a
  if a == .nil then return ""
  out = ""
  do x over a
    if x~isA(.String) then out = out x
    else if x~hasMethod("AT") then do
      n = x["name"]
      if n == .nil then n = x["method"]
      if n \== .nil then out = out n
    end
  end
  return out~strip
::routine oodClText                        -- a warning or finding, on one line
  use strict arg x
  if x~isA(.String) then return x
  out = ""
  if x~hasMethod("ALLINDEXES") then do k over x~allIndexes~sort
    v = x[k]
    if v~isA(.String) then out = out k"="v
  end
  return out~strip~left(200)

::resource strings.en
c.label = Inspector Clouseau
c.col.object = Object
c.col.class = Class
c.col.path = Reached by
c.col.depth = Depth
c.none = Inspector Clouseau cannot be used here: %1
c.howTo = Take a snapshot: of the program running in the studio (The run), of the design (The design), or of an object in .local named in the input line.  Clouseau observes only; its probes stay off.
c.snapshot = Snapshot of %1: %2 object(s), taken %3.
c.object = %1 (%2), %3, reached by %4.
c.class = Class %1, a subclass of %2 (package %3).
c.methods = Methods: %1
c.slots = Slots it found: %1
c.warnings = %1 warning(s):
c.findings = %1 finding(s):
c.act.run = The run
c.act.design = The design
c.act.local = From .local
c.cue = The input line is the name of an object in .local, for From .local.
c.noRun = No program is running in the studio: Run it first.
c.noDesign = There is no design to inspect.
c.needName = Type the .local name of the object in the input line.
c.noLocal = .local has no %1.
c.failed = The snapshot failed: %1
c.done = Snapshot of %1: %2 object(s).
::END
::resource strings.de
c.label = Inspector Clouseau
c.col.object = Objekt
c.col.class = Klasse
c.col.path = Erreicht über
c.col.depth = Tiefe
c.none = Inspector Clouseau kann hier nicht verwendet werden: %1
c.howTo = Eine Momentaufnahme machen: des im Studio laufenden Programms (Der Lauf), des Entwurfs (Der Entwurf) oder eines Objekts in .local, dessen Name in der Eingabezeile steht.  Clouseau beobachtet nur; seine Sonden bleiben aus.
c.snapshot = Momentaufnahme von %1: %2 Objekt(e), gemacht %3.
c.object = %1 (%2), %3, erreicht über %4.
c.class = Klasse %1, eine Unterklasse von %2 (Paket %3).
c.methods = Methoden: %1
c.slots = Gefundene Felder: %1
c.warnings = %1 Warnung(en):
c.findings = %1 Befund(e):
c.act.run = Der Lauf
c.act.design = Der Entwurf
c.act.local = Aus .local
c.cue = Die Eingabezeile ist der Name eines Objekts in .local, für Aus .local.
c.noRun = Im Studio läuft kein Programm: erst ausführen.
c.noDesign = Es gibt keinen Entwurf zu untersuchen.
c.needName = Den .local-Namen des Objekts in die Eingabezeile schreiben.
c.noLocal = .local hat kein %1.
c.failed = Die Momentaufnahme schlug fehl: %1
c.done = Momentaufnahme von %1: %2 Objekt(e).
::END
