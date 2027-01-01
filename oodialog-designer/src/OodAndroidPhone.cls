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

/* OodAndroidPhone.cls -- the emulated phone's window (the model is
   OodPhoneModel.cls): the screen painted, the finger's work found, the
   phone turned, its keyboard, its sizes.
   Design: docs/ANDROID.md.  Architecture: Tom Dyer.  Code: Claude (Fable 5.2). */
::routine oodPhoneShow public
  d = .OodPhoneDlg~new
  .local["OOD.RUN.DIALOG"] = d             -- (the studio's Stop ends it)
  d~execute("SHOWTOP")
::routine oodPhoneStart public            -- the window on a thread of its own: the program's loop goes on (the wire)
  d = .OodPhoneDlg~new
  .local["OOD.RUN.DIALOG"] = d
  .local["OOD.PHONE.DIALOG"] = d
  d~start("execute", "SHOWTOP")
  return d
::routine oodPhoneEnd public              -- the window away, if it is there
  d = .local["OOD.PHONE.DIALOG"]
  .local~remove("OOD.PHONE.DIALOG")
  if d == .nil then return
  signal on syntax name gone
  d~endNow
gone:
  return
::routine oodPhoneChoose public           -- one of a list: its number, 0 for none
  use strict arg title, items
  d = .OodPhoneChoice~new(title, items)
  if d~execute("SHOWTOP") \= 1 then return 0
  return d~chosen
::routine oodPhoneLine public             -- a line of text asked for: .nil when it was not given
  use strict arg title, text
  d = .OodPhoneChoice~new(title, .nil, text)
  if d~execute("SHOWTOP") \= 1 then return .nil
  return d~line
::routine oodPhoneAsk public
  use strict arg title, text, buttons
  d = .OodPhoneBox~new(title, text, buttons)
  d~execute("SHOWTOP")
  return d~pressed
::routine oodPhonePick public
  f = fileNameDialog("", , "All files"'0'x"*.*"'0'x, "LOAD")
  if f == 0 then return ""
  return f

/* ---- the window ---- */
::class OodPhoneDlg public subclass UserDialog inherit OodSurfaceHost
::method init
  expose scale
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  parse value .DlgUtil~getSystemMetrics(1) with screenH .
  if \screenH~dataType("W") then screenH = 800
  if screenH < 300 then screenH = 800
  scale = min(1, max(0.4, (screenH - 150) / 915))   -- the tallest phone offered fits the screen
  given = value("OOD_PHONE_SCALE", , "ENVIRONMENT")   -- (a person's own choice, and the tests')
  if given~dataType("N") then if given >= 0.3 & given <= 3 then scale = given
  self~create(20, 10, 300, 200, "Android (emulated)", "THICKFRAME")
::method defineDialog
  self~defineSurface(100, 2, 2, 100, 100, "phone", 101)
  self~createPushButton(110, 2, 110, 46, 14, "", "&Turn", "onTurn")
  self~createPushButton(111, 50, 110, 56, 14, "", "&Keyboard", "onKeyboard")
  self~createComboBox(112, 110, 110, 86, 80, "LIST VSCROLL")
  self~createPushButton(113, 250, 110, 40, 14, "", "&Back", "onBack")   -- (v0.100) the phone's Back key
  self~createPushButton(IDCANCEL, 200, 110, 46, 14, "", "Close")
::method sizes private
  return .array~of("360 640 small phone", "360 760 phone", "412 915 large phone", "600 960 small tablet", "800 1280 tablet")
::method initDialog
  expose phone scale
  phone = .OodPhoneScreen~new(scale, self)
  self~attachSurface(100, phone, 101)
  .OodPhone~screen = phone
  cb = self~newComboBox(112)
  at = 1
  do s over self~sizes
    cb~add(s~word(1) "x" s~word(2) s~subWord(3))
    if s~word(1) = min(.OodPhone~width, .OodPhone~height) & s~word(2) = max(.OodPhone~width, .OodPhone~height) then at = cb~items
  end
  cb~selectIndex(at)
  self~connectComboBoxEvent(112, "SELCHANGE", "onSize")
  self~fit
  phone~link~focus
::method fit unguarded private            -- the window round the phone
  expose scale phone
  w = trunc(.OodPhone~width * scale); h = trunc(.OodPhone~height * scale)
  s = self~newPushButton(100); s~moveTo(6, 6); s~resizeTo(w, h)
  x = 6
  do id over .array~of(113, 110, 111, 112, IDCANCEL)
    c = self~newPushButton(id)
    if id = 112 then c = self~newComboBox(id)
    c~moveTo(x, h + 12); x += c~getRealSize~width + 4
  end
  r = self~clientRect; z = self~getRealSize
  fw = z~width - r~right; fh = z~height - r~bottom     -- the frame
  if fw < 0 | fh < 0 then do; fw = 0; fh = 0; end      -- (v0.100: Qt6, before the window shows: a client area larger than the window; there the size is the client's)
  self~resizeTo(max(w + 12, x + 4) + fw, h + 48 + fh)
  phone~redraw
::method onTurn unguarded
  .OodPhone~turn
  self~fit
  return 0
::method onBack unguarded                 -- the program's own when it asked for it; else Android's, which leaves the program
  expose phone
  if .OodPhone~backWanted == .true then do; .OodPhone~fire(.nil, "back", ""); phone~redraw; end
  else self~cancel
  return 0
::method onKeyboard unguarded
  .OodPhone~keyboard(\.OodPhone~keyboardUp)
  return 0
::method onSize unguarded
  i = self~newComboBox(112)~selectedIndex
  if i < 1 then return 0
  s = self~sizes[i]
  if .OodPhone~width > .OodPhone~height then .OodPhone~turn(s~word(2), s~word(1))
  else .OodPhone~turn(s~word(1), s~word(2))
  self~fit
  return 0
::method endIfStopped unguarded           -- (the screen asks after every event)
  if .OodPhone~stopped then self~cancel:super
::method cancel unguarded
  .OodPhone~stop
  .OodPhone~closed = .true
  .OodPhone~screen = .nil
  return self~cancel:super
::method endNow unguarded                 -- (the program has ended: no person closed it)
  .OodPhone~screen = .nil
  return self~cancel:super
::method ok unguarded                     -- Enter is a key of the phone's, not the window's end
  return 0

/* the phone's screen: every view painted, the finger's work found */
::class OodPhoneScreen public subclass OodSurfaceControl
::method init unguarded
  expose scale down dragging dropOf dlg
  use strict arg scale = 1, dlg = .nil
  self~init:super
  down = .nil; dragging = .false; dropOf = .nil
::method showsFocus unguarded
  return .false
::method redraw unguarded                 -- now: the window may be up while an event of another window is still being handled, and that would keep every paint back
  if self~link \== .nil then self~link~redrawNow
::method colour private unguarded         -- "#rrggbb" (or "#aarrggbb") as ooDialog's number; else the default
  use strict arg text, default
  if text~left(1) \== "#" then return default
  h = text~substr(2)
  if h~length = 8 then h = h~substr(3)
  if h~length \= 6 | \h~dataType("X") then return default
  return .OodGfx~rgb(h~left(2)~x2d, h~substr(3, 2)~x2d, h~right(2)~x2d)
::method fontOf private unguarded         -- a font for a size in sp, made once
  expose scale
  use strict arg g, size, bold = .false, mono = .false
  px = max(6, format(size * scale * 0.75, , 0))   -- (sp to points)
  key = "P"px || bold || mono
  if \g~cache~fontSpecs~hasIndex(key) then do
    name = "MS Shell Dlg"; if mono then name = "Courier New"
    g~cache~defineFont(key, name, px, bold)
  end
  return key
::method top private unguarded            -- where the root starts on the screen, in dp
  return .OodPhone~barsHeight
::method paint unguarded
  expose scale dropOf
  use strict arg g, w, h
  A = .OodPhone; s = scale
  g~fill(0, 0, w, h, self~colour(A~rootBack, .OodGfx~rgb(250, 250, 250)))
  g~fill(0, 0, w, 24 * s, .OodGfx~rgb(28, 33, 38))                       -- the status bar
  g~text(8 * s, 5 * s, "12:00", .OodGfx~rgb(255, 255, 255), self~fontOf(g, 12))
  g~fill(0, 24 * s, w, 48 * s, .OodGfx~rgb(38, 50, 56))                   -- the app's bar
  g~textIn(A~titleText, 16 * s, 24 * s, w - 64 * s, 48 * s, .OodGfx~rgb(255, 255, 255), "LEFT", self~fontOf(g, 18))
  if A~menuItems~items > 0 then do i = 0 to 2          -- the three dots: the program's own menu
    g~fill(w - 26 * s, (24 + 15 + i * 7) * s, 4 * s, 4 * s, .OodGfx~rgb(255, 255, 255))
  end
  do v over A~views
    if v~isVisible then self~paintView(g, v)
  end
  if dropOf \== .nil then self~paintDrop(g, dropOf)
  if A~keyboardUp then do                                                 -- the keyboard's picture
    kh = A~keyboardHeight * s; ky = h - kh
    g~fill(0, ky, w, kh, .OodGfx~rgb(214, 217, 222))
    rows = .array~of("q w e r t y u i o p", "a s d f g h j k l", "z x c v b n m")
    do r = 1 to 3
      keys = rows[r]~makeArray(" "); kw = w / 10.4
      x0 = (w - keys~items * kw) / 2
      do k = 1 to keys~items
        g~box(x0 + (k - 1) * kw + 2, ky + 8 + (r - 1) * kh / 4.3, kw - 4, kh / 4.3 - 6, .OodGfx~rgb(255, 255, 255), .OodGfx~rgb(190, 190, 190))
        g~textIn(keys[k], x0 + (k - 1) * kw + 2, ky + 8 + (r - 1) * kh / 4.3, kw - 4, kh / 4.3 - 6, 0, "CENTRE", self~fontOf(g, 14))
      end
    end
    g~box(w * 0.25, ky + 8 + 3 * kh / 4.3, w * 0.5, kh / 4.3 - 6, .OodGfx~rgb(255, 255, 255), .OodGfx~rgb(190, 190, 190))
  end
  if A~toastText \== "" then do
    f = self~fontOf(g, 14); z = g~textSize(A~toastText, f)
    tw = min(w - 24, z[1] + 32 * s); ty = h - 90 * s
    if A~keyboardUp then ty = h - A~keyboardHeight * s - 60 * s
    g~box((w - tw) / 2, ty, tw, 40 * s, .OodGfx~rgb(50, 50, 50), .OodGfx~rgb(50, 50, 50))
    g~textIn(A~toastText, (w - tw) / 2 + 8, ty, tw - 16, 40 * s, .OodGfx~rgb(255, 255, 255), "CENTRE", f)
  end
::method box private unguarded            -- a view's rectangle on the surface: .array~of(x, y, w, h) in pixels
  expose scale
  use strict arg v
  o = v~origin; r = v~rect
  return .array~of(o[1] * scale, (o[2] + self~top) * scale, r[3] * scale, r[4] * scale)
::method paintView private unguarded
  expose scale down
  use strict arg g, v
  b = self~box(v); x = b[1]; y = b[2]; w = b[3]; h = b[4]; s = scale
  if w <= 0 | h <= 0 then return
  black = .OodGfx~rgb(33, 33, 33); grey = .OodGfx~rgb(150, 150, 150); accent = .OodGfx~rgb(0, 121, 107)
  if \v~isEnabled then do; black = grey; accent = .OodGfx~rgb(180, 200, 197); end
  fg = self~colour(v~fore, black)
  f = self~fontOf(g, v~fontSize, v~bold, v~mono)
  if v~back \== "" then g~fill(x, y, w, h, self~colour(v~back, .OodGfx~rgb(255, 255, 255)))
  select case v~kind
    when "label" then do
      lines = v~text~makeArray("0a"x); lh = g~textSize("Xg", f)[2]
      do i = 1 to lines~items
        t = g~fitText(lines[i], w, f); tx = x
        if v~across == "center" then tx = x + (w - g~textSize(t, f)[1]) / 2
        if v~across == "right" then tx = x + w - g~textSize(t, f)[1]
        g~text(tx, y + (i - 1) * lh + 2, t, fg, f)
      end
    end
    when "table" then do
      g~box(x, y, w, h, .OodGfx~rgb(255, 255, 255), .OodGfx~rgb(220, 220, 220))
      rh = v~rowHeight * s; hf = self~fontOf(g, 13, .true); rf = self~fontOf(g, max(11, v~rowSize + (v~rowSize = 0) * 14))
      cx = x
      g~fill(x + 1, y + 1, w - 2, rh - 1, .OodGfx~rgb(236, 239, 241))
      do c = 1 to v~titles~items
        cw = v~widths[c] * s
        if cx - x < w then g~textIn(v~titles[c], cx + 8 * s, y, min(cw, x + w - cx) - 10 * s, rh, black, "LEFT", hf)
        cx += cw
      end
      do i = 1 to v~rowList~items
        ry = y + i * rh
        if ry + rh > y + h + 1 then leave
        if i = v~selected then g~fill(x + 1, ry + 1, w - 2, rh - 1, .OodGfx~rgb(204, 232, 228))
        cx = x
        do c = 1 to v~titles~items
          cw = v~widths[c] * s
          cell = v~rowList[i][c]; if cell == .nil then cell = ""
          if cx - x < w then g~textIn(cell, cx + 8 * s, ry, min(cw, x + w - cx) - 10 * s, rh, fg, "LEFT", rf)
          cx += cw
        end
        g~fill(x + 1, ry + rh, w - 2, 1, .OodGfx~rgb(235, 235, 235))
      end
    end
    when "button" then do
      face = accent; if down == v then face = .OodGfx~rgb(0, 90, 80)
      if v~back \== "" then face = self~colour(v~back, face)
      g~box(x, y + 4 * s, w, h - 8 * s, face, face)
      g~textIn(v~text~upper, x + 4, y, w - 8, h, self~colour(v~fore, .OodGfx~rgb(255, 255, 255)), "CENTRE", self~fontOf(g, min(v~fontSize, max(8, v~rect[4] * 0.45)), .true))
    end
    when "edit", "memo" then do
      has = (.OodPhone~focused == v)
      t = v~text; c = fg
      if t == "" & \has then do; t = v~hintText; c = grey; end
      if v~kind == "memo" then do
        g~box(x, y, w, h, .OodGfx~rgb(255, 255, 255), grey)
        lines = t~makeArray("0a"x); lh = g~textSize("Xg", f)[2]
        do i = 1 to lines~items; g~text(x + 4, y + 4 + (i - 1) * lh, g~fitText(lines[i], w - 8, f), c, f); end
        if has then do
          last = ""; if lines~items > 0 then last = lines[lines~items]
          if t~right(1) == "0a"x then do; last = ""; n = lines~items; end; else n = max(0, lines~items - 1)
          cx = x + 5 + g~textSize(last"|", f)[1] - g~textSize("|", f)[1]
          g~fill(cx, y + 4 + n * lh, 2, lh, accent)
        end
      end
      else do
        g~textIn(t, x + 4, y, w - 8, h - 4 * s, c, "LEFT", f)
        if has then do
          cx = x + 5; if t \== "" then cx = x + 5 + min(w - 10, g~textSize(t, f)[1])
          g~fill(cx, y + h * 0.25, 2, h * 0.5, accent)
        end
        line = grey; th = 1; if has then do; line = accent; th = 2; end
        g~fill(x, y + h - 6 * s, w, th, line)
      end
    end
    when "check", "radio" then do
      z = 20 * s; by = y + (h - z) / 2
      if v~kind == "check" then do
        if v~checked then do; g~box(x + 2, by, z, z, accent, accent); g~line(x + 2 + z * 0.2, by + z * 0.5, x + 2 + z * 0.42, by + z * 0.72, .OodGfx~rgb(255, 255, 255), 2); g~line(x + 2 + z * 0.42, by + z * 0.72, x + 2 + z * 0.8, by + z * 0.25, .OodGfx~rgb(255, 255, 255), 2); end
        else g~box(x + 2, by, z, z, .OodGfx~rgb(255, 255, 255), grey)
      end
      else do
        g~ellipse(x + 2, by, z, z, .OodGfx~rgb(255, 255, 255), accent)
        if v~checked then g~ellipse(x + 2 + z * 0.25, by + z * 0.25, z * 0.5, z * 0.5, accent, accent)
      end
      g~textIn(v~text, x + z + 12 * s, y, w - z - 12 * s, h, fg, "LEFT", f)
    end
    when "list" then do
      g~box(x, y, w, h, .OodGfx~rgb(255, 255, 255), .OodGfx~rgb(220, 220, 220))
      rh = v~rowHeight * s
      if v~rowSize > 0 then f = self~fontOf(g, v~rowSize)
      do i = 1 to v~itemList~items
        ry = y + (i - 1) * rh
        if ry + rh > y + h + 1 then leave
        if i = v~selected then g~fill(x + 1, ry + 1, w - 2, rh - 1, .OodGfx~rgb(204, 232, 228))
        g~textIn(v~itemList[i], x + 12 * s, ry, w - 20 * s, rh, fg, "LEFT", f)
        g~fill(x + 1, ry + rh, w - 2, 1, .OodGfx~rgb(235, 235, 235))
      end
    end
    when "combo" then do
      t = ""; if v~selected > 0 & v~selected <= v~itemList~items then t = v~itemList[v~selected]
      g~textIn(t, x + 4, y, w - 28 * s, h - 4 * s, fg, "LEFT", f)
      g~textIn("v", x + w - 24 * s, y, 20 * s, h - 4 * s, grey, "CENTRE", self~fontOf(g, 12))
      g~fill(x, y + h - 6 * s, w, 1, grey)
    end
    when "progress", "slider" then do
      my = y + h / 2; share = 0
      if v~maxValue > 0 then share = max(0, min(1, v~value / v~maxValue))
      g~fill(x, my - 2 * s, w, 4 * s, .OodGfx~rgb(200, 220, 217))
      g~fill(x, my - 2 * s, w * share, 4 * s, accent)
      if v~kind == "slider" then g~ellipse(x + (w - 16 * s) * share, my - 8 * s, 16 * s, 16 * s, accent, accent)
    end
    when "image" then do
      g~box(x, y, w, h, .OodGfx~rgb(236, 239, 241), grey)
      g~textIn(filespec("name", v~imagePath), x + 4, y, w - 8, h, grey, "CENTRE", self~fontOf(g, 12))
    end
    when "panel", "scroll" then if v~back == "" & \(v~parent == .nil & v~rect[3] >= .OodPhone~width) then g~frame(x, y, w, h, .OodGfx~rgb(225, 225, 225))
    when "canvas" then self~paintCanvas(g, v, x, y, w, h)
    otherwise nop
  end
::method paintCanvas private unguarded    -- its commands, as android.cls says them
  expose scale
  use strict arg g, v, x, y, w, h
  s = scale; c = 0; wd = 1; size = 14
  if v~back == "" then g~fill(x, y, w, h, .OodGfx~rgb(255, 255, 255))
  do cmd over v~commands
    parse var cmd op rest
    select case op~upper
      when "C" then c = self~colour(rest~strip, 0)
      when "W" then wd = max(1, format(rest~word(1) * s, , 0))
      when "S" then size = rest~word(1)
      when "X" then g~fill(x, y, w, h, c)
      when "L" then g~line(x + rest~word(1) * s, y + rest~word(2) * s, x + rest~word(3) * s, y + rest~word(4) * s, c, wd)
      when "P" then do i = 1 to rest~words - 3 by 2
        g~line(x + rest~word(i) * s, y + rest~word(i + 1) * s, x + rest~word(i + 2) * s, y + rest~word(i + 3) * s, c, wd)
      end
      when "R" then g~frame(x + rest~word(1) * s, y + rest~word(2) * s, rest~word(3) * s, rest~word(4) * s, c, wd)
      when "F" then g~fill(x + rest~word(1) * s, y + rest~word(2) * s, rest~word(3) * s, rest~word(4) * s, c)
      when "O" then g~ellipse(x + rest~word(1) * s, y + rest~word(2) * s, rest~word(3) * s, rest~word(4) * s, .OodGfx~rgb(255, 255, 255), c)
      when "E" then g~ellipse(x + rest~word(1) * s, y + rest~word(2) * s, rest~word(3) * s, rest~word(4) * s, c, c)
      when "T" then g~text(x + rest~word(1) * s, y + rest~word(2) * s, rest~subWord(3), c, self~fontOf(g, size))
      otherwise nop
    end
  end
::method paintDrop private unguarded      -- a combo's list, open
  expose scale
  use strict arg g, v
  b = self~dropBox(v); rh = 44 * scale
  g~box(b[1], b[2], b[3], b[4], .OodGfx~rgb(255, 255, 255), .OodGfx~rgb(150, 150, 150))
  do i = 1 to v~itemList~items
    g~textIn(v~itemList[i], b[1] + 12 * scale, b[2] + (i - 1) * rh, b[3] - 24 * scale, rh, 0, "LEFT", self~fontOf(g, v~fontSize))
  end
::method dropBox private unguarded
  expose scale
  use strict arg v
  b = self~box(v)
  h = v~itemList~items * 44 * scale
  y = b[2] + b[4]
  z = self~link~size
  if y + h > z[2] then y = max(0, z[2] - h)
  return .array~of(b[1], y, b[3], h)
::method viewAt private unguarded         -- the view on top at a point of the surface, or .nil
  use strict arg x, y
  hit = .nil
  do v over .OodPhone~views
    if \v~isVisible then iterate
    if v~kind == "panel" | v~kind == "scroll" then if v~handlerFor("click") == .nil then iterate
    b = self~box(v)
    if x >= b[1] & x < b[1] + b[3] & y >= b[2] & y < b[2] + b[4] then hit = v
  end
  return hit
::method done private unguarded           -- after an event: shown, and the window ends if the program said stop
  expose dlg
  self~redraw
  if .OodPhone~stopped & .OodPhone~wire == .nil then if dlg \== .nil then do
    .OodPhone~screen = .nil
    dlg~endIfStopped
  end
::method mouseDown unguarded
  expose down dropOf scale
  use strict arg x, y, keys = ""
  A = .OodPhone
  A~toastText = ""
  if dropOf \== .nil then do              -- an open combo: its item, or closed
    b = self~dropBox(dropOf); v = dropOf; dropOf = .nil
    if x >= b[1] & x < b[1] + b[3] & y >= b[2] & y < b[2] + b[4] then A~choose(v, trunc((y - b[2]) / (44 * scale)) + 1)
    self~done
    return
  end
  if A~keyboardUp then if y >= self~link~size[2] - A~keyboardHeight * scale then return   -- (the keyboard's picture: the real keys type)
  if y < A~barsHeight * scale then do     -- the app's bar: its three dots
    if A~menuItems~items > 0 & x > self~link~size[1] - 48 * scale then do
      n = oodPhoneChoose(A~titleText, A~menuItems)
      if n > 0 then A~menuChosen(n)
      self~done
    end
    return
  end
  v = self~viewAt(x, y)
  down = v
  if v == .nil then do
    if A~focused \== .nil then do; A~focused = .nil; A~keyboard(.false); end
    self~redraw
    return
  end
  if \v~isEnabled then do; down = .nil; return; end
  self~link~capture
  b = self~box(v)
  select case v~kind
    when "slider" then A~slide(v, format((x - b[1]) / max(1, b[3]) * v~maxValue, , 0))
    when "canvas" then A~touch(v, "down" trunc((x - b[1]) / scale) trunc((y - b[2]) / scale))
    when "list" then do
      n = trunc((y - b[2]) / (v~rowHeight * scale)) + 1
      if n <= v~itemList~items then A~choose(v, n)
    end
    when "table" then do
      n = trunc((y - b[2]) / (v~rowHeight * scale))
      if n >= 1 & n <= v~rowList~items then A~choose(v, n)
    end
    otherwise nop
  end
  if v~kind \== "edit" & v~kind \== "memo" then if A~focused \== .nil then do; A~focused = .nil; A~keyboard(.false); end
  self~redraw
::method mouseMove unguarded
  expose down scale
  use strict arg x, y, keys = "", isDown = .false
  v = down                                -- (its own: the release may come while this is at work)
  if v == .nil | \isDown then return
  b = self~box(v)
  if v~kind == "slider" then .OodPhone~slide(v, format((x - b[1]) / max(1, b[3]) * v~maxValue, , 0))
  if v~kind == "canvas" then do; .OodPhone~touch(v, "move" trunc((x - b[1]) / scale) trunc((y - b[2]) / scale)); self~redraw; end
::method mouseUp unguarded
  expose down dropOf scale
  use strict arg x = 0, y = 0, keys = ""
  v = down; down = .nil
  if self~link \== .nil then self~link~release
  if v == .nil then return
  b = self~box(v)
  inside = x >= b[1] & x < b[1] + b[3] & y >= b[2] & y < b[2] + b[4]
  select case v~kind
    when "canvas" then .OodPhone~touch(v, "up" trunc((x - b[1]) / scale) trunc((y - b[2]) / scale))
    when "combo" then if inside & v~itemList~items > 0 then dropOf = v
    when "slider", "list", "table" then nop
    otherwise if inside then .OodPhone~tap(v)
  end
  if v~kind == "edit" | v~kind == "memo" then self~link~focus
  self~done
::method key unguarded                    -- the real keyboard types into the view that has the keys
  use strict arg code, shift = .false, control = .false, alt = .false
  v = .OodPhone~focused
  if v == .nil then return .false
  if code = 8 then do; .OodPhone~type("08"x); return .true; end
  if code = 13 then do
    if v~kind == "memo" then .OodPhone~type("0a"x)
    else do; .OodPhone~focused = .nil; .OodPhone~keyboard(.false); end
    self~done
    return .true
  end
  return .false
::method typed unguarded
  use strict arg text
  text = text~changeStr("0d"x, "")~changeStr("0a"x, "")
  if text \== "" then do; .OodPhone~type(text); self~done; end

/* one of a list, or a line of text */
::class OodPhoneChoice subclass UserDialog
::attribute chosen get
::attribute line get
::method init
  expose items line chosen
  use strict arg title, items, line = ""
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  chosen = 0
  self~create(40, 40, 150, 130, title, "CENTER")
::method defineDialog
  expose items
  if items == .nil then self~createEdit(100, 6, 6, 138, 12, "AUTOSCROLLH")
  else self~createListBox(100, 6, 6, 138, 100, "VSCROLL NOTIFY")
  self~createPushButton(IDOK, 22, 111, 58, 14, "DEFAULT", "OK")
  self~createPushButton(IDCANCEL, 84, 111, 58, 14, "", "Cancel")
::method initDialog
  expose items line
  if items == .nil then do; self~newEdit(100)~setText(line); return; end
  lb = self~newListBox(100)
  do i over items; lb~add(i); end
  lb~selectIndex(1)
  self~connectListBoxEvent(100, "DBLCLK", "ok")
::method ok unguarded
  expose items line chosen
  if items == .nil then line = self~newEdit(100)~getText~strip
  else chosen = self~newListBox(100)~selectedIndex
  return self~ok:super

/* a box with two or three buttons */
::class OodPhoneBox subclass UserDialog
::attribute pressed get
::method init
  expose text buttons pressed
  use strict arg title, text, buttons
  forward class (super) arguments (.array~new) continue
  pressed = 0
  if title == "" then title = .OodPhone~titleText
  self~create(40, 40, 200, 70, title, "CENTER")
::method defineDialog
  expose text buttons
  if buttons[1] == "" then buttons[1] = "OK"
  self~createStaticText(-1, 8, 8, 184, 34, "", text)
  x = 8
  do i = 1 to 3
    if buttons[i] == "" then iterate
    self~createPushButton(100 + i, x, 50, 58, 14, "", buttons[i], "onPress")
    x += 62
  end
::method onPress unguarded
  expose pressed
  use arg id
  pressed = id // 65536 - 100
  return self~ok:super

::requires "ooDialog.cls"
::requires "OodSurface.cls"
::requires "OodSurfaceDlg.cls"
::requires "OodPhoneModel.cls"
