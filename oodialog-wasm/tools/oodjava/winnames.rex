/* winnames.rex -- add the Windows file names a test's programs use (parts\Report.rex for Parts/Report.rex),
   as the page's site/oodfiles.js and the Qt6 runner do.  The work is oodialog-qt6/tools/WindowsNames.cls,
   the one source of that rule outside the page; this only calls it.
     usage: rexx winnames.rex FOLDER
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2).  30 Dec 2026.  CPL 1.0. */
parse arg root
say .WindowsNames~new(root~strip)~apply
::requires "../../../oodialog-qt6/tools/WindowsNames.cls"
