/* wi01_mailreader.rex -- Wire Direct Linux's MailReader on the ooDialog
   renderer: the definition it ran under GTK4, Wire's own ooRexx runtime,
   and the behaviour bound as the Builder binds.  A mailbox chosen changes
   the heading; a message chosen fills the document, by its stable identity
   through Wire's SelectionChanged; the scroll bar beside the messages asks
   for a later window (RangeRequested) and the window authority shows it.
   One set of steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Wire Direct Linux: ChatGPT.  This test: Claude
   (Opus 5.5).                                                               */
r = .TestRenderer~new
app = mailReader("mailreader.xml", r)
r~setProperty(1, "width", 940)              -- the page's viewport is 1000 by 700
r~setProperty(1, "height", 620)
app~run
m = app~model
say "heading:" m~elementProperty("messagesHeading", "text")~word(3)
say "message:" m~elementProperty("message", "value")~changeStr("0a"x, " ")~word(6)
say "ranges:" app~ranges~makeString("L", ", ")
say "wi01 ended"
return 0
::requires "MailReaderApp.cls"
::requires "OodWireRenderer.cls"

::class TestRenderer subclass OodWireRenderer
::method makeDialog
  use strict arg win
  return .TestWireDialog~new(self, win)

/* The window, with a test's way to the scroll bar: F5 asks for the
   next page of the messages, as SB_PAGEDOWN from the bar does. */
::class TestWireDialog subclass OodWireDialog
::method initDialog
  forward class (super) continue
  self~connectKeyPress("pageOn", .VK~F5)
::method pageOn unguarded
  h = .nil
  do x over self~renderer~handles
    if self~renderer~node(x)["ID"] == "messages" then h = x
  end
  self~scrollEvent(h, 3)
  return 0
