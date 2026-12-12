/* People.rex -- an ooDialog program made with the ooDialog Designer 0.31.0
   Design: the ::RESOURCE oodDesign at the end.  The designer writes this
   whole file; what you type is the body of each event method.
   ooDialog Designer -- architecture: Tom Dyer; code: Claude (Opus 5.5). */
parse arg key                      -- the key of the Person to edit (none: the design's)
dlg = .People~new(key~strip)
if dlg~initCode \= 0 then return dlg~initCode
return dlg~execute("SHOWTOP")

::requires "ooDialog.cls"
::requires "MappedObjects.cls"        -- the object over its tables (oorexx_mapped_objects)
::requires "People.cls"

::class People subclass UserDialog

::attribute store                    -- the databases (an ObjectStore)
::attribute session                  -- the unit of work: committed by OK
::attribute object                   -- the Person this dialog edits
::attribute cboEmployer_choices          -- what cboEmployer offers: OBJECTS, LABELS
::attribute lvAddresses_current          -- the row its fields show (-1: none)

::method init
  use strict arg key = ""
  forward class (super) arguments (.array~new) continue
  self~create(0, 0, 230, 182, "A person", "CENTER")
  -- the Person it edits: its tables, a unit of work, the object
  self~store = .ObjectStore~new("en")
  self~store~attach("ent", oodBeside("ent"))
  self~session = self~store~session
  if key == "" then key = "1"
  if key == "" then self~object = self~session~new(.Person)
  else self~object = self~session~find(.Person, key)
  if self~object == .nil then do
    say "There is no" "Person" "with key" key
    self~initCode = 1
    return
  end
  self~txtName_data = oodValueOf(self~object, "name")
  self~txtPhone_data = oodValueOf(self~object, "phone")
  self~cboEmployer_choices = oodChoices(self~store, self~session, self~object, "employer", "name")
  self~cboEmployer_data = oodLabelOf(self~cboEmployer_choices, self~object~employer)
  self~chkActive_data = (oodValueOf(self~object, "active") == 1)
  self~txtStreet_data = ""               -- shown when a row of lvAddresses is selected
  self~txtTown_data = ""               -- shown when a row of lvAddresses is selected
  self~lvAddresses_current = -1

::method defineDialog
  self~createStaticText(100, 8, 10, 48, 10, "", "Name")
  self~createEdit(101, 60, 8, 120, 12, "", "txtName_data")
  self~createStaticText(102, 8, 26, 48, 10, "", "Phone")
  self~createEdit(103, 60, 24, 120, 12, "", "txtPhone_data")
  self~createStaticText(104, 8, 42, 48, 10, "", "Employer")
  self~createComboBox(105, 60, 40, 120, 60, "LIST", "cboEmployer_data")
  self~createCheckBox(106, 60, 56, 60, 10, "", "Active", "chkActive_data")
  self~createListView(107, 8, 72, 214, 48, "REPORT SHOWSELALWAYS SINGLESEL")
  self~createStaticText(108, 8, 126, 48, 10, "", "Street")
  self~createEdit(109, 60, 124, 104, 12, "", "txtStreet_data")
  self~createStaticText(110, 8, 142, 48, 10, "", "Town")
  self~createEdit(111, 60, 140, 104, 12, "", "txtTown_data")
  self~createPushButton(112, 170, 124, 52, 12, "", "Add")
  self~createPushButton(113, 170, 140, 52, 12, "", "Remove")
  self~createPushButton(IDOK, 112, 160, 52, 14, "DEFAULT", "Save")
  self~createPushButton(IDCANCEL, 170, 160, 52, 14, "", "Cancel")
  self~connectListViewEvent(107, "SELECTCHANGED", "lvAddresses_bound")
  self~connectButtonEvent(112, "CLICKED", "btnAddAddress_bound")
  self~connectButtonEvent(113, "CLICKED", "btnRemoveAddress_bound")

::method initDialog unguarded
  do choice over self~cboEmployer_choices["LABELS"]   -- not LABEL: DO LABEL names a loop
    self~cboEmployer~add(choice)
  end
  self~lvAddresses~addExtendedStyle("FULLROWSELECT GRIDLINES")
  self~lvAddresses~insertColumn(0, "Street", 120)
  self~lvAddresses~insertColumn(1, "Town", 80)
  do part over oodPartsOf(self~object, "addresses")
    self~lvAddresses~addRow( , , oodValueOf(part, "street"), oodValueOf(part, "town"))
  end
  self~lvAddresses_load(0)

::method lblName unguarded
  return self~newStatic(100)
::method txtName unguarded
  return self~newEdit(101)
::method lblPhone unguarded
  return self~newStatic(102)
::method txtPhone unguarded
  return self~newEdit(103)
::method lblEmployer unguarded
  return self~newStatic(104)
::method cboEmployer unguarded
  return self~newComboBox(105)
::method chkActive unguarded
  return self~newCheckBox(106)
::method lvAddresses unguarded
  return self~newListView(107)
::method lblStreet unguarded
  return self~newStatic(108)
::method txtStreet unguarded
  return self~newEdit(109)
::method lblTown unguarded
  return self~newStatic(110)
::method txtTown unguarded
  return self~newEdit(111)
::method btnAddAddress unguarded
  return self~newPushButton(112)
::method btnRemoveAddress unguarded
  return self~newPushButton(113)
::method btnOk unguarded
  return self~newPushButton(IDOK)
::method btnCancel unguarded
  return self~newPushButton(IDCANCEL)

::method btnAddAddress_bound unguarded
  self~lvAddresses_add
  return 0

::method btnRemoveAddress_bound unguarded
  self~lvAddresses_remove
  return 0

::method lvAddresses_bound unguarded
  use arg id, item, state
  if state~wordPos("SELECTED") > 0, item \= self~lvAddresses_current then do
    self~getData
    self~lvAddresses_save
    self~lvAddresses_load(item)
  end
  return 0

::method lvAddresses_load unguarded
  -- row i of addresses into the fields (0: the first); none: the fields cleared and off
  use strict arg i
  parts = oodPartsOf(self~object, "addresses")
  if i >= parts~items then i = parts~items - 1
  self~lvAddresses_current = i
  if i < 0 then do
    self~txtStreet_data = ""
    self~txtStreet~setText("")
    self~txtStreet~disable
    self~txtTown_data = ""
    self~txtTown~setText("")
    self~txtTown~disable
    return 0
  end
  part = parts[i + 1]
  self~txtStreet_data = oodValueOf(part, "street")
  self~txtStreet~setText(self~txtStreet_data)
  self~txtStreet~enable
  self~txtTown_data = oodValueOf(part, "town")
  self~txtTown~setText(self~txtTown_data)
  self~txtTown~enable
  self~lvAddresses~select(i)
  return 0

::method lvAddresses_save unguarded
  -- the fields into the object of the row they show, and its cells
  i = self~lvAddresses_current
  parts = oodPartsOf(self~object, "addresses")
  if i < 0 | i >= parts~items then return 0
  part = parts[i + 1]
  part~street = oodFromText(self~txtStreet_data)
  part~town = oodFromText(self~txtTown_data)
  call oodRow self~lvAddresses, i, part, "street,town"
  return 0

::method lvAddresses_add unguarded
  -- a new object at the end of addresses: its row, selected, its fields to fill in
  self~getData
  self~lvAddresses_save
  parts = oodPartsOf(self~object, "addresses")
  part = self~session~new(oodPartOf(self~store, self~object, "addresses")~targetClass)
  parts~append(part)
  self~lvAddresses~addRow( , , oodValueOf(part, "street"), oodValueOf(part, "town"))
  self~lvAddresses_load(parts~items - 1)
  self~txtStreet~assignFocus
  return 0

::method lvAddresses_remove unguarded
  -- the selected row's object out of addresses: a new one is dropped, an owned one deleted at OK
  i = self~lvAddresses~selected
  parts = oodPartsOf(self~object, "addresses")
  if i < 0 | i >= parts~items then return 0
  part = parts[i + 1]
  self~lvAddresses_current = -1            -- first: no field is saved into the next row
  parts~delete(i + 1)
  if self~session~stateOf(part) == "NEW" then self~session~delete(part)
  self~lvAddresses~delete(i)
  self~lvAddresses_load(i)
  return 0

::method validate unguarded
  self~getData
  self~lvAddresses_save                 -- the selected row's fields into its object
  self~object~name = oodFromText(self~txtName_data)
  self~object~phone = oodFromText(self~txtPhone_data)
  self~object~employer = oodChosen(self~cboEmployer_choices, self~cboEmployer_data)
  self~object~active = self~chkActive_data
  signal on syntax name refused
  self~session~commit
  self~on_form_saved
  return .true
refused:
  c = condition("O")
  msg = c~at("MESSAGE")
  if c~at("CODE") == "93.900", c~at("ADDITIONAL")~isA(.Array) then msg = c~at("ADDITIONAL")[1]
  call errorDialog msg
  return .false

::method on_form_saved unguarded
  say "saved:" self~object~name "(" || self~object~phone || ")"
  say "employer:" oodValueOf(self~object, "employer.name")
  do a over self~object~addresses
    say "address:" a~street "/" a~town
  end

::routine oodValueOf
  -- a value of the object: an attribute, or a path of them (employer.name); "" for none
  use strict arg obj, path
  v = obj
  do a over path~makeArray(".")
    if v == .nil then return ""
    v = v~send(a)
  end
  if v == .nil then return ""
  return v

::routine oodBeside
  -- a database's folder: as given if absolute, else beside this program
  use strict arg path
  if path~left(1) == "/" | path~left(1) == "\" | path~substr(2, 1) == ":" then return path
  return .File~new(.context~package~name)~parent || .File~separator || path

::routine oodPartsOf
  -- the objects of a many-part: its own array, so a change to it is the object's
  use strict arg obj, attr
  v = obj~send(attr)
  if v == .nil then do
    v = .array~new
    obj~send(attr"=", v)
  end
  return v

::routine oodPartOf
  -- the part attr of the object's class (an ObjectPart): what it holds, and how
  use strict arg store, obj, attr
  do p over store~map(obj~class)~parts
    if p~attribute~caselessEquals(attr) then return p
  end
  raise syntax 93.900 array(obj~class~id "has no part" attr)

::routine oodChoices
  -- what a one-part may hold: its objects, and a label each; the first label, "", is none
  use strict arg store, session, obj, attr, show
  r = .directory~new
  r["OBJECTS"] = .array~new
  r["LABELS"] = .array~of("")
  do o over session~all(oodPartOf(store, obj, attr)~targetClass)
    t = oodValueOf(o, show)
    label = t
    n = 1
    do while r["LABELS"]~hasItem(label)       -- two the same: (2), (3) ...
      n = n + 1
      label = (t "("n")")~strip
    end
    r["OBJECTS"]~append(o)
    r["LABELS"]~append(label)
  end
  return r

::routine oodLabelOf
  -- the label of the object a one-part holds ("" for none)
  use strict arg r, obj
  if obj == .nil then return ""
  i = r["OBJECTS"]~index(obj)
  if i == .nil then return ""
  return r["LABELS"][i + 1]

::routine oodChosen
  -- the object of a label (.nil for none)
  use strict arg r, label
  i = r["LABELS"]~index(label)
  if i == .nil then return .nil
  if i = 1 then return .nil
  return r["OBJECTS"][i - 1]

::routine oodRow
  -- row i of a list view from its object: one attribute a column
  use strict arg lv, i, obj, attrs
  a = attrs~makeArray(",")
  do c = 1 to a~items
    lv~modify(i, c - 1, oodValueOf(obj, a[c]))
  end
  return 0

::routine oodFromText
  -- an entry field's text for the object: empty is no value (NULL)
  use strict arg t
  if t == "" then return .nil
  return t

::resource oodDesign
designer version=0.31.0
form name=People title="A person" w=230 h=182 style=CENTER
binding object=Person file=People.cls key=1 databases="ent=ent"
control type=STATIC name=lblName id=100 x=8 y=10 w=48 h=10 text=Name opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=txtName id=101 x=60 y=8 w=120 h=12 text="" bind=name opts="" tip="" anchor="LEFT TOP"
control type=STATIC name=lblPhone id=102 x=8 y=26 w=48 h=10 text=Phone opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=txtPhone id=103 x=60 y=24 w=120 h=12 text="" bind=phone opts="" tip="" anchor="LEFT TOP"
control type=STATIC name=lblEmployer id=104 x=8 y=42 w=48 h=10 text=Employer opts="" tip="" anchor="LEFT TOP"
control type=COMBOBOX name=cboEmployer id=105 x=60 y=40 w=120 h=60 items="" bind=employer:name opts=LIST tip="" anchor="LEFT TOP"
control type=CHECKBOX name=chkActive id=106 x=60 y=56 w=60 h=10 text=Active checked=0 bind=active opts="" tip="" anchor="LEFT TOP"
control type=LISTVIEW name=lvAddresses id=107 x=8 y=72 w=214 h=48 columns=Street:120|Town:80 rows="" bind=addresses:street,town exstyles="FULLROWSELECT GRIDLINES" opts="REPORT SHOWSELALWAYS SINGLESEL" tip="" anchor="LEFT TOP"
control type=STATIC name=lblStreet id=108 x=8 y=126 w=48 h=10 text=Street opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=txtStreet id=109 x=60 y=124 w=104 h=12 text="" bind=@lvAddresses.street opts="" tip="" anchor="LEFT TOP"
control type=STATIC name=lblTown id=110 x=8 y=142 w=48 h=10 text=Town opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=txtTown id=111 x=60 y=140 w=104 h=12 text="" bind=@lvAddresses.town opts="" tip="" anchor="LEFT TOP"
control type=PUSHBUTTON name=btnAddAddress id=112 x=170 y=124 w=52 h=12 text=Add role="" bind=add:lvAddresses opts="" tip="" anchor="LEFT TOP"
control type=PUSHBUTTON name=btnRemoveAddress id=113 x=170 y=140 w=52 h=12 text=Remove role="" bind=remove:lvAddresses opts="" tip="" anchor="LEFT TOP"
control type=PUSHBUTTON name=btnOk id=114 x=112 y=160 w=52 h=14 text=Save role=OK opts="" tip="" anchor="LEFT TOP"
control type=PUSHBUTTON name=btnCancel id=115 x=170 y=160 w=52 h=14 text=Cancel role=CANCEL opts="" tip="" anchor="LEFT TOP"
event control=form event=SAVED thread=ui
::END
