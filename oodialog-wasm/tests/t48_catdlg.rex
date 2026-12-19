/* t48: the CategoryDialog (deprecated upstream, ported in v0.40.0).  Three
   pages chosen by radio buttons, in the WIZARD style: a page's controls, the
   data attributes of controls on two pages, a page's event method, the
   getXxxDataPage and setXxxDataPage methods, newEdit with a page number,
   sendMessageToCategoryControl, and Ok handing the pages' data back.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .Cats~new( , , , , "WIZARD", "Name Address Options")
d~create(10, 10, 260, 150, "Category test")
d~person = "Ada"; d~town = "Paisley"     -- the attributes are made by create; execute puts them in the controls
rc = d~execute("SHOWTOP")
say "t48 rc" rc "person" d~person "town" d~town "fast" d~fast
-- the DROPDOWN style: a combo box chooses the page; data through a stem
data.401 = 1
e = .Drop~new(data., , , , "DROPDOWN", "One Two")
e~create(10, 10, 220, 110, "Dropdown test")
rc = e~execute("SHOWTOP")
say "t48 drop rc" rc "edit" data.501 "check" data.401
-- the deprecated PropertySheet: a CategoryDialog whose pages are chosen by a tab control
f = .Sheet~new( , "First Second", 6, 6)
f~create(10, 10, 220, 130, "Sheet test")
f~colour = "red"
rc = f~execute("SHOWTOP")
say "t48 sheet rc" rc "colour" f~colour "size" f~size
::requires "ooDialog.cls"

::class Cats subclass CategoryDialog
::method name     -- page 1
  self~createStaticText(-1, 5, 6, 40, 10, , "Name:")
  self~createEdit(201, 50, 5, 120, 12, , "PERSON")
  self~createPushButton(202, 50, 22, 60, 14, , "Shout", "onShout")
::method address  -- page 2
  self~createStaticText(-1, 5, 6, 40, 10, , "Town:")
  self~createEdit(301, 50, 5, 120, 12, , "TOWN")
::method options  -- page 3
  self~createCheckBox(401, 5, 5, 100, 12, , "Fast", "FAST")
::method initOptions
  say "t48 init options, page" self~currentCategory
::method onShout unguarded
  text = self~getEditDataPage(201, 1)
  self~setEditDataPage(201, text~upper, 1)
  e = self~newEdit(301, 2)
  say "t48 shout" text~upper "page" self~currentCategory "page 2 edit" e~getText
  say "t48 lines" self~sendMessageToCategoryControl(201, "0x00BA", 0, 0, 1)   -- EM_GETLINECOUNT
::method pageHasChanged unguarded
  use arg old, new
  say "t48 page" old "->" new

::class Drop subclass CategoryDialog
::method one
  self~createCheckBox(401, 5, 5, 100, 12, , "Check one")
::method two
  self~createEdit(501, 5, 5, 100, 12)
::method initTwo
  say "t48 drop page" self~currentCategory "selected" self~getSelectedPage
::method pageHasChanged unguarded
  use arg old, new
  say "t48 drop page" old "->" new "selected" self~getSelectedPage
  if new == 2 then self~setEditDataPage(501, "typed")

::class Sheet subclass PropertySheet
::method first
  self~createEdit(601, 5, 5, 80, 12, , "COLOUR")
::method second
  self~createEdit(701, 5, 5, 80, 12, , "SIZE")
::method pageHasChanged unguarded
  use arg old, new
  say "t48 sheet page" old "->" new "selected" self~getSelectedPage
  if new == 2 then self~setEditDataPage(701, "large")
