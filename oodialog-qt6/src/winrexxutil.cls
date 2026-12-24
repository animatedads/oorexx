/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.                */
/* All rights reserved.                                                       */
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
/* Neither the name of Rexx Language Association nor the names                */
/* of its contributors may be used to endorse or promote products             */
/* derived from this software without specific prior written permission.      */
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
/* winrexxutil.cls for ooDialog off Windows: the Qt6 renderer on Linux, and the other renderers that carry it (the page).
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-22.
 *
 * RexxUtil functions that exist only in ooRexx for Windows and that upstream's ooDialog programs call.
 * js.cls requires this file, so every ooDialog program on this renderer sees them, as a Windows program
 * sees RexxUtil's.  Where ooRexx for Linux has the function, this file does not define it.
 *
 *   SysIni([file], app, key [, value])   Windows' private profile (.ini) files, as RexxUtil's:
 *       SysIni(file, app, key)           the value, or "ERROR:" when there is none
 *       SysIni(file, app, key, value)    writes it; "" when done, "ERROR:" when the file cannot be written
 *       SysIni(file, app, key, "DELETE:") deletes the key; SysIni(file, app, "DELETE:") the whole section
 *     Section and key names match whatever the case, as on Windows; a new one keeps the case it was given.
 *     A file named without a directory is in the current directory (Windows looks in its own directory);
 *     no file at all is WIN.INI there.  The "ALL:" queries, which fill the caller's stem, raise Error
 *     98.900: a routine cannot set its caller's variables on this interpreter.
 *   (ooRexxTry keeps its window and font in oorexxtry.ini through SysIni.)
 */

::routine SysIni public
  use arg file = "WIN.INI", app = "", key = "", value = .nil
  if file == "" then file = "WIN.INI"
  if app~caselessEquals("ALL:") | key~caselessEquals("ALL:") then
    raise syntax 98.900 array("SysIni ALL: is not provided off Windows (it fills the caller's stem)")
  lines = iniRead(file)
  first = 0; last = 0                                -- the section's header line and its last line
  do i = 1 to lines~items
    t = lines[i]~strip
    if t~left(1) == "[" then do
      if first > 0 then leave
      if t~substr(2)~left(t~length - 2)~strip~caselessEquals(app) & t~right(1) == "]" then first = i
    end
    if first > 0 & t \== "" then last = i
  end
  if key~caselessEquals("DELETE:") then do           -- the whole section
    if first = 0 then return ""
    do last - first + 1; lines~delete(first); end
    return iniWrite(file, lines)
  end
  at = 0
  do i = first + 1 to last while first > 0
    t = lines[i]
    if t~strip~left(1) == ";" then iterate
    if t~pos("=") > 0 then if t~left(t~pos("=") - 1)~strip~caselessEquals(key) then do; at = i; leave; end
  end
  if value == .nil then do                           -- read
    if at = 0 then return "ERROR:"
    t = lines[at]
    return t~substr(t~pos("=") + 1)~strip
  end
  if value~caselessEquals("DELETE:") then do
    if at > 0 then lines~delete(at)
    return iniWrite(file, lines)
  end
  if at > 0 then lines[at] = key"="value
  else if first > 0 then lines~insert(key"="value, last)
  else do
    if lines~items > 0 then if lines[lines~last]~strip \== "" then lines~append("")
    lines~append("["app"]")
    lines~append(key"="value)
  end
  return iniWrite(file, lines)

::routine iniRead
  use arg file
  lines = .array~new
  if \sysFileExists(file) then return lines
  s = .stream~new(file)
  do line over s~arrayIn
    lines~append(line~strip("T", "0d"x))
  end
  s~close
  return lines

::routine iniWrite
  use arg file, lines
  s = .stream~new(file)
  if s~open("write replace") \== "READY:" then return "ERROR:"
  started = .false
  do line over lines
    if \started & line~strip == "" then iterate        -- no blank lines before the first section
    started = .true
    s~lineOut(line)
  end
  s~close
  return ""
