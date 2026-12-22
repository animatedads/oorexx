/* up15/customizeToolBarRc: upstream's customizeToolBar.rex with its dialog read from
   rc\customizeToolBar.rc.  The upstream program takes the dialog from customizeToolBar.dll,
   a compiled file that is not in the source tree; the same dialog is in the .rc file.  This
   test changes two things in a copy of the program and runs the copy: the dialog class
   becomes an RcDialog, and it is given a copy of the .rc file.  In that copy the tool bar's
   class "ToolbarWindow32" is written TOOLBARCLASSNAME: upstream's RC reader
   (DynamicDialog.cls) knows only that name for a tool bar, as for a rebar and a status bar,
   where for the other controls it takes both.  The expected output holds one error, the
   sample's: its onEndAdjust takes (id, toolBar), where the DLL sends ENDADJUST as
   (id, code, toolBar) (tbnSimple in oodToolBar.cpp), so it asks the code for its
   buttonCount.  With those arguments Windows would stop it the same way (not tested there).  Run with
   --tree upstream/examples/controls/ToolBar
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
source = .stream~new("customizeToolBar.rex")
source~open("READ")
text = source~charIn(1, source~chars)
source~close
before = text~countStr("subclass ResDialog") text~countStr("customizeToolBar.dll")
text = text~changeStr("subclass ResDialog", "subclass RcDialog")
text = text~changeStr("customizeToolBar.dll", "customizeToolBarRc.rc")
say "changed" before "->" text~countStr("subclass RcDialog") text~countStr("customizeToolBarRc.rc")
copy = .stream~new("customizeToolBarRc.rex")
copy~open("WRITE REPLACE")
copy~charOut(text)
copy~close
rc = .stream~new("rc/customizeToolBar.rc")
rc~open("READ")
script = rc~charIn(1, rc~chars)
rc~close
say "class names changed" script~countStr('"ToolbarWindow32"')
script = script~changeStr('"ToolbarWindow32"', "TOOLBARCLASSNAME")
rc = .stream~new("rc/customizeToolBarRc.rc")
rc~open("WRITE REPLACE")
rc~charOut(script)
rc~close
call "customizeToolBarRc.rex"
say "ended"
