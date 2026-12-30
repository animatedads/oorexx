/* End-to-end gate for the unmodified ooDialog/WASM native layer.
   Run on ooRexxjava with BSF, using -Doodialog.java.headlessTest=true
   on a headless host. Not qualified until executed with the real interpreter. */
dlg = .JavaWitness~new
if dlg~initCode \== 0 then exit 1
dlg~create(30,30,250,150,"Java Views","CENTER")
rc = dlg~execute("SHOWTOP")
if dlg~evidence \== "2|2|Revised|2|2|1|2" then do
  say "FAIL" dlg~evidence
  exit 2
end
say "PASS ooDialog native layer, Java views, event dispatch and execute:" rc
exit 0

::requires "ooDialog.cls"

::class JavaWitness subclass UserDialog
::attribute evidence
::attribute seen

::method defineDialog
  self~seen = 0
  self~evidence = ""
  self~createTab(100,5,5,200,20)
  self~createListView(101,5,30,100,80,"REPORT")
  self~createTreeView(102,110,30,100,80,"LINES BUTTONS ATROOT")
  self~createPushButton(103,5,120,50,14,,"&Action",onAction)
  self~createPushButton(IDOK,120,120,50,14,"DEFAULT","Close")

::method initDialog
  tab = self~newTab(100)
  tab~addSequence("First","Second")
  list = self~newListView(101)
  list~insertColumnPx(0,"Name",80)
  list~insertColumnPx(1,"Value",80)
  list~addRow(,,"One","Original")
  list~addRow(,,"Two","Other")
  list~setItemText(0,1,"Revised")
  tree = self~newTreeView(102)
  tree~add("Root",,,"EXPANDED")
  tree~add(,"Child")
  self~evidence = list~items || "|" || list~getColumnCount || "|" || list~itemText(0,1) || "|" || tree~items || "|" || tab~items
  /* Queue an action and OK; they must execute in the Rexx dialog pump. */
  self~newPushButton(103)~sendWinIntMsg(245,0,0)
  self~newPushButton(IDOK)~sendWinIntMsg(245,0,0)

::method onAction unguarded
  self~seen = self~seen + 1
  self~evidence = self~evidence || "|" || self~seen || "|" || self~newListView(101)~items
