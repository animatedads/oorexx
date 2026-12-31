/* t60: three option words the page honours and this renderer did not (v0.42.0; OPTIONS_AUDIT.md): SORT on a
   drop-down and a list box (case apart); UPPER and LOWER on a multi-line edit; CENTER and RIGHT on one.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Sonnet 5.6), 2026-12-31. */
d = .OptDlg~new
ret = d~execute("SHOWTOP")
say "t60 ended" ret
return 0
::requires "ooDialog.cls"
::class OptDlg subclass UserDialog
::method init
  forward class (super) continue
  self~noAutoDetection
  self~create(10, 10, 120, 175, "Options")
::method defineDialog
  self~createEdit(100, 5, 5, 110, 25, "MULTILINE UPPER")
  self~createEdit(101, 5, 32, 110, 25, "MULTILINE LOWER")
  self~createEdit(102, 5, 59, 110, 25, "MULTILINE CENTER")
  self~createEdit(103, 5, 86, 110, 25, "MULTILINE RIGHT")
  self~createComboBox(104, 5, 115, 110, 60, "LIST SORT")
  self~createListBox(105, 5, 130, 110, 24, "SORT")
  self~createPushButton(IDOK, 35, 158, 50, 14, "DEFAULT", "OK")
::method initDialog
  self~newEdit(100)~setText("Set")
  say "setText keeps its case:" self~newEdit(100)~getText
  self~newEdit(100)~setText("")
  self~newEdit(102)~setText("middle")
  self~newEdit(103)~setText("right")
  call fill self~newComboBox(104), "combo"
  call fill self~newListBox(105), "list"
  return
fill: procedure
  use arg c, name
  places = ""
  do w over .array~of("pear", "apple", "Mango", "apple")
    places = places c~add(w)
  end
  say name "places" places~strip
  say name "items" c~getText(1) c~getText(2) c~getText(3) c~getText(4)
  return
::method ok
  say "upper" self~newEdit(100)~getText
  say "lower" self~newEdit(101)~getText
  forward class (super)
