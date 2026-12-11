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

/* OodUi.cls -- the ooDialog Designer's own texts, in every language it has:
   ::RESOURCE strings.<language>, key = text, read by OodNls (OodNls.cls), the
   same language support the designer writes into the programs it makes.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).  German: Claude (Opus 5.5),
   to be checked by a German speaker.

   .OodUi~use(lang)       the designer's language ("" or de-DE, de_AT, fr...);
                          answers the one used (no table: en)
   .OodUi~text(key, ...)  a text; %1, %2, ... take the arguments
   oodT(key, ...)         the same, as a routine, for the designer's messages
   .OodUi~tableLines      key TAB text per line, for the page
   .OodUi~languages       the languages the designer has, the base first

   A language is added by adding a ::RESOURCE strings.<language> here with the
   keys of strings.en; a key it lacks shows in English. */

::requires "OodNls.cls"

::class OodUi public inherit OodNls
::method module_version class
  return "0.10.0"
::method module_lastChanged class
  return "2026-11-15"
::method module_version
  return "0.10.0"
::method module_lastChanged
  return "2026-11-15"

::attribute current class

::method use class
  use strict arg lang = ""
  ui = self~new
  used = ui~nlsUse(lang, "en", .resources)   -- this package's tables
  self~current = ui
  return used

::method text class
  use strict arg key, ...
  if \self~current~isA(.OodUi) then self~use   -- (an attribute never set is its own name)
  forward to (self~current) message "NLS"

::method tableLines class
  if \self~current~isA(.OodUi) then self~use   -- (an attribute never set is its own name)
  return self~current~nlsTableLines

::method languages class
  out = "en"
  do name over .resources~allIndexes~sort
    if name~left(8) == "STRINGS.", name \== "STRINGS.EN" then out = out name~substr(9)~lower
  end
  return out

::routine oodT public
  use strict arg key, ...
  return .OodUi~sendWith("TEXT", arg(1, "A"))

::resource strings.en
-- the page
ui.name = ooDialog Designer
ui.footer = Architecture: Tom Dyer.  Designer code: Claude (Opus 5.5).  ooDialog/WASM: Claude (Fable 5.2).  ooRexx/WASM runtime and the Rexx Parser (graph view): Josep Maria Blasco.  ooDialog: the ooRexx project (CPL 1.0).
ui.lang.tip = The designer's own language
ui.lang.now = The designer speaks %1 now.
ex.tip = Start from
ex.new = New dialog
ex.calculator = Calculator (EDM2 DrDialog review)
ex.threads = Threads and a timer
ex.contacts = Tabs, list view and menu
ex.gadgets = Tree view, track bar, date picker
ex.mover = A box the arrow keys move (drawing area, timer, keys)
ex.platformer = Platformer on ChatGPT's game core (install it with Libraries…)
ex.contactsDE = Contacts in English and German (Strings…)
ex.people = A person over five tables (bound to an object)
btn.open = Open…
btn.open.tip = Open a .rex made with the designer
btn.save = Save .rex
btn.save.tip = Download the program (it carries its design)
btn.program = Program
btn.program.tip = Show the ooRexx this design writes
btn.libraries = Libraries…
btn.libraries.tip = Connect to a source of ooRexx libraries and use one
btn.strings = Strings…
btn.strings.tip = The texts in each language: ::RESOURCE strings.<language>
btn.trace = ▶ Trace
btn.trace.tip = Run it, recording each step of the event code with its variables
btn.run = ▶ Run
btn.run.tip = Run it with ooDialog on ooRexx/WASM
btn.stop = Stop
btn.insert = Insert…
btn.insert.tip = Insert an action on a control
btn.add = Add
btn.close = Close
btn.copy = Copy
btn.remove = Remove
lang.label = Language
lang.tip = Show the design, and run it, in this language
lang.base = %1 (base)
lang.shown = Shown in %1; ▶ Run runs in it too.
lang.shownBase = Shown in the base language, %1.
lang.tooLong = Too long here: %1.
lang.tooLong.tip = %1: the text is too long for the control in %2
palette.title = Controls
palette.hint = Drag onto the form, or click to add.
tray.aria = Non-visual controls
side.properties = Properties
side.variables = Variables
side.variables.hint = (the dialog's attributes)
side.libraries = Libraries
side.shared = Shared scope
tree.aria = Objects and events
tree.methods = methods
tree.newMethod = new method name
tree.openAll = Open all
tree.openAll.tip = Show the events of every control
tree.closeAll = Close all
tree.closeAll.tip = Show only the controls, with the count of events that have code
tree.codedOnly = With code only
tree.codedOnly.tip = Show only controls and events that have code
tree.allCode = All code
tree.allCode.tip = All the code of this form in one place, to read straight through
tree.open.tip = Show its events
tree.close.tip = Hide its events
tree.count.tip = %1 event(s) with code
allCode.title = All the code of %1
allCode.close = Back to one piece
allCode.open.tip = Open this piece in the code pane
allCode.none = No code yet: pick an event and write some.
code.pick = Pick an event or a method
code.pickFirst = Pick an event or a method first.
code.method = method %1  →  self~%1(...)
code.placeholder = Rexx for this event.  Controls are methods of self: self~lcd~setText("0").  Drag a control from the list on the left onto this pane for its actions.
thread.label = Runs on
thread.ui = the dialog's thread
thread.bg = its own thread (background)
thread.nowBg = %1 %2 now replies at once and runs on its own thread: the dialog keeps answering.
thread.nowUi = %1 %2 runs on the dialog's thread.
insert.head = Insert an action on…
view.aria = Show the code as
view.code = Code
view.graph = Graph
view.both = Both
out.aria = Program output
-- status
st.ready = Ready.  Drag a control onto the form.
st.noStart = Could not start:
st.added = Added %1.  Rename it in Properties; its events are in the list below.
st.removed = Removed %1 and its events.
st.copied = Copied.
st.saved = Saved %1: the program, with its design inside.
st.opened = Opened %1.
st.new = New dialog.
st.running = Running %1…
st.tracing = Tracing %1…
st.ended = %1 ended, rc %2.
st.runFailed = Run failed: %1
tab.showPage = Show page %1 while designing
tab.designing = %1: designing page %2.  A control's "page" property puts it on a page.
-- properties
prop.form = Form
prop.remove = Remove %1
prop.opts = styles
prop.exstyles = extended
prop.page.always = — (always shown)
prop.role.ok = OK (IDOK, default)
prop.role.cancel = Cancel (IDCANCEL)
prop.name = name
prop.title = title
prop.text = text
prop.x = x
prop.y = y
prop.w = width
prop.h = height
prop.items = items (a|b|c)
prop.groupstart = starts group
prop.interval = interval (s)
prop.erase = clear before DRAW
prop.columns = columns (Title:width|…)
prop.nodes = nodes (a|.child|..grandchild)
prop.rows = rows (a;b|c;d)
studio.title = ooDialog Designer: %1
studio.ready = Choose a kind in the palette, then click on the form to place it.
studio.kind = kind
studio.menu.file = &File
studio.menu.edit = &Edit
studio.menu.layout = &Layout
studio.menu.help = &Help
studio.new = &New
studio.open = &Open...
studio.save = &Save
studio.saveAs = Save &as...
studio.exit = E&xit
studio.delete = &Delete
studio.selectAll = Select &all
studio.alignLeft = Align &left
studio.alignTop = Align &top
studio.alignRight = Align &right
studio.alignBottom = Align &bottom
studio.sameWidth = Same &width
studio.sameHeight = Same &height
studio.grid = Snap to &grid
studio.about = &About
studio.aboutText = ooDialog Designer %1, native front end (phase 1). Architecture: Tom Dyer. Code: Claude (Opus 5.5).
studio.place = Click on the form to place a %1 (Esc: no).
studio.added = Added %1.
studio.moved = Moved or sized %1.
studio.selected = %1 selected.
studio.deleted = Deleted %1.
studio.noEvents = %1 has no events.
studio.menu.run = &Run
studio.run = &Run
studio.trace = &Trace
studio.toggleBreak = Toggle &breakpoint
studio.clearBreaks = &Clear breakpoints
studio.prevStep = &Previous step
studio.nextStep = &Next step
studio.endTrace = &End the trace
studio.stepPrev = < Step
studio.stepNext = Step >
studio.block = Block %1, line %2.
studio.breakSet = Breakpoint at block %1 (line %2).
studio.breakGone = No breakpoint at block %1 (line %2).
studio.breaksCleared = Breakpoints cleared.
studio.noCode = Open an event or a method first.
studio.noBlock = Line %1 has no block a trace can stop at.
studio.runGoing = A run is going: close its window first.
studio.running = Running %1 ...
studio.tracing = Tracing %1 ...
studio.ended = %1 ended (%2).
studio.runFailed = %1 failed: %2
studio.paused = Paused.
studio.resumed = Running again.
studio.step = Step %1 of %2: %3, block %4.
studio.ownThread = (own thread)
studio.dropped = (%1 more not kept)
studio.vars = Variables
studio.varsChanged = Changed
studio.noTrace = No trace: Run, Trace first.
studio.traceEnded = The trace is closed.
studio.breakTitle = Breakpoint
studio.continue = Continue
studio.toEnd = Run to the end
studio.tree.form = Form %1
studio.tree.methods = Methods
studio.tree.newMethod = (new method)
studio.newMethodPrompt = The new method's name:
studio.set = Set %1 of %2.
studio.newDone = A new form.
studio.notDesign = Not a designer program: %1
studio.opened = Opened %1.
studio.saved = Saved %1.
studio.notSaved = Could not save %1.
studio.alignNeeds = Select two or more: the last selected is the one the others line up with.
prop.tabs = tabs (a|b)
prop.popup = menu
prop.role = role
prop.page = page
prop.checked = checked
prop.enabled = enabled
prop.grayed = grayed
prop.min = min
prop.max = max
prop.pos = position
prop.buddy = buddy (its entry field)
prop.anchor = anchored to
prop.resizable = resizable
prop.tip = tool tip
prop.binding.hint = The object it edits (oorexx_mapped_objects): OK saves it
prop.object = object class
prop.objectfile = class file
prop.objectkey = key (none: a new one)
prop.databases = databases (ent=data/ent …)
prop.bind = bound to
prop.bind.edit = attribute, or @list.attribute
prop.bind.checkbox = attribute
prop.bind.static = attribute or path: employer.name
prop.bind.listview = part:attribute,attribute
prop.bind.combobox = part:attribute (a one-part)
prop.bind.pushbutton = add:list or remove:list
err.bind.class = %1 is not a class name
err.bind.databases = %1: a database is name=folder
err.bind.list = %1: a list view binds part:attribute,attribute
err.bind.attr = %1 is not an attribute name
err.bind.path = %1: %2 can only be shown, not edited: bind it to a text
err.bind.noObject = Controls are bound, but the form names no object class
err.bind.noDatabases = The form's object needs its databases (ent=data/ent)
err.bind.columns = %1: its bound attributes and its columns differ in number
err.bind.combo = %1: a combo box binds part:attribute (a one-part, shown by the attribute)
err.bind.button = %1: a push button binds add:list or remove:list
err.bind.detail = %1: a field of a list's row binds @list.attribute
err.bind.fixed = %1 is bound: its fixed items or rows are not used
err.bind.single = %1 has Add, Remove or row fields: give it SINGLESEL
err.bind.noDetail = %1 has Add but no row fields (@%1.attribute): a new row cannot be filled in
err.bind.role = %1 is bound and has a role: the binding is used, the role is not
err.bind.target = %1: %2 is not a bound list view
st.noData = The data for bound dialogs is not in this site (data/files.txt)
var.new = new variable
var.first = first value
var.value.tip = First value: a Rexx expression
var.add.tip = Add the variable
lib.none = Libraries… to add one.
lib.added = ::requires "%1" added.  Put what you make of it in the shared scope; events reach it with expose sharedScope.
lib.replaced = ::requires "%1" added, in place of %2: a file handed to Libraries is installed under lib/, where its bare name does not find it.
shared.name = name
shared.value.tip = Made once, in init: a Rexx expression
shared.add.tip = Add to the shared scope
shared.added = In any event: expose sharedScope, then sharedScope["%1"].
-- the controls
kind.PUSHBUTTON = Push button
kind.STATIC = Text
kind.EDIT = Entry field
kind.CHECKBOX = Check box
kind.RADIOBUTTON = Radio button
kind.GROUPBOX = Group box
kind.LISTBOX = List box
kind.COMBOBOX = Combo box
kind.PROGRESSBAR = Progress bar
kind.LISTVIEW = List view
kind.TAB = Tab strip
kind.TREEVIEW = Tree view
kind.TRACKBAR = Track bar
kind.DATETIME = Date picker
kind.UPDOWN = Up-down
kind.MONTHCALENDAR = Month calendar
kind.MENUITEM = Menu item
kind.TIMER = Timer thread
kind.DRAWAREA = Drawing area
-- actions: the label of each action the catalogue offers
action.Set its text = Set its text
action.Get its text = Get its text
action.Disable it = Disable it
action.Enable it = Enable it
action.Hide it = Hide it
action.Show it = Show it
action.Give it the focus = Give it the focus
action.Add an item = Add an item
action.The selected item = The selected item
action.Remove all items = Remove all items
action.Count the items = Count the items
action.Is it checked? = Is it checked?
action.Check it = Check it
action.Uncheck it = Uncheck it
action.Set the position = Set the position
action.Set the range = Set the range
action.Add a row = Add a row
action.Text of a cell = Text of a cell
action.The selected row = The selected row
action.Count the rows = Count the rows
action.Remove all rows = Remove all rows
action.The selected tab's number (1 for the first) = The selected tab's number (1 for the first)
action.Its selected tab's text = Its selected tab's text
action.The selected node's text = The selected node's text
action.Add a top node = Add a top node
action.Add a child to the last node = Add a child to the last node
action.Remove all nodes = Remove all nodes
action.Its position = Its position
action.Set its position = Set its position
action.Its date and time = Its date and time
action.The position, in DRAG or ENDTRACK = The position, in DRAG or ENDTRACK
action.Set its range = Set its range
action.The selected date = The selected date
action.Select today = Select today
action.Limit the dates = Limit the dates
action.Set it to now = Set it to now
action.Gray it = Gray it
action.Draw it again (runs its DRAW) = Draw it again (runs its DRAW)
action.A pen, in DRAW = A pen, in DRAW
action.A filled rectangle, in DRAW = A filled rectangle, in DRAW
action.A line, in DRAW = A line, in DRAW
action.Text, in DRAW = Text, in DRAW
action.Start the timer = Start the timer
action.Stop the timer = Stop the timer
action.Close the dialog (OK) = Close the dialog (OK)
action.Show a message = Show a message
action.Run a method on a new thread = Run a method on a new thread
action.Set the title = Set the title
-- the trace
trace.prev = Previous step
trace.next = Next step
trace.step = step %1 of %2:  %3, block %4
trace.stepOf = step %1 of %2
trace.waiting = waiting for the first step…
trace.ownThread = (its own thread)
trace.uiThread = (the dialog's thread)
trace.close = Close trace
trace.close.tip = Leave the trace
trace.variable = Variable
trace.value = Value
-- the graph
graph.aria = The event code as blocks
graph.palette.aria = Blocks to drag into the graph
graph.wrap = Wrap in do…end
graph.wrap.tip = A THEN or ELSE holds one instruction: wrap it in DO...END to hold more
graph.delete = Delete
graph.dropHere = drop a block here
graph.howTo = Click a block to select it and its code; double-click to change it; drag it to move it.
graph.noParse = The code does not parse, so the graph is not changed: %1
graph.mendFirst = Mend the code first: the graph is drawn from code that parses.
graph.moved = Moved.
graph.inserted = Inserted.  Double-click it to change it.
graph.insertedAction = Inserted an action on %1.
graph.changed = Changed.
graph.deleted = Deleted.
graph.wrapped = Wrapped in do...end: it takes more than one instruction now.
graph.kind.message = message
graph.kind.command = command
graph.explain.if = IF: runs THEN when the condition is 1 (true), else ELSE.
graph.explain.do = DO ... END: a group of instructions, repeated when it has a loop control (i = 1 to n, x over list, while, until).
graph.explain.loop = LOOP ... END: repeats its instructions.
graph.explain.select = SELECT: runs the first WHEN whose condition is 1; OTHERWISE when none is.
graph.explain.when = WHEN: a condition of a SELECT; its THEN instruction runs when it is 1.
graph.explain.otherwise = OTHERWISE: what a SELECT runs when no WHEN is true.
graph.explain.assign = Assignment: the variable takes the value of the expression.
graph.explain.message = Message: sends a message to an object (self~lcd~setText("0") asks the control to show "0").
graph.explain.command = Command: a string sent to the environment (ADDRESS) to run.
graph.explain.say = SAY: writes a line to the output.
graph.explain.call = CALL: runs a routine or a label.
graph.explain.return = RETURN: leaves this method (with a result, if one is given).
graph.explain.expose = EXPOSE: makes the object's variables (attributes) visible here; it must come first.
graph.explain.use = USE ARG: names the arguments the method was sent.
graph.explain.nop = NOP: does nothing.
graph.explain.leave = LEAVE: ends the loop.
graph.explain.iterate = ITERATE: goes on to the loop's next turn.
graph.explain.reply = REPLY: the caller carries on; this method goes on on its own thread.
-- the Strings panel
strings.title = Strings
strings.head = each language is a `::RESOURCE strings.<language>` in the program, `key = text`
strings.off = The texts are written into the program as they are.  To translate them, give the language they are in:
strings.base.aria = Base language
strings.on = Make translatable
strings.addLang = Add a language
strings.newLang.aria = New language
strings.newString = New event string
strings.key = Key
strings.baseText = Base text
strings.newText.example = Saved %1 records
strings.hint = Edit a text in place.  An empty cell in a translation uses the base language's text.  In event code: `self~nls("key", value1, value2)`; %1, %2 in the text take the values.  ⇩ gives a translator the language as a plain `key = text` file; ⇧ reads it back.
strings.event = event code
strings.cell.aria = %1 in %2
strings.set = %1 in %2 set.
strings.cleared = %1 in %2: none; the base text is used.
strings.use = ↵ code
strings.use.tip = Put self~nls("%1") into the code at the caret
strings.remove.tip = Remove %1
strings.base = base
strings.todo = %1 to do
strings.complete = complete
strings.export.tip = Download %1 as key = text, for a translator
strings.import.tip = Read a translator's %1 file back
strings.drop.tip = Take %1 out (its texts go)
strings.drop.ask = Take %1 out?
strings.dropped = %1 taken out.
strings.exported = Saved %1: give it to the translator; ⇧ reads it back.
strings.made = Translatable: the texts go into ::RESOURCE strings.%1; add a language.
strings.langAdded = Added %1: fill in its column, or ⇩ give it to a translator.
strings.keyAdded = Added %1: in event code, self~nls("%1").
-- plugins (OodPlugins.cls, plugins.js)
plug.err.noSecret = No secret %1 is set: give it in the plugin's settings
plug.err.read = Could not read %1 (%2)
plug.err.none = No plugin %1
plug.err.class = No class %1 in %2
plug.err.off = Plugin %1 is not switched on
plug.err.notAssist = Plugin %1 gives no code assistance
plug.err.notScm = Plugin %1 gives no source control
plug.err.scmOp = No source control operation %1
plug.btn = Plugins…
plug.btn.tip = Optional extras: switch them on here
plug.title = Plugins
plug.hint = Optional extras.  None is loaded until it is switched on; the choice is kept in this browser.
plug.on = on
plug.settings = Settings
plug.secret.set = (set: give a new one to change it)
plug.secret.tip = Kept in this page's memory only, never saved, never shown again
plug.enabled = %1 switched on.
plug.disabled = %1 switched off.
plug.saved = %1 set.
plug.findings = %1 found
plug.fix = Fix
plug.fixed = Fixed %1 on line %2.
plug.line = line %1
ask.btn = Ask…
ask.btn.tip = A proposal for this code from a code assistance plugin
ask.title = Ask for a proposal
ask.task.ph = What should the code do?  For example: add up the numbers 1 to n and show the total in lblTotal
ask.doc.ph = Anything the comment must say (may be empty: the comment is written from the code)
ask.propose = Propose
ask.asking = Asking…
ask.now = The code now
ask.proposal = The proposal
ask.hint = Nothing changes until you apply it; only a proposal that compiles and passes Boston Crab can be applied.
ask.apply = Apply
ask.applied = Proposal applied.
ask.status.ok = It compiles and passes Boston Crab
ask.status.ok.doc = It is one ooRexxDoc comment
ask.doc.now = The comment now
ask.doc.hint = Nothing changes until you apply it; only one ooRexxDoc comment (/** ... */, or --- lines) can be applied.  It goes before the directive.
ask.status.refused = Not to be applied
ask.status.failed = No proposal
ask.model = model %1
ask.cost = cost %1
scm.btn = Repository…
scm.btn.tip = Source control: a plugin's repository or store
scm.title = Source control
scm.files = Files
scm.refresh = Refresh
scm.open = Open
scm.none = No program or class files there.
scm.path = File
scm.check = Check
scm.changes = Changes since it was opened
scm.noChanges = No changes.
scm.message.ph = What the change is for
scm.commit = Commit
scm.history = History
scm.view = View
scm.openVersion = Open this version
scm.notOpened = %1 could not be opened here.
scm.opened = Opened %1 at %2.
scm.state.NEW = Not opened from here: a commit adds it.
scm.state.CURRENT = Current: nobody has changed it since.
scm.state.MOVED = Changed elsewhere since it was opened.
scm.state.UNKNOWN = Not known.
scm.status.ok = Committed.
scm.status.refused = Not committed.
scm.status.failed = The commit failed.
-- the designer refuses
err.graph.oneInstruction = A THEN, ELSE or WHEN takes one instruction: wrap it in do...end first
err.graph.nothing = Nothing to insert
err.graph.lastWhen = A SELECT needs at least one WHEN: delete the SELECT instead
err.graph.clause = A %1 belongs to its block (SELECT, DO or LOOP): move the block, or the instructions in it
err.catch.runtime = This code uses %1, which this ooRexx (r%2) does not know: it would run it as a command. It cannot run here; the program it writes refuses to start on such an ooRexx.
graph.explain.catch = CATCH: when its condition (SYNTAX, ERROR, ANY ...) is raised in the block above, its instructions run instead of the rest; CATCH co = SYNTAX names the condition object.
graph.explain.finally = FINALLY: runs when the block is left, however it is left; it cannot be left with LEAVE, ITERATE, RETURN or EXIT. Not in ooRexx yet: the parser knows it, no interpreter runs it.
err.graph.itself = A block cannot go inside itself
err.graph.empty = A block needs its text; delete it instead
err.graph.noBlock = No block %1
err.catalogue = Unknown catalogue line: %1
err.type = Unknown control type: %1
err.name.needed = A name is needed
err.name.start = Name %1 must start with a letter or _
err.name.chars = Name %1 may only use letters, digits and _
err.name.reserved = Name %1 is already a method of UserDialog
err.name.reservedData = Name %1_data would be a method of UserDialog
err.name.inUse = Name %1 is in use
err.name.inUseBy = Name %1 is in use by %2
err.name.variable = Name %1 is a variable
err.name.method = Name %1 is a method of the form
err.name.sharedScope = sharedScope is the form's shared scope
err.name.on = Names starting on_ are the event methods'
err.name.timer = Names starting timer_ are the timers'
err.name.nls = Names starting nls are the language support's (self~nls)
err.noControl = No control named %1
err.number = Not a number: %1
err.page.noTab = page is tabName:n; there is no control %1
err.page.notTab = %1 is not a tab strip
err.page.number = page is tabName:n with n a tab number
err.page.range = %1 has tabs 1 to %2
err.form.prop = The form has no property %1
err.page.not = %1 cannot sit on a tab page
err.prop = %1 has no property %2
err.style = %1 is not a style of %2; it takes %3
err.exstyle = %1 is not an extended style of %2; it takes %3
err.columns = columns is Title:width|Title:width, width in dialog units
err.columnWidth = column %1's width is a whole number of dialog units
err.tabs = A tab strip needs at least one tab
err.popup = A menu item needs the menu (popup) it is in
err.bool = %1 is 0 or 1
err.role = role is OK, CANCEL or empty
err.role.code = %1 has event code: an %2 button's code goes in the form's %2 event
err.role.taken = %1 already has role %2
err.whole = %1 is a whole number
err.buddy = The buddy %1 is not another control of this form
err.anchor = %1 is not an edge: LEFT, TOP, RIGHT or BOTTOM
err.buddy.gone = %1: its buddy %2 is not on the form any more
err.interval = interval is a number of seconds
err.interval.positive = interval must be more than 0
err.node = A node needs text after its dots: %1
err.node.first = The first node is a top node (no dots)
err.oneLine = %1 is one line
err.require.which = Which file?
err.require.ood = ooDialog.cls is always required
err.shared.value = A value (a Rexx expression) is needed
err.shared.oneLine = The value is one line
err.event = %1 has no event %2
err.thread.noCode = Type the event's code first
err.thread.form = The form's events run on the dialog's thread
err.thread = thread is ui or background
err.lang.twice = Language %1 is listed twice
err.lang.base = The base language is %1: its texts are the design's own
err.lang.baseFirst = Set the base language first
err.lang.code = A language is 2 or 3 letters, perhaps with _ and a region: de, de_AT, pt_BR
err.string.none = No string %1
err.lang.none = No language %1
err.string.oneLine = A string is one line
err.string.baseNeeded = An event string needs its base text; remove it instead
err.lang.first = Set the languages first
err.key.chars = A key is letters, digits, _ and .: msg.noNumbers
err.key.inUse = Key %1 is in use
err.key.owned = Keys %1.… are %1's own
err.string.text = An event string needs its base text
err.string.remove = Only event strings are removed; a control's go with it
err.lang.importBase = The base language's texts are edited in the design
err.read.noDesign = No ::RESOURCE oodDesign in this program
err.read.method = Method %1 is missing
err.read.line = Unknown design line: %1
err.read.event = Method %1 of event %2 %3 is missing
err.read.keyValue = Expected key=value in: %1
err.read.quote = Unclosed quote in: %1
err.code.directive = A line of code cannot start with ::
db.button = Database Lab…
db.title = Database Lab — NoSQLServer
db.close = Close
db.loading = Loading Alchemy database components…
db.notBuilt = Database Lab is not installed in this build. Rebuild with the Alchemy estate package.
db.badManifest = Database Lab package manifest is missing or invalid
db.sessionOnly = This is a separate temporary WASM session, not a production database. Reloading the editor loses this test data.
db.chooseDatabase = Choose database
db.none = none
db.opened = Opened database
db.rows = Rows:
db.affected = Affected:
db.truncated = Showing the first 200 rows only
db.needTable = Enter a table name and at least one column
db.confirmReplace = Replace this EMPTY table's schema? Populated tables cannot be rebuilt here.
db.createdTable = Created table
db.replaced = Replaced empty table
db.database = Database
db.open = Open
db.create = Create
db.current = Current
db.tables = Tables
db.chooseTable = Choose table
db.preview = Preview
db.drop = Drop selected table…
db.schema = Table schema
db.tableName = Table name
db.column = Column
db.type = Type
db.nullable = Nullable
db.primary = Primary
db.unique = Unique
db.addColumn = Add column
db.newTable = New table
db.createTable = Create table
db.replace = Replace EMPTY table…
db.sql = SQL test bench
db.sqlHint = One NoSQLServer statement at a time. CREATE, INSERT, UPDATE, DELETE, SELECT and DROP.
db.run = Execute SQL
db.confirmDrop = Permanently drop this test table
db.dropped = Dropped table
db.removeColumn = Remove column
db.graph = Database graph
db.graphHint = Tables, columns and foreign keys come from the NoSQLServer catalogue. Select a box to edit its schema above.
db.graphObjects = ObjectStore graph lines (optional; OBJECT and PART records)
db.graphObjectPlaceholder = Paste ObjectStore~graphLines here: OBJECT, PART…
db.graphRefresh = Refresh graph
db.graphEmpty = There are no tables in this database yet
db.graphPK = PK
db.graphUQ = UNIQUE
db.graphDelete = ON DELETE
db.graphVia = via
db.graphSelect = Select table
db.graphRows = rows
db.graphDragHint = Drag a primary or unique key to the target foreign-key column to create a relationship. Or select two columns.
db.graphOnDelete = ON DELETE
db.graphNeedKey = Start from a primary key or unique column
db.graphChooseTarget = Choose a target column for
db.graphDifferentTable = A relationship must connect two different tables
db.graphLinked = Relationship created
db.graphRequires = Graphical relationships require Database Lab model v0.1.3
db.graphDropColumn = Drop onto a column in another table
::END

::resource strings.de
-- Deutsch: übersetzt von Claude (Opus 5.5); bitte von einem Muttersprachler prüfen
-- die Seite
ui.name = ooDialog Designer
ui.footer = Architektur: Tom Dyer.  Code des Designers: Claude (Opus 5.5).  ooDialog/WASM: Claude (Fable 5.2).  ooRexx/WASM-Laufzeit und der Rexx Parser (Graphansicht): Josep Maria Blasco.  ooDialog: das ooRexx-Projekt (CPL 1.0).
ui.lang.tip = Die Sprache des Designers
ui.lang.now = Der Designer spricht jetzt %1.
ex.tip = Beginnen mit
ex.new = Neuer Dialog
ex.calculator = Rechner (EDM2-Test von DrDialog)
ex.threads = Threads und ein Zeitgeber
ex.contacts = Registerkarten, Listenansicht und Menü
ex.gadgets = Strukturansicht, Schieberegler, Datumsauswahl
ex.mover = Ein Kasten, den die Pfeiltasten bewegen (Zeichenfläche, Zeitgeber, Tasten)
ex.platformer = Jump-and-Run auf ChatGPTs Spielkern (mit Bibliotheken… installieren)
ex.contactsDE = Kontakte auf Englisch und Deutsch (Texte…)
ex.people = Eine Person über fünf Tabellen (an ein Objekt gebunden)
btn.open = Öffnen…
btn.open.tip = Eine mit dem Designer erstellte .rex öffnen
btn.save = .rex speichern
btn.save.tip = Das Programm herunterladen (es enthält seinen Entwurf)
btn.program = Programm
btn.program.tip = Das ooRexx zeigen, das dieser Entwurf schreibt
btn.libraries = Bibliotheken…
btn.libraries.tip = Mit einer Quelle von ooRexx-Bibliotheken verbinden und eine verwenden
btn.strings = Texte…
btn.strings.tip = Die Texte in jeder Sprache: ::RESOURCE strings.<Sprache>
btn.trace = ▶ Verfolgen
btn.trace.tip = Ausführen und dabei jeden Schritt des Ereigniscodes mit seinen Variablen aufzeichnen
btn.run = ▶ Ausführen
btn.run.tip = Mit ooDialog auf ooRexx/WASM ausführen
btn.stop = Anhalten
btn.insert = Einfügen…
btn.insert.tip = Eine Aktion für ein Steuerelement einfügen
btn.add = Hinzufügen
btn.close = Schließen
btn.copy = Kopieren
btn.remove = Entfernen
lang.label = Sprache
lang.tip = Den Entwurf in dieser Sprache zeigen und ausführen
lang.base = %1 (Basis)
lang.shown = In %1 gezeigt; ▶ Ausführen läuft auch darin.
lang.shownBase = In der Basissprache %1 gezeigt.
lang.tooLong = Hier zu lang: %1.
lang.tooLong.tip = %1: der Text ist in %2 zu lang für das Steuerelement
palette.title = Steuerelemente
palette.hint = Auf das Formular ziehen oder zum Hinzufügen anklicken.
tray.aria = Unsichtbare Steuerelemente
side.properties = Eigenschaften
side.variables = Variablen
side.variables.hint = (die Attribute des Dialogs)
side.libraries = Bibliotheken
side.shared = Gemeinsamer Bereich
tree.aria = Objekte und Ereignisse
tree.methods = Methoden
tree.newMethod = Name der neuen Methode
tree.openAll = Alle öffnen
tree.openAll.tip = Die Ereignisse aller Steuerelemente zeigen
tree.closeAll = Alle schließen
tree.closeAll.tip = Nur die Steuerelemente zeigen, mit der Zahl der Ereignisse mit Code
tree.codedOnly = Nur mit Code
tree.codedOnly.tip = Nur Steuerelemente und Ereignisse mit Code zeigen
tree.allCode = Ganzer Code
tree.allCode.tip = Der ganze Code dieses Formulars an einer Stelle, zum Durchlesen
tree.open.tip = Seine Ereignisse zeigen
tree.close.tip = Seine Ereignisse verbergen
tree.count.tip = %1 Ereignis(se) mit Code
allCode.title = Der ganze Code von %1
allCode.close = Zurück zu einem Stück
allCode.open.tip = Dieses Stück im Codebereich öffnen
allCode.none = Noch kein Code: ein Ereignis wählen und etwas schreiben.
code.pick = Ein Ereignis oder eine Methode wählen
code.pickFirst = Zuerst ein Ereignis oder eine Methode wählen.
code.method = Methode %1  →  self~%1(...)
code.placeholder = Rexx für dieses Ereignis.  Steuerelemente sind Methoden von self: self~lcd~setText("0").  Ein Steuerelement aus der Liste links auf diesen Bereich ziehen, um seine Aktionen zu sehen.
thread.label = Läuft auf
thread.ui = dem Thread des Dialogs
thread.bg = einem eigenen Thread (Hintergrund)
thread.nowBg = %1 %2 antwortet jetzt sofort und läuft auf einem eigenen Thread: der Dialog reagiert weiter.
thread.nowUi = %1 %2 läuft auf dem Thread des Dialogs.
insert.head = Eine Aktion einfügen für…
view.aria = Den Code zeigen als
view.code = Code
view.graph = Graph
view.both = Beides
out.aria = Ausgabe des Programms
-- Status
st.ready = Bereit.  Ein Steuerelement auf das Formular ziehen.
st.noStart = Start nicht möglich:
st.added = %1 hinzugefügt.  Unter Eigenschaften umbenennen; seine Ereignisse stehen in der Liste unten.
st.removed = %1 und seine Ereignisse entfernt.
st.copied = Kopiert.
st.saved = %1 gespeichert: das Programm, mit seinem Entwurf darin.
st.opened = %1 geöffnet.
st.new = Neuer Dialog.
st.running = %1 läuft…
st.tracing = %1 wird verfolgt…
st.ended = %1 beendet, rc %2.
st.runFailed = Ausführung fehlgeschlagen: %1
tab.showPage = Seite %1 beim Entwerfen zeigen
tab.designing = %1: Seite %2 wird entworfen.  Die Eigenschaft „Seite“ eines Steuerelements legt es auf eine Seite.
-- Eigenschaften
prop.form = Formular
prop.remove = %1 entfernen
prop.opts = Stile
prop.exstyles = erweitert
prop.page.always = — (immer sichtbar)
prop.role.ok = OK (IDOK, Standard)
prop.role.cancel = Abbrechen (IDCANCEL)
prop.name = Name
prop.title = Titel
prop.text = Text
prop.x = x
prop.y = y
prop.w = Breite
prop.h = Höhe
prop.items = Einträge (a|b|c)
prop.groupstart = beginnt Gruppe
prop.interval = Intervall (s)
prop.erase = vor DRAW leeren
prop.columns = Spalten (Titel:Breite|…)
prop.nodes = Knoten (a|.Kind|..Enkel)
prop.rows = Zeilen (a;b|c;d)
studio.title = ooDialog Designer: %1
studio.ready = Eine Art in der Palette wählen, dann auf das Formular klicken, um sie zu setzen.
studio.kind = Art
studio.menu.file = &Datei
studio.menu.edit = &Bearbeiten
studio.menu.layout = &Anordnen
studio.menu.help = &Hilfe
studio.new = &Neu
studio.open = Ö&ffnen...
studio.save = &Speichern
studio.saveAs = Speichern &unter...
studio.exit = &Beenden
studio.delete = &Löschen
studio.selectAll = &Alles auswählen
studio.alignLeft = &Links ausrichten
studio.alignTop = &Oben ausrichten
studio.alignRight = &Rechts ausrichten
studio.alignBottom = &Unten ausrichten
studio.sameWidth = Gleiche &Breite
studio.sameHeight = Gleiche &Höhe
studio.grid = Am &Raster ausrichten
studio.about = Ü&ber
studio.aboutText = ooDialog Designer %1, natives Frontend (Phase 1). Architektur: Tom Dyer. Code: Claude (Opus 5.5).
studio.place = Auf das Formular klicken, um ein(e) %1 zu setzen (Esc: nicht).
studio.added = %1 hinzugefügt.
studio.moved = %1 verschoben oder in der Größe geändert.
studio.selected = %1 ausgewählt.
studio.deleted = %1 gelöscht.
studio.noEvents = %1 hat keine Ereignisse.
studio.menu.run = &Ausführen
studio.run = &Ausführen
studio.trace = &Verfolgen
studio.toggleBreak = &Haltepunkt ein/aus
studio.clearBreaks = Haltepunkte &löschen
studio.prevStep = &Vorheriger Schritt
studio.nextStep = &Nächster Schritt
studio.endTrace = Verfolgung &beenden
studio.stepPrev = < Schritt
studio.stepNext = Schritt >
studio.block = Block %1, Zeile %2.
studio.breakSet = Haltepunkt bei Block %1 (Zeile %2).
studio.breakGone = Kein Haltepunkt bei Block %1 (Zeile %2).
studio.breaksCleared = Haltepunkte gelöscht.
studio.noCode = Zuerst ein Ereignis oder eine Methode öffnen.
studio.noBlock = Zeile %1 hat keinen Block, an dem eine Verfolgung halten kann.
studio.runGoing = Ein Lauf ist im Gang: zuerst sein Fenster schließen.
studio.running = %1 läuft ...
studio.tracing = %1 wird verfolgt ...
studio.ended = %1 beendet (%2).
studio.runFailed = %1 fehlgeschlagen: %2
studio.paused = Angehalten.
studio.resumed = Läuft wieder.
studio.step = Schritt %1 von %2: %3, Block %4.
studio.ownThread = (eigener Thread)
studio.dropped = (%1 weitere nicht behalten)
studio.vars = Variablen
studio.varsChanged = Geändert
studio.noTrace = Keine Verfolgung: Ausführen, Verfolgen zuerst.
studio.traceEnded = Die Verfolgung ist geschlossen.
studio.breakTitle = Haltepunkt
studio.continue = Weiter
studio.toEnd = Bis zum Ende
studio.tree.form = Formular %1
studio.tree.methods = Methoden
studio.tree.newMethod = (neue Methode)
studio.newMethodPrompt = Der Name der neuen Methode:
studio.set = %1 von %2 gesetzt.
studio.newDone = Ein neues Formular.
studio.notDesign = Kein Designer-Programm: %1
studio.opened = %1 geöffnet.
studio.saved = %1 gespeichert.
studio.notSaved = %1 konnte nicht gespeichert werden.
studio.alignNeeds = Zwei oder mehr auswählen: Die zuletzt ausgewählte ist die, an der sich die anderen ausrichten.
prop.tabs = Registerkarten (a|b)
prop.popup = Menü
prop.role = Rolle
prop.page = Seite
prop.checked = markiert
prop.enabled = aktiv
prop.grayed = grau
prop.min = Minimum
prop.max = Maximum
prop.pos = Position
prop.buddy = Partner (sein Eingabefeld)
prop.anchor = verankert an
prop.resizable = in der Größe änderbar
prop.tip = Hinweistext
prop.binding.hint = Das Objekt, das er bearbeitet (oorexx_mapped_objects): OK speichert es
prop.object = Objektklasse
prop.objectfile = Klassendatei
prop.objectkey = Schlüssel (keiner: ein neues)
prop.databases = Datenbanken (ent=data/ent …)
prop.bind = gebunden an
prop.bind.edit = Attribut, oder @liste.attribut
prop.bind.checkbox = Attribut
prop.bind.static = Attribut oder Pfad: employer.name
prop.bind.listview = teil:attribut,attribut
prop.bind.combobox = teil:attribut (ein Einzelteil)
prop.bind.pushbutton = add:liste oder remove:liste
err.bind.class = %1 ist kein Klassenname
err.bind.databases = %1: eine Datenbank ist name=ordner
err.bind.list = %1: eine Listenansicht bindet teil:attribut,attribut
err.bind.attr = %1 ist kein Attributname
err.bind.path = %1: %2 kann nur gezeigt, nicht bearbeitet werden: an einen Text binden
err.bind.noObject = Steuerelemente sind gebunden, aber das Formular nennt keine Objektklasse
err.bind.noDatabases = Das Objekt des Formulars braucht seine Datenbanken (ent=data/ent)
err.bind.columns = %1: gebundene Attribute und Spalten unterscheiden sich in der Zahl
err.bind.combo = %1: ein Kombinationsfeld bindet teil:attribut (ein Einzelteil, durch das Attribut gezeigt)
err.bind.button = %1: eine Schaltfläche bindet add:liste oder remove:liste
err.bind.detail = %1: ein Feld einer Listenzeile bindet @liste.attribut
err.bind.fixed = %1 ist gebunden: seine festen Einträge oder Zeilen werden nicht verwendet
err.bind.single = %1 hat Hinzufügen, Entfernen oder Zeilenfelder: SINGLESEL setzen
err.bind.noDetail = %1 hat Hinzufügen, aber keine Zeilenfelder (@%1.attribut): eine neue Zeile kann nicht ausgefüllt werden
err.bind.role = %1 ist gebunden und hat eine Rolle: die Bindung gilt, die Rolle nicht
err.bind.target = %1: %2 ist keine gebundene Listenansicht
st.noData = Die Daten für gebundene Dialoge sind nicht in dieser Seite (data/files.txt)
var.new = neue Variable
var.first = Anfangswert
var.value.tip = Anfangswert: ein Rexx-Ausdruck
var.add.tip = Die Variable hinzufügen
lib.none = Bibliotheken… zum Hinzufügen.
lib.added = ::requires "%1" hinzugefügt.  Was daraus gemacht wird, kommt in den gemeinsamen Bereich; Ereignisse erreichen es mit expose sharedScope.
lib.replaced = ::requires "%1" hinzugefügt, anstelle von %2: eine an Bibliotheken übergebene Datei liegt unter lib/, wo ihr bloßer Name sie nicht findet.
shared.name = Name
shared.value.tip = Einmal in init erzeugt: ein Rexx-Ausdruck
shared.add.tip = Zum gemeinsamen Bereich hinzufügen
shared.added = In jedem Ereignis: expose sharedScope, dann sharedScope["%1"].
-- die Steuerelemente
kind.PUSHBUTTON = Schaltfläche
kind.STATIC = Beschriftung
kind.EDIT = Eingabefeld
kind.CHECKBOX = Kontrollkästchen
kind.RADIOBUTTON = Optionsfeld
kind.GROUPBOX = Gruppenfeld
kind.LISTBOX = Listenfeld
kind.COMBOBOX = Kombinationsfeld
kind.PROGRESSBAR = Fortschrittsanzeige
kind.LISTVIEW = Listenansicht
kind.TAB = Registerkarten
kind.TREEVIEW = Strukturansicht
kind.TRACKBAR = Schieberegler
kind.DATETIME = Datumsauswahl
kind.UPDOWN = Auf-ab-Schalter
kind.MONTHCALENDAR = Monatskalender
kind.MENUITEM = Menüeintrag
kind.TIMER = Zeitgeber-Thread
kind.DRAWAREA = Zeichenfläche
-- Aktionen
action.Set its text = Text setzen
action.Get its text = Text holen
action.Disable it = Deaktivieren
action.Enable it = Aktivieren
action.Hide it = Ausblenden
action.Show it = Einblenden
action.Give it the focus = Den Fokus geben
action.Add an item = Einen Eintrag hinzufügen
action.The selected item = Der gewählte Eintrag
action.Remove all items = Alle Einträge entfernen
action.Count the items = Die Einträge zählen
action.Is it checked? = Ist es markiert?
action.Check it = Markieren
action.Uncheck it = Markierung aufheben
action.Set the position = Die Position setzen
action.Set the range = Den Bereich setzen
action.Add a row = Eine Zeile hinzufügen
action.Text of a cell = Text einer Zelle
action.The selected row = Die gewählte Zeile
action.Count the rows = Die Zeilen zählen
action.Remove all rows = Alle Zeilen entfernen
action.The selected tab's number (1 for the first) = Nummer der gewählten Registerkarte (1 für die erste)
action.Its selected tab's text = Text der gewählten Registerkarte
action.The selected node's text = Text des gewählten Knotens
action.Add a top node = Einen obersten Knoten hinzufügen
action.Add a child to the last node = Dem letzten Knoten ein Kind hinzufügen
action.Remove all nodes = Alle Knoten entfernen
action.Its position = Seine Position
action.Set its position = Seine Position setzen
action.Its date and time = Sein Datum und seine Uhrzeit
action.The position, in DRAG or ENDTRACK = Die Position, in DRAG oder ENDTRACK
action.Set its range = Seinen Bereich setzen
action.The selected date = Das gewählte Datum
action.Select today = Heute wählen
action.Limit the dates = Die Daten begrenzen
action.Set it to now = Auf jetzt setzen
action.Gray it = Grau schalten
action.Draw it again (runs its DRAW) = Neu zeichnen (führt DRAW aus)
action.A pen, in DRAW = Ein Stift, in DRAW
action.A filled rectangle, in DRAW = Ein gefülltes Rechteck, in DRAW
action.A line, in DRAW = Eine Linie, in DRAW
action.Text, in DRAW = Text, in DRAW
action.Start the timer = Den Zeitgeber starten
action.Stop the timer = Den Zeitgeber anhalten
action.Close the dialog (OK) = Den Dialog schließen (OK)
action.Show a message = Eine Meldung zeigen
action.Run a method on a new thread = Eine Methode auf einem neuen Thread ausführen
action.Set the title = Den Titel setzen
-- die Verfolgung
trace.prev = Vorheriger Schritt
trace.next = Nächster Schritt
trace.step = Schritt %1 von %2:  %3, Block %4
trace.stepOf = Schritt %1 von %2
trace.waiting = warte auf den ersten Schritt…
trace.ownThread = (eigener Thread)
trace.uiThread = (Thread des Dialogs)
trace.close = Verfolgung schließen
trace.close.tip = Die Verfolgung verlassen
trace.variable = Variable
trace.value = Wert
-- der Graph
graph.aria = Der Ereigniscode als Blöcke
graph.palette.aria = Blöcke, die in den Graphen gezogen werden können
graph.wrap = In do…end einschließen
graph.wrap.tip = Ein THEN oder ELSE hat eine Anweisung: in DO...END einschließen, damit es mehr aufnimmt
graph.delete = Löschen
graph.dropHere = einen Block hier ablegen
graph.howTo = Einen Block anklicken, um ihn und seinen Code zu wählen; doppelklicken, um ihn zu ändern; ziehen, um ihn zu verschieben.
graph.noParse = Der Code lässt sich nicht zerlegen, daher bleibt der Graph unverändert: %1
graph.mendFirst = Zuerst den Code reparieren: der Graph wird aus zerlegbarem Code gezeichnet.
graph.moved = Verschoben.
graph.inserted = Eingefügt.  Doppelklicken, um ihn zu ändern.
graph.insertedAction = Eine Aktion für %1 eingefügt.
graph.changed = Geändert.
graph.deleted = Gelöscht.
graph.wrapped = In do...end eingeschlossen: jetzt nimmt es mehr als eine Anweisung auf.
graph.kind.message = Nachricht
graph.kind.command = Befehl
graph.explain.if = IF: führt THEN aus, wenn die Bedingung 1 (wahr) ist, sonst ELSE.
graph.explain.do = DO ... END: eine Gruppe von Anweisungen, wiederholt, wenn sie eine Schleifensteuerung hat (i = 1 to n, x over Liste, while, until).
graph.explain.loop = LOOP ... END: wiederholt seine Anweisungen.
graph.explain.select = SELECT: führt das erste WHEN aus, dessen Bedingung 1 ist; OTHERWISE, wenn keines es ist.
graph.explain.when = WHEN: eine Bedingung eines SELECT; seine THEN-Anweisung läuft, wenn sie 1 ist.
graph.explain.otherwise = OTHERWISE: was ein SELECT ausführt, wenn kein WHEN wahr ist.
graph.explain.assign = Zuweisung: die Variable erhält den Wert des Ausdrucks.
graph.explain.message = Nachricht: schickt einem Objekt eine Nachricht (self~lcd~setText("0") bittet das Steuerelement, "0" zu zeigen).
graph.explain.command = Befehl: eine Zeichenkette, die an die Umgebung (ADDRESS) zur Ausführung geht.
graph.explain.say = SAY: schreibt eine Zeile in die Ausgabe.
graph.explain.call = CALL: ruft eine Routine oder eine Marke auf.
graph.explain.return = RETURN: verlässt diese Methode (mit einem Ergebnis, wenn eines angegeben ist).
graph.explain.expose = EXPOSE: macht die Variablen (Attribute) des Objekts hier sichtbar; es muss zuerst kommen.
graph.explain.use = USE ARG: benennt die Argumente, die der Methode geschickt wurden.
graph.explain.nop = NOP: tut nichts.
graph.explain.leave = LEAVE: beendet die Schleife.
graph.explain.iterate = ITERATE: geht zum nächsten Durchlauf der Schleife.
graph.explain.reply = REPLY: der Aufrufer macht weiter; diese Methode läuft auf ihrem eigenen Thread weiter.
-- das Fenster Texte
strings.title = Texte
strings.head = jede Sprache ist eine `::RESOURCE strings.<Sprache>` im Programm, `Schlüssel = Text`
strings.off = Die Texte werden so ins Programm geschrieben, wie sie sind.  Um sie zu übersetzen, die Sprache angeben, in der sie sind:
strings.base.aria = Basissprache
strings.on = Übersetzbar machen
strings.addLang = Eine Sprache hinzufügen
strings.newLang.aria = Neue Sprache
strings.newString = Neuer Ereignistext
strings.key = Schlüssel
strings.baseText = Basistext
strings.newText.example = %1 Datensätze gespeichert
strings.hint = Einen Text an Ort und Stelle bearbeiten.  Eine leere Zelle einer Übersetzung verwendet den Text der Basissprache.  Im Ereigniscode: `self~nls("Schlüssel", Wert1, Wert2)`; %1, %2 im Text nehmen die Werte auf.  ⇩ gibt einem Übersetzer die Sprache als einfache Datei `Schlüssel = Text`; ⇧ liest sie zurück.
strings.event = Ereigniscode
strings.cell.aria = %1 in %2
strings.set = %1 in %2 gesetzt.
strings.cleared = %1 in %2: keiner; der Basistext wird verwendet.
strings.use = ↵ Code
strings.use.tip = self~nls("%1") an der Einfügemarke in den Code setzen
strings.remove.tip = %1 entfernen
strings.base = Basis
strings.todo = %1 offen
strings.complete = vollständig
strings.export.tip = %1 als Schlüssel = Text für einen Übersetzer herunterladen
strings.import.tip = Die %1-Datei eines Übersetzers zurücklesen
strings.drop.tip = %1 herausnehmen (seine Texte gehen verloren)
strings.drop.ask = %1 herausnehmen?
strings.dropped = %1 herausgenommen.
strings.exported = %1 gespeichert: dem Übersetzer geben; ⇧ liest sie zurück.
strings.made = Übersetzbar: die Texte kommen in ::RESOURCE strings.%1; eine Sprache hinzufügen.
strings.langAdded = %1 hinzugefügt: seine Spalte ausfüllen oder mit ⇩ einem Übersetzer geben.
strings.keyAdded = %1 hinzugefügt: im Ereigniscode self~nls("%1").
-- Plugins (OodPlugins.cls, plugins.js)
plug.err.noSecret = Kein Geheimnis %1 gesetzt: in den Einstellungen des Plugins angeben
plug.err.read = %1 konnte nicht gelesen werden (%2)
plug.err.none = Kein Plugin %1
plug.err.class = Keine Klasse %1 in %2
plug.err.off = Das Plugin %1 ist nicht eingeschaltet
plug.err.notAssist = Das Plugin %1 bietet keine Codehilfe
plug.err.notScm = Das Plugin %1 bietet keine Versionsverwaltung
plug.err.scmOp = Keine Operation %1 der Versionsverwaltung
plug.btn = Plugins…
plug.btn.tip = Optionale Erweiterungen: hier einschalten
plug.title = Plugins
plug.hint = Optionale Erweiterungen.  Keine wird geladen, bevor sie eingeschaltet ist; die Wahl bleibt in diesem Browser.
plug.on = an
plug.settings = Einstellungen
plug.secret.set = (gesetzt: zum Ändern ein neues angeben)
plug.secret.tip = Nur im Speicher dieser Seite gehalten, nie gespeichert, nie wieder gezeigt
plug.enabled = %1 eingeschaltet.
plug.disabled = %1 ausgeschaltet.
plug.saved = %1 gesetzt.
plug.findings = %1 gefunden
plug.fix = Beheben
plug.fixed = %1 in Zeile %2 behoben.
plug.line = Zeile %1
ask.btn = Fragen…
ask.btn.tip = Ein Vorschlag für diesen Code von einem Plugin zur Codehilfe
ask.title = Um einen Vorschlag bitten
ask.task.ph = Was soll der Code tun?  Zum Beispiel: die Zahlen 1 bis n addieren und die Summe in lblTotal zeigen
ask.doc.ph = Was der Kommentar sagen muss (darf leer sein: der Kommentar wird aus dem Code geschrieben)
ask.propose = Vorschlagen
ask.asking = Frage…
ask.now = Der Code jetzt
ask.proposal = Der Vorschlag
ask.hint = Nichts ändert sich, bevor Sie ihn übernehmen; nur ein Vorschlag, der sich übersetzen lässt und Boston Crab besteht, kann übernommen werden.
ask.apply = Übernehmen
ask.applied = Vorschlag übernommen.
ask.status.ok = Lässt sich übersetzen und besteht Boston Crab
ask.status.ok.doc = Es ist ein ooRexxDoc-Kommentar
ask.doc.now = Der Kommentar jetzt
ask.doc.hint = Nichts ändert sich, bevor Sie ihn übernehmen; nur ein ooRexxDoc-Kommentar (/** ... */ oder ---Zeilen) kann übernommen werden.  Er steht vor der Direktive.
ask.status.refused = Nicht zu übernehmen
ask.status.failed = Kein Vorschlag
ask.model = Modell %1
ask.cost = Kosten %1
scm.btn = Repository…
scm.btn.tip = Versionsverwaltung: das Repository oder der Speicher eines Plugins
scm.title = Versionsverwaltung
scm.files = Dateien
scm.refresh = Neu laden
scm.open = Öffnen
scm.none = Dort gibt es keine Programm- oder Klassendateien.
scm.path = Datei
scm.check = Prüfen
scm.changes = Änderungen seit dem Öffnen
scm.noChanges = Keine Änderungen.
scm.message.ph = Wozu die Änderung dient
scm.commit = Committen
scm.history = Geschichte
scm.view = Ansehen
scm.openVersion = Diese Fassung öffnen
scm.notOpened = %1 ließ sich hier nicht öffnen.
scm.opened = %1 bei %2 geöffnet.
scm.state.NEW = Nicht von hier geöffnet: ein Commit fügt sie hinzu.
scm.state.CURRENT = Aktuell: seitdem hat sie niemand geändert.
scm.state.MOVED = Seit dem Öffnen anderswo geändert.
scm.state.UNKNOWN = Nicht bekannt.
scm.status.ok = Committet.
scm.status.refused = Nicht committet.
scm.status.failed = Der Commit schlug fehl.
-- der Designer lehnt ab
err.graph.oneInstruction = Ein THEN, ELSE oder WHEN nimmt eine Anweisung: erst in do...end einschließen
err.graph.nothing = Nichts einzufügen
err.graph.lastWhen = Ein SELECT braucht mindestens ein WHEN: stattdessen das SELECT löschen
err.graph.clause = Ein %1 gehört zu seinem Block (SELECT, DO oder LOOP): den Block verschieben oder die Anweisungen darin
err.catch.runtime = Dieser Code verwendet %1, das dieses ooRexx (r%2) nicht kennt: es würde es als Befehl ausführen. Er kann hier nicht laufen; das Programm, das er schreibt, startet auf einem solchen ooRexx nicht.
graph.explain.catch = CATCH: wenn seine Bedingung (SYNTAX, ERROR, ANY ...) im Block darüber eintritt, laufen seine Anweisungen statt des Rests; CATCH co = SYNTAX benennt das Bedingungsobjekt.
graph.explain.finally = FINALLY: läuft, wenn der Block verlassen wird, wie auch immer; es kann nicht mit LEAVE, ITERATE, RETURN oder EXIT verlassen werden. Noch nicht in ooRexx: der Parser kennt es, kein Interpreter führt es aus.
err.graph.itself = Ein Block kann nicht in sich selbst
err.graph.empty = Ein Block braucht seinen Text; stattdessen löschen
err.graph.noBlock = Kein Block %1
err.catalogue = Unbekannte Katalogzeile: %1
err.type = Unbekannter Steuerelementtyp: %1
err.name.needed = Ein Name wird gebraucht
err.name.start = Der Name %1 muss mit einem Buchstaben oder _ beginnen
err.name.chars = Der Name %1 darf nur Buchstaben, Ziffern und _ enthalten
err.name.reserved = Der Name %1 ist schon eine Methode von UserDialog
err.name.reservedData = Der Name %1_data wäre eine Methode von UserDialog
err.name.inUse = Der Name %1 ist vergeben
err.name.inUseBy = Der Name %1 wird von %2 verwendet
err.name.variable = Der Name %1 ist eine Variable
err.name.method = Der Name %1 ist eine Methode des Formulars
err.name.sharedScope = sharedScope ist der gemeinsame Bereich des Formulars
err.name.on = Namen, die mit on_ beginnen, gehören den Ereignismethoden
err.name.timer = Namen, die mit timer_ beginnen, gehören den Zeitgebern
err.name.nls = Namen, die mit nls beginnen, gehören der Sprachunterstützung (self~nls)
err.noControl = Kein Steuerelement namens %1
err.number = Keine Zahl: %1
err.page.noTab = Seite ist Registername:n; es gibt kein Steuerelement %1
err.page.notTab = %1 ist keine Registerkartenleiste
err.page.number = Seite ist Registername:n mit n einer Registernummer
err.page.range = %1 hat die Registerkarten 1 bis %2
err.form.prop = Das Formular hat keine Eigenschaft %1
err.page.not = %1 kann nicht auf einer Registerseite liegen
err.prop = %1 hat keine Eigenschaft %2
err.style = %1 ist kein Stil von %2; erlaubt sind %3
err.exstyle = %1 ist kein erweiterter Stil von %2; erlaubt sind %3
err.columns = Spalten ist Titel:Breite|Titel:Breite, Breite in Dialogeinheiten
err.columnWidth = Die Breite der Spalte %1 ist eine ganze Zahl von Dialogeinheiten
err.tabs = Eine Registerkartenleiste braucht mindestens eine Registerkarte
err.popup = Ein Menüeintrag braucht das Menü (Popup), in dem er steht
err.bool = %1 ist 0 oder 1
err.role = Rolle ist OK, CANCEL oder leer
err.role.code = %1 hat Ereigniscode: der Code einer %2-Schaltfläche gehört in das %2-Ereignis des Formulars
err.role.taken = %1 hat schon die Rolle %2
err.whole = %1 ist eine ganze Zahl
err.buddy = Der Partner %1 ist kein anderes Steuerelement dieses Formulars
err.anchor = %1 ist keine Kante: LEFT, TOP, RIGHT oder BOTTOM
err.buddy.gone = %1: sein Partner %2 ist nicht mehr auf dem Formular
err.interval = Intervall ist eine Anzahl Sekunden
err.interval.positive = Intervall muss größer als 0 sein
err.node = Ein Knoten braucht Text nach seinen Punkten: %1
err.node.first = Der erste Knoten ist ein oberster Knoten (ohne Punkte)
err.oneLine = %1 ist eine Zeile
err.require.which = Welche Datei?
err.require.ood = ooDialog.cls wird immer benötigt
err.shared.value = Ein Wert (ein Rexx-Ausdruck) wird gebraucht
err.shared.oneLine = Der Wert ist eine Zeile
err.event = %1 hat kein Ereignis %2
err.thread.noCode = Zuerst den Code des Ereignisses schreiben
err.thread.form = Die Ereignisse des Formulars laufen auf dem Thread des Dialogs
err.thread = Thread ist ui oder background
err.lang.twice = Die Sprache %1 steht zweimal da
err.lang.base = Die Basissprache ist %1: ihre Texte sind die des Entwurfs
err.lang.baseFirst = Zuerst die Basissprache setzen
err.lang.code = Eine Sprache sind 2 oder 3 Buchstaben, vielleicht mit _ und einer Region: de, de_AT, pt_BR
err.string.none = Kein Text %1
err.lang.none = Keine Sprache %1
err.string.oneLine = Ein Text ist eine Zeile
err.string.baseNeeded = Ein Ereignistext braucht seinen Basistext; stattdessen entfernen
err.lang.first = Zuerst die Sprachen setzen
err.key.chars = Ein Schlüssel besteht aus Buchstaben, Ziffern, _ und .: msg.keineZahlen
err.key.inUse = Der Schlüssel %1 ist vergeben
err.key.owned = Schlüssel %1.… gehören %1
err.string.text = Ein Ereignistext braucht seinen Basistext
err.string.remove = Nur Ereignistexte werden entfernt; die eines Steuerelements gehen mit ihm
err.lang.importBase = Die Texte der Basissprache werden im Entwurf bearbeitet
err.read.noDesign = Keine ::RESOURCE oodDesign in diesem Programm
err.read.method = Die Methode %1 fehlt
err.read.line = Unbekannte Entwurfszeile: %1
err.read.event = Die Methode %1 des Ereignisses %2 %3 fehlt
err.read.keyValue = key=value erwartet in: %1
err.read.quote = Nicht geschlossenes Anführungszeichen in: %1
err.code.directive = Eine Codezeile kann nicht mit :: beginnen
db.button = Datenbanklabor…
db.title = Datenbanklabor — NoSQLServer
db.close = Schließen
db.loading = Alchemy-Datenbankkomponenten werden geladen…
db.notBuilt = Das Datenbanklabor ist in diesem Build nicht installiert. Mit dem Alchemy-Paket neu erstellen.
db.badManifest = Das Paketmanifest des Datenbanklabors fehlt oder ist ungültig
db.sessionOnly = Dies ist eine getrennte, temporäre WASM-Sitzung, keine produktive Datenbank. Beim Neuladen gehen die Testdaten verloren.
db.chooseDatabase = Datenbank auswählen
db.none = keine
db.opened = Datenbank geöffnet
db.rows = Zeilen:
db.affected = Betroffen:
db.truncated = Nur die ersten 200 Zeilen werden angezeigt
db.needTable = Tabellennamen und mindestens eine Spalte eingeben
db.confirmReplace = Schema dieser LEEREN Tabelle ersetzen? Tabellen mit Daten können hier nicht umgebaut werden.
db.createdTable = Tabelle erstellt
db.replaced = Leere Tabelle ersetzt
db.database = Datenbank
db.open = Öffnen
db.create = Erstellen
db.current = Aktuell
db.tables = Tabellen
db.chooseTable = Tabelle auswählen
db.preview = Vorschau
db.drop = Ausgewählte Tabelle löschen…
db.schema = Tabellenschema
db.tableName = Tabellenname
db.column = Spalte
db.type = Typ
db.nullable = NULL erlaubt
db.primary = Primär
db.unique = Eindeutig
db.addColumn = Spalte hinzufügen
db.newTable = Neue Tabelle
db.createTable = Tabelle erstellen
db.replace = LEERE Tabelle ersetzen…
db.sql = SQL-Testbereich
db.sqlHint = Jeweils eine NoSQLServer-Anweisung. CREATE, INSERT, UPDATE, DELETE, SELECT und DROP.
db.run = SQL ausführen
db.confirmDrop = Diese Testtabelle endgültig löschen
db.dropped = Tabelle gelöscht
db.removeColumn = Spalte entfernen
db.graph = Datenbankdiagramm
db.graphHint = Tabellen, Spalten und Fremdschlüssel stammen aus dem NoSQLServer-Katalog. Tabelle anklicken, um oben ihr Schema zu bearbeiten.
db.graphObjects = ObjectStore-Diagrammzeilen (optional; OBJECT- und PART-Einträge)
db.graphObjectPlaceholder = ObjectStore~graphLines hier einfügen: OBJECT, PART…
db.graphRefresh = Diagramm aktualisieren
db.graphEmpty = Diese Datenbank enthält noch keine Tabellen
db.graphPK = PK
db.graphUQ = EINDEUTIG
db.graphDelete = BEI LÖSCHEN
db.graphVia = über
db.graphSelect = Tabelle auswählen
db.graphRows = Zeilen
db.graphDragHint = Primärschlüssel oder eindeutigen Schlüssel auf die Fremdschlüssel-Zielspalte ziehen, um eine Beziehung zu erstellen. Oder zwei Spalten auswählen.
db.graphOnDelete = BEI LÖSCHEN
db.graphNeedKey = Beginnen Sie bei einem Primärschlüssel oder einer eindeutigen Spalte
db.graphChooseTarget = Zielspalte wählen für
db.graphDifferentTable = Eine Beziehung muss zwei verschiedene Tabellen verbinden
db.graphLinked = Beziehung erstellt
db.graphRequires = Grafische Beziehungen benötigen Datenbanklabor-Modell v0.1.3
db.graphDropColumn = Auf einer Spalte in einer anderen Tabelle ablegen
::END
