/* up11/icons: image lists drawn in a list-view, a tree-view, a tab control, a tool bar and a status
   bar.  Run with --tree upstream/examples/propertySheet.tabControls (its bitmaps). */
dlg = .Icons~new
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"

::class Icons subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 300, 200, "Icons")
::method defineDialog
  self~createToolBar(10, "FLAT")
  self~createListView(11, 5, 30, 140, 60, "REPORT")
  self~createTreeView(12, 150, 30, 140, 60, "LINES")
  self~createTab(13, 5, 95, 285, 40)
  self~createStatusBar(14)
  self~createPushButton(IDCANCEL, 240, 150, 50, 14, , "Close")
  self~createStaticText(15, 5, 152, 200, 10, , "")
::method initDialog
  strip = .Image~getImage("rc\propertySheetDemoListView.bmp")
  small = .ImageList~create(.Size~new(16, 16), "COLOR8", 4, 0)
  say "add strip" small~add(strip) "count" small~getCount "again" small~add(strip) "count" small~getCount
  say "null image" small~add(.Image~getImage("rc\nothere.bmp")) "count" small~getCount
  say "getIcon" (small~getIcon(5) == strip) (small~getIcon(8) == .nil) "remove" small~remove(7) small~getCount
  lv = self~newListView(11)
  lv~insertColumnPx(0, "Name", 120)
  say "lv list" (lv~setImageList(small, "SMALL") == .nil) (lv~getImageList("SMALL") == small) (lv~getImageList == .nil)
  lv~addRow( , 0, "first")
  lv~addRow( , 2, "third picture")
  lv~addRow( , , "no picture")
  lv~insert( , , "second picture", 1)
  tv = self~newTreeView(12)
  big = .ImageList~create(.Size~new(32, 32), "COLOR8", 10, 0)
  big~add(.Image~getImage("rc\propertySheetDemoTreeView.bmp"))
  say "tree list" big~getCount (tv~setImageList(big) == .nil)
  root = tv~insert("ROOT", , "Root", 0, 1)
  tv~insert(root, , "Child", 2)
  tv~expand(root)
  tab = self~newTab(13)
  tabs = .ImageList~create(.Size~new(16, 16), "COLOR8", 10, 0)
  tabs~add(.Image~getImage("rc\propertySheetDemoTab.bmp"))
  tab~setImageList(tabs)
  tab~insert( , "One", 0)
  tab~insert( , "Two", 3)
  tab~addFullSeq("Three", 5, , "Plain", , )
  tb = self~newToolBar(10)
  tb~setImageList(small)
  tb~addButtons(.array~of(.TbButton~new(100, "Open", "BUTTON", "ENABLED", , 0), .TbButton~new(101, "", "BUTTON", "ENABLED", , 3)))
  sb = self~newStatusBar(14)
  sb~setParts(.array~of(120, -1))
  sb~setText("ready", 1)
  say "status icon" sb~setIcon(.Image~getImage(.OEM~IDI_ASTERISK, 1), 1) (sb~getIcon(1)~isNull)
  self~newStatic(15)~setText("set")
