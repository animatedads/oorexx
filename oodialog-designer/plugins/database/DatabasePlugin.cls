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

/* DatabasePlugin.cls -- an optional extra for the ooDialog Designer: the
   database side, natively.  It brings in the estate's database packages,
   unchanged, and gives the designer three things:
     labDialog(root)             ChatGPT's native Database Lab
                                 (oorexx_oodialog_database_lab_native v0.2,
                                 over the Database Lab model v0.1.3), its
                                 dialog class loaded only when it is opened,
                                 on a disposable root
     prepareBound(design, dir)   a bound design's run made ready: its object
                                 class beside it, each database folder there,
                                 made from <name>.sql beside it if missing;
                                 "" or why the run cannot start
     seed(folder, sqlFile)       a FILE database made from an SQL file, one
                                 statement a line (as tools/data.rex makes
                                 the page's example)
     tableSource(folder, table, key, subject[, from[, date]])
                                 a Wire list source over a table: count, and
                                 range(start, count) in key order, each row's
                                 stable identity table:key (OodWireTableSource)
   NoSQLServer is loaded only when the plugin is, not into the design's
   own editing session (the lab's own rule).
   Architecture: Tom Dyer.  The Database Lab, its native host, NoSQLServer,
   mapped objects: ChatGPT and the estate (mapped objects: Claude).  This
   plugin: Claude (Opus 5.5).                                               */

::requires "OodPlugins.cls"
::requires "OodDatabaseLabNativeModel.cls"
::requires "MappedObjects.cls"

::class DatabasePlugin public subclass OodPlugin
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::method resources
  return .resources
::method provides
  return "database"
::method init
  use strict arg id = "database"
  self~init:super(id)
  self~language("")

::method labDialog                         -- the native lab's dialog, on a disposable root (made if missing)
  use strict arg root
  if \SysIsFileDirectory(root) then call SysMkDir root
  pkg = .context~package~loadPackage("OodDatabaseLabNative.cls")
  return pkg~findClass("OodDatabaseLabNativeDlg")~new(root)

::method seed
  use strict arg folder, sqlFile
  if SysIsFileDirectory(folder) then return ""
  if \SysIsFile(sqlFile) then return self~nls("db.noSeed", folder, sqlFile)
  call SysMkDir folder
  engine = .FileDatabaseEngine~new(folder)
  cat = .table~new
  cat["name"] = filespec("name", folder); cat["formatVersion"] = 1; cat["tables"] = .array~new
  engine~writeCatalog(cat)
  sql = .NoSQLServerSQL~new(engine)
  n = 0
  do l over .stream~new(sqlFile)~arrayIn
    s = l~strip
    if s == "" | s~left(2) == "--" then iterate
    r = sql~execute(s)
    n += 1
    if r~status \== .Error~SUCCESS then return self~nls("db.seedRefused", filespec("name", sqlFile), n, r~message)
  end
  return ""

::method prepareBound                      -- "" or why a bound design cannot run from dir
  use strict arg design, dir
  if dir~right(1) \== "/" & dir~right(1) \== "\" then dir ||= .File~separator
  of = design~getProp("form", "objectfile")
  if of \== "" then if \SysIsFile(dir || of) then return self~nls("db.noObjectFile", of, dir)
  do spec over design~getProp("form", "databases")~space~makeArray(" ")
    parse var spec name "=" path
    if path~left(1) == "/" | path~left(1) == "\" | path~substr(2, 1) == ":" then folder = path
    else folder = dir || path
    if SysIsFileDirectory(folder) then iterate
    why = self~seed(folder, folder".sql")
    if why \== "" then return why
  end
  return ""

::method tableSource
  use strict arg folder, table, key, subject, from = "", date = ""
  return .OodWireTableSource~new(folder, table, key, subject, from, date)

/* A Wire list source over one table of a FILE database: count, and
   range(start, count) in key order (LIMIT/OFFSET), each row a directory
   IDENTITY STABLE FROM SUBJECT DATE, as the renderer's rows are; STABLE is
   table:key, the row's application identity. */
::class OodWireTableSource public
::attribute table get
::method init
  expose sql table key subject from date
  use strict arg folder, table, key, subject, from = "", date = ""
  do n over .array~of(table, key, subject, from, date)
    if n \== "" & n~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_") > 0 then -
      raise syntax 88.900 array("WIRE_DB_NAME_INVALID", n)
  end
  if \SysIsFileDirectory(folder) then raise syntax 88.900 array("WIRE_DB_MISSING", folder)
  sql = .NoSQLServerSQL~new(.FileDatabaseEngine~new(folder))
::method query private
  expose sql
  use strict arg text
  r = sql~execute(text)
  if r~status \== .Error~SUCCESS then raise syntax 88.900 array("WIRE_DB_QUERY", r~message)
  return r~rows
::method count
  expose table
  rows = self~query("SELECT COUNT(*) AS n FROM" table)
  return rows[1]~asDirectory["n"]
::method range
  expose table key subject from date
  use strict arg start, count
  cols = key "," subject
  if from \== "" then cols ||= "," from
  if date \== "" then cols ||= "," date
  out = .array~new
  i = start
  do row over self~query("SELECT" cols "FROM" table "ORDER BY" key "LIMIT" count "OFFSET" start)
    d = row~asDirectory
    r = .directory~new
    r["IDENTITY"] = i; i += 1
    r["STABLE"] = table":"d[key]
    r["SUBJECT"] = d[subject]~string
    r["FROM"] = ""; r["DATE"] = ""
    if from \== "" then r["FROM"] = d[from]~string
    if date \== "" then r["DATE"] = d[date]~string
    out~append(r)
  end
  return out

::resource strings.en
db.noSeed = The database %1 is not there, and there is no %2 to make it from.  Make it in Tools > Database Lab, or put the .sql file beside the design.
db.seedRefused = %1, statement %2, was refused: %3
db.noObjectFile = The object class file %1 is not in %2: save the design beside it.
::END
::resource strings.de
db.noSeed = Die Datenbank %1 ist nicht da, und es gibt kein %2, um sie anzulegen.  Legen Sie sie unter Werkzeuge > Database Lab an oder legen Sie die .sql-Datei neben den Entwurf.
db.seedRefused = %1, Anweisung %2, wurde abgelehnt: %3
db.noObjectFile = Die Objektklassendatei %1 ist nicht in %2: speichern Sie den Entwurf daneben.
::END
