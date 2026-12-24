/* ReaderDemo.rex -- an ooDialog program made with the ooDialog Designer 0.57.0
   Design: the ::RESOURCE oodDesign at the end.  The designer writes this
   whole file; what you type is the body of each event method.
   ooDialog Designer -- architecture: Tom Dyer; code: Claude (Opus 5.5). */
dlg = .ReaderDemo~new
if dlg~initCode \= 0 then return dlg~initCode
return dlg~execute("SHOWTOP")

::requires "ooDialog.cls"
::requires "OodComponent.cls"         -- the components' base (shipped with the program)
::requires "OodReaderComponent.cls"         -- the reader component

::class ReaderDemo subclass UserDialog

::attribute reader1                 -- the reader component (OodReaderComponent)

::method init
  forward class (super) continue
  self~create(0, 0, 360, 230, "Evidence reader: SLAM on this computer", "CENTER")
  self~reader1Document_data = ""
  self~reader1Question_data = ""
  self~reader1Choices_data = ""
  self~reader1Answer_data = ""

::method defineDialog
  self~createStaticText(100, 10, 8, 60, 10, "", "Document")
  self~createEdit(101, 10, 20, 330, 60, "MULTILINE", "reader1Document_data")
  self~createStaticText(102, 10, 86, 60, 10, "", "Question")
  self~createEdit(103, 74, 84, 266, 12, "", "reader1Question_data")
  self~createStaticText(104, 10, 102, 60, 10, "", "Choices")
  self~createEdit(105, 74, 100, 266, 36, "MULTILINE", "reader1Choices_data")
  self~createPushButton(106, 280, 140, 60, 14, "", "Ask")
  self~createEdit(107, 10, 158, 330, 40, "MULTILINE READONLY", "reader1Answer_data")
  self~connectButtonEvent(106, "CLICKED", "reader1_ask_clicked")

::method initDialog unguarded
  self~reader1 = .OodReaderComponent~new(self, "reader1", "engine=slam;slam=oorexx_slam_bostoncrab_v0.61;command=;endpoint=local:boston-crab;residency=LOCAL", "documentLabel=reader1DocumentLabel document=reader1Document questionLabel=reader1QuestionLabel question=reader1Question choicesLabel=reader1ChoicesLabel choices=reader1Choices ask=reader1Ask answer=reader1Answer", "UK")
  self~setData
  self~on_form_init
  self~getData

::method reader1DocumentLabel unguarded
  return self~newStatic(100)
::method reader1Document unguarded
  return self~newEdit(101)
::method reader1QuestionLabel unguarded
  return self~newStatic(102)
::method reader1Question unguarded
  return self~newEdit(103)
::method reader1ChoicesLabel unguarded
  return self~newStatic(104)
::method reader1Choices unguarded
  return self~newEdit(105)
::method reader1Ask unguarded
  return self~newPushButton(106)
::method reader1Answer unguarded
  return self~newEdit(107)

::method reader1_ask_clicked unguarded
  self~reader1~ask

::method on_form_init unguarded
  -- a story to ask about: change it, ask again
  self~reader1Document~setText("Pip walked to the bush." || "0d0a"x || "Pip shook the bush." || "0d0a"x || "A little nose appeared." || "0d0a"x || "It was Molly the mouse.")
  self~reader1Question~setText("Who did Pip find in the bush?")
  self~reader1Choices~setText("Molly the mouse" || "0d0a"x || "A fox")

::resource oodDesign
designer version=0.57.0
form name=ReaderDemo title="Evidence reader: SLAM on this computer" w=360 h=230 style=CENTER
residency value=UK
control type=STATIC name=reader1DocumentLabel id=100 x=10 y=8 w=60 h=10 text=Document opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=reader1Document id=101 x=10 y=20 w=330 h=60 text="" opts=MULTILINE tip="" anchor="LEFT TOP"
control type=STATIC name=reader1QuestionLabel id=102 x=10 y=86 w=60 h=10 text=Question opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=reader1Question id=103 x=74 y=84 w=266 h=12 text="" opts="" tip="" anchor="LEFT TOP"
control type=STATIC name=reader1ChoicesLabel id=104 x=10 y=102 w=60 h=10 text=Choices opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=reader1Choices id=105 x=74 y=100 w=266 h=36 text="" opts=MULTILINE tip="" anchor="LEFT TOP"
control type=PUSHBUTTON name=reader1Ask id=106 x=280 y=140 w=60 h=14 text=Ask role="" opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=reader1Answer id=107 x=10 y=158 w=330 h=40 text="" opts="MULTILINE READONLY" tip="" anchor="LEFT TOP"
control type=COMPONENT name=reader1 id=108 x=0 y=0 w=0 h=0 component=reader class=OodReaderComponent file=OodReaderComponent.cls events="ANSWERED ERROR" handles="ask.CLICKED=ask" members="documentLabel=reader1DocumentLabel document=reader1Document questionLabel=reader1QuestionLabel question=reader1Question choicesLabel=reader1ChoicesLabel choices=reader1Choices ask=reader1Ask answer=reader1Answer" settings="engine=slam;slam=oorexx_slam_bostoncrab_v0.61;command=;endpoint=local:boston-crab;residency=LOCAL" flows="a document, a question and its choices: read on this computer by SLAM, or sent to the model command's endpoint"
event control=form event=INIT thread=ui
::END
