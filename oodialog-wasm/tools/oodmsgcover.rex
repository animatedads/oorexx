/*----------------------------------------------------------------------------*/
/* Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.                */
/* All rights reserved.                                                       */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*----------------------------------------------------------------------------*/
/* oodmsgcover.rex: which Win32 messages that upstream's own Rexx classes send
 * does the page answer?
 *
 * Every native is in the layer since v0.40.0, but upstream implements many
 * control methods in Rexx, as a message sent through one generic native:
 *   self~sendWinIntMsg(self~TCM_GETCURSEL, 0, 0)
 * Such a call reaches the page's ood.msg (src/oodialog-web.js).  A message the
 * page does not answer returns 0 and does nothing, silently.  This tool lists,
 * class by class, each message the generated ooDialog.cls sends, and whether
 * ood.msg answers it for that class's control kind.  A message sent to a dialog
 * (the dialog classes) is answered by the layer itself, in wb_sendWinIntMsg of
 * oodWeb.cls: its "code == N" tests are read as the dialog's answers.
 *
 *   rexx tools/oodmsgcover.rex [--missing] [ooDialog.cls] [oodialog-web.js] [oodWeb.cls]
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
cls = here"../dist/ooDialog.cls"
js = here"../src/oodialog-web.js"
layer = here"../src/oodWeb.cls"
if files~hasIndex(1) then cls = files[1]
if files~hasIndex(2) then js = files[2]
if files~hasIndex(3) then layer = files[3]

cover = .MsgCover~new
log = .ToolProgress~new("oodmsgcover", cover, "RUN")~logger
cover~useLogger(log)
return cover~run(cls, js, layer, missingOnly)

::requires "LogStreamTarget.cls"

::class MsgCover
::attribute log

::method useLogger
  expose log
  use arg log

::method run
  expose log
  use arg cls, js, layer, missingOnly
  log~log(.Log~INFO, "reading" cls)
  sends = self~sendsOf(cls)                    -- array of [class, constant name, value, line]
  log~log(.Log~INFO, sends~items "messages sent through generic natives")
  log~log(.Log~INFO, "reading" js)
  answered = self~answeredBy(js)               -- kind -> set of message numbers
  log~log(.Log~INFO, "reading" layer)
  answered["DIALOG"] = self~dialogAnswers(layer)
  log~log(.Log~INFO, answered~items "control kinds (and DIALOG) with messages answered")
  kinds = self~kindTable
  total = 0; covered = 0; unknown = 0
  missing = .array~new
  do s over sends
    kind = kinds[s[1]~upper]
    if kind == .nil then do
      unknown += 1
      say "?      " s[1]~left(22) s[2]~left(26) s[3]~left(8) "(no control kind for this class)"
      iterate
    end
    total += 1
    numeric digits 20
    n = self~number(s[3])
    ok = .false
    if answered~hasIndex(kind) then ok = answered[kind]~hasIndex(n)
    if \ok then if answered~hasIndex("ANY") then ok = answered["ANY"]~hasIndex(n)
    if \ok then if kind == "ANY" then ok = self~anyKindAnswers(answered, n)
    if ok then covered += 1
    else missing~append(s)
    if ok & missingOnly then iterate
    if ok then mark = "ok     "
    else mark = "MISSING"
    say mark s[1]~left(22) s[2]~left(26) s[3]~left(8) "line" s[4]
  end
  log~log(.Log~INFO, "answered" covered "of" total "messages sent by classes with a control kind;" unknown "sent by other classes")
  if missing~items > 0 then log~log(.Log~WARN, missing~items "not answered")
  return missing~items

::method sendsOf                     -- every send...Msg(self~CONST, ...) in the generated classes
  use arg file
  constants = .Directory~new         -- class -> (name -> value)
  global = .Directory~new
  sends = .array~new
  cur = ""
  s = .stream~new(file)
  s~open("read")
  lineNo = 0
  pending = .array~new               -- sends whose constant is defined later in the class
  do while s~lines > 0
    line = s~linein
    lineNo += 1
    t = line~strip
    if t~caselessStartsWith("::class ") then do
      parse var t . name .
      cur = name~strip("B", "'")~strip("B", '"')
      constants[cur~upper] = .Directory~new
      iterate
    end
    if t~caselessStartsWith("::constant ") then do
      parse var t . name value .
      value = value~strip("B", '"')~strip("B", "'")
      if cur \== "" then constants[cur~upper][name~upper] = value
      global[name~upper] = value
      iterate
    end
    p = 1
    do forever
      p = t~caselessPos("~send", p)
      if p == 0 then leave
      rest = t~substr(p + 1)
      parse var rest verb "(" args
      p += 1
      if \self~isSendVerb(verb) then iterate
      args = args~strip
      if \args~caselessStartsWith("self~") then iterate
      parse var args "self~" cname . "," .
      cname = cname~strip~strip("T", ")")~strip~upper
      pending~append(.array~of(cur, cname, lineNo))
    end
  end
  s~close
  do e over pending
    value = .nil
    if constants~hasIndex(e[1]~upper) then value = constants[e[1]~upper][e[2]]
    if value == .nil then value = global[e[2]]
    if value == .nil then value = "?"
    sends~append(.array~of(e[1], e[2], value, e[3]))
  end
  return sends

::method isSendVerb
  use arg verb
  verb = verb~strip~upper
  return wordpos(verb, "SENDWININTMSG SENDWINUINTMSG SENDWININTMSGH SENDWINHANDLEMSG SENDWINHANDLE2MSG SENDMESSAGE") > 0

::method answeredBy                  -- the cases of ood.msg, by control kind
  use arg file
  answered = .Directory~new
  s = .stream~new(file)
  s~open("read")
  inside = .false
  kinds = .array~new
  lastWasKind = .false
  do while s~lines > 0
    line = s~linein
    if \inside then do
      if line~pos("ood.msg = function") > 0 then inside = .true
      iterate
    end
    if line~left(4) == "  };" then leave
    t = line~strip
    if t~pos("c.kind === '") > 0 then do      -- if (c.kind === 'TAB') switch (msg) {
      parse var t "c.kind === '" k "'" .
      kinds = .array~of(k)
      lastWasKind = .false
      iterate
    end
    p = 1
    foundKind = .false
    do forever                        -- case 'BUTTON': case 'CHECK':
      p = t~pos("case '", p)
      if p == 0 then leave
      parse value t~substr(p + 6) with k "'" .
      if \lastWasKind & \foundKind then kinds = .array~new
      kinds~append(k)
      foundKind = .true
      p += 6
    end
    if foundKind then do
      lastWasKind = .true
      iterate
    end
    p = 1
    do forever                        -- case 0xF5: ... case 0x1015:
      p = t~pos("case ", p)
      if p == 0 then leave
      parse value t~substr(p + 5) with v ":" .
      p += 5
      v = v~strip
      if \(v~left(2)~lower == "0x" | v~datatype("W")) then iterate
      n = self~number(v)
      lastWasKind = .false
      if kinds~items == 0 then ks = .array~of("ANY")
      else ks = kinds
      do k over ks
        if \answered~hasIndex(k) then answered[k] = .Set~new
        answered[k]~put(n)
      end
    end
  end
  s~close
  return answered

::method dialogAnswers              -- the "code == N" tests of wb_sendWinIntMsg in oodWeb.cls
  use arg file
  set = .Set~new
  s = .stream~new(file)
  s~open("read")
  inside = .false
  do while s~lines > 0
    line = s~linein
    if line~pos("::method wb_sendWinIntMsg ") == 1 then do; inside = .true; iterate; end
    if \inside then iterate
    if line~pos("::method ") == 1 then leave
    p = 1
    do forever
      p = line~pos("code == ", p)
      if p == 0 then leave
      parse value line~substr(p + 8) with v .
      v = v~strip("T", ")")
      if v~datatype("W") then set~put(v + 0)
      p += 8
    end
  end
  s~close
  return set

::method anyKindAnswers             -- a DialogControl message: answered for every kind the page knows
  use arg answered, n
  if \answered~hasIndex("ANY") then return .false   -- (Rexx's & does not short-circuit)
  return answered["ANY"]~hasIndex(n)

::method number
  use arg v
  numeric digits 20
  if v~left(2)~lower == "0x" then return x2d(v~substr(3))
  if v~datatype("W") then return v + 0
  return -1

::method kindTable                   -- ooDialog class -> the page's control kind
  t = .Directory~new
  t["BUTTON"] = "BUTTON";      t["PUSHBUTTON"] = "BUTTON"
  t["CHECKBOX"] = "CHECK";     t["RADIOBUTTON"] = "RADIO"
  t["EDIT"] = "EDIT";          t["LISTBOX"] = "LIST"
  t["COMBOBOX"] = "COMBO";     t["PROGRESSBAR"] = "PROGRESS"
  t["TRACKBAR"] = "TRACKBAR";  t["TAB"] = "TAB"
  t["TREEVIEW"] = "TREEVIEW";  t["LISTVIEW"] = "LISTVIEW"
  t["UPDOWN"] = "UPDOWN";      t["MONTHCALENDAR"] = "MONTHCALENDAR"
  t["DATETIMEPICKER"] = "DATETIMEPICKER"
  t["STATUSBAR"] = "STATUSBAR"; t["TOOLBAR"] = "TOOLBAR"
  t["REBAR"] = "REBAR";        t["SCROLLBAR"] = "SCROLLBAR"
  t["STATIC"] = "STATIC";      t["GROUPBOX"] = "GROUP"
  t["DIALOGCONTROL"] = "ANY"
  do d over .array~of("PLAINBASEDIALOG", "DIALOGEXTENSIONS", "USERDIALOG", "RCDIALOG", "RESDIALOG", -
                      "PROPERTYSHEETDIALOG", "CONTROLDIALOG", "WINDOWBASE", "WINDOWEXTENSIONS")
    t[d] = "DIALOG"
  end
  return t
