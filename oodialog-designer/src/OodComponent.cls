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

/* OodComponent.cls -- the base of a component's runtime class, shipped with
   every program that has a component (docs/PREPACKAGED.md), and the rules
   on its endpoints, which the designer applies when it makes the program and
   the component applies again when it runs.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                          */

::class OodComponent public
::attribute dialog get
::attribute name get
::attribute settings get                  -- .directory  KEY -> value
::attribute members get                   -- .directory  ROLE -> the control's name
::attribute residency get                 -- the form's: ANY, LOCAL, UK, ...

::method module_version class
  return "0.1.0"

::method init
  expose dialog name settings members residency
  use strict arg dialog, name, settingsText, membersText, residency = "ANY"
  settings = oodSettings(settingsText)
  members = .directory~new
  do m over membersText~makeArray(" ")
    if m == "" then iterate
    parse var m role "=" who
    members[role~upper] = who
  end
  why = oodEndpointProblem(self~setting("endpoint"), self~setting("residency"), residency, self~setting("plain"))
  if why \== "" then raise syntax 93.900 array(name": refused:" why)

::method setting
  expose settings
  use strict arg key, default = ""
  v = settings[key~upper]
  if v == .nil then return default
  return v

::method member                           -- a member's control object, or .nil when it is not on the form
  expose dialog members
  use strict arg role
  who = members[role~upper]
  if who == .nil then return .nil
  if \dialog~hasMethod(who) then return .nil
  return dialog~send(who)

::method text                             -- a member's text ("" when it is not there)
  use strict arg role
  c = self~member(role)
  if c == .nil then return ""
  return c~getText

::method show                             -- a member's text set (when it is there)
  use strict arg role, text
  c = self~member(role)
  if c \== .nil then c~setText(text)
  return 0

::method fire                             -- one of the component's events, to the design's code for it
  expose dialog name
  use arg event, ...
  m = "on_"name"_"event~lower
  if \dialog~hasMethod(m) then return 0
  args = arg(2, "A")
  dialog~sendWith(m, args)                -- (the design's code returns nothing)
  return 0

::method log                              -- a line for the operator (standard error), never the screen
  expose name
  use strict arg text
  .error~lineout(name":" text)
  return 0


/* "key=value;key=value": a component's settings ("\;" is a semicolon in a value) */
::routine oodSettings public
  use strict arg text
  d = .directory~new
  text = text~changeStr("\;", "00"x)
  do pair over text~makeArray(";")
    if pair~strip == "" then iterate
    parse var pair key "=" value
    d[key~strip~upper] = value~changeStr("00"x, ";")~strip
  end
  return d

/* the host of an endpoint: "ldaps://h:636", "tn3270s://h:992", "h:23" */
::routine oodEndpointHost public
  use strict arg endpoint
  e = endpoint
  if e~pos("://") > 0 then e = e~substr(e~pos("://") + 3)
  if e~left(1) == "[" then return e~substr(2, e~pos("]") - 2)      -- [::1]:389
  parse var e host ":" .
  return host

::routine oodEndpointScheme public
  use strict arg endpoint
  if endpoint~pos("://") > 0 then return endpoint~left(endpoint~pos("://") - 1)~lower
  if endpoint~pos(":") > 0 then do
    w = endpoint~left(endpoint~pos(":") - 1)~lower
    if wordpos(w, "file scripted local") > 0 then return w
  end
  return "tcp"

::routine oodIsLocalHost public
  use strict arg host
  return wordpos(host~lower, "localhost 127.0.0.1 ::1") > 0

/* how an endpoint is protected: LOCAL (no network), TLS, PLAIN (test only) */
::routine oodEndpointProtection public
  use strict arg endpoint, plain = ""
  sch = oodEndpointScheme(endpoint)
  if endpoint == "" | wordpos(sch, "file scripted local") > 0 then return "LOCAL"   -- (local: a program on this computer)
  if sch~right(1) == "s" then return "TLS"           -- ldaps, tn3270s, https
  if oodIsLocalHost(oodEndpointHost(endpoint)) then return "LOCAL"
  return "PLAIN"

/* why an endpoint is refused ("" when it is not): the form's residency, and
   TLS to any host but this computer unless plain=test */
::routine oodEndpointProblem public
  use strict arg endpoint, label, residency, plain = ""
  if endpoint == "" then return ""
  prot = oodEndpointProtection(endpoint, plain)
  if prot == "PLAIN", plain~lower \== "test" then return "a plain connection to" oodEndpointHost(endpoint) "(TLS, or plain=test)"
  residency = residency~upper
  label = label~upper
  if prot == "LOCAL" then return ""                   -- this computer: within any residency
  if residency == "" | residency == "ANY" then return ""
  if label == "" then return "no residency is given for" endpoint "(the form's is" residency")"
  if label \== residency then return endpoint "is in" label", the form's residency is" residency
  return ""

/* a setting whose name says it holds a secret: its value must be secret://... */
::routine oodLooksSecret public
  use strict arg key
  k = key~lower
  do w over .array~of("password", "passwd", "secret", "token", "apikey", "api_key", "privatekey", "credential")
    if k~pos(w) > 0 then return .true
  end
  return .false
