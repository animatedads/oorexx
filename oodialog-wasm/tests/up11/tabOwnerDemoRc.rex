/* up11/tabOwnerDemoRc: upstream's TabOwnerDemo.rex with its pages read from TabOwnerDemo.rc.
   The upstream program takes the pages from TabOwnerDemo.dll, a compiled file that is not
   in the source tree.  The same dialogs are in rc\TabOwnerDemo.rc, so this test changes two
   things in a copy of the program and runs the copy: the page classes become
   RcControlDialog, and they are given the .rc file.  Run with
   --tree upstream/examples/propertySheet.tabControls */
source = .stream~new("TabOwnerDemo.rex")
source~open("READ")
text = source~charIn(1, source~chars)
source~close
before = text~countStr("ResControlDialog") text~countStr('TabOwnerDemo.dll", ')
text = text~changeStr("subclass ResControlDialog", "subclass RcControlDialog")
text = text~changeStr(", , , exArgs)", ", , , , , exArgs)")
text = text~changeStr("TabOwnerDemo.dll", "TabOwnerDemo.rc")
say "changed" before "->" text~countStr("RcControlDialog") text~countStr(", , , , , exArgs)")
copy = .stream~new("TabOwnerDemoRc.rex")
copy~open("WRITE REPLACE")
copy~charOut(text)
copy~close
call "TabOwnerDemoRc.rex"
say "ended"
