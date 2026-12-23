/* st20_views.rex -- plugin views in the native studio (v0.62): Tools > Plugin
   views opens the Queue Fabric's tab; a queue made from the input line and
   chosen; text put on it; the program run in the studio puts a package on
   the same manager (.local["OOD.QUEUE.MANAGER"]) and the tab shows it; then
   the Storage Fabric's tab (a file added to a test catalogue) and Inspector
   Clouseau's (a snapshot of the design).  Native only (the Storage Fabric's
   SHA-256 is the system's); on the Linux Qt6 renderer.  The view is chosen
   without the list's window (TestStudio): the offscreen platform does not
   make the studio active again when a modal window closes.
   Architecture: Tom Dyer.  Queue and Storage Fabric: ChatGPT.  Code: Claude
   (Opus 5.5).                                                              */
.OodUi~use("")
here = directory()
call SysMkDir here"/st20_storage"
call value "STORAGE_CLI_STATE_ROOT", here"/st20_storage", "ENVIRONMENT"
call charout here"/st20_clip.txt", "a clip for the catalogue"; call charout here"/st20_clip.txt"
.local["ST20.CLIP"] = here"/st20_clip.txt"
d = .OodDesign~new("Orders")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setProp(b, "text", "Order")
code = 'm = .local["OOD.QUEUE.MANAGER"]' || "0a"x || 'if m \== .nil then m~put("WORK", "an order from the form", .nil, "admin")' || "0a"x || 'self~ok'
d~setEventCode("form", "INIT", code)
s = .stream~new("st20_orders.rex"); s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
.local["ST20.PICKS"] = .queue~of(1, 2, 3)   -- the views chosen in turn (see TestStudio)
studio = .TestStudio~new("st20_orders.rex")
studio~execute("SHOWTOP")
m = .local["OOD.QUEUE.MANAGER"]
say "queues:" m~queues~items
say "work depth:" m~depth("WORK", "admin")~value["total"]
say "storage objects:" .local["OOD.STORAGE.SERVICE"]~objects~items
say "tabs:" studio~tabs~items
say "st20 ended"
return 0
::requires "OodStudio.cls"
-- Plugin views... chosen without its list's window: on the Qt6 renderer's offscreen platform the studio
-- is not made active again when a modal window closes, so nothing could be typed into it after one
::class TestStudio subclass OodStudio
::method pickOne
  use strict arg title, names
  say "offered:" names~makeString("L", ", ")
  return .local["ST20.PICKS"]~pull
