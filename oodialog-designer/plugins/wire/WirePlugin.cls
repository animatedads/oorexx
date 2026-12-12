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

/* WirePlugin.cls -- an optional extra for the ooDialog Designer: Alchemy
   Wire applications.  It brings in Wire's own ooRexx runtime from the
   estate package wire_direct_linux (WireApplicationModel, the controller,
   the event port, the Builder session, the binding compiler), unchanged,
   and runs a Wire definition (.wire or XML) on the designer's ooDialog
   renderer (OodWireRenderer), where Wire Direct Linux ran it on GTK4.
   Architecture: Tom Dyer.  Wire Direct Linux and its runtime: ChatGPT.
   This plugin and the ooDialog port: Claude (Opus 5.5).

   provides wire:
     definition(path)                 an OodWireDefinition, read and checked
     application(path, sources[, renderer])   an OodWireApp, loaded: bind
                                      behaviours with app~behaviour and
                                      app~bind, then app~run
     preview(path)                    the definition run as it is: every
                                      virtual list on synthetic rows, no
                                      behaviours; answers the application
     previewSources(definition)       those synthetic sources, by name
   The renderer (ooDialog) is loaded only when a window is wanted, so the
   model, the bindings and the tests run with no dialog.                     */

::requires "OodPlugins.cls"
::requires "OodWireApp.cls"

::class WirePlugin public subclass OodPlugin
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::method resources
  return .resources
::method provides
  return "wire"
::method definition
  use strict arg path
  return .OodWireDefinition~fromFile(path)
::method application
  use strict arg path, sources, renderer = (self~renderer)
  app = .OodWireApp~new(self~definition(path), sources, renderer)
  app~load
  return app
::method renderer                          -- the ooDialog renderer, loaded when it is wanted: the plugin's model needs no dialog
  pkg = .context~package~loadPackage("OodWireRenderer.cls")
  return pkg~findClass("OodWireRenderer")~new
::method previewSources
  use strict arg definition
  out = .directory~new
  do n over definition~nodes
    if n["KIND"] \== "VirtualList" then iterate
    name = definition~prop(n, "source", "")
    if name \== "" & \out~hasIndex(name) then out[name] = .OodWireSyntheticRows~new(1000, name)
  end
  return out
::method preview
  use strict arg path, renderer = (self~renderer)
  d = self~definition(path)
  app = .OodWireApp~new(d, self~previewSources(d), renderer)
  app~load
  app~run
  return app

::resource strings.en
wire.title=Alchemy Wire applications
wire.preview=Preview a Wire definition
::END
::resource strings.de
wire.title=Alchemy-Wire-Anwendungen
wire.preview=Eine Wire-Definition ansehen
::END
