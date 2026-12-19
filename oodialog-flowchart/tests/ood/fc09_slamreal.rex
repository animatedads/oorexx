/* fc09: slamwatch on a real ooRexx_slam SlamStore (v0.6): the busiest node's
   neighbourhood, Pass best way writes a lesson and the edge turns TESTED,
   Live on and off.  Native ooRexx and Qt6 only: SlamStore needs Rexx/SQL.
   The database: OODFC_SLAMDB (made by SLAM's ingest; tests/slamreal.sh
   shows how).  Not in the browser suite.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
db = value("OODFC_SLAMDB", , "ENVIRONMENT")
if db == "" then do
  say "fc09: set OODFC_SLAMDB to a SLAM database"
  exit 2
end
work = db".fc09.db"                          -- a copy each run: the test writes lessons, the database given is left as it was
src = .stream~new(db)
src~open("READ")
dst = .stream~new(work)
dst~open("WRITE REPLACE")
dst~charOut(src~charIn(1, src~chars))
src~close
dst~close
db = work
.context~package~loadPackage("SlamStore.cls")
store = .context~package~findClass("SlamStore")~new(db)
best = 0; centre = 1
do id = 1 to 400
  n = store~successors(id, 50)~items
  if n > best then do
    best = n; centre = id
  end
end
store~close
call "slamwatch.rex" db, "#" || centre~d2x~right(4, "0")
call SysFileDelete work
say "fc09 ended"
