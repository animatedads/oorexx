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

/* OodWireApp.cls -- (the wire plugin) a Wire application's composition root in ooRexx: what
   Wire Direct Linux's C hosts (examples/wire_mailreader_demo.c) do, with
   Wire's own ooRexx runtime (WireApplicationModel, WireApplicationController,
   WireRendererEventPort, WireBuilderSession, WireBindingCompiler, from the
   estate package wire_direct_linux) and the ooDialog renderer.  No dialog
   code here.
   Architecture: Tom Dyer.  Wire Direct Linux and its runtime classes:
   ChatGPT.  This composition and the ooDialog port: Claude (Opus 5.5).

     app = .OodWireApp~new(definition, sources, renderer)
             definition: an OodWireDefinition; sources: name -> a list source
             (count, range(start, count)); renderer: OodWireRenderer or any
             object with its contract
     app~behaviour(name, object)         a behaviour object, by name
     app~bind(id, element, trigger, behaviour, method)   as the Builder binds:
             WireBuilderSession select element, event, bindBehaviour; then
             WireBindingCompiler makes the runtime WireBinding
     app~load                            the definition into the renderer, an
             element (WireElementState) for each id in the model, the model's
             projection to the renderer
     app~run                             the renderer's window, until closed
     app~model  app~session  app~ranges (the RangeRequested demands seen)
   Events from the renderer: RangeRequested on a virtual list is demand; the
   application's window authority (here) answers with showListRange at the
   list's declared resident count, then delivers the event to its bindings.
   Changed from a TextInput (the ooDialog renderer's addition) puts the
   user's text into the element's state first, not projected back, so
   behaviours read it with event~ui~byId(id)~value.  Every other event goes through WireRendererEventPort to the controller, so
   behaviours get an event with a scoped UI proxy (event~ui~byId(...)).     */

::class OodWireApp public
::attribute model get
::attribute session get
::attribute controller get
::attribute port get
::attribute renderer get
::attribute definition get
::attribute ranges get
::method init
  expose definition sources renderer model controller port session registry handles lists ranges
  use strict arg definition, sources, renderer
  model = .WireApplicationModel~new
  controller = .WireApplicationController~new(model)
  port = .WireRendererEventPort~new(controller, model)
  session = .WireBuilderSession~new
  registry = .WireBehaviourRegistry~new
  handles = .directory~new                -- semantic id -> handle
  lists = .directory~new                  -- list id -> .array(handle, sourceName, start, count)
  ranges = .array~new
::method behaviour
  expose registry
  use strict arg name, object
  return registry~register(name, object)
::method bind
  expose session registry model
  use strict arg id, element, trigger, behaviour, method
  session~selectElement(element)~selectEvent(trigger)
  spec = session~bindBehaviour(id, behaviour, method)
  model~addBinding(.WireBindingCompiler~new(registry)~compile(spec))
  return spec
::method load
  expose definition sources renderer model handles
  renderer~setDispatch(self)
  root = definition~load(renderer, sources, self)
  model~projection = .OodWireProjection~new(renderer, handles)
  return root
::method elementLoaded                     -- (the loader) an element with a semantic id: it is in the model
  expose model handles definition
  use strict arg id, h, kind
  handles[id] = h
  state = .WireElementState~new(id, kind)
  n = definition~byId(id)
  if n \== .nil then do
    t = definition~prop(n, "text"); if t \== .nil then state~setProperty("text", t)
    v = definition~prop(n, "value"); if v \== .nil then state~setProperty("value", v)
  end
  model~addElement(id, state)
::method virtualListLoaded                 -- (the loader) the declared resident window of a list
  expose lists
  use strict arg id, h, sourceName, start, count
  lists[id] = .array~of(h, sourceName, start, count)
::method run
  expose renderer
  return renderer~run
::method wireEvent unguarded               -- (the renderer) a semantic event
  expose port lists renderer ranges
  use strict arg source, trigger, detailKey = "", detailValue = .nil
  if trigger == "RangeRequested" & lists~hasIndex(source) then do
    l = lists[source]
    ranges~append(source detailValue l[4])
    renderer~showListRange(l[1], detailValue, l[4])     -- the window authority's answer
    return port~deliver(port~captureRange(source, detailValue~string, l[4]~string))
  end
  if trigger == "Changed" & detailKey == "value" then do
    state = self~model~element(source)
    if state \== .nil then state~setProperty("value", detailValue)
  end
  return port~dispatch(source, trigger, detailKey, detailValue)

/* The model's projection: an element's property, set on the renderer. */
::class OodWireProjection public
::method init
  expose renderer handles
  use strict arg renderer, handles
::method setElementProperty
  expose renderer handles
  use strict arg id, name, value
  h = handles[id]
  if h == .nil then return
  if value == .nil then value = ""
  if value == .true then value = "true"
  else if value == .false then value = "false"
  renderer~setProperty(h, name, value)

/* A synthetic list source, as the C demo's: n rows, "prefix:n" identities. */
::class OodWireSyntheticRows public
::method init
  expose total prefix
  use strict arg total, prefix
::method count
  expose total
  return total
::method range
  expose total prefix
  use strict arg start, count
  out = .array~new
  do i = start to min(total, start + count) - 1
    d = .directory~new
    d["IDENTITY"] = i
    d["STABLE"] = prefix":"i
    select
      when prefix == "folder" then do; d["FROM"] = ""; d["SUBJECT"] = "Mailbox" i; end
      when prefix == "message" then do; d["FROM"] = "sender@example.invalid"; d["SUBJECT"] = "Message" i; end
      otherwise do; d["FROM"] = ""; d["SUBJECT"] = prefix i; end
    end
    d["DATE"] = "2026-09-20"
    out~append(d)
  end
  return out

::requires "WireApplicationModel.cls"
::requires "WireApplicationController.cls"
::requires "WireRendererEventPort.cls"
::requires "WireBuilderSession.cls"
::requires "WireBehaviourRegistry.cls"
::requires "WireBindingCompiler.cls"
::requires "WireElementState.cls"
::requires "OodWireDefinition.cls"
