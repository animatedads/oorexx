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

/* ScreenWorkstation.cls -- a display file at work: a program sends its records
   to the estate's 5250 (the Terminal Machine) and gets back what was typed.

   For an engine it is an object with one method,
       exchange(file, format, operation, out) -> answer
   (the agreement with oorexx_asm_machine dev32, REQ-00015827).  A program that
   waits for a person cannot wait inside that call.  So with no answer there,
   exchange refuses (93.900 WAITING) and says so in waiting; the engine undoes
   the refused step, the person types (answer), and the same step is taken
   again.  No thread, no second run.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).  Terminal Machine: ChatGPT. */

::requires "ScreenModel.cls"
::requires "ScreenTarget.cls"
::requires "OodPluginViews.cls"
::requires "ProgramPicture.cls"

/* the Terminal Machine's package, loaded once; a text: why it is not here */
::routine screenTerminal public
  use strict arg folder
  if .local~hasIndex("OOD.SCREEN.TERMINAL") then return .local["OOD.SCREEN.TERMINAL"]
  why = ""
  do v over .array~of("oorexx_terminal_machine_v0.22-candidate27", "oorexx_terminal_machine_v0.22-candidate24", "oorexx_terminal_machine")   -- (the one that was tested first: the folder without a version can be an older one)
    f = screenEstate(folder, v"/src")
    if f == "" then iterate
    signal on syntax name failed
    p = .context~package~loadPackage(f)
    signal off syntax
    .local["OOD.SCREEN.TERMINAL"] = p
    return p
  end
  return "oorexx_terminal_machine"
failed:
  return condition("O")~message
::routine screenEstate
  use strict arg dir, src
  signal on syntax name none
  return oodEstateUse(dir, .array~of("oorexx_crypto_v0.1/src", "alchemy_objects_v0.8/src", src), "DataStream5250.cls")
none:
  return ""

::class ScreenWorkstation public inherit ScreenModule
::method waiting                            -- the ScreenRecord it waits at, or .nil
  expose waiting pictures
  if self~inPicture then return pictures~record
  return waiting
::method graphics                          -- for CALL 'GDDM', or .nil: this Terminal Machine has no 5292
  expose pictures machine
  if pictures == .nil then if .ProgramPicture~can(machine) then pictures = .ProgramPicture~new(machine)
  return pictures
::method inPicture                         -- does the program wait at a picture (ASREAD)?
  expose pictures
  if pictures == .nil then return .false
  return pictures~waiting
::attribute file get                       -- and its ScreenFile
::attribute history get                    -- .Array of .Array("shows" | "send", text)
::method init                              -- files: .Directory NAME -> ScreenFile
  expose machine target files model dec waiting file history answer gone drawn list held heldName pictures
  use strict arg machine, target, files
  pictures = .nil
  held = .nil; heldName = ""
  list = .nil                              -- the subfile that is shown: SUB CONTROL OUT TOP LAST TYPED
  waiting = .nil; file = .nil; answer = .nil; history = .array~new; gone = .false; drawn = .false
  model = .nil; dec = .nil
::method reset private
  expose machine model dec
  model = machine~findClass("PresentationSpace5250")~new
  dec = machine~findClass("DataStream5250Machine")~new(model, machine~findClass("CodePage037")~new)

::method exchange
  expose target files waiting file answer gone drawn history list held heldName
  use strict arg fileName, format, operation, out
  a = .directory~new
  if gone then do; a["END"] = 1; return a; end
  file = files[fileName~upper]
  if file == .nil then raise syntax 93.900 array("There is no display file" fileName "in the project.")
  r = file~record(format)
  if r == .nil then raise syntax 93.900 array("The display file" fileName "has no record format" format".")
  shown = target~resolved(r, out)
  sub = target~subfile(file, shown)
  if sub \== .nil & operation \== "WRITE" & \shown~hasKeyword("SFLDSPCTL") then raise syntax 93.900 array(format "is read, and SFLDSPCTL is not on: IBM's text wants it for an input operation.")
  if \drawn then do
    if sub == .nil then list = .nil
    else if operation == "READ" & held \== .nil & heldName == r~name then list = held       -- (written before, read now)
    else do; self~openList(shown, sub, out); held = list; heldName = r~name; end
  end
  if list \== .nil then do; if operation \== "READ" & \drawn then self~drawPage; shown = self~pageRecord; end
  else if operation \== "READ" & \drawn then self~draw(shown, out)
  if operation == "WRITE" then return a
  if answer == .nil then do
    waiting = shown; drawn = .true                                       -- (the same step comes again: not drawn twice)
    raise syntax 93.900 array("WAITING")
  end
  a = answer; answer = .nil; waiting = .nil; drawn = .false
  return a
/* ---- a subfile: the page of it that is shown, and what was typed into any page ---- */
::method openList private
  expose target list file
  use strict arg control, sub, out
  do k over target~NOSUBFILE~makeArray(" ")
    if control~hasKeyword(k) then raise syntax 93.900 array(k "of the record" control~name "is not modelled.")
  end
  records = out["SUBFILE"]; if records == .nil then records = .directory~new
  last = 0; do n over records~allIndexes; last = max(last, n); end
  list = .directory~new
  list["SUB"] = sub; list["CONTROL"] = control; list["OUT"] = out~copy; list["HEAD"] = .directory~new; list["RECORDS"] = records; list["LAST"] = last; list["TYPED"] = .directory~new
  list["SHOWN"] = control~hasKeyword("SFLDSP")
  if list["SHOWN"] & last = 0 then raise syntax 93.900 array("SFLDSP of" control~name "is on, and the subfile has no records: IBM's text says that is an error of the program.")
  list["TOP"] = 1
  do f over control~fields                                               -- SFLRCDNBR: the page with that record
    e = f~entry("SFLRCDNBR"); if e == .nil then iterate
    n = out[f~name]; if n == .nil then iterate
    if \list["SHOWN"] then iterate
    if n < 1 | n > last then raise syntax 93.900 array("SFLRCDNBR: the subfile has no record" n + 0", its last is" last".")
    n = n + 0
    if e~text~upper~pos("*TOP") > 0 then list["TOP"] = n
    else list["TOP"] = (n - 1) % sub["PAGE"] * sub["PAGE"] + 1
    if e~text~upper~pos("CURSOR") > 0 then list["CURSOR"] = n
  end
::method pageRecord private                -- control record and the page's lines as one record
  expose target list
  sub = list["SUB"]; control = list["CONTROL"]
  r = .ScreenRecord~new(control~name); r~entries = control~entries
  if list["SHOWN"] then do
    do place = 1 to sub["PAGE"]
      n = list["TOP"] + place - 1
      d = list["RECORDS"][n]; if d == .nil then iterate
      do f over target~line(target~resolved(sub["RECORD"], d), sub, n, place)
        if list["CURSOR"] == n & f~inputCapable then do; f~entries~append(.ScreenEntry~new("DSPATR(PC)")); list["CURSOR"] = .nil; list["CURSORAT"] = f~name; end
        else if list["CURSORAT"] == f~name then f~entries~append(.ScreenEntry~new("DSPATR(PC)"))
        r~fields~append(f)
      end
    end
    m = target~moreText(control, sub, list["TOP"] + sub["PAGE"] - 1 < list["LAST"])
    if m \== .nil then r~fields~append(m)
  end
  if control~hasKeyword("SFLDSPCTL") then r~fields~appendAll(control~fields)
  return r
::method drawPage private
  expose list
  out = list["OUT"]~copy
  do n over list["RECORDS"]~allIndexes
    if n < list["TOP"] | n >= list["TOP"] + list["SUB"]["PAGE"] then iterate
    d = list["RECORDS"][n]
    do name over d~allIndexes; if d[name] \== .nil then out[name || "." || n] = d[name]; end
  end
  do key over list["TYPED"]~allIndexes; out[key] = list["TYPED"][key]; end    -- typed on a page that was left
  self~draw(self~pageRecord, out)
::method turn private                      -- PAGEDOWN or PAGEUP: "" when a page was turned, "PROGRAM" when the program is to do it, else why not
  expose target file list
  use strict arg key
  own = target~pageKey(file, list["CONTROL"], key)
  sub = list["SUB"]
  if list["SHOWN"] & sub["SIZE"] \= sub["PAGE"] then do
    if key == "PAGEDOWN" & list["TOP"] + sub["PAGE"] <= list["LAST"] then do; list["TOP"] = list["TOP"] + sub["PAGE"]; list["CURSORAT"] = .nil; self~drawPage; return ""; end
    if key == "PAGEUP" & list["TOP"] > 1 then do; list["TOP"] = max(1, list["TOP"] - sub["PAGE"]); list["CURSORAT"] = .nil; self~drawPage; return ""; end
    if own then return "PROGRAM"
    return "There is no page" word("before behind", 1 + (key == "PAGEDOWN")) "this one."
  end
  if own then return "PROGRAM"
  return "The key" key "is not supported here: SFLSIZ is SFLPAG, and the DDS does not name it."
::method draw private
  expose target file model dec history
  use strict arg record, out
  if model == .nil then self~reset
  clear = \record~hasKeyword("OVERLAY")
  if clear then self~reset
  values = .directory~new
  do f over record~fields
    if f~isConstant | f~usage == "I" then iterate
    v = out[f~name]
    if v == .nil then iterate
    t = target~shownAs(f, v)
    values[f~name] = t
    if t~strip \== "" & \f~hasWord("DSPATR", "ND") & f~row > 0 then history~append(.array~of("shows", t~strip))
  end
  s = target~stream(file, record, values, clear)
  if clear then do; res = dec~consume(s~left(2)); s = s~substr(3); if \res~ok then self~refused(res); end
  res = dec~consume(s)
  if \res~ok then self~refused(res)
::method refused private
  use strict arg res
  raise syntax 93.900 array("The 5250 refused the screen:" res~code res~message)

/* What the person did: NAME=text; NAME=text; KEY.  "" when it is taken, else why
   not, and then nothing was typed: the program never sees a mistake at the keys. */
::method answer
  expose target waiting file model answer history list pictures
  use strict arg input
  if self~inPicture then do                                              -- (a picture has no fields)
    if input~pos("=") > 0 then return "A picture has no fields: only a key."
    keys = input~strip~strip("T", ";"); if keys == "" then keys = "ENTER"
    why = pictures~answer(keys)
    if why \== "" then return why
    do w over pictures~words; history~append(.array~of("shows", w)); end
    history~append(.array~of("send", keys)); return ""
  end
  if waiting == .nil then return "No screen is waiting."
  typed = .array~new; key = "ENTER"; keys = 0
  do part over input~makeArray(";")
    if part~strip == "" then iterate
    if part~pos("=") = 0 then do; key = part~strip~upper; keys += 1; iterate; end
    parse var part name "=" v
    f = waiting~field(name~strip)
    if f == .nil then return "The record" waiting~name "has no field" name~strip~upper", or it is not shown now."
    if \f~inputCapable | f~hasWord("DSPATR", "PR") then return f~name "takes no input."
    v = v~strip
    if \f~hasWord("CHECK", "LC") then v = v~upper
    why = target~mayType(f, v)
    if why \== "" then return why
    typed~append(.array~of(f, v))
  end
  if keys > 1 then return "One key at a time."
  if key == "*END" then do; self~hangUp; history~append(.array~of("send", "*END")); return ""; end
  if key == "ROLLUP" then key = "PAGEDOWN"
  if key == "ROLLDOWN" then key = "PAGEUP"
  paging = key == "PAGEDOWN" | key == "PAGEUP"
  if paging & list == .nil then if target~pageKey(file, waiting, key) then paging = .false; else return key "is not a key of the record" waiting~name"."
  if key~left(4) == "PAGE" then kind = "CF"
  else kind = target~keyKind(file, waiting, key)
  if kind == "" then return key "is not a key of the record" waiting~name"."
  a = .directory~new; a["AID"] = key
  numbers = .directory~new
  do x over typed
    f = x[1]
    if f~decimals == "" then do; a[f~name] = x[2]; iterate; end
    n = target~numberFrom(f, x[2])
    if n~word(1) == "!" then return n~subword(2)
    a[f~name] = n
  end
  if kind \== "CA" then do x over typed                                  -- (a CA key brings no data, so none is wrong)
    why = target~mayBe(x[1], a[x[1]~name]); if why \== "" then return why
  end
  turned = ""
  if paging then do                                                      -- (first the page: what is typed stays with its record)
    was = .array~of(list["TYPED"]~copy, list["OUT"]~copy, list["HEAD"]~copy)
    do x over typed
      name = x[1]~name; v = a[name]
      if name~pos(".") > 0 then list["TYPED"][name] = v
      else do; list["OUT"][name] = v; list["HEAD"][name] = v; end
    end
    turned = self~turn(key)
    if turned == "" then do; waiting = self~pageRecord; history~append(.array~of("send", input~strip)); return ""; end
    if turned \== "PROGRAM" then do; list["TYPED"] = was[1]; list["OUT"] = was[2]; list["HEAD"] = was[3]; return turned; end
  end
  do x over typed                                                        -- all of it may be typed: now on the terminal
    f = x[1]
    r = model~setCursor(f~row, f~column)
    r = model~setInputField("F" || ((f~row - 1) * file~columns + f~column)~right(4, "0"), "")
    if x[2] \== "" then r = model~typeAtCursor(x[2])
    if \r~ok then return "The 5250 refused it:" r~code r~message
  end
  r = model~queueReadModified(key)
  if \r~ok then return "The 5250 refused the key:" r~code r~message
  if list \== .nil then a = self~listAnswer(a)
  if kind == "CA" & list \== .nil then a["CHANGED"] = .directory~new            -- (a CA key brings no data)
  answer = a
  history~append(.array~of("send", input~strip))
  return ""
::method listAnswer private                -- the control record's fields, and CHANGED: record number -> its typed fields
  expose list
  use strict arg a
  b = .directory~new; changed = .directory~new
  do part over .array~of(list["HEAD"], list["TYPED"], a)
    do key over part~allIndexes
      p = key~lastPos(".")
      if p = 0 then do; b[key] = part[key]; iterate; end
      n = key~substr(p + 1)
      if changed[n] == .nil then changed[n] = .directory~new
      changed[n][key~left(p - 1)] = part[key]
    end
  end
  b["CHANGED"] = changed
  return b
::method answered                          -- .true when the program has an answer to fetch
  expose answer
  return answer \== .nil
::method hangUp                            -- the workstation is gone
  expose gone waiting
  gone = .true; waiting = .nil
::method screen                            -- what stands on it, .Array of lines; inputs still empty as underlines
  expose model file waiting target pictures
  out = .array~new
  if self~inPicture then return pictures~sketch
  if model == .nil then return out
  do i = 1 to file~rows; out~append(model~readLinearText(i, 1, file~columns)); end
  if waiting \== .nil then do f over waiting~fields
    if f~row = 0 | \f~inputCapable then iterate
    r = f~row; c = f~column
    do target~cells(f)
      if c > file~columns then do; c = 1; r += 1; end
      if out[r]~substr(c, 1) == " " | out[r]~substr(c, 1) == "00"x then out[r] = out[r]~overlay("_", c)
      c += 1
    end
  end
  return out
::method shows                             -- does that text stand on the screen?
  expose pictures
  use strict arg text
  if self~inPicture then do w over pictures~words; if w~pos(text) > 0 then return .true; end
  do l over self~screen; if l~pos(text) > 0 then return .true; end
  return .false
