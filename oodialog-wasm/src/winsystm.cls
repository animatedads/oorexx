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
/* winsystm.cls for ooDialog on Qt6 (Linux).
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-22.
 *
 * On Windows, winsystm.cls is ooRexx's own class file for Windows itself (rxwinsys): the registry, the
 * desktop's windows and menus, the event log, program groups and the clipboard.  Eighteen of upstream's
 * ooDialog samples require it, and on Linux they stopped at "Could not find file winsystm.cls".  Most use
 * one class of it: WindowsClipboard (the userGuide exercises through NumberOnlyEditEx.cls, ooRexxTry,
 * stopWatch).  This file gives that class on the system clipboard, through the renderer, with the methods
 * and return values of upstream's.  The classes that drive Windows itself are named, so that a program
 * finds them, and say what they are when a program makes one: on Linux there is no registry, no Notepad
 * and no Program Manager to drive.  VirtualKeyCodes (a mixin of WindowObject and WindowsProgramManager)
 * is not provided.
 *
 *   WindowsClipboard  copy(text), paste, empty, isDataAvailable, makeArray, locale, deinstall, initCode.
 *                     Text is UTF-8, as every ooRexx string on Linux.  The code page arguments of copy and
 *                     paste (rxwinsys converts through UTF-16) are accepted when they say UTF-8 (UTF8,
 *                     65001) or nothing; another code page raises an error, as an unknown one does there.
 *                     locale returns "" (there is no clipboard locale on Linux).  On X11 and Wayland the
 *                     text stays on the clipboard only while the program that put it there runs.
 *   WindowsRegistry, WindowsManager, WindowObject, WindowsProgramManager, WindowsEventLog, MenuObject
 *                     new raises Error 98.900 naming the class: Windows only.
 */

::requires "js.cls"

::class 'WindowsClipboard' public

::method copy
  use arg text, codepage = "", flags = ""
  self~checkCodePage(codepage)
  return self~call("set", text)

::method paste
  use arg codepage = "", flags = "", defaultChar = ""
  self~checkCodePage(codepage)
  return self~call("get")

::method empty
  return self~call("empty")

::method isDataAvailable
  return self~call("has")

::method makeArray
  return self~call("get")~makeArray

::method locale
  return ""

::method deinstall                          -- deprecated there too: does nothing

::attribute initCode get
  return 0

::method call private
  use arg op, text = ""
  renderer = .js~page["__ood"]
  if renderer~typeof("clipboard") \== "function" then
    raise syntax 98.900 array("WindowsClipboard: this ooDialog renderer has no clipboard")
  return renderer~clipboard(op, text)

::method checkCodePage private
  use arg codepage
  if codepage == "" then return
  if "UTF8 UTF-8 65001"~caselessWordPos(codepage) > 0 then return
  raise syntax 98.900 array("WindowsClipboard: code page" codepage "is not supported on Linux; text is UTF-8")

-- The classes of winsystm.cls that drive Windows itself.  Each is here so a program that names it loads;
-- making one says plainly why it cannot work.
::class 'WindowsOnly' mixinclass Object
::method init
  raise syntax 98.900 array(self~class~id "is part of Windows (rxwinsys); on Linux winsystm.cls has WindowsClipboard only")

::class 'WindowsRegistry'       public inherit WindowsOnly
::class 'WindowsManager'        public inherit WindowsOnly
::class 'WindowObject'          public inherit WindowsOnly
::class 'WindowsProgramManager' public inherit WindowsOnly
::class 'WindowsEventLog'       public inherit WindowsOnly
::class 'MenuObject'            public inherit WindowsOnly
