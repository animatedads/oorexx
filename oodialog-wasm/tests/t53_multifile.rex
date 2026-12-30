/* t53: FileNameDialog with MULTI: two files selected in the list (v0.43.0).  Before, the
   second selected file raised "nonnumeric value" in the dialog's onSelect (found by the
   ooDialog ncurses chat, REQ-00013841).  The answer is Windows': the directory, then the
   names, with the separator character between them.
   Architecture: Tom Dyer.  Code: Claude (Fable 5.2).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
call SysMkDir "docs"
call charout "docs/alpha.txt", "one"
call charout "docs/beta.txt", "two"
call charout "docs/gamma.txt", "three"
call stream "docs/alpha.txt", "c", "close"
call stream "docs/beta.txt", "c", "close"
call stream "docs/gamma.txt", "c", "close"
filter = "Text Files (*.txt)" || "00"~x2c || "*.txt" || "00"~x2c
say "two:" FileNameDialog("docs\", , filter, "LOAD", "Pick two files", , "MULTI", "|")
say "one:" FileNameDialog("docs\", , filter, "LOAD", "Pick one of several", , "MULTI", "|")
::requires "ooDialog.cls"
