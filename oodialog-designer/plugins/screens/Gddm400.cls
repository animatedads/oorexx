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

/* Gddm400.cls -- the graphics routines that an AS/400 program calls (GDDM),
   drawn on the IBM 5292 Model 2 of the estate's Terminal Machine.

   Names, order of the parameters, value tables and defaults are IBM's:
   Application System/400 GDDM Reference, SC41-3718-00.  No IBM code.
   What that book leaves open, or shows only as a picture, is marked DECISION.

   gddm = .Gddm400~new(machine, station)
   gddm~call("GSLINE", .array~of(100, 50))    the array comes back with what is output
   .Gddm400~signature("GSLINE")               "F F": what an engine needs to know
       I integer in, F float in, C characters in, IA FA arrays in,
       IO integer out, FO array of floats out

   ASREAD waits for a person: as ScreenWorkstation's exchange, it refuses
   (93.900 WAITING) until answer(KEY) was given, and is then called again.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).  Terminal: ChatGPT and Claude. */

::requires "rxmath" LIBRARY

::class Gddm400 public
::constant WIDTH 480
::constant HEIGHT 288
::constant DEFAULT_DEPTH .529663           -- IBM: the default picture space of a graphics work station is 1 by this
::constant ROUTINES ("FSINIT/ FSTERM/ FSFRCE/ FSPCLR/ FSALRM/ ASREAD/IO,IO,IO DSOPEN/I,I,C,I,IA,I,CA DSUSE/I,I DSCLS/I,I" -
  "GSFLD/I,I,I,I GSPS/F,F GSVIEW/F,F,F,F GSWIN/F,F,F,F GSCLP/I GSCLR/ GSSEG/I GSSCLS/" -
  "GSCOL/I GSMIX/I GSLT/I GSLW/I GSFLW/F GSMS/I GSPAT/I GSCM/I GSCS/I GSCB/F,F GSCA/F,F GSCH/F,F GSCD/I GSLSS/I,C,I GSRSS/I,I" -
  "GSMOVE/F,F GSLINE/F,F GSPLNE/I,FA,FA GSVECM/I,FA GSARC/F,F,F GSMARK/F,F GSMRKS/I,FA,FA" -
  "GSAREA/I GSENDA/ GSCHAR/F,F,I,C GSCHAP/I,C GSQTB/I,C,I,FO,FO GSIMG/I,I,I,I,C")
/* IBM's marker 0 to 10 -> the 5292's 0 to 8.  DECISION: 10, a small circle, is not on a 5292: its empty diamond */
::constant MARKERS "4 4 3 6 2 7 8 5 0 1 6"
/* line types 0 to 8 as a style of the 5292.  DECISION: the lengths; and 6 (dash dot dot) has one dot, a 5292 has two pieces */
::constant STYLES "15,0,15,0 1,3,1,3 4,4,4,4 8,3,1,3 1,2,1,6 11,4,11,4 12,2,2,2 15,0,15,0 -"
/* patterns 1 to 8, density going down.  DECISION: as lines of +45 degrees */
::constant DENSITY "7,1,7,1 4,1,4,1 2,1,2,1 1,1,1,1 1,2,1,2 1,3,1,3 1,5,1,5 1,8,1,8"
/* IBM's vector symbol sets that have a counterpart in vector-letters.txt; the letters are Dr. Hershey's, not IBM's */
::constant SETS ("ADMMVSS/SIMPLEX ADMDVSS/SIMPLEX ADMDVSSE/SIMPLEX ADMUVSRP/SIMPLEX ADMUVDRP/DUPLEX ADMUVCRP/COMPLEX ADMUVTRP/TRIPLEX" -
  "ADMUVCIP/ITALIC ADMUVTIP/TRIPLEXITALIC ADMUVCSP/SCRIPT ADMUVGEP/GOTHICENGLISH ADMUVGGP/GOTHICGERMAN ADMUVGIP/GOTHICITALIAN")
::constant NOMINAL 24                      -- DECISION: a box is 24 of the font's units wide and 32 high,
::constant TALL 32                         -- and the letters stand 7 units above its floor, for g, p and y
::constant FLOOR 7
::method signature class                   -- "" for a routine that is not here
  use strict arg name
  do r over self~ROUTINES~makeArray(" ")
    parse var r n "/" s
    if n == name~strip~upper then return s~translate(" ", ",")
  end
  return ""
::method knows class
  use strict arg name
  return (" "self~ROUTINES)~pos(" "name~strip~upper"/") > 0

::attribute waiting get                    -- does ASREAD wait for a key?
::attribute begun get
::method signature
  use strict arg name
  return self~class~signature(name)
::method init
  expose machine station waiting begun answer drawn sets letters
  use strict arg machine, station
  waiting = .false; begun = .false; answer = ""; drawn = .false
  sets = .directory~new; letters = .nil
::method answer                            -- "" or why not
  expose waiting answer
  use strict arg key
  if \waiting then return "ASREAD is not waiting."
  key = key~strip~upper
  ok = wordpos(key, "ENTER CLEAR HELP HOME PRINT ROLLUP ROLLDOWN PAGEUP PAGEDOWN *END") > 0
  if key~left(1) == "F" then do; n = key~substr(2); if n~datatype("W") then ok = (n >= 1 & n <= 24); end
  if \ok then return key "is not a key that ASREAD tells of."
  answer = key
  return ""

::method call
  expose begun
  use strict arg name, args = (.array~new)
  name = name~strip~upper
  if \self~class~knows(name) then self~wrong(name, "is not modelled here")
  want = self~class~signature(name)
  if args~items \= want~words then self~wrong(name, "takes" want~words "parameters, not" args~items)
  if name \== "FSINIT" & \begun then self~wrong(name, "before FSINIT, which must be the first")
  do i = 1 to want~words                                                 -- numbers are numbers, integers are whole
    v = args[i]
    select case want~word(i)
      when "I" then do; if \v~datatype("W") then self~wrong(name, "parameter" i "is an integer, not" v); args[i] = v + 0; end
      when "F" then if \v~datatype("N") then self~wrong(name, "parameter" i "is a number, not" v)
      when "FA" then do x over v; if \x~datatype("N") then self~wrong(name, "parameter" i "has" x", which is no number"); end
      otherwise nop
    end
  end
  self~sendWith("do_"name, .array~of(args))
  return args
::method wrong private
  use strict arg name, text
  raise syntax 93.900 array("GDDM" name":" text)
::method within private
  use strict arg name, v, low, high
  if v < low | v > high then self~wrong(name, v "is not" low "to" high)

/* ---- beginning, sending, reading ---- */
::method do_fsinit private
  expose begun page area fieldAt space view window clip
  use strict arg a
  if begun then self~wrong("FSINIT", "was called before")
  begun = .true
  fieldAt = .array~of(1, 1, 24, 80); space = .nil; area = .nil; clip = 0
  self~newView
  window = .array~of(0, 100, 0, 100)                                     -- IBM: before the first GSWIN
  page = .array~new
  self~attributes
::method attributes private                -- as GSSEG sets them
  expose colour mix type weight marker pattern x y mode set box angle shear way
  mode = 0; set = 0; box = .array~of(1.25, 4.166); angle = .array~of(1, 0); shear = .array~of(0, 1); way = 1
  colour = 0; mix = 2; type = 0; weight = 1; marker = 0; pattern = 0; x = 0; y = 0
::method do_fsterm private
  expose begun page
  use strict arg a
  begun = .false; page = .nil
::method do_fspclr private
  expose page
  use strict arg a
  page~empty
::method do_gsclr private
  expose page
  use strict arg a
  page~empty
::method do_fsalrm private; use strict arg a
::method do_fsfrce private
  use strict arg a
  self~send("FSFRCE")
::method do_asread private
  expose waiting answer drawn
  use strict arg a
  if \waiting then do; self~send("ASREAD"); waiting = .true; end
  if answer == "" then raise syntax 93.900 array("WAITING")
  key = answer; answer = ""; waiting = .false
  a[1] = 6; a[2] = 0; a[3] = 0
  select
    when key == "ENTER" then a[1] = 0
    when key == "CLEAR" then a[1] = 5
    when key == "*END" then self~wrong("ASREAD", "the workstation is gone")
    when key~left(1) == "F" then do; a[1] = 1; a[2] = key~substr(2) + 0; end
    otherwise nop
  end
::method do_dsopen private
  use strict arg a
  if a[2] \= 1 then self~wrong("DSOPEN", "the family must be 1")
  if wordpos(a[3]~strip~upper, "* 5292M2") = 0 then self~wrong("DSOPEN", "the device" a[3]~strip "is not modelled, only * and 5292M2")
::method do_dsuse private
  use strict arg a
  if a[1] \= 1 then self~wrong("DSUSE", "the usage must be 1")
::method do_dscls private
  use strict arg a
  if a[2] \= 0 then self~wrong("DSCLS", "the option must be 0")

::method send private                      -- the whole page, as writes of the 5250
  expose station
  use strict arg name
  do s over self~streams
    code = station~consume(s)
    if code \== "" then self~wrong(name, "the terminal refuses it:" code)
  end
::method streams                           -- CLEAR UNIT, the characters, the graphic blocks
  expose page machine
  out = .array~of("0440"x)
  text = "0411"x || "0008"x
  pen = machine~findClass("Pen5292")~new
  pen~on~background(0)
  do c over .array~of("1 0 0 7", "2 7 0 0", "3 7 0 7", "4 0 7 0", "5 0 7 7", "6 7 7 0", "7 7 7 7")
    pen~table(c~word(1), c~word(2), c~word(3), c~word(4))                -- GDDM's numbers for the colours, so that OR and XOR come out as IBM's figure 2-7
  end
  now = .directory~new
  now["COLOR"] = 7; now["MIX"] = "REPLACE"; now["WEIGHT"] = 1; now["STYLE"] = "15,0,15,0"; now["MARKER"] = 0; now["FILL"] = "BOTH VERTICAL"
  do p over page
    if p["KIND"] == "TEXT" then do; text = text || self~textOrder(p); iterate; end
    self~change(pen, now, "MIX", p["MIX"]); self~change(pen, now, "COLOR", p["COLOR"])
    select case p["KIND"]
      when "LINE" then do
        self~change(pen, now, "STYLE", p["STYLE"]); self~change(pen, now, "WEIGHT", p["WEIGHT"])
        pen~lines(p["POINTS"])
      end
      when "MARKS" then do; self~change(pen, now, "MARKER", p["MARKER"]); pen~marks(p["POINTS"]); end
      when "SCAN" then pen~scan(p["X"], p["Y"], p["BITS"])
      otherwise do                                                       -- AREA: each figure without the others, so what lies in two is empty
        self~change(pen, now, "STYLE", p["STYLE"]); self~change(pen, now, "FILL", p["FILL"])
        do i = 1 to p["FIGURES"]~items
          do k = 1 to p["FIGURES"]~items; if k \= i then pen~shield(p["FIGURES"][k]); end
          pen~polygon(p["FIGURES"][i])
        end
      end
    end
  end
  if text~length > 4 then out~append(text)
  out~appendAll(pen~streams)
  return out
::method change private
  use strict arg pen, now, what, v
  if now[what] == v then return
  now[what] = v
  select case what
    when "MIX" then pen~mix(v)
    when "COLOR" then pen~color(v)
    when "WEIGHT" then pen~weight(v)
    when "MARKER" then pen~marker(v)
    when "STYLE" then do; parse var v a "," b "," c "," d; pen~style(a, b, c, d); end
    otherwise pen~fill(v~word(1), v~word(2))
  end
::method textOrder private
  expose machine
  use strict arg p
  at = (p["ROW"] - 1) * 80 + p["COLUMN"]; t = p["TEXT"]
  e = machine~findClass("CodePage037")~new~encode(t)
  o = ""
  if at > 1 then o = self~sba(at - 1) || x2c(word("22 3A 28 38 20 30 32 22", p["COLOR"] + 1))   -- the colour stands in the place before
  else o = self~sba(1)
  o = o || e
  if at + t~length <= 1920 then o = o || "20"x
  return o
::method sba private
  use strict arg at
  return "11"x || d2c((at - 1) % 80 + 1) || d2c((at - 1) // 80 + 1)

/* ---- where things are: window -> viewport -> picture space -> field -> pels ---- */
::method newView private
  expose view
  s = self~pictureSpace
  view = .array~of(0, s[1], 0, s[2])
::method fieldPels private                 -- left, low, wide, high in steps between pels
  expose fieldAt
  parse value fieldAt[1] fieldAt[2] fieldAt[3] fieldAt[4] with r c d w
  return .array~of((c - 1) * 6, (24 - (r - 1) - d) * 12, w * 6 - 1, d * 12 - 1)
::method unit private                      -- pels of one unit of the default picture space, across and up: a pel is not square
  return .array~of(self~WIDTH - 1, (self~HEIGHT - 1) / self~DEFAULT_DEPTH)
::method pictureSpace private              -- DECISION: without GSPS a smaller field has a picture space of its own shape
  expose space
  if space \== .nil then return space
  f = self~fieldPels; u = self~unit
  w = f[3] / u[1]; h = f[4] / u[2]; m = max(w, h)
  return .array~of(w / m, h / m)
::method place private                     -- of the program's x and y, in pels and parts of them
  expose view window
  use strict arg x, y
  f = self~fieldPels; u = self~unit; s = self~pictureSpace
  scale = min(f[3] / (s[1] * u[1]), f[4] / (s[2] * u[2]))
  vx = view[1] + (x - window[1]) / (window[2] - window[1]) * (view[2] - view[1])
  vy = view[3] + (y - window[3]) / (window[4] - window[3]) * (view[4] - view[3])
  return .array~of(f[1] + f[3] / 2 + (vx - s[1] / 2) * u[1] * scale, f[2] + f[4] / 2 + (vy - s[2] / 2) * u[2] * scale)
::method bounds private                    -- what is cut away: outside the viewport with GSCLP(1), else outside the field
  expose clip view window
  if clip then do
    a = self~place(window[1], window[3]); b = self~place(window[2], window[4])
    return .array~of(min(a[1], b[1]), min(a[2], b[2]), max(a[1], b[1]), max(a[2], b[2]))
  end
  f = self~fieldPels
  return .array~of(f[1], f[2], f[1] + f[3], f[2] + f[4])
::method do_gsfld private
  expose fieldAt space
  use strict arg a
  self~within("GSFLD", a[1], 1, 24); self~within("GSFLD", a[2], 1, 80)
  if a[3] < 1 | a[4] < 1 | a[1] + a[3] - 1 > 24 | a[2] + a[4] - 1 > 80 then self~wrong("GSFLD", "a field of" a[3] "by" a[4] "at" a[1]","a[2] "is not on the screen")
  fieldAt = a~copy; space = .nil
  self~newView
::method do_gsps private
  expose space
  use strict arg a
  if space \== .nil then self~wrong("GSPS", "the picture space of this field is set")
  if max(a[1], a[2]) \= 1 | min(a[1], a[2]) <= 0 then self~wrong("GSPS", "one value is 1, the other over 0 and at most 1")
  space = .array~of(a[1], a[2])
  self~newView
::method do_gsview private
  expose view
  use strict arg a
  s = self~pictureSpace
  if a[1] >= a[2] | a[3] >= a[4] | a[1] < 0 | a[3] < 0 | a[2] > s[1] | a[4] > s[2] + .000001 then self~wrong("GSVIEW", "the viewport" a[1] a[2] a[3] a[4] "does not lie in the picture space of" s[1] "by" s[2])
  view = a~copy
::method do_gswin private
  expose window
  use strict arg a
  if a[1] = a[2] | a[3] = a[4] then self~wrong("GSWIN", "a window without a width or a depth")
  window = a~copy
::method do_gsclp private
  expose clip
  use strict arg a
  self~within("GSCLP", a[1], 0, 1); clip = a[1]

/* ---- segments and attributes ---- */
::method do_gsseg private
  expose area
  use strict arg a
  if area \== .nil then self~wrong("GSSEG", "in an area")
  self~within("GSSEG", a[1], 0, 32766)
  self~attributes
::method do_gsscls private; use strict arg a
::method do_gscol private
  expose colour
  use strict arg a
  if wordpos(a[1], "-2 -1 0 1 2 3 4 5 6 7 8 10 11 14") = 0 then self~wrong("GSCOL", a[1] "is not a colour that this display has a colour for")
  colour = a[1]
::method ink private                       -- 0 to 7 of the colour table that is loaded
  expose colour
  select case colour
    when 0 then return 4                                                 -- IBM: the default is green on a display
    when -2 then return 7
    when -1, 8 then return 0
    when 10, 11 then return colour - 8
    when 14 then return 6
    otherwise return colour
  end
::method do_gsmix private
  expose mix
  use strict arg a
  if wordpos(a[1], "0 1 2 4") = 0 then self~wrong("GSMIX", "the mode" a[1] "is not supported on an AS/400: 0, 1, 2 or 4")
  mix = a[1]; if mix = 0 then mix = 2
::method do_gslt private; expose type; use strict arg a; self~within("GSLT", a[1], 0, 8); type = a[1]
::method do_gslw private; expose weight; use strict arg a; self~within("GSLW", a[1], 0, 100); weight = min(2, max(1, a[1]))
::method do_gsflw private; expose weight; use strict arg a; self~within("GSFLW", a[1], 0, 100); weight = 1 + (a[1] >= 1.5)
::method do_gsms private; expose marker; use strict arg a; self~within("GSMS", a[1], 0, 10); marker = a[1]
::method do_gspat private; expose pattern; use strict arg a; self~within("GSPAT", a[1], 0, 16); pattern = a[1]
::method do_gscm private
  expose mode
  use strict arg a
  if a[1] \= 0 & a[1] \= 3 then self~wrong("GSCM", "mode" a[1] "is not modelled: 0, the characters of the terminal, or 3, vector letters")
  mode = a[1]
::method do_gscs private
  expose set sets
  use strict arg a
  if a[1] \= 0 then if sets[a[1]] == .nil then self~wrong("GSCS", "no vector symbol set" a[1] "is loaded")
  set = a[1]
::method do_gslss private
  expose sets
  use strict arg a
  if a[1] \= 2 then self~wrong("GSLSS", "only vector symbol sets, type 2, are modelled")
  self~within("GSLSS", a[3], 65, 223)
  name = a[2]~strip~upper
  even = name~left(4) \== "ADMU" | name~substr(5, 1) \== "W"               -- IBM: with W the letters have their own widths
  if \even then name = name~overlay("V", 5)
  do s over self~SETS~makeArray(" ")
    parse var s n "/" style
    if n == name then do; sets[a[3]] = .array~of(style, even); return; end
  end
  self~wrong("GSLSS", "the symbol set" a[2]~strip "has no counterpart here")
::method do_gsrss private
  expose sets set
  use strict arg a
  if a[1] \= 2 | sets[a[2]] == .nil then self~wrong("GSRSS", "no vector symbol set" a[2] "is loaded")
  sets~remove(a[2]); if set = a[2] then set = 0
::method do_gscb private
  expose box
  use strict arg a
  if a[1] <= 0 | a[2] <= 0 then self~wrong("GSCB", "the box must have a width and a height")
  box = a~copy
::method do_gsca private                   -- DECISION: the book gives the default as 0,1 and says cosine and sine; text runs to the right by default, which is 1,0
  expose angle
  use strict arg a
  angle = self~one("GSCA", a)
::method do_gsch private
  expose shear
  use strict arg a
  if a[2] = 0 then self~wrong("GSCH", "upright strokes cannot lie on the line")
  shear = a~copy
::method one private                       -- a direction of length 1
  use strict arg name, a
  r = RxCalcSqrt(a[1] ** 2 + a[2] ** 2)
  if r = 0 then self~wrong(name, "0,0 is no direction")
  return .array~of(a[1] / r, a[2] / r)
::method do_gscd private
  expose way
  use strict arg a
  self~within("GSCD", a[1], 0, 4); way = max(1, a[1])
::method item private                      -- something on the page, with the attributes of now
  expose page colour mix
  use strict arg kind
  d = .directory~new
  d["KIND"] = kind; d["COLOR"] = self~ink; d["MIX"] = word("OR REPLACE . XOR", mix)
  page~append(d)
  return d

/* ---- lines ---- */
::method do_gsmove private
  expose x y area
  use strict arg a
  x = a[1]; y = a[2]
  if area \== .nil then area["FIGURES"]~append(.array~of(self~place(x, y)))
::method do_gsline private
  use strict arg a
  self~path(.array~of(.array~of(a[1], a[2])))
::method do_gsplne private
  use strict arg a
  self~path(self~pairs("GSPLNE", a[1], a[2], a[3]))
::method pairs private
  use strict arg name, n, ax, ay
  if n < 1 | n > ax~items | n > ay~items then self~wrong(name, "count" n "and arrays of" ax~items "and" ay~items)
  out = .array~new
  do i = 1 to n; out~append(.array~of(ax[i], ay[i])); end
  return out
::method do_gsvecm private                 -- control 0 moves, 1 draws
  use strict arg a
  v = a[2]
  if a[1] < 1 | a[1] * 3 > v~items then self~wrong("GSVECM", "count" a[1] "and an array of" v~items)
  do i = 1 to a[1] * 3 by 3
    if v[i] = 0 then self~do_gsmove(.array~of(v[i + 1], v[i + 2]))
    else if v[i] = 1 then self~path(.array~of(.array~of(v[i + 1], v[i + 2])))
    else self~wrong("GSVECM", "the control is 0 or 1, not" v[i])
  end
::method do_gsarc private                  -- counterclockwise for a positive angle, a circle in the program's own units
  expose x y
  use strict arg a
  parse value a[1] a[2] a[3] with cx cy angle
  r = RxCalcSqrt((x - cx) ** 2 + (y - cy) ** 2)
  if r = 0 then self~wrong("GSARC", "the current position is the centre")
  from = RxCalcArcCos(max(-1, min(1, (x - cx) / r)), , "D")
  if y < cy then from = -from
  c = self~place(cx, cy); e = self~place(cx + r, cy); f = self~place(cx, cy + r)
  long = max(abs(e[1] - c[1]), abs(f[2] - c[2])) * abs(angle) * .01745
  steps = max(4, min(90, (long / 4)~ceiling))
  pts = .array~new
  do i = 1 to steps
    d = from + angle * i / steps
    pts~append(.array~of(cx + r * RxCalcCos(d, , "D"), cy + r * RxCalcSin(d, , "D")))
  end
  self~path(pts)
::method path private                      -- from the current position over these points
  expose x y area type weight
  use strict arg pts
  here = .array~of(self~place(x, y))
  do p over pts; here~append(self~place(p[1], p[2])); end
  x = pts~lastItem[1]; y = pts~lastItem[2]
  if area \== .nil then do
    if area["FIGURES"]~items = 0 then area["FIGURES"]~append(.array~of(here[1]))
    here~delete(1)
    area["FIGURES"]~lastItem~appendAll(here)
    return
  end
  self~lines(here, type, weight)
::method lines private                     -- as few polylines as the edges allow
  use strict arg pts, type, weight
  style = self~STYLES~word(type + 1)
  if style == "-" then return                                            -- 8: invisible
  run = .nil
  do i = 2 to pts~items
    c = self~cut(pts[i - 1], pts[i])
    if c == .nil then do; run = .nil; iterate; end
    s = self~pel(c[1]); e = self~pel(c[2])
    if run \== .nil then if s[1] \= run[run~items - 1] | s[2] \= run~lastItem then run = .nil
    if run == .nil then do
      d = self~item("LINE"); run = .array~of(s[1], s[2])
      d["STYLE"] = style; d["WEIGHT"] = weight; d["POINTS"] = run
    end
    run~append(e[1]); run~append(e[2])
  end
::method pel private
  use strict arg p
  return .array~of(max(0, min(self~WIDTH - 1, (p[1] + .5)~floor)), max(0, min(self~HEIGHT - 1, (p[2] + .5)~floor)))
::method cut private                       -- the part of a line within the bounds, or .nil
  use strict arg p, q
  b = self~bounds; from = 0; to = 1
  dx = q[1] - p[1]; dy = q[2] - p[2]
  do t over .array~of(.array~of(-dx, p[1] - b[1]), .array~of(dx, b[3] - p[1]), .array~of(-dy, p[2] - b[2]), .array~of(dy, b[4] - p[2]))
    if t[1] = 0 then do; if t[2] < 0 then return .nil; iterate; end
    r = t[2] / t[1]
    if t[1] < 0 then from = max(from, r); else to = min(to, r)
  end
  if from > to then return .nil
  return .array~of(.array~of(p[1] + from * dx, p[2] + from * dy), .array~of(p[1] + to * dx, p[2] + to * dy))

/* ---- areas ---- */
::method do_gsarea private
  expose area pattern type weight
  use strict arg a
  if area \== .nil then self~wrong("GSAREA", "in an area: they cannot be nested")
  self~within("GSAREA", a[1], 0, 1)
  area = .directory~new
  area["EDGE"] = a[1]; area["FIGURES"] = .array~new; area["PATTERN"] = pattern; area["TYPE"] = type; area["WEIGHT"] = weight
::method do_gsenda private
  expose area
  use strict arg a
  if area == .nil then self~wrong("GSENDA", "without GSAREA")
  now = area; area = .nil
  figures = .array~new; edges = 0
  do f over now["FIGURES"]
    if f~items < 3 then iterate
    q = self~cutFigure(f)
    if q~items < 3 then iterate
    flat = .array~new
    do p over q; e = self~pel(p); flat~append(e[1]); flat~append(e[2]); end
    figures~append(flat); edges += q~items
  end
  if figures~items > 0 & now["PATTERN"] \= 15 then do                    -- 15: no shading
    if edges > 128 then self~wrong("GSENDA", "an area of" edges "edges; a 5292 fills one of 128")
    if now["PATTERN"] = 10 then self~horizontal(figures)
    else do
      d = self~item("AREA"); d["FIGURES"] = figures
      parse value self~shade(now["PATTERN"]) with style line
      d["STYLE"] = style; d["FILL"] = "INSIDE" line
    end
  end
  if now["EDGE"] then do f over now["FIGURES"]
    if f~items < 2 then iterate
    g = f~copy; g~append(f[1])
    self~lines(g, now["TYPE"], now["WEIGHT"])
  end
::method shade private                     -- DECISION: how wide the lines of a pattern stand; IBM shows them as a picture
  use strict arg n
  if n >= 1 & n <= 8 then return self~DENSITY~word(n) "RIGHT"
  select case n
    when 9 then return "1,5,1,5 VERTICAL"
    when 11 then return "1,5,1,5 RIGHT"
    when 12 then return "2,6,2,6 RIGHT"
    when 13 then return "1,5,1,5 LEFT"
    when 14 then return "2,6,2,6 LEFT"
    otherwise return "15,0,15,0 VERTICAL"                                -- 0 and 16: solid
  end
::method horizontal private                -- a 5292 has no level fill lines: each is drawn
  use strict arg figures
  low = self~HEIGHT; high = -1
  do f over figures; do i = 2 to f~items by 2; low = min(low, f[i]); high = max(high, f[i]); end; end
  do y = low + (4 - low // 4) // 4 to high by 4
    cuts = .array~new
    do f over figures
      do i = 1 to f~items by 2
        k = (i + 1) // f~items + 1
        parse value f[i] f[i + 1] f[k] f[k + 1] with ax ay bx by
        if ay = by | y < min(ay, by) | y >= max(ay, by) then iterate
        cuts~append(ax + (y - ay) * (bx - ax) / (by - ay))
      end
    end
    cuts = cuts~sortWith(.NumericComparator~new)
    do i = 1 to cuts~items - 1 by 2
      d = self~item("LINE")
      d["STYLE"] = "15,0,15,0"; d["WEIGHT"] = 1; d["POINTS"] = .array~of(cuts[i]~ceiling, y, max(cuts[i]~ceiling, cuts[i + 1]~floor), y)
    end
  end
::method cutFigure private                 -- a figure within the bounds, one side after the other
  use strict arg f
  b = self~bounds; out = f
  do side = 1 to 4
    axis = 1 + (side // 2 = 0); lim = b[word("1 2 3 4", side)]; low = side < 3
    in = out; out = .array~new
    do i = 1 to in~items
      p = in[i]; q = in[i // in~items + 1]
      pin = (low & p[axis] >= lim) | (\low & p[axis] <= lim)
      qin = (low & q[axis] >= lim) | (\low & q[axis] <= lim)
      if pin then out~append(p)
      if pin \= qin then do
        t = (lim - p[axis]) / (q[axis] - p[axis])
        out~append(.array~of(p[1] + t * (q[1] - p[1]), p[2] + t * (q[2] - p[2])))
      end
    end
    if out~items = 0 then return out
  end
  return out

/* ---- markers, characters, images ---- */
::method do_gsmark private
  use strict arg a
  self~marks(.array~of(.array~of(a[1], a[2])))
::method do_gsmrks private
  use strict arg a
  self~marks(self~pairs("GSMRKS", a[1], a[2], a[3]))
::method marks private                     -- DECISION: one that does not fit on the screen is left out; the 5292 would say G5
  expose x y marker
  use strict arg pts
  b = self~bounds; flat = .array~new
  do p over pts
    q = self~place(p[1], p[2])
    if q[1] < b[1] | q[1] > b[3] | q[2] < b[2] | q[2] > b[4] then iterate
    e = self~pel(q)
    if e[1] < 2 | e[2] < 2 | e[1] > self~WIDTH - 3 | e[2] > self~HEIGHT - 3 then iterate
    flat~append(e[1]); flat~append(e[2])
  end
  x = pts~lastItem[1]; y = pts~lastItem[2]
  if flat~items = 0 then return
  d = self~item("MARKS"); d["MARKER"] = self~MARKERS~word(marker + 1); d["POINTS"] = flat
::method do_gschar private
  expose x y
  use strict arg a
  x = a[1]; y = a[2]
  self~do_gschap(.array~of(a[3], a[4]))
::method do_gschap private                 -- in the character's cell: the default box is one cell of 24 by 80
  expose x y mode page
  use strict arg a
  if a[1] < 0 | a[1] > a[2]~length then self~wrong("GSCHAP", "length" a[1] "of a text of" a[2]~length)
  t = a[2]~left(a[1])
  if mode = 3 then do; e = self~write("GSCHAP", t, .true)[5]; x += e[1]; y += e[2]; return; end
  x0 = x; long = t~length
  if t~verify(xrange("20"x, "7E"x)) > 0 then self~wrong("GSCHAP", "a character that is not modelled: letters, digits and signs only")
  q = self~place(x, y); f = self~fieldPels                               -- cells, not pels: a field of 80 by 24 cells has its borders at 0, 1, 2 ...
  column = max(0, min(79, ((f[1] + (q[1] - f[1]) * (f[3] + 1) / f[3]) / 6 + .0001)~floor)) + 1
  row = 24 - max(0, min(23, ((f[2] + (q[2] - f[2]) * (f[4] + 1) / f[4]) / 12 + .0001)~floor))
  one = self~place(x + 1, y)[1] - q[1]                                    -- IBM: the position goes to the end of the text
  x = x0 + long * 6 * f[3] / (f[3] + 1) / one
  t = t~left(min(t~length, 81 - column))
  if t == "" then return
  if page~items > 0 then do                                              -- text that goes on: no colour byte between, it takes a cell
    p = page~lastItem
    if p["KIND"] == "TEXT" then if p["ROW"] = row & p["COLOR"] = self~ink & p["COLUMN"] + p["TEXT"]~length = column then do; p["TEXT"] = p["TEXT"] || t; return; end
  end
  d = self~item("TEXT"); d["ROW"] = row; d["COLUMN"] = column; d["TEXT"] = t
/* ---- vector letters, mode 3: each is strokes in a box that can be of any size, turned and slanted ---- */
::method font private
  expose letters
  use strict arg style
  if letters == .nil then do
    letters = .directory~new
    s = .stream~new(filespec("location", .context~package~name)"vector-letters.txt")
    do l over s~arrayIn
      if l~left(1) == "#" then iterate
      if l~abbrev("SET ") then do; now = .directory~new; letters[l~word(2)] = now; iterate; end
      parse var l code l1 r1 strokes
      now[code~d2c] = .array~of(l1, r1, strokes)
    end
    s~close
  end
  return letters[style]
::method write private                     -- draw, or only measure: the five points of GSQTB, relative to the position
  expose x y set sets box angle shear way
  use strict arg name, t, draw
  style = "SIMPLEX"; even = .true
  if set \= 0 then parse value sets[set][1] sets[set][2] with style even
  f = self~font(style)
  ax = angle[1]; ay = angle[2]                                           -- along the line, and up from it
  ux = -ay; uy = ax
  sl = shear[1] / abs(shear[2]); up = sign(shear[2])
  w = box[1]; h = box[2]; unit = w / self~NOMINAL
  nx = 0; ny = 0; rowAt = 0; far = 0                                      -- in the line's own directions
  parse value word("1,0 0,-1 -1,0 0,1", way) with gx "," gy               -- where the next letter goes
  do i = 1 to t~length
    c = t~substr(i, 1)
    if c == "15"x then do                                                -- IBM: one box, clockwise from the way of writing
      rowAt += 1; nx = rowAt * gy * w; ny = -rowAt * gx * h
      iterate
    end
    g = f[c]
    if g == .nil then self~wrong(name, "the character" c~c2x "is not in the symbol set")
    wide = g[2] - g[1]; step = w; k = unit
    if \even then step = wide * unit
    else if wide > self~NOMINAL then k = w / wide                         -- DECISION: in even spacing a wide letter is made to fit
    if draw then do stroke over g[3]~makeArray("/")
      pts = .array~new
      do p over stroke~makeArray(" ")
        parse var p px "," py
        v = (py + self~FLOOR) * h / self~TALL
        if even then u = w / 2 + (px - (g[1] + g[2]) / 2) * k; else u = (px - g[1]) * k
        u += v * sl; if up < 0 then v = h - v
        u += nx; v += ny
        pts~append(self~place(x + u * ax + v * ux, y + u * ay + v * uy))
      end
      if pts~items = 1 then pts~append(pts[1])
      self~lines(pts, 0, 1)                                              -- IBM: always the default width and type
    end
    nx += gx * step; ny += gy * h
    far = max(far, abs(nx * gx + ny * gy))
  end
  rows = rowAt + 1                                                       -- the box around it all, before it is turned
  select case way
    when 1 then parse value 0 far (1 - rows) * h h with le ri bo to
    when 3 then parse value w - far w 0 rows * h with le ri bo to
    when 2 then parse value (1 - rows) * w w h - far h with le ri bo to
    otherwise parse value 0 rows * w 0 far with le ri bo to
  end
  out = .array~new
  do q over .array~of(.array~of(le, to), .array~of(le, bo), .array~of(ri, to), .array~of(ri, bo), .array~of(nx, ny))
    out~append(.array~of(q[1] * ax + q[2] * ux, q[1] * ay + q[2] * uy))
  end
  return out
::method do_gsqtb private
  use strict arg a
  if a[1] < 0 | a[1] > a[2]~length then self~wrong("GSQTB", "length" a[1] "of a text of" a[2]~length)
  p = self~write("GSQTB", a[2]~left(a[1]), .false)
  do i = 1 to min(5, a[3]); a[4][i] = p[i][1]; a[5][i] = p[i][2]; end
::method do_gsimg private
  expose x y
  use strict arg a
  parse value a[1] a[2] a[3] a[4] with type w h long
  if type \= 0 then self~wrong("GSIMG", "the type must be 0")
  if w < 1 | w >= 2040 | h < 1 then self~wrong("GSIMG", "an image of" w "by" h)
  row = (w + 7) % 8
  if long \= row * h | a[5]~length < long then self~wrong("GSIMG", "the length must be" row * h)
  e = self~pel(self~place(x, y))
  do i = 0 to h - 1 while e[2] - i >= 0
    bits = a[5]~substr(i * row + 1, row)~c2x~x2b~left(w)~left(min(w, self~WIDTH - e[1]))
    if bits~pos("1") = 0 then iterate
    d = self~item("SCAN"); d["X"] = e[1]; d["Y"] = e[2] - i; d["BITS"] = bits
  end
