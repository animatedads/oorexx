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

/* OodMainframeComponent.cls -- the mainframe screen's runtime
   (docs/PREPACKAGED.md), shipped beside a program that has one: an object
   data source over an IBM 3270 screen, through the Terminal Machine's TN3270
   wire (oorexx_terminal_machine, ChatGPT), loaded from ESTATE_PACKAGES when
   first needed.
     endpoint   tn3270s://host:992 (TLS), host:23 or tn3270://host:23 with
                plain=test, or scripted:<file> (screens served in-process,
                OodScriptedHost below: demonstrations and tests)
     signon     the logon panel on the same form whose user and password
                sign on (handed over once, never kept)
     navigate   the sign-on, steps a "|" apart: wait:TEXT, field:N=VALUE
                (%u the user, %p the password), enter, pf:N, clear
     fields     the screen map: NAME@row,column,length ... (1-based); on
                every new screen each is read into the object and shown in
                its member, field.NAME, when the form has one
   Members: screen (a list box: the screen's rows), command, status, and
   the buttons connect, enter, pf3.  Events: SCREEN(first row), ERROR(why).
   field(name), fields (a .directory), screenText: the object's data.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).  The TN3270 wire, the
   3270 data stream and the transports: ChatGPT (Terminal Machine).        */

::class OodMainframeComponent public subclass OodComponent
::attribute fields get                    -- .directory  NAME -> the value on the screen now
::attribute screenText get                -- the screen's rows, "0a"x between them
::attribute connected get

::method module_version class
  return "0.1.0"

::method init
  expose fields screenText connected wire transport
  forward class (super) continue
  fields = .directory~new; screenText = ""; connected = .false
  wire = .nil; transport = .nil

::method field                            -- a mapped field's value ("" when the screen has none)
  expose fields
  use strict arg name
  v = fields[name~upper]
  if v == .nil then return ""
  return v

::method connect unguarded                -- the Connect button: open, sign on, show
  expose wire transport connected
  if connected then return 0
  signal on syntax name failed
  self~loadWire
  e = self~setting("endpoint")
  if oodEndpointScheme(e) == "scripted" then
    transport = .OodScriptedHost~new(self~beside(e~substr(10)))
  else transport = self~tcpTransport(e)
  wire = .TN3270Wire~new
  r = transport~open
  if \r~ok then raise syntax 93.900 array("not reached:" r~code)
  connected = .true
  self~pumpUntilScreen(15)
  self~signOn
  self~refresh
  return 0
failed:
  why = condition("O")~message
  self~close
  return self~failed(why)

::method enter unguarded                  -- the Enter button: the command typed at the cursor, then ENTER
  expose wire connected
  if \connected then return self~connect
  signal on syntax name failed
  cmd = self~text("command")
  if cmd \== "" then do
    r = wire~model~setInputTextAtCursor(cmd, wire~stream~codepage)
    if \r~ok then raise syntax 93.900 array("the command does not fit:" r~code)
    self~show("command", "")
  end
  self~send(.Aid3270~ENTER)
  self~refresh
  return 0
failed:
  return self~failed(condition("O")~message)

::method pf3 unguarded                    -- the PF3 button
  expose connected
  if \connected then return 0
  signal on syntax name failed
  self~send(.Aid3270~PF3)
  self~refresh
  return 0
failed:
  return self~failed(condition("O")~message)

::method close unguarded
  expose transport connected
  if connected then signal on syntax name gone
  if connected then transport~close
gone:
  connected = .false
  return 0

::method failed private
  use strict arg why
  self~log(why)
  self~show("status", "Error:" why)
  return self~fire("ERROR", why)

::method signOn private                   -- the navigate steps, with the logon panel's user and password
  expose wire
  steps = self~setting("navigate")
  if steps == "" then return
  u = ""; p = ""
  who = self~setting("signon")
  if who \== "" then do
    if \self~dialog~hasMethod(who) then raise syntax 93.900 array("no logon panel" who "on the form")
    lp = self~dialog~send(who)
    c = lp~credentials
    if c == .nil then raise syntax 93.900 array("nobody has logged on in" who)
    u = c[1]; p = c[2]
  end
  do s over steps~makeArray("|")
    parse var s verb ":" what
    select
      when verb~caselessEquals("wait") then self~waitFor(what, 15)
      when verb~caselessEquals("field") then do
        parse var what n "=" v
        v = v~changeStr("%u", u)~changeStr("%p", p)
        f = wire~model~inputFields[n]
        if f == .nil then raise syntax 93.900 array("the screen has no input field" n)
        r = wire~model~setFieldText(f, v, wire~stream~codepage)
        if \r~ok then raise syntax 93.900 array("field" n":" r~code)
      end
      when verb~caselessEquals("enter") then self~send(.Aid3270~ENTER)
      when verb~caselessEquals("clear") then self~send(.Aid3270~CLEAR)
      when verb~caselessEquals("pf") then self~send(.Aid3270~send("PF"what))
      otherwise raise syntax 93.900 array("unknown step" s)
    end
  end
  p = ""

::method send private                     -- an AID with the modified fields; then the next screen
  expose wire transport
  use strict arg aid
  before = wire~model~generation
  r = transport~sendBytes(wire~frameInput(wire~stream~buildReadModified(aid)))
  if \r~ok then raise syntax 93.900 array("send:" r~code)
  wire~model~resetModified
  self~pumpUntilScreen(15, before)

::method pumpUntilScreen private          -- bytes from the host until the screen is newer than before
  expose wire transport
  use strict arg seconds, before = 0
  started = time("E")
  do while wire~model~generation <= before
    left = seconds - (time("E") - started)
    if left <= 0 then raise syntax 93.900 array("no new screen in" seconds "seconds")
    r = transport~waitReadable(left)
    if \r~ok then raise syntax 93.900 array("wait:" r~code)
    if \r~value then iterate
    got = transport~receiveBytes(16384)
    if \got~ok then raise syntax 93.900 array("receive:" got~code)
    if got~value~length == 0 then raise syntax 93.900 array("the host closed the session")
    wire~feed(got~value)
    out = wire~drainOutbound
    if out~length > 0 then transport~sendBytes(out)
  end

::method waitFor private                  -- until the screen shows the text
  expose wire
  use strict arg text, seconds
  started = time("E")
  do while wire~model~text(wire~stream~codepage)~pos(text) = 0
    left = seconds - (time("E") - started)
    if left <= 0 then raise syntax 93.900 array("the screen did not show" text)
    self~pumpUntilScreen(left, wire~model~generation)
  end

::method refresh private                  -- the screen into the object, the members, the SCREEN event
  expose wire fields screenText
  screenText = wire~model~text(wire~stream~codepage)
  rows = screenText~makeArray("0a"x)
  lb = self~member("screen")
  if lb \== .nil then do
    self~monospace(lb)
    lb~deleteAll
    do r over rows
      lb~add(r~strip("T"))
    end
  end
  fields = .directory~new
  do spec over self~setting("fields")~makeArray(" ")
    if spec == "" then iterate
    parse var spec name "@" row "," col "," len
    v = ""
    if rows~hasIndex(row) then v = rows[row]~substr(col, len)~strip
    fields[name~upper] = v
    self~show("field."name, v)
  end
  first = ""
  if rows~items > 0 then first = rows[1]~strip
  self~show("status", first)
  return self~fire("SCREEN", first)

::method monospace private               -- the screen's rows in a fixed font, once (where the runner has fonts)
  expose fixedFont
  use strict arg lb
  if var("fixedFont") then return
  fixedFont = .nil
  signal on syntax name none
  fixedFont = self~dialog~createFontEx("Courier New", 9)
  lb~setFont(fixedFont)
none:
  return

::method loadWire private                 -- the Terminal Machine's TN3270 wire, from the estate
  if .context~package~findProgram("TN3270Wire.cls") \== .nil then do
    .context~package~loadPackage("TN3270Wire.cls")
    return
  end
  e = value("ESTATE_PACKAGES", , "ENVIRONMENT")
  if e == "" then raise syntax 93.900 array("ESTATE_PACKAGES is not set: the Terminal Machine is needed")
  do d over .array~of("oorexx_crypto_v0.1/src", "alchemy_objects_v0.8/src", "oorexx_terminal_machine/src")
    self~addPath(e"/"d)
  end
  .context~package~loadPackage(e"/oorexx_terminal_machine/src/TN3270Wire.cls")

::method tcpTransport private             -- TLS (tn3270s, by the Terminal Machine's socat transport) or plain
  use strict arg e
  host = oodEndpointHost(e)
  rest = e~substr(e~pos(host) + length(host))
  port = 23
  if oodEndpointScheme(e) == "tn3270s" then port = 992
  if rest~left(1) == ":" then port = rest~substr(2)~strip("T", "/")
  .context~package~loadPackage("TerminalTransport.cls")
  if oodEndpointScheme(e) == "tn3270s" then return .SocatTlsTerminalTransport~new(host, port)
  return .TcpTerminalTransport~new(host, port)

::method beside private
  use strict arg f
  if f~left(1) == "/" | f~pos(":\") = 2 then return f
  here = .context~package~name
  return here~left(here~lastPos(.File~separator)) || f

::method addPath private
  use strict arg dir
  sep = ":"
  if .File~separator == "\" then sep = ";"
  old = value("REXX_PATH", , "ENVIRONMENT")
  if (sep || old || sep)~pos(sep || dir || sep) = 0 then call value "REXX_PATH", dir || sep || old, "ENVIRONMENT"


/* A host of recorded screens, served in-process as a transport would serve
   a real one (open, waitReadable, receiveBytes, sendBytes, close): for
   demonstrations and tests, never a live system.  Its script, a line each:
     screen NAME
     text ROW COL "TEXT"            a protected field, its text from that column
     input ROW COL LENGTH           an input field from that column (the first gets the cursor)
     secret ROW COL LENGTH          an input field not shown
   (each field's attribute byte is in the column before: column 2 at least)
     on AID goto NAME [if N=VALUE ...] [else NAME] [message "TEXT"]
   AID: ENTER, PF1..PF24, CLEAR.  N: the Nth input field of the screen.
   The first screen is sent when it opens.  A demonstration's values are in
   the script, as a test host's are: they are the host's, not the program's. */
::class OodScriptedHost public
::method init
  expose screens order pending current message
  use strict arg file
  screens = .directory~new; order = .array~new; pending = ""; current = ""; message = ""
  s = .stream~new(file)
  if s~query("exists") == "" then raise syntax 93.900 array("no screens file" file)
  s~open("read"); text = s~charIn(1, s~chars); s~close
  cur = .nil
  do l over text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
    w = l~strip
    if w == "" | w~left(2) == "--" then iterate
    if w~word(1)~caselessEquals("screen") then do
      cur = .directory~new; cur["ITEMS"] = .array~new; cur["RULES"] = .array~new
      screens[w~word(2)~upper] = cur; order~append(w~word(2)~upper)
      iterate
    end
    if cur == .nil then raise syntax 93.900 array("a line before the first screen:" w)
    if w~word(1)~caselessEquals("on") then cur["RULES"]~append(w)
    else cur["ITEMS"]~append(w)
  end
  if order~items = 0 then raise syntax 93.900 array("no screen in" file)
::method open
  expose order
  self~show(order[1])
  return .TerminalResult~success(.true)
::method close
  return .TerminalResult~success(.true)
::method waitReadable
  expose pending
  use arg seconds = 1
  return .TerminalResult~success(pending \== "")
::method receiveBytes
  expose pending
  use arg maximum = 16384
  out = pending~left(min(maximum, pending~length))
  pending = pending~substr(out~length + 1)
  return .TerminalResult~success(out)
::method sendBytes                        -- the terminal's input: AID, cursor, the modified fields
  expose screens current
  use arg bytes
  rec = bytes
  if rec~right(2) == "FFEF"x then rec = rec~left(rec~length - 2)
  rec = rec~changeStr("FFFF"x, "FF"x)
  if rec~length == 0 then return .TerminalResult~success(length(bytes))
  aid = rec~left(1)
  values = .directory~new                -- the field's address -> what was typed
  cp = .CodePage3270Registry~forName("37")
  rest = rec~substr(4)
  do while rest~pos("11"x) = 1
    a = .Address3270~decode(rest~substr(2, 2))
    rest = rest~substr(4)
    n = rest~pos("11"x)
    if n = 0 then n = rest~length + 1
    values[a] = cp~decode(rest~left(n - 1))
    rest = rest~substr(n)
  end
  self~follow(aid, values)
  return .TerminalResult~success(length(bytes))
::method follow private                   -- the screen's rule for the AID
  expose screens current message
  use strict arg aid, values
  scr = screens[current]
  do r over scr["RULES"]
    parse var r . want . target rest
    if .Aid3270~send(want~upper) \== aid then iterate
    ok = .true; other = current; message = ""
    do while rest \== ""
      parse var rest kw rest
      select
        when kw~caselessEquals("if") then nop
        when kw~caselessEquals("else") then parse var rest other rest
        when kw~caselessEquals("message") then parse var rest '"' message '"' rest
        otherwise do                      -- N=VALUE
          parse var kw n "=" v
          if self~inputValue(scr, n, values) \== v then ok = .false
        end
      end
    end
    if ok then do; message = ""; return self~show(target~upper); end
    return self~show(other~upper)
  end
  return self~show(current)               -- no rule: the same screen again
::method inputValue private               -- what was typed in the Nth input field of the screen
  use strict arg scr, n, values
  i = 0
  do it over scr["ITEMS"]
    k = it~word(1)~lower
    if k \== "input" & k \== "secret" then iterate
    i += 1
    if i \= n then iterate
    a = (it~word(2) - 1) * 80 + it~word(3) - 1 -- the field's first byte (the column given)
    v = values[a]
    if v == .nil then return ""
    return v~strip
  end
  return ""
::method show private                     -- a screen, as a host's ERASE WRITE
  expose screens current pending message
  use strict arg name
  scr = screens[name]
  if scr == .nil then raise syntax 93.900 array("no screen" name)
  current = name
  cp = .CodePage3270Registry~forName("37")
  rec = .Command3270~ERASE_WRITE || "C2"x
  first = .true
  do it over scr["ITEMS"]
    parse var it kind row col rest
    a = (row - 1) * 80 + col - 2              -- the attribute, so that the text starts at the column
    select
      when kind~caselessEquals("text") then do
        parse var rest '"' t '"'
        rec = rec || .Order3270~SBA || .Address3270~encode(a) || .Order3270~SF || "60"x || cp~encode(t)
      end
      when kind~caselessEquals("input") | kind~caselessEquals("secret") then do
        attr = "40"x
        if kind~caselessEquals("secret") then attr = "4C"x
        rec = rec || .Order3270~SBA || .Address3270~encode(a) || .Order3270~SF || attr
        if first then rec = rec || .Order3270~IC
        first = .false
        rec = rec || copies("00"x, rest~strip) || .Order3270~SF || "60"x
      end
      otherwise raise syntax 93.900 array("unknown line:" it)
    end
  end
  if message \== "" then rec = rec || .Order3270~SBA || .Address3270~encode(23 * 80 + 1) || .Order3270~SF || "60"x || cp~encode(message)
  pending = pending || .TelnetCodec~frameRecord(rec)
  return 0

::requires "OodComponent.cls"
