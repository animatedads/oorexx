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

/* OodMainframeMap.cls -- the mainframe builder's screen map onto a design:
   each mapped field gets a label and a read-only value (roles label.NAME and
   field.NAME), placed under the component's other members; a field no
   longer mapped loses its two.  No ooDialog here: the builder and the
   tests use it.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                          */

::class OodMainframeMap public
::method apply class                       -- a builder's settings (ENDPOINT RESIDENCY PLAIN SIGNON NAVIGATE FIELDS): "" or why not
  use strict arg d, name, v
  text = d~getProp(name, "settings")
  ep = oodAt(v, "ENDPOINT")~strip
  if ep == "" then return oodT("comp.mainframe.needEndpoint")
  res = oodAt(v, "RESIDENCY")~strip~upper
  sch = oodEndpointScheme(ep)
  if sch == "scripted" | sch == "file" then res = "LOCAL"
  plain = ""
  if oodAt(v, "PLAIN")~caselessEquals("test") then plain = "test"
  why = oodEndpointProblem(ep, res, d~getProp("form", "residency"), plain)
  if why \== "" then return why
  fields = oodAt(v, "FIELDS")~space
  do spec over fields~makeArray(" ")
    parse var spec fname "@" row "," col "," len
    if \oodIsSymbol(fname) | \datatype(row, "W") | \datatype(col, "W") | \datatype(len, "W") then
      return oodT("comp.mainframe.badField", spec)
  end
  signon = oodAt(v, "SIGNON")~strip
  if signon \== "", \d~hasControl(signon) then return oodT("comp.mainframe.noPanel", signon)
  text = oodSettingsAdd(text, "endpoint", ep)
  text = oodSettingsAdd(text, "residency", res)
  text = oodSettingsAdd(text, "plain", plain)
  text = oodSettingsAdd(text, "signon", signon)
  text = oodSettingsAdd(text, "navigate", oodAt(v, "NAVIGATE")~strip)
  text = oodSettingsAdd(text, "fields", fields)
  d~setProp(name, "settings", text)
  self~mapFields(d, name, fields)
  return ""
::method mapFields class                  -- the screen map's members on the design (see above): .true when it changed
  use strict arg d, name, fields
  members = d~getProp(name, "members")
  keep = ""; have = .directory~new
  do m over members~makeArray(" ")
    if m == "" then iterate
    parse var m role "=" who
    if role~left(6)~caselessEquals("field.") | role~left(6)~caselessEquals("label.") then have[role~upper] = who
    else keep = keep m
  end
  -- under the lowest member: where new fields go
  bottom = 0; left = 999999
  do m over keep~makeArray(" ")
    if m == "" then iterate
    parse var m . "=" who
    if \d~hasControl(who) then iterate
    bottom = max(bottom, d~getProp(who, "y") + d~getProp(who, "h"))
    left = min(left, d~getProp(who, "x"))
  end
  if left = 999999 then left = 10
  y = bottom + 6
  do spec over fields~makeArray(" ")
    if spec == "" then iterate
    parse var spec fname "@" .
    vr = "FIELD."fname~upper; lr = "LABEL."fname~upper
    if have~hasIndex(vr), d~hasControl(have[vr]) then do
      keep = keep "label."fname"="have[lr] "field."fname"="have[vr]
      have~remove(vr); have~remove(lr)
      iterate
    end
    lbl = d~addControl("STATIC", left, y + 2)
    d~setProp(lbl, "text", fname":")
    d~setProp(lbl, "w", 60)
    val = d~addControl("EDIT", left + 64, y)
    d~setProp(val, "opts", "READONLY")
    d~setProp(val, "w", 140)
    want = name || fname~left(1)~upper || fname~substr(2)~lower
    if \d~hasControl(want) then d~setProp(val, "name", want)
    else want = val
    keep = keep "label."fname"="lbl "field."fname"="want
    y += 16
  end
  do role over have~allIndexes                -- mapped no longer: its controls go
    if d~hasControl(have[role]) then d~removeControl(have[role])
  end
  d~setProp(name, "members", keep~strip)
  return .true


::requires "OodComponents.cls"
