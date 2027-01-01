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

/* OodProject.cls -- a project: the forms of one application, and its
   documents (v0.60).  No ooDialog: the studio's tabs, the page and the tests
   use it alike.

   A 20-panel application is 20 forms.  Each form is one design (OodDesign),
   kept in its own designer program; each document is a Markdown text.  The
   studio opens any of them on a tab of its own, and as many tabs onto one of
   them as the person wants (its form, its code, its documentation beside it):
   every tab shows the one design or the one text, so a change made on one
   tab is on all of them.  The design tells its listeners (OodDesign's change
   bus); a document does the same (OodProjectDoc~setText).

   The project file (<name>.oodproj) is lines in the designer's idiom:
       project name=Bank
       form name=Logon file=Logon.rex doc=Logon
       form name=Accounts file=Accounts.rex
       doc name=Logon file=Logon.md
       doc name=Overview file=README.md
   Files are relative to the project file's folder.

   The overview: each form, and the forms it opens (its code makes another
   form of the project: .Accounts~new), as a Mermaid flowchart for the
   studio's chart (OodFlowChart).

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */

::class OodProject public
::attribute name
::attribute path                           -- the project file, or "" (not saved yet)
::attribute forms get                      -- .array of OodProjectForm, in the project's order
::attribute docs get                       -- .array of OodProjectDoc
::attribute dirty                          -- the project file itself has changed (a form or doc added, removed, renamed)
::attribute layout                         -- its code layout (v0.63): a layout's id or file ("" the person's own choice)
::method init
  expose forms docs listeners
  use strict arg name = "Project"
  self~name = name; self~path = ""; self~dirty = .false; self~layout = ""
  forms = .array~new; docs = .array~new; listeners = .array~new

/* ---- listeners: projectChanged(project, item, what) after a change to the
   project, one of its forms (what: the design's change) or its documents ---- */
::method addListener
  expose listeners
  use strict arg l
  do o over listeners; if o == l then return; end
  listeners~append(l)
::method removeListener
  expose listeners
  use strict arg l
  i = listeners~index(l)
  if i \== .nil then listeners~delete(i)
::method tell                              -- (its forms and documents) item changed
  expose listeners
  use strict arg item, what
  do l over listeners~copy
    call oodProjectTell l, self, item, what
  end

/* ---- forms ---- */
::method addForm                           -- a design as a form of the project; its name must be new here
  expose forms
  use strict arg design, file = ""
  n = design~getProp("form", "name")
  if self~formNamed(n) \== .nil then call oodRefuse oodT("project.err.formTwice", n)
  if file == "" then file = n".rex"
  f = .OodProjectForm~new(self, design, file)
  forms~append(f)
  self~dirty = .true
  self~tell(f, "ADDFORM")
  return f
::method newForm                           -- a new, empty design under a name not used here
  use strict arg base = "Form"
  i = self~forms~items + 1
  do while self~formNamed(base || i) \== .nil; i += 1; end
  return self~addForm(.OodDesign~new(base || i))
::method removeForm
  expose forms
  use strict arg f
  i = forms~index(f)
  if i == .nil then return
  forms~delete(i)
  f~detach
  self~dirty = .true
  self~tell(f, "REMOVEFORM")
::method formNamed                         -- by its form name, or .nil
  expose forms
  use strict arg n
  do f over forms; if f~name~caselessEquals(n) then return f; end
  return .nil
::method formOf                            -- the entry of a design, or .nil
  expose forms
  use strict arg d
  do f over forms; if f~design == d then return f; end
  return .nil

/* ---- documents ---- */
::method addDoc
  expose docs
  use strict arg name, file = "", text = ""
  if self~docNamed(name) \== .nil then call oodRefuse oodT("project.err.docTwice", name)
  if file == "" then file = name".md"
  d = .OodProjectDoc~new(self, name, file, text)
  docs~append(d)
  self~dirty = .true
  self~tell(d, "ADDDOC")
  return d
::method docNamed
  expose docs
  use strict arg n
  do d over docs; if d~name~caselessEquals(n) then return d; end
  return .nil
::method docFor                            -- a form's documentation: its document, made the first time it is asked for
  use strict arg f
  if f~docName \== "" then do
    d = self~docNamed(f~docName)
    if d \== .nil then return d
  end
  n = f~name
  d = self~docNamed(n)
  if d == .nil then d = self~addDoc(n, n".md", "#" f~design~getProp("form", "title") || "0a"x || "0a"x)
  f~docName = n
  self~dirty = .true
  return d

/* ---- the overview ---- */
::method links                             -- .array of .array(from form, to form): the forms each form's code opens
  expose forms
  out = .array~new
  do a over forms
    code = a~design~allCode~upper
    do b over forms
      if a == b then iterate
      if code~pos("." || b~name~upper || "~NEW") > 0 then out~append(.array~of(a, b))
    end
  end
  return out
::method screensOf                         -- (v0.100) the Android screens a screen's code opens (.Name~new), and those they open: an array of forms
  expose forms
  use strict arg design
  links = self~links; found = .array~new
  todo = .array~of(design)
  do while todo~items > 0
    d = todo[1]; todo~delete(1)
    do l over links
      if l[1]~design \== d | l[2]~design == design then iterate
      if l[2]~design~getProp("form", "target") \== "android" then iterate
      if found~hasItem(l[2]) then iterate
      found~append(l[2]); todo~append(l[2]~design)
    end
  end
  return found
::method joinScreens                       -- every screen's program requires the programs of the screens it opens; .true: something was added
  expose forms
  added = .false
  do l over self~links
    a = l[1]~design; b = l[2]
    if a~getProp("form", "target") \== "android" | b~design~getProp("form", "target") \== "android" then iterate
    f = filespec("name", b~file)
    if a~requires~hasItem(f) then iterate
    a~addRequire(f); l[1]~dirty = .true; added = .true
  end
  return added
::method overview                          -- the forms and their links, as Mermaid (for OodFlowMermaid~read)
  expose forms
  out = .array~of("flowchart TD")
  do f over forms
    t = f~design~getProp("form", "title")~changeStr('"', "'")
    out~append("  " || f~name || '["' || t || " (" || f~name || ')"]')
  end
  do l over self~links
    out~append("  " || l[1]~name || " --> " || l[2]~name)
  end
  return out~makeString("L", "0a"x)

::method summary                           -- (v0.71) what a view draws its tabs and overview from: one line each, fields by tabs
  expose forms docs                        --   FORM name title docName dirty / DOC name file dirty / LINK from to / LAYOUT id
  tab = "09"x
  out = .array~new
  do f over forms
    out~append("FORM" || tab || f~name || tab || f~design~getProp("form", "title") || tab || f~docName || tab || (f~dirty = 1))
  end
  do d over docs; out~append("DOC" || tab || d~name || tab || d~file || tab || (d~dirty = 1)); end
  do l over self~links; out~append("LINK" || tab || l[1]~name || tab || l[2]~name); end
  out~append("LAYOUT" || tab || self~layout)
  return out~makeString("L", "0a"x)

/* ---- the file ---- */
::method folder                            -- where its files are: the project file's folder, else here
  if self~path == "" then return directory()
  return filespec("location", .File~new(self~path)~absolutePath)~strip("T", .File~separator)
::method fileOf                            -- a project-relative file, as a path
  use strict arg rel
  if rel~left(1) == "/" | rel~substr(2, 1) == ":" then return rel
  return self~folder || .File~separator || rel
::method text                              -- the project file's lines
  expose forms docs
  out = .array~of("project name="oodQ(self~name))
  if self~layout \== "" then out~append("layout use="oodQ(self~layout))
  do f over forms
    l = "form name="oodQ(f~name) "file="oodQ(f~file)
    if f~docName \== "" then l = l "doc="oodQ(f~docName)
    out~append(l)
  end
  do d over docs; out~append("doc name="oodQ(d~name) "file="oodQ(d~file)); end
  return out~makeString("L", "0a"x) || "0a"x
::method save                              -- the project file, every changed form's program and every changed document; "" or why not
  expose forms docs
  use strict arg p = (self~path)
  if p == "" then return oodT("project.err.noPath")
  self~path = p
  signal on syntax name failed
  signal on notready name failed
  self~joinScreens
  do f over forms
    if \f~dirty, SysFileExists(self~fileOf(f~file)) then iterate
    call oodProjectWrite self~fileOf(f~file), f~design~generate
    f~dirty = .false
  end
  do d over docs
    if \d~dirty, SysFileExists(self~fileOf(d~file)) then iterate
    call oodProjectWrite self~fileOf(d~file), d~text
    d~dirty = .false
  end
  call oodProjectWrite p, self~text
  self~dirty = .false
  return ""
failed:
  c = condition("O")
  why = c["MESSAGE"]
  if c["ADDITIONAL"] \== .nil then if c["ADDITIONAL"]~items > 0 then why = c["ADDITIONAL"][1]
  return oodT("project.err.unsaved", p, why)
::method read class                        -- a project from its file; a form whose program cannot be read is refused, and why
  use strict arg p
  s = .stream~new(p)
  if s~query("exists") == "" then call oodRefuse oodT("project.err.noFile", p)
  s~open("READ"); lines = s~charIn(1, s~chars)~makeArray("0a"x); s~close
  return self~assemble(lines, .nil, .File~new(p)~absolutePath)

/* ---- (v0.71) the bundle: the whole project in one text, for a place with
   no folder to keep its files in (the page: one download, one file to
   open).  The project file, then each form's program and each document:
     -- ooDialog Designer project bundle 1
     == PROJECT CHARS n
     <the project file's n characters>
     == FILE CHARS n NAME <its file, as the project file names it>
     <its n characters>
   Each part is counted in characters, so a program or a document may hold
   anything, a line like these included. ---- */
::constant bundleHead "-- ooDialog Designer project bundle 1"
::method bundle                            -- the project, its forms' programs and its documents, as one text
  expose forms docs
  nl = "0a"x
  t = self~text
  out = .mutableBuffer~new(self~class~bundleHead || nl)
  out~append("== PROJECT CHARS" t~length || nl || t || nl)
  do f over forms
    t = f~design~generate
    out~append("== FILE CHARS" t~length "NAME" f~file || nl || t || nl)
  end
  do d over docs
    t = d~text
    out~append("== FILE CHARS" t~length "NAME" d~file || nl || t || nl)
  end
  return out~string
::method fromBundle class                  -- a project from its bundle; a bundle that is not one, or is cut short, is refused, and why
  use strict arg text
  nl = "0a"x
  at = text~pos(nl)
  if at = 0 then call oodRefuse oodT("project.err.notBundle")
  if text~left(at - 1)~strip("T", "0d"x) \== self~bundleHead then call oodRefuse oodT("project.err.notBundle")
  at = at + 1
  files = .directory~new
  project = .nil
  do while at <= text~length
    e = text~pos(nl, at)
    if e = 0 then e = text~length + 1
    head = text~substr(at, e - at)~strip("T", "0d"x)
    at = e + 1
    if head~strip == "" then iterate
    parse var head "==" kind "CHARS" n rest
    kind = kind~strip
    if \n~datatype("W") | (kind \== "PROJECT" & kind \== "FILE") then call oodRefuse oodT("project.err.badBundle", head)
    if at + n - 1 > text~length then call oodRefuse oodT("project.err.shortBundle", head)
    body = text~substr(at, n)
    at = at + n + 1                        -- (and its line end)
    if kind == "PROJECT" then project = body
    else do
      parse var rest "NAME" name
      files[name~strip] = body
    end
  end
  if project == .nil then call oodRefuse oodT("project.err.badBundle", self~bundleHead)
  return self~assemble(project~makeArray(nl), files, "")
::method assemble class private            -- a project from its file's lines; each file from files (a bundle) or, with .nil, from the disk
  use strict arg lines, files, path
  pr = self~new
  pr~path = path
  docOf = .directory~new
  do l over lines
    l = l~strip("T", "0d"x)~strip
    if l == "" | l~left(2) == "--" then iterate
    f = oodFields(l)
    select
      when f["*"] == "project" then pr~name = oodAt(f, "NAME")
      when f["*"] == "layout" then pr~layout = oodAt(f, "USE")
      when f["*"] == "form" then do
        file = oodAt(f, "FILE")
        if files == .nil then t = oodProjectReadText(pr~fileOf(file))
        else t = files[file]
        if t == .nil then call oodRefuse oodT("project.err.noForm", file)
        e = pr~addForm(.OodDesign~fromSource(t), file)
        e~dirty = .false
        if oodAt(f, "DOC") \== "" then docOf[e~name~upper] = oodAt(f, "DOC")
      end
      when f["*"] == "doc" then do
        file = oodAt(f, "FILE")
        if files == .nil then t = oodProjectReadText(pr~fileOf(file))
        else t = files[file]
        if t == .nil then t = ""
        d = pr~addDoc(oodAt(f, "NAME"), file, t)
        d~dirty = .false
      end
      otherwise nop                        -- (a later version's line: kept out, not refused)
    end
  end
  do e over pr~forms
    if docOf~hasIndex(e~name~upper) then e~docName = docOf[e~name~upper]
  end
  pr~dirty = .false
  return pr

/* ---- a form of the project: its design, its file, whether it has changed;
   it listens to its design and tells the project ---- */
::class OodProjectForm public
::attribute project get
::attribute design get
::attribute file                           -- relative to the project's folder
::attribute dirty
::attribute docName                        -- its documentation's document, or ""
::method init
  expose project design
  use strict arg project, design, file
  self~file = file; self~dirty = .true; self~docName = ""
  design~addListener(self)
::method name                              -- the form's name: its class in the program
  expose design
  return design~getProp("form", "name")
::method path
  expose project
  return project~fileOf(self~file)
::method modelChanged                      -- (the design's change bus)
  expose project
  use strict arg d, what, args
  self~dirty = .true
  project~tell(self, what)
::method detach
  expose design
  design~removeListener(self)
::method replaceDesign                     -- another design in its place (a recovery, a repository's text)
  expose design project
  use strict arg d
  design~removeListener(self)
  design = d
  design~addListener(self)
  self~dirty = .true
  project~tell(self, "REPLACE")

/* ---- a document of the project: Markdown text; whoever changes it says so,
   and every other view of it is told ---- */
::class OodProjectDoc public
::attribute project get
::attribute name
::attribute file
::attribute text get
::attribute dirty
::attribute kit                            -- (v0.64) what the editor is given for its language (OodRulesKit), or .nil: Markdown
::method init
  expose project text views
  use strict arg project, name, file, text = ""
  self~name = name; self~file = file; self~dirty = .true; self~kit = .nil
  views = .array~new
::method setText                           -- the new text; by: the view it came from (not told again)
  expose project text views
  use strict arg new, by = .nil
  if new == text then return
  text = new
  self~dirty = .true
  do v over views~copy
    if v \== by then call oodProjectDocTell v, self, by
  end
  project~tell(self, "SETTEXT")
::method addView                           -- view~docChanged(doc, by) when another view changes it
  expose views
  use strict arg v
  do o over views; if o == v then return; end
  views~append(v)
::method removeView
  expose views
  use strict arg v
  i = views~index(v)
  if i \== .nil then views~delete(i)
::method path
  expose project
  return project~fileOf(self~file)

::routine oodProjectTell
  use strict arg l, project, item, what
  signal on syntax name failed
  l~projectChanged(project, item, what)
failed:
  return
::routine oodProjectDocTell
  use strict arg v, doc, by
  signal on syntax name failed
  v~docChanged(doc, by)
failed:
  return
::routine oodProjectWrite
  use strict arg p, t
  s = .stream~new(p)
  s~open("WRITE REPLACE")
  s~charOut(t)
  s~close
::routine oodProjectReadText              -- a file's text, or .nil
  use strict arg p
  s = .stream~new(p)
  if s~query("exists") == "" then return .nil
  s~open("READ"); t = s~charIn(1, s~chars); s~close
  return t

::requires "OodDesigner.cls"
