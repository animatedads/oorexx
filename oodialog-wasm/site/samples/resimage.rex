/* Demo page sample (the same program as tests/res/t36_resimage): ResourceImage.  Pictures from a real binary: images.dll, made by llvm-rc and lld-link
   from images.rc (a 24-bit bitmap, an 8-bit bitmap with a colour table, an icon of two sizes,
   a cursor).  The reader is oorexx_win_resources; the one message this test adds to it,
   resourceData, is the contract of oodWeb.cls ("ResourceImage").
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2), 2026-12-03. */
.oodn~resourceProvider = .Reader~new
ri = .ResourceImage~new("res\images.dll")
say "module null" ri~isNull "error" ri~systemErrorCode
gone = .ResourceImage~new("nothere.dll")
say "missing file null" gone~isNull "error" gone~systemErrorCode
dlg = .Show~new
dlg~ri = ri
dlg~execute("SHOWTOP")
say "release" ri~release "null" ri~isNull
signal on syntax
ri~getImage(101)
say "FAIL: no error after release"
return 1
syntax:
  say "after release:" condition("O")~message
  return 0

::requires "ooDialog.cls"
::requires "WinResources.cls"

::class Reader subclass WinResourceProvider
::method resourceData
  use strict arg library, type, id
  entry = self~resources(library)~find(type, id)
  if entry == .nil then return .nil
  return entry~data

::class Show subclass UserDialog
::attribute ri
::method init
  forward class (super) continue
  self~create(30, 30, 220, 120, "Resource images")
::method defineDialog
  self~createStaticImage(10, 10, 10, 40, 20, "BITMAP")
  self~createStaticImage(11, 60, 10, 32, 32, "ICON")
  self~createStaticImage(12, 100, 10, 16, 16, "ICON")
  self~createStaticImage(13, 130, 10, 32, 32, "ICON")
  self~createStaticImage(14, 170, 10, 32, 32, "ICON")
  self~createListView(15, 10, 50, 120, 40, "REPORT")
  self~createStaticText(16, 10, 95, 120, 10, , "")
  self~createPushButton(IDCANCEL, 160, 100, 50, 14, , "Close")
::method initDialog
  ri = self~ri
  pic = ri~getImage(101)
  strip = ri~getImage(102, .Image~toID("IMAGE_BITMAP"))
  icon = ri~getImage(201, .Image~toID("IMAGE_ICON"))
  small = ri~getImage(201, .Image~toID("IMAGE_ICON"), .Size~new(16, 16))
  cursor = ri~getImage(301, .Image~toID("IMAGE_CURSOR"))
  say "images null" pic~isNull strip~isNull icon~isNull small~isNull cursor~isNull "error" ri~systemErrorCode
  none = ri~getImage(999)
  say "no such id null" none~isNull "error" ri~systemErrorCode
  say "icon as bitmap null" ri~getImage(201)~isNull
  both = ri~getImages(.array~of(101, 102, 999))
  say "getImages" both~items both[1]~isNull both[2]~isNull both[3]~isNull
  say "same picture, same handle" (pic~handle == both[1]~handle)
  own = .ResourceImage~new(self)
  old = .ResourceImage~new("ooDialog.dll", self)
  say "ooDialog.dll" own~isNull own~getImage(14, 1)~isNull old~getImage(.constDir["IDI_DLG_OOREXX"], 1)~isNull own~getImage(14)~isNull
  self~newStatic(10)~setImage(pic)
  self~newStatic(11)~setIcon(icon)
  self~newStatic(12)~setIcon(small)
  self~newStatic(13)~setImage(cursor)
  self~newStatic(14)~setIcon(own~getImage(14, 1))
  list = self~newListView(15)
  images = .ImageList~create(.Size~new(16, 16), .Image~toID("ILC_COLOR8"), 2, 0)
  say "strip added at" images~add(strip) "count" images~getCount
  list~setImageList(images, "SMALL")
  list~insertColumn(0, "Name", 60)
  list~addRow( , 0, "green")
  list~addRow( , 1, "yellow")
  self~newStatic(16)~setText("set")
