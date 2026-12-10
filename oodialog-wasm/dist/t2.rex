dlg = .Simple~new
say "new done" dlg
if dlg~initCode = 0 then do
  dlg~create(30, 30, 257, 123, "Simple Dialog", "CENTER")
  dlg~execute("SHOWTOP")
end
::requires "ooDialog.cls"
::class Simple subclass UserDialog
::method defineDialog
  self~createPushButton(901, 142, 99, 50, 14, "DEFAULT", "Cancel", cancel)
  self~createStaticText(-1, 10, 10, 100, 12, , "Hello")
  self~createEdit(102, 10, 30, 100, 12, , "name")
