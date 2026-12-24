/* t53: winsystm.cls's WindowsClipboard on Linux (v0.30.0).  Eighteen upstream samples require
   winsystm.cls; most use only WindowsClipboard (the userGuide exercises, ooRexxTry, stopWatch).
   The class here is the renderer's, on the system clipboard: copy, paste, isDataAvailable,
   empty, makeArray, with rxwinsys's return values; text is UTF-8.  The edit's WM_COPY and
   WM_PASTE go through the same clipboard, so text passes both ways.  The classes that drive
   Windows itself raise Error 98.900 when made.  The file is required as winSystm.cls, as
   stopWatch.rex does: ooRexx on Linux finds it whatever the case.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-22. */
d = .ClipDlg~new
d~execute("SHOWTOP")
say "t53 ended"
return 0
::requires "ooDialog.cls"
::requires "winSystm.cls"
::class ClipDlg subclass UserDialog
::method init
  forward class (super) continue
  self~create(10, 10, 220, 80, "Clipboard")
::method defineDialog
  self~createEdit(100, 5, 5, 200, 12, "AUTOSCROLLH")
  self~createStaticText(102, 5, 25, 200, 12, "", "waiting")
  self~createPushButton(110, 5, 45, 50, 14, "", "Check", "check")
  self~createPushButton(IDCANCEL, 155, 45, 50, 14, "DEFAULT", "Close")
::method check unguarded
  cb = .WindowsClipboard~new
  e = self~newEdit(100)
  text = "Grüße" "x"~copies(3)
  say "copy" cb~copy(text) "available" cb~isDataAvailable "paste [" || cb~paste || "]" "same" (cb~paste == text)
  say "utf8 copy" cb~copy("one", "UTF8") "paste [" || cb~paste("65001") || "]"
  say "makeArray" cb~copy("a" || "0a"x || "b")~string cb~makeArray~items cb~makeArray[2]
  e~setText("")
  cb~copy("into the edit")
  e~sendWinIntMsg(770, 0, 0)                                -- WM_PASTE
  say "edit pasted [" || e~getText || "]"
  e~setText("from the edit")
  e~sendWinIntMsg(177, 0, -1)                               -- EM_SETSEL all
  e~sendWinIntMsg(769, 0, 0)                                -- WM_COPY
  say "edit copied [" || cb~paste || "]"
  say "empty" cb~empty "available" cb~isDataAvailable "paste [" || cb~paste || "]" "locale [" || cb~locale || "]" "initCode" cb~initCode
  signal on syntax name cp
  cb~copy("x", "1252")
  say "code page 1252 accepted"
  signal r
cp:
  say "code page 1252:" condition("O")~code
r:
  signal on syntax name rg
  .WindowsRegistry~new
  say "registry made"
  signal done
rg:
  say "registry:" condition("O")~code condition("O")~message
done:
  self~newStatic(102)~setText("checked")
