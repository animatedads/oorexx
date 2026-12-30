/* Real ooRexxjava/BSF witness. Run on a JVM with a display.
 * The renderer queues BM_CLICK, and Rexx dispatches the result on this thread.
 */
r = .js~page["__ood"]
r~setHandler(.js~handler(.Receiver~new, "event"))
spec = .stringTable~new
spec["key"] = 1
spec["x"] = 0; spec["y"] = 0; spec["cx"] = 100; spec["cy"] = 60
spec["title"] = "Java bridge"; spec["opts"] = "CENTER"
spec["fontName"] = "Dialog"; spec["fontSize"] = 8
c = .stringTable~new
c["kind"] = "BUTTON"; c["id"] = 1
c["x"] = 10; c["y"] = 10; c["cx"] = 40; c["cy"] = 14
c["text"] = "OK"; c["opts"] = "DEFAULT"
r~create(spec, .array~of(c))
if r~op(1, 1, "getText") \== "OK" then exit 1
r~op(1, 1, "setText", "Rexx" || "1f1e"x)
if r~op(1, 1, "getText") \== "Rexx" || "1f1e"x then exit 2
r~show(1, "NORMAL")
r~msg(1, 1, 245, 0, 0)
event = .js~nextEvent(2)
if event == .nil then exit 3
event~dispatch
r~destroy(1)
if .local~witness \== "1 CMD 1 0" then exit 4
say "PASS JVM bridge and Rexx event dispatch"
exit 0

::requires "js.cls"
::class Receiver
::method event
  use strict arg key, kind, id, code, extra
  .local~witness = key kind id code
