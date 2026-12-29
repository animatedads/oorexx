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

/* OodPluginViews.cls -- plugin views (v0.62): a plugin's own kind of tab in
   the studio, drawn from data, so the plugin has no ooDialog code, is tested
   without a dialog, and shows the same on Windows, Linux Qt6 and the page.

   A plugin that offers views says so in plugins/index.txt (provides = view)
   and answers
       views                     .array of .array(kind, label)
       openView(kind, context)   an OodPluginView
   context (OodStudioViewContext, or a test's own) answers design, project,
   runDialog (the program running in the studio, or .nil), runFolder and
   language.

   The studio shows a view as a list (columns, rows), the chosen row's detail,
   an input line and up to eight buttons (actions).  A button calls
   act(id, row, input); its answer is said on the status line.  A view whose
   data changes on its own (a queue's trigger, say) calls changed, and the
   studio draws it again.

   (v0.64) A view may also give the studio's chart a graph for the chosen
   row (graph(n): an OodFlowGraph, or .nil for none), drawn in the centre
   while its tab is shown, and hear the chart's clicks (graphEvent(event,
   node, n): the status line's text).  After an action it may ask for a
   project document on its tab (showDoc: .array(doc, start, length), the
   span chosen in the editor when length > 0).  doc(n): a project document
   the studio edits for row n in its pane, above the buttons (a rule's
   source), with the document's own kit (language, completion, check).

   Estate packages a view uses are found where the plugins were laid out
   (plugins/estate/...), else in ESTATE_PACKAGES, and put on REXX_PATH before
   the plugin loads them (oodEstateUse).

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */

::class OodPluginView public
::attribute label                          -- the tab's text
::attribute listener                       -- told pluginViewChanged(view) when its data changes
::attribute context                        -- what the studio gives it
::attribute chosenRow                      -- (the view, after an action) the row to choose now: a queue or object it made (0: as it was)
::attribute inputText                      -- (the studio) what its input line held when its tab was left
::attribute showDoc                        -- (the view, after an action) .array(doc, start, length [, "HERE"]): a document to show (.nil: none); HERE (v0.85): in the view, when it shows it
::method init
  use strict arg context = .nil
  self~context = context; self~label = "View"; self~listener = .nil; self~chosenRow = 0; self~inputText = ""; self~showDoc = .nil
::method dirty                             -- (a tab's * mark) its own data unsaved: none by default
  return .false
::method columns                           -- .array of .array(title, width in dialog units)
  return .array~new
::method rows                              -- .array of .array of cells (strings), one a row
  return .array~new
::method detail                            -- the text under the list for row n (0: none chosen)
  use strict arg n
  return ""
::method enterAct                          -- (v0.86) the button that Enter in the input line presses: its id; "" for none
  return ""
::method detailFixed                       -- (v0.85) .true: the detail in a fixed font, its columns under each other, as on the page; .false: in the dialog's own (the studio)
  return .true
::method actions                           -- .array of .array(id, label): the buttons, at most eight
  return .array~new
::method inputCue                          -- what the input line is for (said when the view is shown)
  return ""
::method act                               -- a button: the status line's text (what was done, or why not)
  use strict arg id, n, input
  return ""
::method refresh                           -- its data read again
  return
::method graph                             -- (v0.64) the chart's graph for row n: an OodFlowGraph, or .nil (no chart)
  use strict arg n
  return .nil
::method graphEvent                        -- (v0.64) a click on the chart: the status line's text
  use strict arg event, node, n
  return ""
::method doc                               -- (v0.64) a project document to edit above the buttons for row n, or .nil
  use strict arg n
  return .nil
::method close                             -- its tab closed
  return
::method changed                           -- (the view) its data changed: its tab is drawn again
  l = self~listener
  if l == .nil then return
  signal on syntax name skip
  l~pluginViewChanged(self)
skip:
  return

/* An estate package's folders on REXX_PATH, and the path of a file of it, for
   the plugin to load in its own package:
       .context~package~loadPackage(oodEstateUse(dir, dirs, "ObjectQueueFabric.cls"))
   dirs: folders relative to the estate's packages, found where the plugins
   were laid out (pluginsDir/estate/...), else in ESTATE_PACKAGES.  Refused
   (93.900) when one is not there. */
::routine oodEstateUse public
  use strict arg pluginsDir, dirs, file
  sep = ":"
  if .File~separator == "\" then sep = ";"
  e = value("ESTATE_PACKAGES", , "ENVIRONMENT")
  found = ""
  do d over dirs
    p = ""
    if pluginsDir \== "" then if SysIsFileDirectory(pluginsDir"/estate/"d) then p = pluginsDir"/estate/"d
    if p == "", e \== "" then if SysIsFileDirectory(e"/"d) then p = e"/"d
    if p == "" then call oodRefuse oodT("view.err.noEstate", d)
    old = value("REXX_PATH", , "ENVIRONMENT")
    if (sep || old || sep)~pos(sep || p || sep) = 0 then call value "REXX_PATH", p || sep || old, "ENVIRONMENT"
    if SysIsFile(p"/"file) then found = p"/"file
  end
  if found == "" then call oodRefuse oodT("view.err.noEstate", file)
  return found

::requires "OodUi.cls"
