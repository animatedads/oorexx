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

/* BostonCrabPlugin.cls -- an optional extra for the ooDialog Designer and the
   ooRexx Object Editor: Boston Crab's ooRexx pitfall checks (P1 to P5) on the
   code being written, with the fix for P1 and P2.  The checks are Boston
   Crab's own class, RexxPitfallChecker (oorexx_slam_bostoncrab v0.26,
   tests/PitfallChecker.cls), not a copy of them.
   v0.9.0: P5 (a value put in RESULT, a CALL, then RESULT read) has its own
   message.  Before, every rule the plugin did not name took P4's message,
   so P5 would have been shown as P4.  A rule a later checker adds is now
   shown under its own name with a plain message.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).  German: Claude (Opus 5.5). */

::requires "OodPlugins.cls"
::requires "PitfallChecker.cls"

::class BostonCrabPlugin public subclass OodPlugin
::method module_version class
  return "0.9.0"
::method module_lastChanged class
  return "2026-12-03"
::method module_version
  return "0.9.0"
::method module_lastChanged
  return "2026-12-03"

::method resources
  return .resources

::method provides
  return "diagnose fix"

::method diagnose
  use strict arg lines, context = ""
  out = .array~new
  do p over .RexxPitfallChecker~new~check(lines)
    fixId = ""
    if p~fixAt > 0 then fixId = p~line":"p~fixAt
    out~append(.OodFinding~new(self~id, p~rule, p~line, p~column, "warning", self~message(p), fixId))
  end
  return out

::method message
  use strict arg p
  select
    when p~rule == "P1" then return self~nls("p1")
    when p~rule == "P2" then return self~nls("p2", p~after)
    when p~rule == "P3" then return self~nls("p3", p~names[1], p~names[2])
    when p~rule == "P4" then return self~nls("p4", p~names[1])
    when p~rule == "P5" then return self~nls("p5", p~names[1], p~names[2])
    otherwise return self~nls("other", p~rule)
  end

-- fixId: line:column of the fix, as diagnose gave it; the finding is found
-- again in these lines, so a fix is only made where it still applies
::method fix
  use strict arg lines, fixId
  parse var fixId line ":" col
  checker = .RexxPitfallChecker~new
  do p over checker~check(lines)
    if p~line = line, p~fixAt = col then return checker~fix(lines, p)
  end
  return lines

::resource strings.en
p1 = P1: a string followed at once by "(" calls a routine named by the string.  Fix: put || between them.
p2 = P2: a string followed at once by %1 is a hexadecimal or binary literal.  Fix: put || between them.
p3 = P3: %1 and %2 differ only in case, and are one name to ooRexx.
p4 = P4: the loop variable %1 overwrites the "use arg" argument of the same name.
p5 = P5: the value put in RESULT on line %1 is lost: the CALL on line %2 sets or drops RESULT.  Keep the value in a name of its own.
other = %1: a pitfall this version of the Boston Crab plugin cannot describe; see Boston Crab's README.
::END

::resource strings.de
-- Deutsch: übersetzt von Claude (Opus 5.5); bitte von einem Muttersprachler prüfen
p1 = P1: eine Zeichenkette direkt vor "(" ruft eine Routine mit dem Namen der Zeichenkette auf.  Abhilfe: || dazwischen setzen.
p2 = P2: eine Zeichenkette direkt vor %1 ist ein Hexadezimal- oder Binärliteral.  Abhilfe: || dazwischen setzen.
p3 = P3: %1 und %2 unterscheiden sich nur in der Groß- und Kleinschreibung und sind für ooRexx ein Name.
p4 = P4: die Schleifenvariable %1 überschreibt das gleichnamige "use arg"-Argument.
p5 = P5: der in Zeile %1 in RESULT abgelegte Wert geht verloren: der CALL in Zeile %2 setzt RESULT neu oder löscht es.  Den Wert unter einem eigenen Namen ablegen.
other = %1: eine Falle, die diese Version des Boston-Crab-Plugins nicht beschreiben kann; siehe Boston Crabs README.
::END
