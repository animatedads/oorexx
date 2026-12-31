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

/* KicksRun.cls -- Run and Send of a COBOL program with EXEC CICS: the studio's side of a terminal under KICKS on AlchemyOS3xx.
   The machine is a process of its own (KicksDesk.rex) and stays there between two presses of Send.  The same sources again: the
   machine is laid back to its start, nothing is compiled.
   What belongs together says a .kicks document of the project (examples/SHOP.kicks) with a line for this program.  Without one:
   the maps the program names, and a transaction called as typed at Run, or by the first four letters of the program.
   KicksTerminal is what the view and RpgTests know as a workstation: screen, waiting, answer, shows, history.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6), 29 December 2026. */
::requires "RpgEngine.cls"

::routine isKicks public                   -- does the program speak to CICS?  (comments do not count)
  use strict arg text
  do l over text~changeStr("0d"x, "")~makeArray("0a"x); if l~substr(7, 1) \== "*" then if l~upper~pos("EXEC CICS") > 0 | l~upper~pos("EXEC KICKS") > 0 then return .true; end
  return .false

::class KicksRun public
::attribute box get
::method init                              -- command: what starts a rexx program with the packages of AlchemyOS3xx
  expose command folders here box key
  use strict arg command, folders, here
  box = ""; key = ""
::method setup                             -- .Array(lines, .Directory file -> text, transaction); refused in words
  use strict arg unit
  name = unit~members[1][1]~upper; own = .array~new; script = .nil; have = .directory~new
  do d over unit~beside
    have[d[1]~upper] = d[2]
    if d[1]~upper~right(6) \== ".KICKS" | script \== .nil then iterate
    do l over d[2]~changeStr("0d"x, "")~makeArray("0a"x); if l~word(1)~lower == "program" & self~base(l~word(2)) == name then script = d; end
  end
  own = have; own[name".COB"] = unit~members[1][3]; lines = .array~new; files = .directory~new; ids = .array~new; mine = ""
  if script \== .nil then do l over script[2]~changeStr("0d"x, "")~makeArray("0a"x)
    v = l~word(1)~lower; if wordPos(v, "job map program file transaction") = 0 then iterate
    if wordPos(v, "job map program") > 0 then do
      f = l~word(2); t = own[f~upper]; if t == .nil then t = own[self~base(f) || ".COB"]; if t == .nil | f~upper~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_#@$.-") > 0 then raise syntax 93.900 array(script[1] "names" f", which is not in the project.")
      files[f] = t; l = v f
    end
    if v == "transaction" then do; ids~append(l~word(2)~upper); if l~word(3)~upper == name & mine == "" then mine = l~word(2)~upper; end
    lines~append(l)
  end
  else do
    up = unit~members[1][3]~upper
    p = 1; do forever; p = up~pos("DATASET(", p); if p = 0 then leave; parse value up~substr(p) with "'" dd "'"; raise syntax 93.900 array("The program uses the file" dd". Put a .kicks document in the project that says which data set it is: lines  job FILE.jcl, map FILE.bms, program" name".cob, file" dd "DATASET, transaction ID" name"."); end
    do f over have~allIndexes~sort; if f~right(4) == ".BMS" & up~pos("'"self~base(f)"'") > 0 then do; lines~append("map" f); files[f] = have[f]; end; end
    f = name".COB"; files[f] = own[f]; lines~append("program" f); mine = unit~transaction; if mine == "" then mine = name~left(4)~strip; lines~append("transaction" mine name); ids~append(mine)
  end
  if unit~transaction \== "" then do; mine = unit~transaction; if \ids~hasItem(mine) then raise syntax 93.900 array("There is no transaction" mine". There is:" ids~toString("L", " ")); end
  if mine == "" then if ids~items > 0 then mine = ids[1]; else raise syntax 93.900 array(script[1] "has no line: transaction ID" name)
  return .array~of(lines, files, mine, ids)
::method base private; use strict arg f; f = f~upper; if f~pos(".") > 1 then return f~left(f~pos(".") - 1); return f
/* the machine with these sources: "" when the terminal is there, else .Array(line of the setup, why) */
::method open
  expose box key command folders here
  use strict arg s, check = .false
  k = check; do l over s[1]; k = k || "0a"x || l; end; do f over s[2]~allIndexes~sort; k = k || "00"x || f || "0a"x || s[2][f]; end
  if k == key & \check then do; a = self~order(.array~of("again")); if a[1] == "OK" then return ""; end
  self~close; box = SysTempFileName("/tmp/kicks-??????"); call SysMkDir box
  o = .stream~new(box"/setup")~~open("write replace"); do l over s[1]; o~lineOut(l); end; o~close
  do f over s[2]~allIndexes; o = .stream~new(box"/"f)~~open("write replace"); o~charOut(s[2][f]~changeStr("0d"x, "")); o~close; end
  word = ""; if check then word = "CHECK"
  address system "(" command "rexx '"here"KicksDesk.rex'" folders box SysQueryProcess("PID") word "> '"box"/log' 2>&1; touch '"box"/ended' 2>/dev/null ) > /dev/null 2>&1 < /dev/null &"
  a = self~await("ready", 600); if a[1] == "OK" then do; if check then self~close; else key = k; return ""; end
  self~close; parse value a[1] with . line; a~delete(1); return .array~of(line, a~toString("L", "0a"x))
::method await private                     -- an answer's lines; the first is OK or WRONG
  expose box
  use strict arg name, seconds
  do seconds * 20
    if SysFileExists(box"/"name) then do; o = .stream~new(box"/"name); a = o~arrayIn; o~close; call SysFileDelete box"/"name; return a; end
    if SysFileExists(box"/ended") then if \SysFileExists(box"/"name) then do; o = .stream~new(box"/log"); a = o~arrayIn; o~close; do while a~items > 6; a~delete(1); end; return .array~of("WRONG", "The machine has ended:" a~toString("L", " ")); end
    call SysSleep 0.05
  end
  return .array~of("WRONG", "No answer in" seconds "seconds.")
::method order
  expose box
  use strict arg lines
  if box == "" then return .array~of("WRONG", "No machine is there.")
  if \SysIsFileDirectory(box) then return .array~of("WRONG", "The machine has ended: it was quiet for an hour.  Run it again.")
  o = .stream~new(box"/req.new")~~open("write replace"); do l over lines; o~lineOut(l); end; o~close; address system "mv '"box"/req.new' '"box"/req'"
  return self~await("ans", 120)
::method close
  expose box key
  if box \== "" then if SysIsFileDirectory(box) then do; address system "touch '"box"/stop'; (sleep 5; rm -rf '"box"') > /dev/null 2>&1 < /dev/null &"; end
  box = ""; key = ""

/* one entry field, and the screen they are on: what the view asks of a record */
::class KicksField
::attribute name get
::attribute row get
::attribute column get
::attribute length get
::method init; expose name row column length; use strict arg name, row, column, length
::method inputCapable; return .true
::class KicksScreen
::attribute name get
::attribute fields get
::method init; expose name fields; use strict arg name, fields

::class KicksTerminal public
::attribute screen get                     -- 24 lines
::attribute waiting get                    -- a KicksScreen
::attribute history get
::attribute lost get                       -- "" or why the machine gave no screen
::method init                              -- records: the maps of the project, from Bms3270Target
  expose desk records ids history screen waiting lost
  use strict arg desk, records, ids
  history = .array~new; screen = .array~new; waiting = .KicksScreen~new("", .array~new); lost = ""
::method inPicture; return .false
::method graphics; return .nil
::method shows; expose screen; use strict arg text; do l over screen; if l~pos(text) > 0 then return .true; end; return .false
::method blank private; expose screen; return screen~toString("L", "")~strip == ""
/* the conversation is over: nothing can be typed and the screen names no key.  KICKS itself does not tell a terminal more. */
::method over
  expose screen waiting lost
  if lost \== "" then return .true
  if waiting~fields~items > 0 | self~blank then return .false
  t = screen~toString("L", " ")~upper~space; if t~pos("ENTER") > 0 | t~pos("PRESS") > 0 | t~pos("CLEAR") > 0 then return .false
  do i = 1 to 24; if t~pos("F"i"=") > 0 | t~wordPos("PF"i) > 0 | t~wordPos("F"i) > 0 then return .false; end
  return .true
::method do
  expose desk records screen waiting history lost
  use strict arg lines
  a = desk~order(lines); if a[1] \== "OK" then do; lost = a~section(2)~toString("L", " "); return lost; end
  screen = .array~new; places = .array~new; at = .directory~new
  do l over a~section(2); if l~left(1) == "R" then screen~append(l~substr(3)); else do; parse var l . r c n; places~append(.array~of(r, c, n)); at[r c] = n; end; end
  best = .nil; most = 0
  do m over records
    n = 0; do f over m~fields; if f~name == "" | \f~inputCapable then iterate; if at[f~row f~column] == .nil then do; n = 0; leave; end; n += 1; end
    if n > most then do; most = n; best = m; end
  end
  names = .directory~new; if best \== .nil then do f over best~fields; if f~name \== "" & f~inputCapable then names[f~row f~column] = f~name~upper; end
  fields = .array~new; do p over places; n = names[p[1] p[2]]; if n == .nil then if best == .nil then n = "R"p[1]"C"p[2]; else iterate; fields~append(.KicksField~new(n, p[1], p[2], p[3])); end
  if best == .nil then waiting = .KicksScreen~new("", fields); else waiting = .KicksScreen~new(best~name, fields)
  if best == .nil then do; do l over screen; if l~strip \== "" then history~append(.array~of("shows", l~strip)); end; end
  else do f over best~fields; if f~name == "" | f~row < 1 | f~row > screen~items then iterate; v = screen[f~row]~substr(f~column, f~digits)~strip; if v \== "" then history~append(.array~of("shows", v)); end
  return ""
/* NAME=text; NAME=text; KEY.  "" when it was sent, else why not, and then nothing was typed. */
::method answer
  expose waiting history ids screen
  use strict arg input
  key = "ENTER"; keys = 0; typed = .array~new
  do part over input~makeArray(";")
    if part~strip == "" then iterate
    if part~pos("=") = 0 then do; key = part~strip~upper~changeStr(" ", ""); keys += 1; if keys > 1 then return "One key only."; iterate; end
    parse var part name "=" v; name = name~strip~upper; v = v~strip; f = .nil; have = ""
    do x over waiting~fields; have = have x~name; if x~name == name then f = x; end
    if f == .nil then return "The screen has no entry field" name". It has:" have~strip
    if v~length > f~length then return name "has" f~length "places, and that has" v~length "characters."
    do i = 1 to v~length; if v~substr(i, 1) < " " | v~substr(i, 1) > "~" then return "That cannot be typed at a 3270:" v; end
    typed~append("type" f~row f~column v~left(f~length))
  end
  if ids~hasItem(key) & typed~items = 0 then do
    if \self~blank then return "A transaction is typed on an empty screen: send CLEAR first."
    history~append(.array~of("send", key)); return self~do(.array~of("enter" key))
  end
  if key~left(1) == "F" & key~substr(2)~datatype("W") then key = "P"key
  if wordPos(key, "ENTER CLEAR PA1 PA2 PA3") = 0 then do
    n = key~substr(3); if key~left(2) \== "PF" | n == "" | n~verify("0123456789") > 0 then return "A 3270 has no key" key": ENTER, CLEAR, PF1 to PF24, PA1 to PA3."
    if n < 1 | n > 24 then return "A 3270 has PF1 to PF24."; key = "PF"n + 0
  end
  history~append(.array~of("send", input~strip)); return self~do(.array~of("key" key)~~appendAll(typed))
