/* ooDialog Java host bridge, based on the Qt6 js.cls seam.
 * Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (see LICENSE).
 * No JavaScript engine; BSF4ooRexx is the bridge to the JVM.
 */
::requires "BSF.CLS"

::class JS public
::method page class
  expose page
  if \var("PAGE") then do
    page = .directory~new
    page["__ood"] = .OodJavaRenderer~new
  end
  return page

::method undefined class
  expose undefined
  if \var("UNDEFINED") then undefined = .object~new
  return undefined

::method handler class
  use strict arg target, message
  return .OodJavaHandler~new(target, message)

::method nextEvent class
  use arg seconds = 0
  renderer = self~page["__ood"]
  record = renderer~backend~pollEvent(trunc(max(0, seconds) * 1000)~string)
  if record == "" then return .nil
  return .OodJavaEvent~new(renderer~handler, record)

::class OodJavaHandler
::attribute target get
::attribute message get
::method init
  expose target message
  use strict arg target, message

::class OodJavaEvent
::method init
  expose handler fields
  use strict arg handler, record
  fs = "1F"x
  parse var record key (fs) kind (fs) id (fs) code (fs) extra
  fields = .array~of(key, kind, id, code, extra)
::method dispatch
  expose handler fields
  if handler \== .nil then handler~target~sendWith(handler~message, fields)

::class OodJavaRenderer public
::attribute backend get
::attribute handler get
::method init
  expose backend handler
  handler = .nil
  backend = .bsf~new("org.alchemy.oodialog.SwingRenderer")

::method setHandler
  expose handler
  use strict arg handler
  return "1"

::method create
  use strict arg spec, ctrls
  records = .array~of(self~record(spec))
  do c over ctrls
    records~append(self~record(c))
  end
  return self~send("create", records)

::method addControl
  use strict arg key, c
  return self~send("addControl", .array~of(key, self~record(c)))

::method show;       return self~send("show", arg(1, "A"))
::method destroy;    return self~send("destroy", arg(1, "A"))
::method sub;        return self~send("sub", arg(1, "A"))
::method msg;        return self~send("msg", arg(1, "A"))
::method op;         return self~send("op", arg(1, "A"))
::method msgBox;     return self~send("msgBox", arg(1, "A"))
::method measure;    return self~send("measure", arg(1, "A"))
::method screen;     return self~send("screen", .array~of(""))
::method image;      return self~send("image", arg(1, "A"))
::method hasImage;   return self~send("hasImage", arg(1, "A"))
::method topDialog;  return self~send("topDialog", arg(1, "A"))
::method setMenu;    return self~send("setMenu", arg(1, "A"))
::method popupMenu;  return self~send("popupMenu", arg(1, "A"))
::method windowAt;   return self~send("windowAt", arg(1, "A"))
::method keyDown;    return self~send("keyDown", arg(1, "A"))
::method deliver;    return self~send("deliver", arg(1, "A"))
::method gdiBatch;   return self~send("gdiBatch", arg(1, "A"))
::method gdiShow;    return self~send("gdiShow", .array~of(""))
::method dropPath;   return self~send("dropPath", arg(1, "A"))
::method dropName;   return self~send("dropName", arg(1, "A"))
::method dropSize;   return self~send("dropSize", arg(1, "A"))
::method dropFile;   return self~send("dropFile", arg(1, "A"))
::method dropFree;   return self~send("dropFree", arg(1, "A"))
::method clipboard;  use strict arg op, text = ""; return self~send("clipboard", .array~of(op, text))   -- dev23: for winsystm.cls
::method soundLoad;  return self~send("soundLoad", arg(1, "A"))    -- dev32: sound, for Play() of layer v0.44.0
::method soundPlay;  return self~send("soundPlay", arg(1, "A"))
::method soundStop;  return self~send("soundStop", arg(1, "A"))
::method soundCount; return self~send("soundCount", arg(1, "A"))
::method typeof
  use strict arg name
  if "gdiBatch gdiShow dropPath dropName dropSize dropFile dropFree clipboard soundLoad soundPlay soundStop soundCount"~caselessWordPos(name) > 0 then return "function"
  return "undefined"

::method send private
  expose backend
  use strict arg name, args
  return backend~renderCall(name, self~pack(args))

/* Hex rather than the Qt shim's separator replacement: arbitrary UTF-8,
   empty arguments, equals signs, FS, RS and GS all survive. */
::method pack private
  use strict arg args
  parts = .array~new
  do i = 1 to args~last
    val = ""
    if args~hasIndex(i) then if args[i] \== .nil then val = args[i]~string
    parts~append("x" || val~c2x)
  end
  return parts~makeString("L", " ")

::method record private
  use strict arg table
  fields = .array~new
  do name over table~allIndexes
    fields~append(name)
    fields~append(table[name])
  end
  return self~pack(fields)
