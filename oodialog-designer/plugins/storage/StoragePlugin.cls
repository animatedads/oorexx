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

/* StoragePlugin.cls -- the Alchemy Storage Fabric on a tab of the studio
   (v0.62): the catalogue's objects with their names, sizes, virtual paths and
   copies; an object's digest, metadata and locations; Add a file, Find,
   All, Unpublish and Refresh.

   It works through the Storage Fabric's own command service
   (StorageCommandService, as its storage CLI does), on a state root:
     STORAGE_CLI_STATE_ROOT        the root it shows (a node's, or a test's);
                                   else storage-fabric-test in the run folder,
                                   made the first time, its node "designer",
                                   its local copies DISPOSABLE.
   A program run in the studio finds the same service in
   .local["OOD.STORAGE.SERVICE"], so a test can add an object and see it here.
   Unpublish removes one virtual path; it never deletes a file or a copy.
   Storage Fabric: oorexx_storage_fabric_v0.1-dev24-zoning2 (ChatGPT), with
   Alchemy Objects v0.8 and crypto v0.1.  Its SHA-256 is the system's
   (sha256sum), or takes it in ooRexx where there is none (v0.81).
   Architecture: Tom Dyer.  Storage Fabric: ChatGPT.  This plugin: Claude
   (Opus 5.5).                                                              */

::requires "OodPlugins.cls"
::requires "OodPluginViews.cls"

::class StoragePlugin public subclass OodPlugin
::method resources
  return .resources
::method provides
  return "view"
::method init
  use strict arg id = "storage"
  self~init:super(id)
  self~language("")
::method views
  return .array~of(.array~of("storage", self~nls("s.label")))
::method openView
  use strict arg kind, context
  return .StorageFabricView~new(self, context)
::method estate                            -- the Storage Fabric's command service loaded (once): "" or why not
  expose loaded
  if var("LOADED") then return ""
  dir = ""
  if self~host \== .nil then dir = self~host~folder
  signal on syntax name refused
  f = oodEstateUse(dir, .array~of("oorexx_crypto_v0.1/src", "alchemy_objects_v0.8/src", "oorexx_storage_fabric_v0.1-dev24-zoning2/src"), "StorageCommand.cls")
  pkg = .context~package~loadPackage(f)
  -- (v0.81) the Fabric takes a file's digest with /usr/bin/sha256sum; where there is none (a
  -- browser, macOS) its verifier's digestFile is given here, in ooRexx.  Its files are not changed.
  if \SysFileExists("/usr/bin/sha256sum") then do
    v = pkg~findClass("StoragePosixSha256Verifier")
    if v \== .nil then v~define("DIGESTFILE", .OodSha256~method("FILE"))
  end
  loaded = .true
  return ""
refused:
  c = condition("O")
  if c["ADDITIONAL"] \== .nil then if c["ADDITIONAL"]~items > 0 then return c["ADDITIONAL"][1]
  return c["MESSAGE"]

/* SHA-256 in ooRexx (FIPS 180-4), for where the system has no sha256sum.  Slow
   beside it: about a second for each 20 to 100 KB, by the machine. */
::class OodSha256 public
::method file                              -- a file's digest, 64 lower-case hex digits; "" when it cannot be read
  use arg path
  s = .stream~new(path~string)
  if s~query("exists") == "" then return ""
  s~open("READ")
  data = ""
  if s~chars > 0 then data = s~charIn(1, s~chars)
  s~close
  return sha256Of(data)

::class StorageFabricView public subclass OodPluginView
::attribute plugin
::attribute service
::attribute root
::attribute why
::attribute query                          -- Find's words ("" all)
::method init
  use strict arg plugin, context = .nil, root = ""
  self~init:super(context)
  self~plugin = plugin
  self~label = plugin~nls("s.label")
  self~service = .nil; self~query = ""
  self~why = plugin~estate
  if self~why \== "" then return
  if root == "" then root = value("STORAGE_CLI_STATE_ROOT", , "ENVIRONMENT")
  if root == "" then do
    base = directory()
    if context \== .nil then base = context~runFolder
    root = base || .File~separator || "storage-fabric-test"
  end
  if \SysIsFileDirectory(root) then call SysMkDir root
  self~root = root
  signal on syntax name refused
  self~service = .context~package~findClass("StorageCommandService")~new(root, "designer", "DISPOSABLE")
  .local["OOD.STORAGE.SERVICE"] = self~service
  return
refused:
  c = condition("O")
  self~why = c["MESSAGE"]
  if c["ADDITIONAL"] \== .nil then if c["ADDITIONAL"]~items > 0 then self~why = c["ADDITIONAL"][1]
::method columns
  p = self~plugin
  return .array~of(.array~of(p~nls("s.col.name"), 35), .array~of(p~nls("s.col.size"), 18), .array~of(p~nls("s.col.paths"), 50), -
    .array~of(p~nls("s.col.copies"), 15), .array~of(p~nls("s.col.object"), 55))
::method shown                             -- the objects shown: all, or those Find matched
  out = .array~new
  if self~service == .nil then return out
  q = self~query~lower
  do o over self~service~objects
    if q \== "" then do
      text = (o~displayName self~pathsOf(o) o~ref~objectId)~lower
      do ea over o~eas~all; text = text ea~name~lower ea~value~string~lower; end
      if text~pos(q) = 0 then iterate
    end
    out~append(o)
  end
  return out
::method pathsOf                           -- an object's virtual paths: "namespace:path ..."
  use strict arg o
  out = ""
  do n over self~service~snapshot~allNamespaces
    do b over n~localBindings
      if b~ref~objectId == o~ref~objectId then out = out n~namespaceId || ":" || b~path
    end
  end
  return out~strip
::method rows
  out = .array~new
  do o over self~shown
    out~append(.array~of(o~displayName, o~sizeBytes, self~pathsOf(o), o~locations~items, o~ref~objectId))
  end
  return out
::method detail
  use strict arg n
  p = self~plugin
  if self~service == .nil then return p~nls("s.none", self~why)
  objs = self~shown
  if n < 1 | n > objs~items then return p~nls("s.howTo", self~root)
  o = objs[n]
  out = .array~of(p~nls("s.object", o~displayName, o~sizeBytes, o~mediaType))
  out~append("  " o~ref~objectId)
  out~append(p~nls("s.paths", self~pathsOf(o)))
  out~append(p~nls("s.meta"))
  k = 0
  do ea over o~eas~all
    k += 1
    out~append("   " ea~namespace || ":" || ea~name "=" ea~value)
  end
  if k = 0 then out~append("   " p~nls("s.nothing"))
  out~append(p~nls("s.locations"))
  do l over o~locations
    out~append("   " l~providerId " " l~nodeId " " l~locator " " l~state " " l~safetyClass)
  end
  return out~makeString("L", "0a"x)
::method actions
  p = self~plugin
  return .array~of(.array~of("add", p~nls("s.act.add")), .array~of("find", p~nls("s.act.find")), .array~of("all", p~nls("s.act.all")), -
    .array~of("unpublish", p~nls("s.act.unpublish")), .array~of("refresh", p~nls("s.act.refresh")))
::method inputCue
  return self~plugin~nls("s.cue")
::method refresh
  if self~service \== .nil then self~service~refresh
::method act
  use strict arg id, n, input
  p = self~plugin
  s = self~service
  if s == .nil then return p~nls("s.none", self~why)
  select
    when id == "refresh" then do
      s~refresh
      return p~nls("s.count", s~objects~items)
    end
    when id == "all" then do
      self~query = ""
      return p~nls("s.count", s~objects~items)
    end
    when id == "find" then do
      self~query = input~strip
      return p~nls("s.found", self~shown~items, self~query)
    end
    when id == "add" then do
      f = input~strip
      if f == "" then return p~nls("s.needFile")
      if \SysIsFile(f) then return p~nls("s.noFile", f)
      r = s~addFile(f, "", "/designer/" || filespec("name", f), "media", "", "", "")
      if \r["ok"] then return p~nls("s.refused", p~nls("s.act.add"), r["code"])
      self~query = ""
      shown = self~shown
      do k = 1 to shown~items; if shown[k]~ref~objectId == r["object"]~ref~objectId then self~chosenRow = k; end
      return p~nls("s.added", filespec("name", f), "/designer/" || filespec("name", f))
    end
    when id == "unpublish" then do
      objs = self~shown
      if n < 1 | n > objs~items then return p~nls("s.choose")
      paths = self~pathsOf(objs[n])
      if paths == "" then return p~nls("s.noPath")
      parse value paths~word(1) with ns ":" vp
      r = s~removeBinding(vp, ns)
      if \r["ok"] then return p~nls("s.refused", p~nls("s.act.unpublish"), r["code"])
      return p~nls("s.unpublished", ns || ":" || vp)
    end
    otherwise return ""
  end

::routine sha256Of public
  use strict arg data
  numeric digits 24
  w32 = 4294967296
  k = .array~new
  do x over ("428a2f98 71374491 b5c0fbcf e9b5dba5 3956c25b 59f111f1 923f82a4 ab1c5ed5 d807aa98 12835b01 243185be 550c7dc3 72be5d74 80deb1fe 9bdc06a7 c19bf174" -
    "e49b69c1 efbe4786 0fc19dc6 240ca1cc 2de92c6f 4a7484aa 5cb0a9dc 76f988da 983e5152 a831c66d b00327c8 bf597fc7 c6e00bf3 d5a79147 06ca6351 14292967" -
    "27b70a85 2e1b2138 4d2c6dfc 53380d13 650a7354 766a0abb 81c2c92e 92722c85 a2bfe8a1 a81a664b c24b8b70 c76c51a3 d192e819 d6990624 f40e3585 106aa070" -
    "19a4c116 1e376c08 2748774c 34b0bcb5 391c0cb3 4ed8aa4a 5b9cca4f 682e6ff3 748f82ee 78a5636f 84c87814 8cc70208 90befffa a4506ceb bef9a3f7 c67178f2")~makeArray(" ")
    k~append(x2d(x))
  end
  parse value "6a09e667 bb67ae85 3c6ef372 a54ff53a 510e527f 9b05688c 1f83d9ab 5be0cd19" with h1 h2 h3 h4 h5 h6 h7 h8
  h = .array~of(x2d(h1), x2d(h2), x2d(h3), x2d(h4), x2d(h5), x2d(h6), x2d(h7), x2d(h8))
  size = data~length
  data = data || "80"x
  data = data || copies("00"x, (56 - data~length // 64 + 64) // 64) || d2c(size * 8, 8)
  w = .array~new(64)
  do at = 1 to data~length by 64
    do t = 1 to 16; w[t] = c2d(data~substr(at + t * 4 - 4, 4)); end
    do t = 17 to 64
      x = w[t - 15]; xx = x * w32 + x
      s0 = c2d(d2c(xx % 128 // w32, 4)~bitXor(d2c(xx % 262144 // w32, 4))~bitXor(d2c(x % 8, 4)))
      x = w[t - 2]; xx = x * w32 + x
      s1 = c2d(d2c(xx % 131072 // w32, 4)~bitXor(d2c(xx % 524288 // w32, 4))~bitXor(d2c(x % 1024, 4)))
      w[t] = (w[t - 16] + s0 + w[t - 7] + s1) // w32
    end
    a = h[1]; b = h[2]; c = h[3]; d = h[4]; e = h[5]; f = h[6]; g = h[7]; z = h[8]
    do t = 1 to 64
      ee = e * w32 + e
      s1 = c2d(d2c(ee % 64 // w32, 4)~bitXor(d2c(ee % 2048 // w32, 4))~bitXor(d2c(ee % 33554432 // w32, 4)))
      ec = d2c(e, 4); gc = d2c(g, 4)
      ch = c2d(d2c(f, 4)~bitXor(gc)~bitAnd(ec)~bitXor(gc))
      t1 = z + s1 + ch + k[t] + w[t]
      aa = a * w32 + a
      s0 = c2d(d2c(aa % 4 // w32, 4)~bitXor(d2c(aa % 8192 // w32, 4))~bitXor(d2c(aa % 4194304 // w32, 4)))
      ac = d2c(a, 4); bc = d2c(b, 4)
      maj = c2d(ac~bitAnd(bc)~bitOr(ac~bitOr(bc)~bitAnd(d2c(c, 4))))
      z = g; g = f; f = e; e = (d + t1) // w32
      d = c; c = b; b = a; a = (t1 + s0 + maj) // w32
    end
    h[1] = (h[1] + a) // w32; h[2] = (h[2] + b) // w32; h[3] = (h[3] + c) // w32; h[4] = (h[4] + d) // w32
    h[5] = (h[5] + e) // w32; h[6] = (h[6] + f) // w32; h[7] = (h[7] + g) // w32; h[8] = (h[8] + z) // w32
  end
  out = ""
  do x over h; out ||= d2x(x, 8); end
  return out~lower

::resource strings.en
s.label = Storage Fabric
s.col.name = Name
s.col.size = Bytes
s.col.paths = Virtual paths
s.col.copies = Copies
s.col.object = Object
s.none = The Storage Fabric cannot be used here: %1
s.howTo = The catalogue at %1.  Choose an object for its metadata and copies.  A program run in the studio finds this service in .local["OOD.STORAGE.SERVICE"].
s.object = %1: %2 bytes, %3
s.paths = Virtual paths: %1
s.meta = Metadata:
s.nothing = (none)
s.locations = Copies:
s.act.add = Add a file
s.act.find = Find
s.act.all = All
s.act.unpublish = Unpublish
s.act.refresh = Refresh
s.cue = The input line is a file to add (its full path), or the words to find.
s.count = %1 object(s).
s.found = %1 object(s) match "%2".
s.needFile = Type the file's full path in the input line.
s.noFile = There is no file %1.
s.refused = %1 was refused: %2
s.added = %1 added, at %2.
s.choose = Choose an object first.
s.noPath = It has no virtual path to unpublish.
s.unpublished = %1 unpublished: the object and its copies stay.
::END
::resource strings.de
s.label = Storage Fabric
s.col.name = Name
s.col.size = Bytes
s.col.paths = Virtuelle Pfade
s.col.copies = Kopien
s.col.object = Objekt
s.none = Die Storage Fabric kann hier nicht verwendet werden: %1
s.howTo = Der Katalog in %1.  Ein Objekt wählen, um seine Metadaten und Kopien zu sehen.  Ein im Studio laufendes Programm findet diesen Dienst in .local["OOD.STORAGE.SERVICE"].
s.object = %1: %2 Bytes, %3
s.paths = Virtuelle Pfade: %1
s.meta = Metadaten:
s.nothing = (keine)
s.locations = Kopien:
s.act.add = Datei hinzufügen
s.act.find = Suchen
s.act.all = Alle
s.act.unpublish = Zurückziehen
s.act.refresh = Auffrischen
s.cue = Die Eingabezeile ist eine hinzuzufügende Datei (ihr voller Pfad) oder die zu suchenden Wörter.
s.count = %1 Objekt(e).
s.found = %1 Objekt(e) passen zu "%2".
s.needFile = Den vollen Pfad der Datei in die Eingabezeile schreiben.
s.noFile = Es gibt keine Datei %1.
s.refused = %1 wurde abgelehnt: %2
s.added = %1 hinzugefügt, unter %2.
s.choose = Zuerst ein Objekt wählen.
s.noPath = Es hat keinen virtuellen Pfad zum Zurückziehen.
s.unpublished = %1 zurückgezogen: das Objekt und seine Kopien bleiben.
::END
