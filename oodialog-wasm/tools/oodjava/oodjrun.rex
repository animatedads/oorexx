/* oodjrun.rex -- run one ooDialog program on the Java/Swing renderer with the player.
   usage: rexx oodjrun.rex STEPS|PROBE LOGFILE PROGRAM
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2).  30 Dec 2026.  CPL 1.0. */
parse arg steps log program
player = .bsf~new("OodJavaPlayer", steps, log)
player~bsf.invoke("start")       -- not player~start: START is a method of Object, so it never reaches Java
signal on syntax
interpret "call '"program~strip"'"
player~bsf.invoke("join", 20000)     -- let the player write its result
exit
syntax:
  co = condition("O")
  say "Error" co~code co~message
  player~bsf.invoke("join", 20000)
  exit 1
::requires "BSF.CLS"
