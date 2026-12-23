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

/* QueuesPlugin.cls -- the Alchemy Queue Fabric on a tab of the studio (v0.62):
   its queues with their depths, a queue's waiting packages and its recent
   traffic; New queue, Put, Get, Delete queue and Refresh.

   It works on the queue manager a program in the studio uses, so a test can
   watch and drive the queues while the program runs:
     .local["OOD.QUEUE.MANAGER"]   the manager it shows: a program run in the
                                   studio uses it (or puts its own there);
                                   when none is there, the view makes one in
                                   memory (no journal) and puts it there.
   The view acts as principal "admin" (OOD.QUEUE.PRINCIPAL changes it): a
   manager that refuses it says so on the status line.  A queue's triggers
   (PUT, GET, CLAIM, ACK, NACK, EXPIRE, DEAD_LETTER) draw the tab again as
   the program works.
   Queue Fabric: oorexx_queue_fabric_v0.9-dev10 (ChatGPT), with Alchemy
   Objects v0.8 and crypto v0.1.
   Architecture: Tom Dyer.  Queue Fabric: ChatGPT.  This plugin: Claude
   (Opus 5.5).                                                              */

::requires "OodPlugins.cls"
::requires "OodPluginViews.cls"

::class QueuesPlugin public subclass OodPlugin
::method resources
  return .resources
::method provides
  return "view"
::method init
  use strict arg id = "queues"
  self~init:super(id)
  self~language("")
::method views
  return .array~of(.array~of("queues", self~nls("q.label")))
::method openView
  use strict arg kind, context
  return .QueueFabricView~new(self, context)
::method estate                            -- the Queue Fabric loaded (once): "" or why not
  expose loaded
  if var("LOADED") then return ""
  dir = ""
  if self~host \== .nil then dir = self~host~folder
  signal on syntax name refused
  f = oodEstateUse(dir, .array~of("oorexx_crypto_v0.1/src", "alchemy_objects_v0.8/src", "oorexx_queue_fabric_v0.9-dev10/src"), "ObjectQueueFabric.cls")
  .context~package~loadPackage(f)
  loaded = .true
  return ""
refused:
  c = condition("O")
  if c["ADDITIONAL"] \== .nil then if c["ADDITIONAL"]~items > 0 then return c["ADDITIONAL"][1]
  return c["MESSAGE"]

::class QueueFabricView public subclass OodPluginView
::attribute plugin
::attribute manager
::attribute principal
::attribute why                            -- why there is no manager ("" there is)
::method init
  expose watched
  use strict arg plugin, context = .nil
  self~init:super(context)
  self~plugin = plugin
  self~label = plugin~nls("q.label")
  watched = .set~new
  self~manager = .nil
  self~principal = .local["OOD.QUEUE.PRINCIPAL"]
  if self~principal == .nil then self~principal = "admin"
  self~why = plugin~estate
  if self~why == "" then self~attach
::method attach private                    -- the program's manager, else one in memory for it
  m = .local["OOD.QUEUE.MANAGER"]
  if m == .nil then do
    m = .context~package~findClass("ObjectQueueManager")~new("", .context~package~findClass("QueueGraphPayloadCodec")~new, self~principal)
    .local["OOD.QUEUE.MANAGER"] = m
  end
  self~manager = m
::method columns
  p = self~plugin
  return .array~of(.array~of(p~nls("q.col.queue"), 35), .array~of(p~nls("q.col.type"), 24), .array~of(p~nls("q.col.ready"), 15), -
    .array~of(p~nls("q.col.inflight"), 17), .array~of(p~nls("q.col.total"), 15), .array~of(p~nls("q.col.capacity"), 19))
::method queueNames                        -- the queues, in the manager's order
  out = .array~new
  if self~manager == .nil then return out
  do q over self~manager~queues; out~append(q~name); end
  return out
::method rows
  out = .array~new
  if self~manager == .nil then return out
  self~watch
  do q over self~manager~queues
    d = self~manager~depth(q~name, self~principal)
    if d~ok then do
      v = d~value
      cap = q~maxDepth
      if cap = 0 then cap = "-"
      out~append(.array~of(q~name, q~lifecycle, v["ready"], v["inflight"], v["total"], cap))
    end
    else out~append(.array~of(q~name, q~lifecycle, "?", "?", "?", d~code))
  end
  return out
::method detail
  use strict arg n
  p = self~plugin
  if self~manager == .nil then return p~nls("q.noManager", self~why)
  names = self~queueNames
  if n < 1 | n > names~items then return p~nls("q.howTo")
  name = names[n]
  q = self~manager~queue(name)
  out = .array~of(p~nls("q.queue", name, q~lifecycle, q~securityDomain, q~state))
  out~append("")
  out~append(p~nls("q.packages"))
  k = 0
  do pk over self~manager~authorisedPackages(self~principal)
    if \pk~currentQueue~caselessEquals(name) then iterate
    k += 1
    out~append("  " pk~packageId " " p~nls("q.prio") pk~priority " " pk~state " " oodQfShow(pk~payload))
  end
  if k = 0 then out~append("  " p~nls("q.none"))
  out~append("")
  out~append(p~nls("q.traffic"))
  t = self~manager~traffic
  shown = 0
  do i = t~items to 1 by -1 while shown < 10
    e = t[i]
    if \e~queueName~caselessEquals(name) then iterate
    shown += 1
    ok = "ok"
    if \e~success then ok = p~nls("q.refused")
    out~append("  " e~timestamp " " e~eventType " " e~packageId " " e~principal " " ok)
  end
  if shown = 0 then out~append("  " p~nls("q.none"))
  return out~makeString("L", "0a"x)
::method actions
  p = self~plugin
  return .array~of(.array~of("new", p~nls("q.act.new")), .array~of("put", p~nls("q.act.put")), .array~of("get", p~nls("q.act.get")), -
    .array~of("delete", p~nls("q.act.delete")), .array~of("refresh", p~nls("q.act.refresh")))
::method inputCue
  return self~plugin~nls("q.cue")
::method act
  use strict arg id, n, input
  p = self~plugin
  m = self~manager
  if m == .nil then return p~nls("q.noManager", self~why)
  if id == "refresh" then return p~nls("q.refreshed", m~queues~items)
  if id == "new" then do
    if input~strip == "" then return p~nls("q.needName")
    r = m~createQueue(input~strip, "TEMPORARY", "DEFAULT", 0, self~principal)
    if \r~ok then return p~nls("q.failed", p~nls("q.act.new"), r~code, r~detail)
    self~watch
    self~chosenRow = m~queues~items
    return p~nls("q.made", input~strip)
  end
  names = self~queueNames
  if n < 1 | n > names~items then return p~nls("q.chooseQueue")
  name = names[n]
  select
    when id == "put" then do
      if input == "" then return p~nls("q.needText")
      r = m~put(name, input, .nil, self~principal)
      if \r~ok then return p~nls("q.failed", p~nls("q.act.put"), r~code, r~detail)
      return p~nls("q.put", name, r~value~packageId)
    end
    when id == "get" then do
      r = m~get(name, self~principal)
      if \r~ok then return p~nls("q.failed", p~nls("q.act.get"), r~code, r~detail)
      return p~nls("q.got", name, r~value~packageId, oodQfShow(r~value~payload))
    end
    when id == "delete" then do
      r = m~deleteQueue(name, self~principal)
      if \r~ok then return p~nls("q.failed", p~nls("q.act.delete"), r~code, r~detail)
      return p~nls("q.deleted", name)
    end
    otherwise return ""
  end
::method watch private                     -- each queue's triggers draw the tab again (registered once a queue)
  expose watched
  m = self~manager
  if m == .nil then return
  target = .context~package~findClass("QueueDirectTriggerTarget")~new(self, "onQueueTrigger")
  do q over m~queues
    if watched~hasIndex(q~queueId) then iterate
    watched~put(q~queueId)
    do kind over .array~of("PUT", "GET", "CLAIM", "ACK", "NACK", "EXPIRE", "DEAD_LETTER")
      m~registerTrigger(q~name, kind, target, 0, self~principal)   -- (refused for a principal without MANAGE: then not watched)
    end
  end
::method onQueueTrigger unguarded          -- a queue changed: the tab drawn again
  use arg event
  self~changed
  return .true

::routine oodQfShow                        -- a payload, short, on one line
  use strict arg v
  signal on syntax name other
  if v~isA(.String) then t = v
  else if v~isA(.Collection) then t = v~class~id "(" || v~items || ")"
  else t = v~objectName
  t = t~changeStr("0a"x, " ")~changeStr("0d"x, " ")
  if t~length > 60 then t = t~left(57) || "..."
  return t
other:
  return "?"

::resource strings.en
q.label = Queue Fabric
q.col.queue = Queue
q.col.type = Type
q.col.ready = Ready
q.col.inflight = In flight
q.col.total = Total
q.col.capacity = Capacity
q.noManager = The Queue Fabric cannot be used here: %1
q.howTo = Choose a queue for its waiting packages and its traffic.  A program run in the studio finds this manager in .local["OOD.QUEUE.MANAGER"].
q.queue = Queue %1: %2, security domain %3, %4.
q.packages = Waiting and in flight:
q.prio = priority
q.none = (none)
q.traffic = Its last traffic, newest first:
q.refused = refused
q.act.new = New queue
q.act.put = Put
q.act.get = Get
q.act.delete = Delete queue
q.act.refresh = Refresh
q.cue = The input line is a new queue's name, or the text to put.
q.refreshed = %1 queue(s).
q.needName = Type the new queue's name in the input line.
q.needText = Type the text to put in the input line.
q.chooseQueue = Choose a queue first.
q.failed = %1 was refused: %2 %3
q.made = Queue %1 made.
q.put = Put on %1: %2.
q.got = Got from %1: %2, %3.
q.deleted = Queue %1 deleted.
::END
::resource strings.de
q.label = Queue Fabric
q.col.queue = Warteschlange
q.col.type = Art
q.col.ready = Bereit
q.col.inflight = In Arbeit
q.col.total = Gesamt
q.col.capacity = Höchstens
q.noManager = Die Queue Fabric kann hier nicht verwendet werden: %1
q.howTo = Eine Warteschlange wählen, um ihre wartenden Pakete und ihren Verkehr zu sehen.  Ein im Studio laufendes Programm findet diesen Manager in .local["OOD.QUEUE.MANAGER"].
q.queue = Warteschlange %1: %2, Sicherheitsbereich %3, %4.
q.packages = Wartend und in Arbeit:
q.prio = Priorität
q.none = (keine)
q.traffic = Ihr letzter Verkehr, neuester zuerst:
q.refused = abgelehnt
q.act.new = Neue Schlange
q.act.put = Einstellen
q.act.get = Abholen
q.act.delete = Schlange löschen
q.act.refresh = Auffrischen
q.cue = Die Eingabezeile ist der Name einer neuen Warteschlange oder der einzustellende Text.
q.refreshed = %1 Warteschlange(n).
q.needName = Den Namen der neuen Warteschlange in die Eingabezeile schreiben.
q.needText = Den einzustellenden Text in die Eingabezeile schreiben.
q.chooseQueue = Zuerst eine Warteschlange wählen.
q.failed = %1 wurde abgelehnt: %2 %3
q.made = Warteschlange %1 angelegt.
q.put = In %1 eingestellt: %2.
q.got = Aus %1 abgeholt: %2, %3.
q.deleted = Warteschlange %1 gelöscht.
::END
