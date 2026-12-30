/* BankDemo.rex -- an ooDialog program made with the ooDialog Designer 0.56.0
   Design: the ::RESOURCE oodDesign at the end.  The designer writes this
   whole file; what you type is the body of each event method.
   ooDialog Designer -- architecture: Tom Dyer; code: Claude (Opus 5.5). */
dlg = .BankDemo~new
if dlg~initCode \= 0 then return dlg~initCode
return dlg~execute("SHOWTOP")

::requires "ooDialog.cls"
::requires "OodComponent.cls"         -- the components' base (shipped with the program)
::requires "OodLogonComponent.cls"         -- the logon component
::requires "OodMainframeComponent.cls"         -- the mainframe component

::class BankDemo subclass UserDialog

::attribute logon1                 -- the logon component (OodLogonComponent)
::attribute mainframe1                 -- the mainframe component (OodMainframeComponent)

::method init
  forward class (super) continue
  self~create(0, 0, 360, 330, "Rasen Falcon Demo Bank", "CENTER")
  self~logon1User_data = ""
  self~logon1Password_data = ""
  self~mainframe1Command_data = ""
  self~mainframe1Account_data = ""
  self~mainframe1Holder_data = ""
  self~mainframe1Balance_data = ""

::method defineDialog
  self~createStaticText(100, 10, 8, 50, 10, "", "User")
  self~createEdit(101, 65, 6, 120, 12, "", "logon1User_data")
  self~createStaticText(102, 10, 24, 50, 10, "", "Password")
  self~createEdit(103, 65, 22, 120, 12, "PASSWORD", "logon1Password_data")
  self~createPushButton(104, 125, 40, 60, 14, "", "Log on")
  self~createStaticText(105, 10, 58, 175, 10, "", "")
  self~createListBox(107, 10, 78, 330, 150, "", "mainframe1Screen_data")
  self~createStaticText(108, 10, 234, 40, 10, "", "Command")
  self~createEdit(109, 52, 232, 150, 12, "", "mainframe1Command_data")
  self~createPushButton(110, 206, 231, 40, 14, "", "Enter")
  self~createPushButton(111, 250, 231, 30, 14, "", "PF3")
  self~createPushButton(112, 284, 231, 56, 14, "", "Connect")
  self~createStaticText(113, 10, 250, 330, 10, "", "")
  self~createStaticText(115, 10, 268, 60, 10, "", "ACCOUNT:")
  self~createEdit(116, 74, 266, 140, 12, "READONLY", "mainframe1Account_data")
  self~createStaticText(117, 10, 284, 60, 10, "", "HOLDER:")
  self~createEdit(118, 74, 282, 140, 12, "READONLY", "mainframe1Holder_data")
  self~createStaticText(119, 10, 300, 60, 10, "", "BALANCE:")
  self~createEdit(120, 74, 298, 140, 12, "READONLY", "mainframe1Balance_data")
  self~connectButtonEvent(104, "CLICKED", "logon1_logon_clicked")
  self~connectButtonEvent(112, "CLICKED", "mainframe1_connect_clicked")
  self~connectButtonEvent(110, "CLICKED", "mainframe1_enter_clicked")
  self~connectButtonEvent(111, "CLICKED", "mainframe1_pf3_clicked")

::method initDialog unguarded
  self~logon1 = .OodLogonComponent~new(self, "logon1", "source=file;users=users.txt;endpoint=file:users.txt;residency=LOCAL;dn=uid=%u,ou=people,dc=example,dc=org;tries=3", "userLabel=logon1UserLabel user=logon1User passwordLabel=logon1PasswordLabel password=logon1Password logon=logon1Logon message=logon1Message", "UK")
  self~mainframe1 = .OodMainframeComponent~new(self, "mainframe1", "endpoint=scripted:bank-screens.txt;residency=LOCAL;signon=logon1;navigate=wait:USERID|field:1=%u|field:2=%p|enter|wait:ACCOUNT SUMMARY;fields=ACCOUNT@4,20,8 HOLDER@5,20,20 BALANCE@6,20,14", "screen=mainframe1Screen commandLabel=mainframe1CommandLabel command=mainframe1Command enter=mainframe1Enter pf3=mainframe1Pf3 connect=mainframe1Connect status=mainframe1Status label.ACCOUNT=lbl1 field.ACCOUNT=mainframe1Account label.HOLDER=lbl2 field.HOLDER=mainframe1Holder label.BALANCE=lbl3 field.BALANCE=mainframe1Balance", "UK")

::method logon1UserLabel unguarded
  return self~newStatic(100)
::method logon1User unguarded
  return self~newEdit(101)
::method logon1PasswordLabel unguarded
  return self~newStatic(102)
::method logon1Password unguarded
  return self~newEdit(103)
::method logon1Logon unguarded
  return self~newPushButton(104)
::method logon1Message unguarded
  return self~newStatic(105)
::method mainframe1Screen unguarded
  return self~newListBox(107)
::method mainframe1CommandLabel unguarded
  return self~newStatic(108)
::method mainframe1Command unguarded
  return self~newEdit(109)
::method mainframe1Enter unguarded
  return self~newPushButton(110)
::method mainframe1Pf3 unguarded
  return self~newPushButton(111)
::method mainframe1Connect unguarded
  return self~newPushButton(112)
::method mainframe1Status unguarded
  return self~newStatic(113)
::method lbl1 unguarded
  return self~newStatic(115)
::method mainframe1Account unguarded
  return self~newEdit(116)
::method lbl2 unguarded
  return self~newStatic(117)
::method mainframe1Holder unguarded
  return self~newEdit(118)
::method lbl3 unguarded
  return self~newStatic(119)
::method mainframe1Balance unguarded
  return self~newEdit(120)

::method logon1_logon_clicked unguarded
  self~logon1~logon

::method mainframe1_connect_clicked unguarded
  self~mainframe1~connect

::method mainframe1_enter_clicked unguarded
  self~mainframe1~enter

::method mainframe1_pf3_clicked unguarded
  self~mainframe1~pf3

::method on_logon1_loggedon unguarded
  -- the user is known: the mainframe signs on as the same user
  self~mainframe1~connect

::method on_mainframe1_error unguarded
  use arg why
  -- the reason is on the status line and in the operator's log

::resource oodDesign
designer version=0.56.0
form name=BankDemo title="Rasen Falcon Demo Bank" w=360 h=330 style=CENTER
residency value=UK
control type=STATIC name=logon1UserLabel id=100 x=10 y=8 w=50 h=10 text=User opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=logon1User id=101 x=65 y=6 w=120 h=12 text="" opts="" tip="" anchor="LEFT TOP"
control type=STATIC name=logon1PasswordLabel id=102 x=10 y=24 w=50 h=10 text=Password opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=logon1Password id=103 x=65 y=22 w=120 h=12 text="" opts=PASSWORD tip="" anchor="LEFT TOP"
control type=PUSHBUTTON name=logon1Logon id=104 x=125 y=40 w=60 h=14 text="Log on" role="" opts="" tip="" anchor="LEFT TOP"
control type=STATIC name=logon1Message id=105 x=10 y=58 w=175 h=10 text="" opts="" tip="" anchor="LEFT TOP"
control type=COMPONENT name=logon1 id=106 x=0 y=0 w=0 h=0 component=logon class=OodLogonComponent file=OodLogonComponent.cls events="LOGGEDON REFUSED LOCKED" handles="logon.CLICKED=logon" members="userLabel=logon1UserLabel user=logon1User passwordLabel=logon1PasswordLabel password=logon1Password logon=logon1Logon message=logon1Message" settings="source=file;users=users.txt;endpoint=file:users.txt;residency=LOCAL;dn=uid=%u,ou=people,dc=example,dc=org;tries=3" flows="a user's name and password, checked; nothing kept"
control type=LISTBOX name=mainframe1Screen id=107 x=10 y=78 w=330 h=150 items="" opts="" tip="" anchor="LEFT TOP"
control type=STATIC name=mainframe1CommandLabel id=108 x=10 y=234 w=40 h=10 text=Command opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=mainframe1Command id=109 x=52 y=232 w=150 h=12 text="" opts="" tip="" anchor="LEFT TOP"
control type=PUSHBUTTON name=mainframe1Enter id=110 x=206 y=231 w=40 h=14 text=Enter role="" opts="" tip="" anchor="LEFT TOP"
control type=PUSHBUTTON name=mainframe1Pf3 id=111 x=250 y=231 w=30 h=14 text=PF3 role="" opts="" tip="" anchor="LEFT TOP"
control type=PUSHBUTTON name=mainframe1Connect id=112 x=284 y=231 w=56 h=14 text=Connect role="" opts="" tip="" anchor="LEFT TOP"
control type=STATIC name=mainframe1Status id=113 x=10 y=250 w=330 h=10 text="" opts="" tip="" anchor="LEFT TOP"
control type=COMPONENT name=mainframe1 id=114 x=0 y=0 w=0 h=0 component=mainframe class=OodMainframeComponent file=OodMainframeComponent.cls events="SCREEN ERROR" handles="connect.CLICKED=connect enter.CLICKED=enter pf3.CLICKED=pf3" members="screen=mainframe1Screen commandLabel=mainframe1CommandLabel command=mainframe1Command enter=mainframe1Enter pf3=mainframe1Pf3 connect=mainframe1Connect status=mainframe1Status label.ACCOUNT=lbl1 field.ACCOUNT=mainframe1Account label.HOLDER=lbl2 field.HOLDER=mainframe1Holder label.BALANCE=lbl3 field.BALANCE=mainframe1Balance" settings="endpoint=scripted:bank-screens.txt;residency=LOCAL;signon=logon1;navigate=wait:USERID|field:1=%u|field:2=%p|enter|wait:ACCOUNT SUMMARY;fields=ACCOUNT@4,20,8 HOLDER@5,20,20 BALANCE@6,20,14" flows="the screens of a 3270 host, and what is typed into them; with signon, a logon panel's user and password, once"
control type=STATIC name=lbl1 id=115 x=10 y=268 w=60 h=10 text=ACCOUNT: opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=mainframe1Account id=116 x=74 y=266 w=140 h=12 text="" opts=READONLY tip="" anchor="LEFT TOP"
control type=STATIC name=lbl2 id=117 x=10 y=284 w=60 h=10 text=HOLDER: opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=mainframe1Holder id=118 x=74 y=282 w=140 h=12 text="" opts=READONLY tip="" anchor="LEFT TOP"
control type=STATIC name=lbl3 id=119 x=10 y=300 w=60 h=10 text=BALANCE: opts="" tip="" anchor="LEFT TOP"
control type=EDIT name=mainframe1Balance id=120 x=74 y=298 w=140 h=12 text="" opts=READONLY tip="" anchor="LEFT TOP"
event control=logon1 event=LOGGEDON thread=ui
event control=mainframe1 event=ERROR thread=ui
::END
