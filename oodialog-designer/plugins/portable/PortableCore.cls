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

/* PortableCore.cls -- what ties ooRexx code to Windows or to Unix, and what
   the other platforms have instead: the map (portable.txt, read by
   PortableMap), the scan of a program's text (PortableScanner), and a whole
   program's report (PortableReport).  No dialog: the portable plugin and
   tools/portcheck.rex use it, and tests/t30_portable.rex tests it.
   Architecture: Tom Dyer.  Design and code: Claude (Opus 5.5).

   The scan reads code as ooRexx reads it, so a name in a comment or a
   string is not a use: block comments (nested, across lines), line
   comments and strings are taken out first.  What it finds:
     class     .Name, or subclass Name / inherit Name
     routine   Name( as a function, or call Name
     requires  ::requires "name" (any case, with or without LIBRARY)
     address   address NAME, address "NAME" (the environment)
     text      the code as written, blanks and quote kinds ignored
     path      a string that is a Windows drive path or a Unix root path
   Each use answers the item, its line and column, and the targets that
   lack it. */

/* The map: portable.txt's entries, by every name each one has. */
::class PortableMap public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::attribute entries get                -- in the file's order: directories
::attribute byName get                 -- KIND:NAME (upper case) -> the entry

::method init
  expose entries byName
  use strict arg text
  entries = .array~new
  byName = .directory~new
  cur = .nil
  do l over text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
    s = l~strip
    if s == "" | s~left(2) == "--" then iterate
    if s~word(1) == "item" then do
      cur = .directory~new
      cur["NAMES"] = s~subWord(2)
      entries~append(cur)
      iterate
    end
    if cur == .nil then iterate
    parse var s key "=" value
    cur[key~strip~upper] = value~strip
  end
  do e over entries
    do n over e["NAMES"]~makeArray(" ")
      byName[e["KIND"]~upper || ":" || n~upper] = e
    end
  end

-- the map beside this file (portable.txt)
::method beside class
  f = .context~package~name
  dir = f~left(max(f~lastPos("/"), f~lastPos("\")))
  s = .stream~new(dir || "portable.txt")
  s~open("read")
  t = s~charIn(1, s~chars)
  s~close
  return self~new(t)

::method entry
  expose byName
  use strict arg kind, name
  return byName[kind~upper || ":" || name~upper]

-- the names of one kind, upper case
::method names
  expose entries
  use strict arg kind
  out = .array~new
  do e over entries
    if e["KIND"] \== kind then iterate
    do n over e["NAMES"]~makeArray(" ")
      out~append(n~upper)
    end
  end
  return out

-- the platforms an entry is not on, of the targets asked for
-- (targets: words of windows linux wasm)
::method missingOn
  use strict arg e, targets
  out = ""
  do t over targets~lower~makeArray(" ")
    if t == "" then iterate
    if e["ON"] == "windows", t == "windows" then iterate
    if e["ON"] == "unix", t == "linux" then iterate
    out = out t
  end
  return out~strip


/* One use found: where, which name, which entry, which targets lack it. */
::class PortableUse public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::attribute line
::attribute column
::attribute name                       -- as the map spells it
::attribute written                    -- as the code wrote it
::attribute entry
::attribute missing                    -- the targets that lack it: words
::method init
  expose line column name written entry missing
  use strict arg line, column, name, written, entry, missing


/* The scan of a program's lines. */
::class PortableScanner public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::attribute map get

::method init
  expose map
  use strict arg map

-- every use in the lines whose entry some target lacks, in order of line
-- then column
::method scan
  expose map
  use strict arg lines, targets = "windows linux wasm"
  out = .array~new
  depth = 0
  classes = map~names("class")
  routines = map~names("routine")
  texts = map~names("text")
  do i = 1 to lines~items
    raw = lines[i]
    parts = splitLine(raw, depth)
    depth = parts["DEPTH"]
    code = parts["CODE"]                -- strings and comments as blanks
    kept = parts["KEPT"]                -- comments as blanks, strings kept
    found = .array~new
    up = code~upper
    -- classes: .Name, subclass Name, inherit Name
    do n over classes
      p = 0
      do forever
        p = up~pos("." || n, p + 1)
        if p = 0 then leave
        if \symbolEnds(up, p, n~length + 1, .true) then iterate
        found~append(.array~of(p, "class", n, code~substr(p, n~length + 1)))
      end
      do kw over .array~of("SUBCLASS", "INHERIT", "MIXINCLASS")
        q = wordAfter(up, kw, n)
        if q > 0 then found~append(.array~of(q, "class", n, code~substr(q, n~length)))
      end
    end
    -- routines: Name( and call Name
    do n over routines
      p = 0
      do forever
        p = up~pos(n, p + 1)
        if p = 0 then leave
        if \symbolEnds(up, p, n~length) then iterate
        after = up~substr(p + n~length, 1)
        if after == "(" then found~append(.array~of(p, "routine", n, code~substr(p, n~length)))
        else if callBefore(up, p) then found~append(.array~of(p, "routine", n, code~substr(p, n~length)))
      end
    end
    -- text: as written, blanks and quote kinds ignored
    norm = normalise(kept)
    do n over texts
      q = norm["TEXT"]~pos(normalise(n)["TEXT"])
      if q > 0 then found~append(.array~of(norm["COLS"][q], "text", n, n))
    end
    -- ::requires "name" [LIBRARY]
    s = kept~strip
    if s~left(10)~caselessEquals("::requires") then do
      parse var s . rest
      rest = rest~strip
      qch = rest~left(1)
      if qch == '"' | qch == "'" then parse var rest (qch) lib (qch) .
      else lib = rest~word(1)
      e = map~entry("requires", lib)
      if e == .nil then e = map~entry("requires", filespec("name", lib))
      if e \== .nil then found~append(.array~of(kept~pos(lib), "requires", lib, lib))
    end
    -- address NAME
    w1 = code~strip~word(1)
    if w1~caselessEquals("address") then do
      rest = kept~strip~substr(8)~strip
      env = rest~word(1)~strip("B", "'")~strip("B", '"')
      e = map~entry("address", env)
      if e \== .nil then found~append(.array~of(kept~caselessPos(env), "address", env~upper, env))
    end
    -- paths in strings
    do str over parts["STRINGS"]
      t = str[2]
      kind = ""
      if t~length >= 3, t~substr(2, 2) == ":\", t~left(1)~datatype("M") then kind = "DRIVE"
      do root over .array~of("/home/", "/tmp/", "/usr/", "/etc/", "/opt/", "/var/", "/proc/", "/dev/")
        if t~left(root~length) == root then kind = "UNIXROOT"
      end
      if kind \== "" then found~append(.array~of(str[1], "path", kind, t))
    end
    do f over found
      e = map~entry(f[2], f[3])
      if e == .nil then iterate
      missing = map~missingOn(e, targets)
      if missing == "" then iterate
      out~append(.PortableUse~new(i, f[1], spelt(e, f[3]), f[4], e, missing))
    end
  end
  return out~sortWith(.PortableUseOrder~new)


::class PortableUseOrder
::method compare
  use strict arg a, b
  if a~line < b~line then return -1
  if a~line > b~line then return 1
  if a~column < b~column then return -1
  if a~column > b~column then return 1
  return 0


/* A whole program's report: each item once, where it is used, and per
   target what that platform has instead. */
::class PortableReport public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::attribute items get                  -- directories: NAME ENTRY LINES MISSING, in first-use order

::method init
  expose items
  use strict arg uses
  items = .array~new
  seen = .directory~new
  do u over uses
    k = u~entry["KIND"]":"u~name~upper
    it = seen[k]
    if it == .nil then do
      it = .directory~new
      it["NAME"] = u~name; it["ENTRY"] = u~entry; it["LINES"] = .array~new; it["MISSING"] = u~missing
      seen[k] = it
      items~append(it)
    end
    if \it["LINES"]~hasItem(u~line) then it["LINES"]~append(u~line)
  end

-- the report as text, for a person: per item, its lines, then each target's counterpart
::method lines
  expose items
  use strict arg title = ""
  out = .array~new
  if title \== "" then out~append(title)
  if items~items = 0 then do
    out~append("Nothing here is tied to one platform, as far as the map knows.")
    return out
  end
  do it over items
    e = it["ENTRY"]
    on = e["ON"]
    if on == "unix" then on = "Unix"
    else on = "Windows"
    label = .directory~of(("windows", "Windows"), ("linux", "Linux"), ("wasm", "The page (ooRexx/WASM)"))
    lw = "lines"
    if it["LINES"]~items = 1 then lw = "line"
    out~append("")
    out~append(it["NAME"] "(" || e["KIND"] || ", " || on "only: " || e["FROM"] || ")," lw it["LINES"]~makeString("L", ", "))
    out~append("  " || e["WHAT"])
    do t over it["MISSING"]~makeArray(" ")
      out~append("  " || label[t] || ": " || e[t~upper])
    end
    if e~hasIndex("PORTABLE") then out~append("  Portable: " || e["PORTABLE"])
  end
  return out

-- the library a portable layer would need: each proposed class or call, by
-- how portable the map says it is
::method plan
  expose items
  out = .directory~new
  do w over .array~of("YES", "PARTLY", "NO")
    out[w] = .array~new
  end
  do it over items
    p = it["ENTRY"]["PORTABLE"]
    if p == .nil then iterate
    w = p~word(1)~strip("T", ":")~upper
    if out~hasIndex(w) then out[w]~append(it["NAME"] || ": " || p~subWord(2))
  end
  return out


/* The routines. */

-- a line with comments and strings taken out: CODE (both blanked), KEPT
-- (comments blanked, strings kept), STRINGS (column, text), DEPTH (block
-- comments still open at its end)
::routine splitLine
  use strict arg raw, depth
  code = ""
  kept = ""
  strings = .array~new
  i = 1
  n = raw~length
  do while i <= n
    c = raw~subchar(i)
    two = raw~substr(i, 2)
    if depth > 0 then do
      if two == "/*" then do; depth += 1; code = code"  "; kept = kept"  "; i += 2; iterate; end
      if two == "*/" then do; depth -= 1; code = code"  "; kept = kept"  "; i += 2; iterate; end
      code = code" "; kept = kept" "; i += 1
      iterate
    end
    if two == "/*" then do; depth = 1; code = code"  "; kept = kept"  "; i += 2; iterate; end
    if two == "--" then do
      code = code || copies(" ", n - i + 1); kept = kept || copies(" ", n - i + 1)
      leave
    end
    if c == '"' | c == "'" then do
      j = i + 1
      text = ""
      do while j <= n
        if raw~subchar(j) == c then do
          if raw~subchar(j + 1) == c then do; text = text || c; j += 2; iterate; end
          leave
        end
        text = text || raw~subchar(j)
        j += 1
      end
      len = min(j, n) - i + 1
      strings~append(.array~of(i + 1, text))
      code = code || copies(" ", len)
      kept = kept || raw~substr(i, len)
      i = i + len
      iterate
    end
    code = code || c; kept = kept || c
    i += 1
  end
  out = .directory~new
  out["CODE"] = code; out["KEPT"] = kept; out["STRINGS"] = strings; out["DEPTH"] = depth
  return out

-- .true when the name at p (of length len) stands alone: not part of a
-- longer symbol, not a compound variable's tail (x.Name), and, for a
-- routine, not a message (obj~Name)
::routine symbolEnds
  use strict arg up, p, len, isClass = .false
  sym = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.!?"
  before = ""
  if p > 1 then before = up~subchar(p - 1)
  if before \== "", sym~pos(before) > 0 then return .false
  if \isClass, before == "~" then return .false
  after = up~subchar(p + len)
  if after \== "", sym~pos(after) > 0 then return .false
  return .true

-- .true when the word before p is CALL, at the start of a clause
::routine callBefore
  use strict arg up, p
  before = up~left(p - 1)~strip("T")
  if before~right(4) \== "CALL" then return .false
  rest = before~left(before~length - 4)~strip("T")
  return rest == "" | rest~right(1) == ";" | rest~right(4) == "THEN" | rest~right(4) == "ELSE" | rest~right(2) == "DO"

-- the column of NAME after the keyword KW (SUBCLASS Name), or 0
::routine wordAfter
  use strict arg up, kw, name
  p = 0
  do forever
    p = up~wordPos(kw, p + 1)
    if p = 0 then return 0
    w = up~word(p + 1)~strip("B", "'")~strip("B", '"')
    if w == name then return up~wordIndex(p + 1) + (up~word(p + 1)~left(1) == '"' | up~word(p + 1)~left(1) == "'")
  end

-- text for matching: upper case, blanks out, ' as "; COLS: each kept
-- character's column in the line
::routine normalise
  use strict arg s
  t = ""
  cols = .array~new
  do i = 1 to s~length
    c = s~subchar(i)
    if c == " " | c == "09"x then iterate
    if c == "'" then c = '"'
    t = t || c~upper
    cols~append(i)
  end
  out = .directory~new
  out["TEXT"] = t; out["COLS"] = cols
  return out

-- the name as the map spells it
::routine spelt
  use strict arg e, name
  do n over e["NAMES"]~makeArray(" ")
    if n~caselessEquals(name) then return n
  end
  return name
