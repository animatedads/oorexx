/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer. All rights reserved.                          */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*                                                                            */
/* Redistribution and use in source and binary forms, with or                 */
/* without modification, are permitted provided that the following            */
/* conditions are met:                                                        */
/*                                                                            */
/* Redistributions of source code must retain the above copyright             */
/* notice, this list of conditions and the following disclaimer.              */
/* Redistributions in binary form must reproduce the above copyright          */
/* notice, this list of conditions and the following disclaimer in            */
/* the documentation and/or other materials provided with the distribution.   */
/*                                                                            */
/* Neither the name of Tom Dyer nor the names of the contributors             */
/* may be used to endorse or promote products derived from this               */
/* software without specific prior written permission.                        */
/*                                                                            */
/* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS        */
/* "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT          */
/* LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS          */
/* FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT   */
/* OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,      */
/* SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED   */
/* TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,        */
/* OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY     */
/* OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING    */
/* NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS         */
/* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.               */
/*                                                                            */
/*----------------------------------------------------------------------------*/

/* t06_plugins.rex -- the plugin host (OodPlugins.cls) and the Boston Crab
   plugin, without a browser: the index, nothing loaded until switched on,
   findings with their fixes, in the designer's language, secrets kept back.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   usage: rexx t06_plugins.rex PLUGINS_DIR
     (REXX_PATH: src, and Boston Crab's tests/ for PitfallChecker.cls)      */
parse arg dir
dir = dir~strip
if dir~left(1) == '"' & dir~right(1) == '"' & dir~length > 1 then dir = dir~substr(2, dir~length - 2)   -- quotes a Windows shell leaves
if dir == "" then dir = "plugins"
fails = 0
checks = 0
.OodUi~use("en")
host = .OodPluginHost~new(dir, "en")
cat = host~catalogueLines
call check "the index lists Boston Crab, off", cat~pos("bostoncrab" || "09"x || "Boston Crab: ooRexx pitfalls") = 1 & cat~right(1) == "0"
call check "nothing enabled", host~enabledIds == ""
call refuses "a plugin not switched on", "host~plugin('bostoncrab')"
call refuses "a plugin there is not", "host~enable('nosuch')"
p = host~enable("bostoncrab")
call check "switched on: its class", p~class~id~caselessEquals("BostonCrabPlugin") & host~enabledIds == "bostoncrab"
call check "it says what it does", p~provides == "diagnose fix"
call check "module_version", p~module_version == "0.9.0" & .OodPluginHost~module_version == "0.8.0"
code = "use arg n" || "0a"x || "say '""'(n)'""'" || "0a"x || "x = 'zz'x" || "0a"x || "Total = 1; total2 = TOTAL"
f = host~diagnose(code)~makeArray("0a"x)
call check "findings, in order:" f~items, f~items = 3
parse value f[1] with pl "09"x rule "09"x line "09"x col "09"x sev "09"x fixId "09"x msg
call check "  P1 on line 2, with a fix:" msg, pl == "bostoncrab" & rule == "P1" & line == 2 & fixId \== ""
fixed = host~fix("bostoncrab", code, fixId)
call check "  fixed:" fixed~makeArray("0a"x)[2], fixed~makeArray("0a"x)[2] == "say '""' || (n)'""'"
parse value f[2] with . "09"x rule2 "09"x line2 "09"x . "09"x . "09"x fix2 "09"x msg2
call check "  P2 on line 3:" msg2, rule2 == "P2" & line2 == 3 & msg2~pos("x is a hexadecimal") > 0
parse value f[3] with . "09"x rule3 "09"x . "09"x . "09"x . "09"x fix3 "09"x msg3
call check "  P3, no fix:" msg3, rule3 == "P3" & fix3 == ""
call check "fixing both leaves only P3", host~diagnose(host~fix("bostoncrab", fixed, host~diagnose(fixed)~makeArray("0a"x)[1]~makeArray("09"x)[6]))~makeArray("0a"x)~items = 1
call check "a fix that no longer applies changes nothing", host~fix("bostoncrab", fixed, "2:13") == fixed
-- P5 (Boston Crab v0.26): its own message, not P4's
r5 = "Result = this~that(thing)" || "0a"x || "call mycall .true" || "0a"x || "say result"
f5 = host~diagnose(r5)~makeArray("0a"x)
parse value f5[1] with . "09"x rule5 "09"x line5 "09"x . "09"x . "09"x fix5 "09"x msg5
call check "P5 on line 3, no fix:" msg5, f5~items = 1 & rule5 == "P5" & line5 == 3 & fix5 == ""
call check "  it names the two lines", msg5~pos("line 1") > 0 & msg5~pos("line 2") > 0 & msg5~pos("loop variable") = 0
call check "RESULT read straight after a CALL is not flagged", host~diagnose("call mycall .true" || "0a"x || "say result") == ""
unknown = .directory~new; unknown~rule = "P9"      -- a rule a later checker might add
call check "a rule the plugin does not know keeps its own name", p~message(unknown)~left(3) == "P9:"
host~setLanguage("de")
.OodUi~use("de")
parse value host~diagnose(code)~makeArray("0a"x)[1] with . "09"x . "09"x . "09"x . "09"x . "09"x . "09"x msgDe
call check "messages in the designer's language:" msgDe, msgDe~pos("ruft eine Routine") > 0
call check "the catalogue in German", host~catalogueLines~pos("ooRexx-Fallen") > 0
-- secrets: kept by the host, never handed back to the page
host~secrets~put("ANTHROPIC_KEY", "sk-test-123")
call check "a secret is held", host~secrets~acquire("anthropic_key") == "sk-test-123"
call check "the page sees its name only", host~secrets~referenceLines == "ANTHROPIC_KEY"
call refuses "a secret not set", "host~secrets~acquire('OPENAI_KEY')"
host~disable("bostoncrab")
call check "switched off", host~enabledIds == "" & host~diagnose(code) == ""
-- (v0.80) a plugin whose folders REXX_PATH has not: the message names them
host~setLanguage("en"); .OodUi~use("en")
call check "a plugin whose folders are not on REXX_PATH: refused, the folders named", whyNot(host, "agentbox")~pos("REXX_PATH:" dir"/agentbox" dir"/common") > 0
say "t06_plugins:" checks - fails "of" checks "checks passed"
return fails

check: procedure expose fails checks
  use arg ckLabel, ckOk
  checks = checks + 1
  if ckOk then say "  ok  " ckLabel
  else do
    say "  FAIL" ckLabel
    fails = fails + 1
  end
  return

whyNot: procedure                         -- the reason a plugin did not load; "" if it did
  use arg host, id
  signal on syntax name wnRefused
  host~enable(id)
  return ""
wnRefused:
  return condition("O")~message

refuses: procedure expose fails checks host
  use arg rfLabel, rfCode
  checks = checks + 1
  signal on syntax name rfRefused
  interpret rfCode
  say "  FAIL not refused:" rfLabel
  fails = fails + 1
  return
rfRefused:
  if condition("O")~at("CODE") \== "93.900" | condition("O")~at("ADDITIONAL")~isA(.Array) = .false then do
    say "  FAIL refused, but not by the host:" rfLabel "--" condition("O")~at("MESSAGE")
    fails = fails + 1
    return
  end
  say "  ok   refuses" rfLabel "--" condition("O")~at("ADDITIONAL")[1]
  return

::requires "OodPlugins.cls"
