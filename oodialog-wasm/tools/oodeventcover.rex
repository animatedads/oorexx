/*----------------------------------------------------------------------------*/
/* Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.                */
/* All rights reserved.                                                       */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*----------------------------------------------------------------------------*/
/* oodeventcover.rex: which event keywords that upstream's connectXxxEvent
 * methods accept does the layer connect?
 *
 * Upstream's DLL reads the event keyword of each connectXxxEvent with a table
 * (keyword2lvn, keyword2tvn, ... in oodMessaging.cpp): a StrCmpI(keyword, "X")
 * for each keyword.  The layer's en_connectXxxEvent (src/oodWeb.cls) holds its
 * own table, as a string of keyword and code pairs.  A keyword upstream takes
 * and the layer's table lacks is either refused (-1) or accepted and never
 * produced.  This tool lists, method by method, each upstream keyword and
 * whether the layer's table has it.
 *
 *   rexx tools/oodeventcover.rex [--missing] [oodMessaging.cpp] [oodWeb.cls]
 *
 * Progress and the totals go through the Alchemy logging framework
 * (oorexx_logging, ToolProgress); the table goes to standard output.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-19.
 */
parse arg argline
missingOnly = .false
files = .array~new
do w over argline~makeArray(" ")
  if w == "" then iterate
  if w == "--missing" then missingOnly = .true
  else files~append(w)
end
here = filespec("location", .context~package~name)
cpp = here"../upstream/ooDialog/oodMessaging.cpp"
layer = here"../src/oodWeb.cls"
if files~hasIndex(1) then cpp = files[1]
if files~hasIndex(2) then layer = files[2]

cover = .EventCover~new
cover~log = .ToolProgress~new("oodeventcover", cover, "RUN")~logger
return cover~run(cpp, layer, missingOnly)

::requires "LogStreamTarget.cls"

::class EventCover
::attribute log

::method run
  expose log
  use arg cpp, layer, missingOnly
  log~log(.Log~INFO, "reading" cpp)
  tables = self~upstreamTables(cpp)          -- connect method -> array of keywords
  log~log(.Log~INFO, tables~items "connectXxxEvent methods with a keyword table upstream")
  log~log(.Log~INFO, "reading" layer)
  total = 0; have = 0
  do method over tables~allIndexes~sortWith(.CaselessComparator~new)
    words = self~layerWords(layer, method)
    do k over tables[method]
      total += 1
      ok = words~hasIndex(k)
      if ok then have += 1
      if ok & missingOnly then iterate
      if ok then mark = "ok     "
      else mark = "MISSING"
      say mark method~left(32) k
    end
  end
  log~log(.Log~INFO, "the layer connects" have "of" total "upstream event keywords")
  if have < total then log~log(.Log~WARN, total - have "not in the layer's tables")
  return total - have

::method upstreamTables              -- keyword2xxx(): its keywords, named by the RexxMethod that calls it
  use arg file
  lines = .stream~new(file)~arrayIn
  keywords = .Directory~new          -- function -> keywords
  callers = .Directory~new           -- function -> connect method
  fn = ""
  method = ""
  do line over lines
    t = line~strip
    if t~startsWith("RexxMethod") then do
      parse var t "(" . "," name "," .
      method = name~strip
    end
    if t~startsWith("static bool keyword2") then do
      parse var t "static bool " fn "(" .
      keywords[fn] = .array~new
      iterate
    end
    if fn \== "" then do
      if line~strip("T") == "}" then fn = ""          -- the function's own closing brace, in column 1
      else do
        p = t~pos('keyword,')
        if p > 0 then do
          parse value t~substr(p) with '"' k '"' .
          if k \== "" then keywords[fn]~append(k~upper)
        end
      end
      iterate
    end
    do f over keywords~allIndexes
      if t~pos(f"(") > 0 then if method~startsWith("en_connect") then callers[f] = method
    end
  end
  tables = .Directory~new
  do f over callers~allIndexes
    tables[callers[f]] = keywords[f]
  end
  return tables

::method layerWords                  -- the words of the string literals in the layer's method of that name,
  use arg file, method, depth = 0    -- and in the layer's own helpers it calls that hold a table (sbCodes)
  words = .Set~new
  common = "CONNECTNOTIFY CONNECTBYKEYWORD RESOLVEID OPT ADDNOTIFY NOTPRODUCED ADDCOMMAND CTLOPWHENLIVE SBTABLE SBSTART"
  helpers = .Set~new
  s = .stream~new(file)
  s~open("read")
  inside = .false
  do while s~lines > 0
    line = s~linein
    if line~caselessPos("::method" method" ") == 1 then do; inside = .true; iterate; end
    if \inside then iterate
    if line~pos("::method ") == 1 then leave
    p = 1
    do forever                       -- self~helper( ... ): a helper of the layer's own
      p = line~pos("self~", p)
      if p == 0 then leave
      parse value line~substr(p + 5) with h "(" .
      p += 5
      if h~datatype("S") & wordpos(h~upper, common) == 0 then helpers~put(h)
    end
    rest = line
    if line~pos("notProduced(") > 0 then rest = ""     -- (a keyword named only to be refused does not count)
    do while rest~pos('"') > 0
      parse var rest '"' lit '"' rest
      do w over lit~makeArray(" ")
        do part over w~makeArray("+")
          if part~datatype("M") then words~put(part~upper)
        end
      end
    end
  end
  s~close
  if depth == 0 then do h over helpers
    do w over self~layerWords(file, h, 1)
      words~put(w)
    end
  end
  return words
