/* kittest's oodrun check (kit 0.10): a program that requires a file by its Windows name, as
   Windows programs do; oodrun adds the name, so the program ends with 0.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-12. */
if .View~show \== "found" then exit 1
exit 0
::requires "support\view.rex"
