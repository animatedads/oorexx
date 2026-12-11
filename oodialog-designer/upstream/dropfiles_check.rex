/* dropfiles_check.rex -- checks the proposed ooDialog connectDropFiles() on
   Windows, with ooDialog built from 0001-ooDialog-connectDropFiles.patch.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   Run it, then drag files from Explorer onto the edit, onto the list box and
   onto the dialog's empty space.  Each drop prints a line:
     drop: N file(s) at (x, y) on id ID (CLASS): first-name
   and adds the names to the list box.  Close it with OK.

   Checks, for the report:
     1. a drop on the dialog's empty space: id 0, class .nil
     2. a drop on the edit: id 100, class Edit; on the list box: 101, ListBox
     3. several files at once: all their names, full paths
     4. connectDropFiles is called in init, before the dialog exists:
        setDlgHandle() must still make the dialog accept files
     5. a disabled or hidden control is skipped (CWP_SKIPINVISIBLE)
     6. run elevated ("Run as administrator"): Explorer's drops are blocked
        by UIPI; this is expected and is in the RFE's notes            */
dlg = .DropCheck~new
if dlg~initCode <> 0 then do
  say "dropfiles_check: the dialog could not be created"
  return 1
end
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"

::class DropCheck subclass UserDialog
::method init
  forward class (super) continue
  if \self~hasMethod("CONNECTDROPFILES") then do
    say "dropfiles_check: this ooDialog has no connectDropFiles (the patch is not in it)"
    self~initCode = 1
    return
  end
  self~connectDropFiles                       -- default handler: onDropFiles
  self~create(30, 30, 260, 150, "connectDropFiles check", "CENTER")
::method defineDialog
  self~createEdit(100, 10, 10, 240, 40, "MULTILINE")
  self~createListBox(101, 10, 56, 240, 70)
  self~createPushButton(IDOK, 195, 130, 55, 14, "DEFAULT", "OK")
::method onDropFiles
  use arg files, point, id, control
  cls = .nil
  if control \== .nil then cls = control~class~id
  say "drop:" files~items "file(s) at ("point~x"," point~y") on id" id "("cls"):" files[1]
  lb = self~newListBox(101)
  do f over files
    lb~add(f)
  end
  return 0
