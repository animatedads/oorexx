/* ooPaint.cls -- natural-media painting: the model, the brushes, the media,
   the pigment mixers and the renderers of the ooPaint demo.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   How it is built
   ---------------
   The picture is kept as vectors: every stroke is a StrokeCommand that holds
   the pointer's points, their timing and a random seed.  Replaying the
   commands gives the same picture again, so undo, layers, saving and SVG
   export all come from the one record.

   Under the vectors each layer has a PigmentGrid: a coarse "pseudo bit-level"
   surface (one cell per CELL pixels) holding the paint's colour, its
   wetness and its thickness.  The physics works on the grid: wet paint mixes,
   the brush picks colour up, paint dries with time, watercolour runs when the
   canvas is tilted, the palette knife flattens impasto.  Commands such as Dry
   and Clear act on the grid alone.

   A brush (PaintBrush) turns a stroke sample into marks: discs and
   segments.  A medium (PaintMedium) decides what each mark does: its
   colour, what it picks up, what it leaves on the grid.  A mixer
   (PigmentMixer) says how two colours mix: as pigment (Kubelka-Munk, so blue
   and yellow give green) or as light (RGB averages, as a pixel editor does).
   A renderer (PaintRenderer) draws the marks: on an ooDialog device context,
   into an SVG file, or nowhere.  Each family is registered by name in
   PaintRegistry, and the dialog fills its lists from there: a new brush,
   medium or mixer is one class and one register call.

   Nothing in this file needs ooDialog.  DCRenderer only sends ooDialog's
   drawing messages (createPen, createBrush, objectToDC, drawPie, drawLine,
   rectangle, deleteObject) to the window object it is given.
*/

.PaintRegistry~registerMixer("KM", .KubelkaMunkMixer~new)
.PaintRegistry~registerMixer("RGB", .RgbMixer~new)
.PaintRegistry~registerBrush("Round", .RoundBrush)
.PaintRegistry~registerBrush("Bristle", .BristleBrush)
.PaintRegistry~registerBrush("Flat", .FlatBrush)
.PaintRegistry~registerBrush("Airbrush", .AirBrush)
.PaintRegistry~registerMedium("Oil", .OilPaint)
.PaintRegistry~registerMedium("Watercolour", .Watercolour)
.PaintRegistry~registerMedium("Chalk", .Chalk)
.PaintRegistry~registerMedium("Knife", .PaletteKnife)
.PaintRegistry~registerMedium("Eraser", .Eraser)
.PaintRegistry~registerCommand("STROKE", .StrokeCommand)
.PaintRegistry~registerCommand("DRY", .DryCommand)
.PaintRegistry~registerCommand("CLEAR", .ClearCommand)


/* ======================================================================
   Registry: brushes, media, mixers and commands by name
   ====================================================================== */
::class PaintRegistry public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method init class
  expose brushes brushOrder media mediaOrder mixers mixerOrder commands
  brushes = .directory~new
  brushOrder = .array~new
  media = .directory~new
  mediaOrder = .array~new
  mixers = .directory~new
  mixerOrder = .array~new
  commands = .directory~new
::method registerBrush class
  expose brushes brushOrder
  use strict arg name, brushClass
  if \brushes~hasIndex(name) then brushOrder~append(name)
  brushes[name] = brushClass
::method registerMedium class
  expose media mediaOrder
  use strict arg name, mediumClass
  if \media~hasIndex(name) then mediaOrder~append(name)
  media[name] = mediumClass
::method registerMixer class
  expose mixers mixerOrder
  use strict arg name, mixer
  if \mixers~hasIndex(name) then mixerOrder~append(name)
  mixers[name] = mixer
::method registerCommand class
  expose commands
  use strict arg kind, commandClass
  commands[kind] = commandClass
::method brushNames class
  expose brushOrder
  return brushOrder~copy
::method mediumNames class
  expose mediaOrder
  return mediaOrder~copy
::method mixerNames class
  expose mixerOrder
  return mixerOrder~copy
::method brush class
  expose brushes
  use strict arg name
  if \brushes~hasIndex(name) then raise syntax 93.900 array("ooPaint: no brush named" name)
  return brushes[name]
::method medium class
  expose media
  use strict arg name
  if \media~hasIndex(name) then raise syntax 93.900 array("ooPaint: no medium named" name)
  return media[name]
::method mixer class
  expose mixers
  use strict arg name
  if \mixers~hasIndex(name) then raise syntax 93.900 array("ooPaint: no mixer named" name)
  return mixers[name]
::method command class
  expose commands
  use strict arg kind
  if \commands~hasIndex(kind) then return .nil
  return commands[kind]


/* ======================================================================
   Small arithmetic: Rexx has no square root
   ====================================================================== */
::routine paintSqrt public
  use arg v
  if v <= 0 then return 0
  x = v
  if x < 1 then x = 1
  do 30
    nx = (x + v / x) / 2
    if abs(nx - x) < 0.0001 then return nx
    x = nx
  end
  return x


::routine paintUnion public          -- the union of two boxes "x1 y1 x2 y2"; .nil is empty
  use arg a, b
  if a == .nil then return b
  if b == .nil then return a
  parse var a a1 a2 a3 a4
  parse var b b1 b2 b3 b4
  return min(a1, b1) min(a2, b2) max(a3, b3) max(a4, b4)

::routine paintMeets public          -- do two boxes overlap?
  use arg a, b
  if a == .nil | b == .nil then return .false
  parse var a a1 a2 a3 a4
  parse var b b1 b2 b3 b4
  if a1 > b3 then return .false
  if b1 > a3 then return .false
  if a2 > b4 then return .false
  if b2 > a4 then return .false
  return .true


/* ======================================================================
   Colour and the deterministic random numbers
   ====================================================================== */
::class PaintColour public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::attribute r get
::attribute g get
::attribute b get
::method init
  expose r g b
  use strict arg r, g, b
  r = max(0, min(255, r~format(, 0)))
  g = max(0, min(255, g~format(, 0)))
  b = max(0, min(255, b~format(, 0)))
::method fromString class          -- "r g b"
  use strict arg text
  parse var text r g b .
  return self~new(r, g, b)
::method makeString
  expose r g b
  return r g b
::method mix                       -- straight average of the light: t of other
  expose r g b
  use strict arg other, t
  return .PaintColour~new(r + (other~r - r) * t, g + (other~g - g) * t, b + (other~b - b) * t)
::method multiply                  -- light through both: a transparent film over this colour
  expose r g b
  use strict arg other
  return .PaintColour~new(r * other~r / 255, g * other~g / 255, b * other~b / 255)
::method shade                     -- f > 0 toward white, f < 0 toward black
  expose r g b
  use strict arg f
  if f >= 0 then return .PaintColour~new(r + (255 - r) * f, g + (255 - g) * f, b + (255 - b) * f)
  k = 1 + f
  return .PaintColour~new(r * k, g * k, b * k)
::method colorRef                  -- a Windows COLORREF; 1 to 19 would be read as palette indexes
  expose r g b
  n = r + g * 256 + b * 65536
  if n < 20 then return 0
  return n
::method hex
  expose r g b
  return "#" || (r~d2x(2) || g~d2x(2) || b~d2x(2))~lower


::class PaintRandom public          -- a seeded generator: a replayed stroke draws the same
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method init
  expose state
  use strict arg seed
  state = seed // 2147483647
::method next                      -- 0 <= n < 1
  expose state
  numeric digits 20
  state = (state * 1103515245 + 12345) // 2147483648
  numeric digits 9
  return (state / 2147483648)~format(, 6)
::method inDisc                    -- a point in the unit disc, as "dx dy"
  do 6
    dx = self~next * 2 - 1
    dy = self~next * 2 - 1
    if dx * dx + dy * dy <= 1 then return dx dy
  end
  return 0 0


/* ======================================================================
   The paper or canvas: its colour and the height of its weave
   ====================================================================== */
::class PaintPaper public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::attribute colour
::method init
  expose colour tile
  use strict arg colour
  profile = .array~of(0.15, 0.55, 0.9, 1, 0.9, 0.55)  -- the rise and fall of one thread
  rng = .PaintRandom~new(4242)
  tile = .array~new(1024)
  do y = 0 to 31
    do x = 0 to 31
      over = (((x % 6) + (y % 6)) // 2) == 0             -- warp over weft, then under
      if over then h = profile[(x // 6) + 1]
      else h = profile[(y // 6) + 1]
      tile[y * 32 + x + 1] = (0.7 * h + 0.3 * rng~next)~format(, 3)
  end
  end
::method grain                     -- the height of the paper at x, y: 0 (a hollow) to 1 (a ridge)
  expose tile
  use arg x, y
  xi = abs(x~format(, 0)) // 32
  yi = abs(y~format(, 0)) // 32
  return tile[yi * 32 + xi + 1]


/* ======================================================================
   Pigment mixers
   ====================================================================== */
::class PigmentMixer public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title abstract
::method mix abstract              -- mix(colour1, colour2, t): t of colour2
::method glaze                     -- a transparent film of pigment over base, at strength t
  use strict arg base, pigment, t
  return base~mix(base~multiply(pigment), t)


::class RgbMixer subclass PigmentMixer public   -- light: what a pixel editor does
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title
  return "Light (RGB average)"
::method mix
  use strict arg c1, c2, t
  return c1~mix(c2, t)


::class KubelkaMunkMixer subclass PigmentMixer public
/* Pigment: each channel's reflectance R becomes the ratio of absorption to
   scattering, K/S = (1 - R)**2 / (2R); paints mix by adding K/S in proportion,
   and the result is turned back to a reflectance.  Three channels stand in for
   the spectrum, which is enough for blue and yellow to make green and for white
   to tint rather than grey.  The inverse is a search of the 256-entry table. */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method init
  expose ks
  ks = .array~new(256)
  do c = 0 to 255
    rr = max(c, 1) / 255
    ks[c + 1] = (1 - rr) * (1 - rr) / (2 * rr)
  end
::method title
  return "Pigment (Kubelka-Munk)"
::method mix
  use strict arg c1, c2, t
  if t <= 0 then return c1
  if t >= 1 then return c2
  return .PaintColour~new(self~channel(c1~r, c2~r, t), self~channel(c1~g, c2~g, t), self~channel(c1~b, c2~b, t))
::method channel
  expose ks
  use arg a, b, t
  if a == b then return a
  k = ks[a + 1] * (1 - t) + ks[b + 1] * t
  lo = 0
  hi = 255
  do while lo < hi                                       -- ks falls as the channel rises
    mid = (lo + hi) % 2
    if ks[mid + 1] > k then lo = mid + 1
    else hi = mid
  end
  return lo


/* ======================================================================
   The pseudo bit-level surface of a layer
   ====================================================================== */
::class PigmentGrid public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::attribute cell get
::attribute cols get
::attribute rows get
::method init
  expose cell cols rows colour wet thick wetCells
  use strict arg width, height, cell
  cols = (width + cell - 1) % cell
  rows = (height + cell - 1) % cell
  self~clear
::method clear
  expose cols rows colour wet thick wetCells
  colour = .array~new(cols * rows)
  wet = .array~new(cols * rows)
  thick = .array~new(cols * rows)
  wetCells = .set~new
::method index                     -- the cell at x, y; 0 outside the surface
  expose cell cols rows
  use arg x, y
  if x < 0 | y < 0 then return 0
  cx = x % cell
  cy = y % cell
  if cx >= cols | cy >= rows then return 0
  return cy * cols + cx + 1
::method colourAt                  -- .nil where there is no paint
  expose colour
  use arg x, y
  i = self~index(x, y)
  if i == 0 then return .nil
  return colour[i]
::method colourOf
  expose colour
  use arg i
  return colour[i]
::method wetAt
  expose wet
  use arg x, y
  i = self~index(x, y)
  if i == 0 then return 0
  w = wet[i]
  if w == .nil then return 0
  return w
::method thickAt
  expose thick
  use arg x, y
  i = self~index(x, y)
  if i == 0 then return 0
  t = thick[i]
  if t == .nil then return 0
  return t
::method cellsIn                   -- the cells whose centres lie within r of x, y (at least the one under x, y)
  expose cell cols rows
  use arg x, y, r
  found = .array~new
  c0 = max(0, (x - r) % cell)
  c1 = min(cols - 1, (x + r) % cell)
  r0 = max(0, (y - r) % cell)
  r1 = min(rows - 1, (y + r) % cell)
  reach = (r + cell / 2) * (r + cell / 2)
  do cy = r0 to r1
    dy = cy * cell + cell / 2 - y
    do cx = c0 to c1
      dx = cx * cell + cell / 2 - x
      if dx * dx + dy * dy <= reach then found~append(cy * cols + cx + 1)
    end
  end
  if found~items == 0 then do
    i = self~index(x, y)
    if i > 0 then found~append(i)
  end
  return found
::method deposit                   -- paint on the cells under a mark
  expose colour wet thick wetCells
  use arg x, y, r, c, wetness, thickAdd, thickScale, base
  do i over self~cellsIn(x, y, r)
    if base \== .nil then if \base~hasIndex(i) then do   -- what was there before this stroke
      old = colour[i]
      if old == .nil then base[i] = "BELOW"
      else base[i] = old
    end
    colour[i] = c
    if wetness > 0 then do
      w = wet[i]
      if w == .nil then w = 0
      wet[i] = max(w, wetness)
      wetCells~put(i)
    end
    t = thick[i]
    if t == .nil then t = 0
    thick[i] = min(3, t * thickScale + thickAdd)
  end
::method erase
  expose colour wet thick wetCells
  use arg x, y, r
  gone = self~cellsIn(x, y, r)
  do i over gone
    colour~remove(i)
    wet~remove(i)
    thick~remove(i)
    wetCells~remove(i)
  end
  return gone
::method centreOf                  -- "x y" of a cell's centre
  expose cell cols
  use arg i
  cx = (i - 1) // cols
  cy = (i - 1) % cols
  return (cx * cell + cell / 2) (cy * cell + cell / 2)
::method boxOf                     -- "x1 y1 x2 y2" of a cell
  expose cell cols
  use arg i
  cx = (i - 1) // cols
  cy = (i - 1) % cols
  return (cx * cell) (cy * cell) (cx * cell + cell) (cy * cell + cell)
::method dry                       -- every wet cell keeps factor of its water
  expose wet wetCells
  use arg factor
  do i over wetCells~allItems
    w = wet[i] * factor
    if w < 0.03 then do
      wet~remove(i)
      wetCells~remove(i)
    end
    else wet[i] = w
  end
::method dryAll
  expose wet wetCells
  do i over wetCells~allItems
    wet~remove(i)
  end
  wetCells = .set~new
::method wetCount
  expose wetCells
  return wetCells~items


/* ======================================================================
   Layers and the document
   ====================================================================== */
::class PaintLayer public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::attribute name
::attribute visible
::attribute opacity                -- 0 to 100
::attribute grid get
::attribute commands get           -- .List of PaintCommand, oldest first
::attribute lastTime               -- the document clock of its last command, for drying
::method init
  expose name visible opacity grid commands lastTime
  use strict arg name, width, height, cell
  visible = .true
  opacity = 100
  grid = .PigmentGrid~new(width, height, cell)
  commands = .list~new
  lastTime = 0
::method reset
  expose grid lastTime
  grid~clear
  lastTime = 0
::method replayList                -- the commands since the last Clear
  expose commands
  todo = .array~new
  do cmd over commands
    if cmd~kind == "CLEAR" then todo = .array~new
    else todo~append(cmd)
  end
  return todo
::method hasPaint
  expose commands
  return commands~items > 0


::class PaintDocument public
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-11"
::attribute width get
::attribute height get
::attribute cell get
::attribute paper
::attribute layers get             -- .array, bottom first
::attribute history get            -- .List of steps; a step is an .array of .array(layer, command)
::attribute active                 -- index of the layer painted on
::method init
  expose width height cell paper layers history active startTime clockBase
  use strict arg width, height
  cell = 3
  paper = .PaintPaper~new(.PaintColour~new(246, 241, 228))
  layers = .array~new
  history = .list~new
  active = 0
  clockBase = 0
  numeric digits 20
  startTime = time("F")
::method clock                     -- milliseconds since the document was made
  expose startTime clockBase
  numeric digits 20
  return clockBase + (time("F") - startTime) % 1000
::method continueClockFrom         -- a loaded document's clock goes on after its last command
  expose startTime clockBase
  use strict arg ms
  numeric digits 20
  clockBase = ms
  startTime = time("F")
::method layer
  expose layers
  use strict arg k
  return layers[k]
::method activeLayer
  expose layers active
  return layers[active]
::method addLayer                  -- above the active layer; it becomes the active layer
  expose width height cell layers active
  use strict arg name
  new = .PaintLayer~new(name, width, height, cell)
  rebuilt = .array~new
  if layers~items == 0 then rebuilt~append(new)
  k = 0
  do L over layers
    k = k + 1
    rebuilt~append(L)
    if k == active then rebuilt~append(new)
  end
  layers = rebuilt
  active = active + 1
  return new
::method removeLayer
  expose layers active history
  use strict arg k
  if layers~items <= 1 then return .false
  gone = layers[k]
  kept = .array~new
  do L over layers
    if L \== gone then kept~append(L)
  end
  layers = kept
  steps = .list~new                -- its commands leave the history too
  do step over history
    left = .array~new
    do pair over step
      if pair[1] \== gone then left~append(pair)
    end
    if left~items > 0 then steps~append(left)
  end
  history = steps
  active = min(active, layers~items)
  return .true
::method moveLayer                 -- delta +1 up, -1 down
  expose layers active
  use strict arg k, delta
  j = k + delta
  if j < 1 | j > layers~items then return .false
  L = layers[k]
  layers[k] = layers[j]
  layers[j] = L
  if active == k then active = j
  else if active == j then active = k
  return .true
::method record                    -- one step of the history: pairs of (layer, command)
  expose history
  use strict arg pairs
  do pair over pairs
    pair[1]~commands~append(pair[2])
  end
  history~append(pairs)
::method undo                      -- answers the step taken back, or .nil
  expose history
  if history~items == 0 then return .nil
  step = history~remove(history~last)
  do pair over step
    cmds = pair[1]~commands
    cmds~remove(cmds~last)
  end
  return step
::method compositeBelow            -- what shows under layer k at x, y
  expose layers paper
  use arg k, x, y
  c = paper~colour
  do j = 1 to k - 1
    L = layers[j]
    if \L~visible then iterate
    cc = L~grid~colourAt(x, y)
    if cc == .nil then iterate
    if L~opacity >= 100 then c = cc
    else c = c~mix(cc, L~opacity / 100)
  end
  return c
::method compositeAt
  expose layers
  use arg x, y
  return self~compositeBelow(layers~items + 1, x, y)
::method commandCount
  expose layers
  n = 0
  do L over layers
    n = n + L~replayList~items
  end
  return n
::method replay                    -- the whole picture again, bottom layer first
  expose layers paper width height
  use arg renderer, progress = .nil
  renderer~clear(paper~colour, width, height)
  total = self~commandCount
  done = 0
  k = 0
  do L over layers
    k = k + 1
    L~reset
    if L~visible then r = renderer
    else r = .NullRenderer~new
    ctx = .PaintContext~new(self, k, r)
    do cmd over L~replayList
      cmd~execute(ctx)
      done = done + 1
      if progress \== .nil then progress~step(done, total, L~name)
    end
  end
::method redrawMarks               -- the picture from each command's recorded marks; .false if a command has none yet
  expose layers paper width height
  use strict arg renderer
  do L over layers
    if \L~visible then iterate
    do cmd over L~replayList
      if cmd~marks == .nil then return .false
    end
  end
  renderer~clear(paper~colour, width, height)
  do L over layers
    if \L~visible then iterate
    do cmd over L~replayList
      cmd~drawMarks(renderer)
    end
  end
  return .true
::method repaintRegion             -- redraw only what touches a box
/* The commands of visible layers whose boxes meet the region are found, the
   region grown by their boxes until no other command meets it, and the region
   cleared to the paper.  Then the layers are drawn bottom first:
   - a layer in dirty (its grid has changed) is rebuilt from its record: all
     its commands are worked, and those found are drawn as they are worked;
   - a layer above low that holds a command found is rebuilt the same way,
     because what it drew was mixed with what lay under it (glazes, opacity);
   - any other layer draws the commands found from the marks they recorded.
   low is the lowest layer whose paint or showing changed: by default the
   lowest in dirty.  Nothing outside the region is touched, and nothing inside
   it is left out.  Answers the number of commands drawn. */
  expose layers paper
  use strict arg renderer, region, dirty = (.set~new), low = .nil
  if region == .nil then return 0
  if low == .nil then do
    low = layers~items + 1
    do k over dirty
      low = min(low, k)
    end
  end
  entries = .array~new
  k = 0
  do L over layers
    k = k + 1
    if \L~visible then iterate
    do cmd over L~replayList
      if cmd~bbox \== .nil then entries~append(.array~of(k, cmd))
    end
  end
  found = .identityTable~new
  rebuild = .set~new
  do k over dirty
    rebuild~put(k)
  end
  holds = .set~new
  grown = .true
  do while grown
    grown = .false
    do e over entries
      if found~hasIndex(e[2]) then iterate
      if \paintMeets(e[2]~bbox, region) then iterate
      found[e[2]] = .true
      holds~put(e[1])
      if e[1] > low then rebuild~put(e[1])
      if e[2]~marks == .nil then rebuild~put(e[1])           -- never drawn: it must be worked
      region = paintUnion(region, e[2]~bbox)
      grown = .true
    end
  end
  parse var region x1 y1 x2 y2
  renderer~box(max(0, x1), max(0, y1), x2, y2, paper~colour)
  none = .NullRenderer~new
  k = 0
  do L over layers
    k = k + 1
    if \rebuild~hasIndex(k) then do                      -- unchanged: what it drew is drawn again
      if \holds~hasIndex(k) then iterate
      do cmd over L~replayList
        if found~hasIndex(cmd) then cmd~drawMarks(renderer)
      end
      iterate
    end
    L~reset
    ctx = .PaintContext~new(self, k, none)
    do cmd over L~replayList
      if found~hasIndex(cmd) then ctx~renderer = renderer
      else ctx~renderer = none
      cmd~execute(ctx)
    end
  end
  return found~items
::method layerBox                  -- what layer k has drawn
  expose layers
  use strict arg k
  box = .nil
  do cmd over layers[k]~replayList
    box = paintUnion(box, cmd~bbox)
  end
  return box
::method paintAbove                -- is there visible paint above layer k?
  expose layers
  use arg k
  do j = k + 1 to layers~items
    if layers[j]~visible then if layers[j]~hasPaint then return .true
  end
  return .false
::method dryAll                    -- the Dry command on every layer, as one step
  expose layers
  pairs = .array~new
  do L over layers
    cmd = .DryCommand~new
    cmd~execute(.PaintContext~new(self, 1, .NullRenderer~new)~forLayer(L))
    pairs~append(.array~of(L, cmd))
  end
  self~record(pairs)
::method saveAs                    -- the vector record as text
  expose width height layers paper
  use strict arg path
  lines = .array~new
  lines~append("OOPAINT 1")
  lines~append("SIZE" width height)
  lines~append("PAPER" paper~colour~makeString)
  k = 0
  do L over layers
    k = k + 1
    lines~append("LAYER" k (L~visible == 1) L~opacity L~name)
  end
  do step over self~history
    parts = .array~new
    do pair over step
      parts~append(self~indexOf(pair[1]) pair[2]~makeString)
    end
    lines~append("STEP" parts~makeString("L", " ; "))
  end
  file = .stream~new(path)
  if file~open("WRITE REPLACE") \== "READY:" then return .false
  do line over lines
    file~lineOut(line)
  end
  file~close
  return .true
::method indexOf
  expose layers
  use arg layer
  k = 0
  do L over layers
    k = k + 1
    if L == layer then return k
  end
  return 0
::method load class                -- a document from what saveAs wrote; .nil if it is not one
  use strict arg path
  file = .stream~new(path)
  if file~open("READ") \== "READY:" then return .nil
  lines = file~arrayIn
  file~close
  if lines~items == 0 then return .nil
  if lines[1]~word(1) \== "OOPAINT" then return .nil
  doc = .nil
  last = 0
  do line over lines
    parse var line key rest
    select
      when key == "SIZE" then do
        parse var rest w h .
        doc = self~new(w, h)
      end
      when doc == .nil then nop
      when key == "PAPER" then doc~paper~colour = .PaintColour~fromString(rest)
      when key == "LAYER" then do
        parse var rest k visible opacity name
        L = doc~addLayer(name)
        L~visible = (visible == 1)
        L~opacity = opacity
      end
      when key == "STEP" then do
        pairs = .array~new
        do part over rest~makeArray(" ; ")
          parse var part k kind .
          cmdClass = .PaintRegistry~command(kind)
          if cmdClass == .nil then iterate
          cmd = cmdClass~fromString(part~subword(2))
          if cmd~hasMethod("T0") then last = max(last, cmd~t0)
          pairs~append(.array~of(doc~layer(k), cmd))
        end
        if pairs~items > 0 then doc~record(pairs)
      end
      otherwise nop
    end
  end
  if doc \== .nil then doc~continueClockFrom(last + 1000)
  return doc


/* ======================================================================
   The context a command runs in
   ====================================================================== */
::class PaintContext public
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-11"
::attribute document get
::attribute layer get
::attribute layerIndex get
::attribute renderer
::attribute mixer
::attribute rng
::attribute stroke
::attribute paper get
::attribute bbox                   -- "x1 y1 x2 y2" of all a command has drawn; .nil before it draws
::attribute marks                  -- .array the marks are recorded in, as drawn; .nil: not recorded
::method init
  expose document layerIndex layer renderer paper mixer bbox marks
  use strict arg document, layerIndex, renderer
  layer = document~layer(layerIndex)
  paper = document~paper
  mixer = .PaintRegistry~mixer("KM")
  bbox = .nil
  marks = .nil
::method extend
  expose bbox
  use arg x1, y1, x2, y2
  if bbox == .nil then do
    bbox = x1 y1 x2 y2
    return
  end
  parse var bbox b1 b2 b3 b4
  if x1 < b1 | y1 < b2 | x2 > b3 | y2 > b4 then bbox = min(x1, b1) min(y1, b2) max(x2, b3) max(y2, b4)
::method forLayer                  -- the same context on another layer object (for Dry)
  expose layer
  use strict arg L
  layer = L
  return self
::method below                     -- the lower layers at x, y
  expose document layerIndex
  use arg x, y
  return document~compositeBelow(layerIndex, x, y)
::method under                     -- this layer's paint at x, y, or what shows through it
  expose layer
  use arg x, y
  c = layer~grid~colourAt(x, y)
  if c \== .nil then return c
  return self~below(x, y)
::method seen                      -- a colour of this layer as it shows, through the layer's opacity
  expose layer
  use arg colour, x, y
  if colour == .nil then return .nil
  if layer~opacity >= 100 then return colour
  return self~below(x, y)~mix(colour, layer~opacity / 100)
::method disc
  expose renderer marks
  use arg x, y, r, colour, rim = .nil
  self~extend(x - r - 1, y - r - 1, x + r + 1, y + r + 1)
  c = self~seen(colour, x, y)
  rc = self~seen(rim, x, y)
  renderer~disc(x, y, r, c, rc)
  if marks \== .nil then marks~append(.array~of("D", x, y, r, c, rc))
::method line
  expose renderer marks
  use arg x1, y1, x2, y2, width, colour
  h = width / 2 + 1
  self~extend(min(x1, x2) - h, min(y1, y2) - h, max(x1, x2) + h, max(y1, y2) + h)
  c = self~seen(colour, x2, y2)
  renderer~line(x1, y1, x2, y2, width, c)
  if marks \== .nil then marks~append(.array~of("L", x1, y1, x2, y2, width, c))
::method box                       -- drawn as given: not through the layer's opacity
  expose renderer marks
  use arg x1, y1, x2, y2, colour
  self~extend(x1 - 1, y1 - 1, x2 + 1, y2 + 1)
  renderer~box(x1, y1, x2, y2, colour)
  if marks \== .nil then marks~append(.array~of("B", x1, y1, x2, y2, colour))
::method mark                      -- a brush mark: a disc, or a segment from the bristle's last place
  use arg mark, colour, rim = .nil
  if mark~kind == "SEG" then self~line(mark~x0, mark~y0, mark~x, mark~y, mark~r * 2, colour)
  else self~disc(mark~x, mark~y, mark~r, colour, rim)


/* ======================================================================
   Commands: the vector record
   ====================================================================== */
::class PaintCommand public
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-11"
::attribute bbox                   -- what it drew when it last ran, "x1 y1 x2 y2"; .nil if nothing or not yet run
::attribute marks                  -- the marks it drew when it last ran, with their colours; .nil if not yet run
::method init                      -- both start empty: an object variable never set answers its own name, not .nil
  expose bbox marks
  bbox = .nil
  marks = .nil
::method kind abstract
::method drawMarks                 -- draw again what it drew, without working the paint
  expose marks
  use strict arg renderer
  if marks == .nil then return
  do m over marks
    select
      when m[1] == "D" then renderer~disc(m[2], m[3], m[4], m[5], m[6])
      when m[1] == "L" then renderer~line(m[2], m[3], m[4], m[5], m[6], m[7])
      otherwise renderer~box(m[2], m[3], m[4], m[5], m[6])
    end
  end
::method execute abstract          -- execute(context)
::method makeString
  return self~kind
::method fromString class
  return self~new


::class DryCommand subclass PaintCommand public   -- the hair dryer: the layer's paint stops being wet
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-11"
::method kind
  return "DRY"
::method execute
  use strict arg ctx
  ctx~layer~grid~dryAll
  self~marks = .array~new


::class ClearCommand subclass PaintCommand public
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-11"
::method kind
  return "CLEAR"
::method execute
  use strict arg ctx
  ctx~layer~reset
  self~marks = .array~new


::class PaintSample public          -- one place along a stroke
::attribute x get
::attribute y get
::attribute ux get                 -- the unit direction of travel
::attribute uy get
::attribute pressure get
::attribute step get               -- pixels since the sample before
::method init
  expose x y ux uy pressure step
  use strict arg x, y, ux, uy, pressure, step


::class PaintMark public            -- what a brush puts down at a sample
::attribute kind get               -- DISC or SEG
::attribute x get
::attribute y get
::attribute r get                  -- radius, or half the width of a segment
::attribute bristle get            -- 0: the whole brush; 1..n: one bristle
::attribute x0 get                 -- a segment starts here
::attribute y0 get
::method init
  expose kind x y r bristle x0 y0
  use strict arg kind, x, y, r, bristle, x0 = 0, y0 = 0


::class StrokeCommand subclass PaintCommand public
/* A stroke: the tool, the colour, the seed and the pointer's path.  It is
   played the same way live and in a replay: begin, addPoint for each point,
   finish.  Pressure is simulated from the pointer's speed (fast is light);
   the stroke tapers in, and flicks out along its last direction. */
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-11"
::attribute brushName get
::attribute size get
::attribute mediumName get
::attribute mixerName get
::attribute colour get
::attribute seed get
::attribute tilt get
::attribute t0 get
::attribute points get             -- .array of "x y dt"
::attribute base get               -- what each cell held before this stroke (media use it)
::attribute trail get              -- every sixth sample, "x y load" (for drips)
::method init
  expose brushName size mediumName mixerName colour seed tilt t0 points
  use strict arg brushName, size, mediumName, mixerName, colour, seed, tilt, t0
  self~init:super
  points = .array~new
::method kind
  return "STROKE"
::method makeString
  expose brushName size mediumName mixerName colour seed tilt t0 points
  return "STROKE" brushName size mediumName mixerName colour~makeString seed (tilt == 1) t0 points~makeString("L", ",")
::method fromString class
  use strict arg text
  parse var text . brushName size mediumName mixerName r g b seed tilt t0 path
  cmd = self~new(brushName, size, mediumName, mixerName, .PaintColour~new(r, g, b), seed, (tilt == 1), t0)
  do p over path~makeArray(",")
    if p~words == 3 then cmd~points~append(p)
  end
  return cmd
::method medium
  expose medium
  return medium
::method brush
  expose brush
  return brush
::method begin
  expose brushName size mediumName mixerName colour seed t0 brush medium loads reservoirs base trail -
         lastX lastY lastDt ux uy pressure travelled carry speed samples
  use strict arg ctx
  ctx~stroke = self
  ctx~bbox = .nil
  ctx~marks = .array~new
  ctx~mixer = .PaintRegistry~mixer(mixerName)
  ctx~rng = .PaintRandom~new(seed)
  L = ctx~layer
  gap = t0 - L~lastTime                                  -- the paint has dried a little since the last stroke
  if gap > 0 then do
    halvings = gap % 15000
    factor = (0.5 ** min(halvings, 20)) * (1 - 0.5 * (gap // 15000) / 15000)
    L~grid~dry(factor)
  end
  L~lastTime = t0
  brush = .PaintRegistry~brush(brushName)~new(size)
  medium = .PaintRegistry~medium(mediumName)~new
  brush~begin(ctx, self)
  loads = .array~new
  reservoirs = .array~new
  rng = ctx~rng
  do b = 0 to brush~bristles
    loads[b + 1] = 1
    if b == 0 then reservoirs[b + 1] = colour
    else reservoirs[b + 1] = colour~shade((rng~next - 0.5) * 0.1)   -- no two bristles hold quite the same paint
  end
  base = .table~new
  trail = .array~new
  lastX = .nil
  lastY = .nil
  lastDt = 0
  ux = 1
  uy = 0
  pressure = 0.55
  travelled = 0
  carry = 0
  speed = 0
  samples = 0
  medium~begin(ctx, self)
::method loadOf
  expose loads
  use arg b
  return loads[b + 1]
::method reservoirOf               -- the colour a bristle carries; .nil when it carries none
  expose reservoirs
  use arg b
  return reservoirs[b + 1]
::method setReservoir
  expose reservoirs
  use arg b, c
  if c == .nil then reservoirs~remove(b + 1)
  else reservoirs[b + 1] = c
::method addLive                   -- a point from the pointer: recorded, then painted
  expose points
  use strict arg ctx, x, y, dt
  points~append(x y dt)
  self~addPoint(ctx, x, y, dt)
::method addPoint
  expose brush medium lastX lastY lastDt ux uy pressure carry speed
  use strict arg ctx, x, y, dt
  if lastX == .nil then do                               -- the brush lands
    lastX = x
    lastY = y
    lastDt = dt
    self~sampleAt(ctx, x, y, 0)
    return
  end
  dx = x - lastX
  dy = y - lastY
  dist = paintSqrt(dx * dx + dy * dy)
  if dist < 0.75 then return
  nx = ux * 0.35 + dx / dist * 0.65                      -- the brush turns, it does not jump
  ny = uy * 0.35 + dy / dist * 0.65
  n = paintSqrt(nx * nx + ny * ny)
  if n > 0.001 then do
    ux = nx / n
    uy = ny / n
  end
  speed = dist / max(1, dt - lastDt)                     -- pixels a millisecond
  target = max(0.3, min(1, 1.08 - speed * 0.3))
  spacing = brush~spacing * medium~spacingFactor
  pos = spacing - carry
  do while pos <= dist
    f = pos / dist
    pressure = pressure + (target - pressure) * 0.3
    self~sampleAt(ctx, lastX + dx * f, lastY + dy * f, spacing)
    pos = pos + spacing
  end
  carry = dist - (pos - spacing)
  lastX = x
  lastY = y
  lastDt = dt
::method sampleAt
  expose brush medium size loads ux uy pressure travelled trail samples
  use strict arg ctx, x, y, step
  travelled = travelled + step
  taper = min(1, 0.35 + travelled / max(4, size * 1.2))
  s = .PaintSample~new(x, y, ux, uy, pressure * taper, step)
  if step > 0 then do b = 0 to brush~bristles
    loads[b + 1] = max(0, loads[b + 1] - step * medium~drain * brush~drainFactor(b))
  end
  do m over brush~marks(ctx, s)
    medium~paint(ctx, m, s)
  end
  samples = samples + 1
  if samples // 6 == 1 then trail~append(x y loads[1])
::method finish                    -- the brush leaves the canvas still moving: a flick
  expose brush medium size lastX lastY ux uy pressure speed
  use strict arg ctx
  if lastX == .nil then return
  spacing = brush~spacing * medium~spacingFactor
  length = min(size * 2.5, max(size * 0.5, speed * 30))
  k = max(2, (length / spacing) % 1)
  p = pressure
  do i = 1 to k
    pressure = p * (1 - i / (k + 1))
    self~sampleAt(ctx, lastX + ux * spacing * i, lastY + uy * spacing * i, spacing)
  end
  medium~finish(ctx, self)
  self~bbox = ctx~bbox
  self~marks = ctx~marks
::method execute                   -- the replay
  expose points
  use strict arg ctx
  self~begin(ctx)
  do p over points
    parse var p x y dt
    self~addPoint(ctx, x, y, dt)
  end
  self~finish(ctx)
::method needsRepaint              -- an eraser shows what is under it only after a full repaint
  expose medium
  return medium~needsRepaint


/* ======================================================================
   Brushes: the shape of the tip
   ====================================================================== */
::class PaintBrush public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::attribute size
::method title abstract
::method init
  use strict arg size
  self~size = size
::method spacing                   -- pixels between samples
  return max(1.5, self~size * 0.18)
::method bristles                  -- reservoirs beyond the whole brush's own
  return 0
::method drainFactor
  return 1
::method begin
  nop
::method marks abstract            -- marks(context, sample): .array of PaintMark


::class RoundBrush subclass PaintBrush public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title
  return "Round brush"
::method marks
  use strict arg ctx, s
  r = max(0.7, self~size / 2 * s~pressure)
  return .array~of(.PaintMark~new("DISC", s~x, s~y, r, 0))


::class BristleBrush subclass PaintBrush public
/* A row of bristles across the direction of travel.  Each bristle has its
   own thickness and runs dry at its own rate, so a loaded brush paints a
   solid band and a tired one leaves streaks; each draws a track (a segment
   from where it was). */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title
  return "Bristle brush"
::method spacing
  return max(2, self~size * 0.3)
::method bristleCount
  return max(5, min(12, self~size % 4 + 3))
::method bristles
  expose n
  return n
::method drainFactor
  expose drains
  use arg b
  if b == 0 then return 1
  return drains[b]
::method begin
  expose n offsets widths drains lastX lastY
  use strict arg ctx, stroke
  rng = ctx~rng
  n = self~bristleCount
  offsets = .array~new
  widths = .array~new
  drains = .array~new
  lastX = .array~new
  lastY = .array~new
  do i = 1 to n
    offsets[i] = -1 + 2 * (i - 0.5) / n + (rng~next - 0.5) * 0.7 / n
    widths[i] = 0.7 + rng~next * 0.6
    drains[i] = 0.5 + rng~next * 1.4
  end
::method axis                      -- the line the bristles lie on: across the travel
  use strict arg s
  return (-s~uy) s~ux
::method contact                   -- half the width of the row in contact with the canvas
  use strict arg s
  return self~size / 2 * (0.2 + 0.8 * s~pressure)     -- light pressure: the bristles close up
::method marks
  expose n offsets widths lastX lastY
  use strict arg ctx, s
  parse value self~axis(s) with ax ay
  half = self~contact(s)
  rng = ctx~rng
  out = .array~new
  do i = 1 to n
    o = offsets[i] * half
    bx = s~x + ax * o + (rng~next - 0.5) * 0.6
    by = s~y + ay * o + (rng~next - 0.5) * 0.6
    r = max(0.6, self~size / n * 0.85 * widths[i] * (0.5 + 0.5 * s~pressure))
    if lastX[i] == .nil then out~append(.PaintMark~new("DISC", bx, by, r, i))
    else out~append(.PaintMark~new("SEG", bx, by, r, i, lastX[i], lastY[i]))
    lastX[i] = bx
    lastY[i] = by
  end
  return out


::class FlatBrush subclass BristleBrush public
/* A flat brush held at 45 degrees: the bristles lie on a fixed line, so the
   mark is broad across that line and thin along it, as with a chisel tip or a
   calligraphy pen. */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title
  return "Flat brush (45 degrees)"
::method bristleCount
  return max(6, min(18, self~size % 2 + 2))
::method axis
  return 0.7071 (-0.7071)
::method contact
  use strict arg s
  return self~size / 2 * (0.75 + 0.25 * s~pressure)


::class AirBrush subclass PaintBrush public   -- a spray of droplets: paint as dots
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title
  return "Airbrush"
::method spacing
  return max(2, self~size * 0.3)
::method marks
  use strict arg ctx, s
  rng = ctx~rng
  half = self~size / 2
  count = max(1, min(30, (self~size * self~size * 0.04 * s~pressure) % 1))
  out = .array~new
  do count
    parse value rng~inDisc with dx dy
    spread = 0.4 + 0.6 * rng~next                        -- denser at the centre
    out~append(.PaintMark~new("DISC", s~x + dx * half * spread, s~y + dy * half * spread, 0.6 + rng~next * 0.9, 0))
  end
  return out


/* ======================================================================
   Media: what the paint does
   ====================================================================== */
::class PaintMedium public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title abstract
::method drain                     -- load lost per pixel travelled
  return 0.0012
::method begin
  nop
::method paint abstract            -- paint(context, mark, sample)
::method finish
  nop
::method needsRepaint
  return .false
::method spacingFactor             -- a medium that flows needs fewer samples than the brush's own
  return 1
::method paints                    -- does a bristle with this load touch the paper here?
  use strict arg ctx, load, x, y
  return ctx~paper~grain(x, y) >= 1 - load * 1.6       -- a tired brush only touches the ridges


::class OilPaint subclass PaintMedium public
/* Opaque, slow to dry.  Into wet paint the colours mix on the canvas, and
   the brush picks up what it touched, so its colour drifts along the stroke.
   Paint builds thickness (impasto): the bristles leave darker grooves, and
   light catches the ridges of thick paint. */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title
  return "Oil paint"
::method drain
  return 0.0011
::method paint
  use strict arg ctx, mark, s
  stroke = ctx~stroke
  b = mark~bristle
  load = stroke~loadOf(b)
  x = mark~x
  y = mark~y
  if \self~paints(ctx, load, x, y) then return
  grid = ctx~layer~grid
  res = stroke~reservoirOf(b)
  c = res
  cell = grid~colourAt(x, y)
  if cell \== .nil then do
    w = grid~wetAt(x, y)
    if w > 0.1 then do
      c = ctx~mixer~mix(res, cell, 0.5 * w)                   -- wet into wet
      stroke~setReservoir(b, ctx~mixer~mix(res, cell, 0.15 * w))  -- the brush is dirtied
    end
  end
  thick = grid~thickAt(x, y) + 0.05 * load
  if mark~kind == "SEG" then do                         -- a bristle's track: its ridge throws a shadow down and right
    ctx~line(mark~x0 + 1, mark~y0 + 1, x + 1, y + 1, mark~r * 2, c~shade(-0.07 - 0.12 * min(1, thick)))
    ctx~mark(mark, c)
    if thick > 0.6 then ctx~line(mark~x0 - 0.6, mark~y0 - 0.6, x - 0.6, y - 0.6, 1, c~shade(0.1 + 0.1 * min(1, thick)))
  end
  else do
    ctx~mark(mark, c)
    if thick > 0.7 then if mark~r > 2.5 then             -- light catches the top of thick paint
      ctx~disc(x - mark~r * 0.35, y - mark~r * 0.35, mark~r * 0.28, c~shade(0.22))
  end
  grid~deposit(x, y, mark~r, c, 1, 0.05 * load, 1, .nil)


::class Watercolour subclass PaintMedium public
/* Transparent: a film of pigment over what is already there, so washes
   darken as they are laid over one another.  Within one stroke a cell is
   glazed once, over what it held before the stroke, so a wash is even.  Into
   a wet area the paint blooms outward.  Pigment gathers where the wash meets
   dry paper: when the stroke ends, the rims of all its dabs are drawn and
   then all their fills, so only the outer edge keeps the darker rim.  In the
   hollows of the paper the pigment granulates.  With the canvas tilted,
   heavy wet paint runs down and ends in a bead. */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title
  return "Watercolour"
::method spacingFactor
  return 1.5
::method drain
  return 0.0008
::method begin
  expose dabs specks
  use strict arg ctx, stroke
  dabs = .array~new
  specks = .array~new
::method before                    -- a cell as it was before this stroke
  use strict arg ctx, i, x, y
  base = ctx~stroke~base
  if base~hasIndex(i) then do
    c = base[i]
    if c == "BELOW" then return ctx~below(x, y)
    return c
  end
  return ctx~under(x, y)
::method paint
  expose dabs specks
  use strict arg ctx, mark, s
  stroke = ctx~stroke
  b = mark~bristle
  load = stroke~loadOf(b)
  x = mark~x
  y = mark~y
  grid = ctx~layer~grid
  i = grid~index(x, y)
  if i == 0 then return
  if load < 0.05 then return
  under = self~before(ctx, i, x, y)
  pigment = stroke~reservoirOf(b)
  strength = (0.3 + 0.45 * load) * (0.65 + 0.35 * s~pressure)
  c = ctx~mixer~glaze(under, pigment, strength)
  r = mark~r
  if \stroke~base~hasIndex(i) then do                    -- wet paint from earlier: the new wash blooms into it
    w = grid~wetAt(x, y)
    if w > 0.25 then do
      r = r * (1 + 0.5 * w)
      old = grid~colourOf(i)
      if old \== .nil then c = ctx~mixer~mix(c, old, 0.35 * w)
    end
  end
  self~draw(ctx, mark, r, c)
  dabs~append(.array~of(mark, r, c, ctx~mixer~glaze(c, pigment, 0.3)))
  grid~deposit(x, y, r, c, 1, 0, 1, stroke~base)
  rng = ctx~rng
  if rng~next < 0.4 then do                              -- granulation: pigment settles in the hollows of the paper
    parse value rng~inDisc with dx dy
    gx = x + dx * r
    gy = y + dy * r
    if ctx~paper~grain(gx, gy) < 0.35 then specks~append(.array~of(gx, gy, 0.6 + rng~next * 0.6, ctx~mixer~glaze(c, pigment, 0.35)))
  end
::method draw                      -- one dab or track of the wash, at radius r (a rim is r plus 1.5)
  use strict arg ctx, mark, r, c
  if mark~kind == "SEG" then ctx~line(mark~x0, mark~y0, mark~x, mark~y, r * 2, c)
  else ctx~disc(mark~x, mark~y, r, c)
::method finish
  expose dabs specks
  use strict arg ctx, stroke
  do d over dabs                                         -- the rims first ...
    self~draw(ctx, d[1], d[2] + 1.5, d[4])
  end
  do d over dabs                                         -- ... then the fills cover all but the outer edge
    self~draw(ctx, d[1], d[2], d[3])
  end
  do g over specks
    ctx~disc(g[1], g[2], g[3], g[4])
  end
  if \stroke~tilt then return
  rng = ctx~rng
  trail = stroke~trail
  if trail~items == 0 then return
  count = 1 + (rng~next * 2.5) % 1
  do count
    pick = trail[1 + (rng~next * trail~items) % 1]
    parse var pick x y load
    if load < 0.3 then iterate
    self~drip(ctx, stroke, x, y, rng)
  end
::method drip                      -- a run of wet paint down the tilted canvas, ending in a bead
  use strict arg ctx, stroke, x, y, rng
  grid = ctx~layer~grid
  pigment = stroke~reservoirOf(0)
  if pigment == .nil then pigment = stroke~colour
  length = 18 + rng~next * 50
  r = max(1.2, stroke~size * 0.1)
  d = 0
  do while d <= length
    x = x + (rng~next - 0.5) * 0.8
    yy = y + d
    i = grid~index(x, yy)
    if i == 0 then leave
    rr = r * (1 - 0.35 * d / length)
    c = ctx~mixer~glaze(self~before(ctx, i, x, yy), pigment, 0.45)   -- glazed once over what was there, as the wash is
    ctx~disc(x, yy, rr, c)
    grid~deposit(x, yy, rr, c, 1, 0, 1, stroke~base)
    d = d + 2
  end
  i = grid~index(x, y + length + 1)
  if i > 0 then do
    c = ctx~mixer~glaze(self~before(ctx, i, x, y + length + 1), pigment, 0.65)
    ctx~disc(x, y + length + 1, r * 1.5, ctx~mixer~glaze(c, pigment, 0.3))
    ctx~disc(x, y + length + 1, r * 1.2, c)
  end


::class Chalk subclass PaintMedium public
/* Dry and opaque: the chalk only marks the ridges of the paper, more of
   them the harder it is pressed.  Nothing mixes. */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title
  return "Chalk / pastel"
::method drain
  return 0.0003
::method paint
  use strict arg ctx, mark, s
  stroke = ctx~stroke
  b = mark~bristle
  load = stroke~loadOf(b)
  res = stroke~reservoirOf(b)
  rng = ctx~rng
  x = mark~x
  y = mark~y
  r = mark~r
  count = max(2, min(10, (r * r * 0.3) % 1))
  reach = 1 - s~pressure * load * 0.85
  do count
    parse value rng~inDisc with dx dy
    px = x + dx * r
    py = y + dy * r
    if ctx~paper~grain(px, py) < reach then iterate    -- a hollow of the paper: the chalk skips it
    ctx~disc(px, py, 0.9 + rng~next * 0.9, res~shade((rng~next - 0.5) * 0.12))
  end
  ctx~layer~grid~deposit(x, y, r * 0.8, res, 0, 0.01, 1, .nil)


::class PaletteKnife subclass PaintMedium public
/* No paint of its own: it picks up the layer's paint where it first touches,
   drags it, smears it into what it meets and flattens the impasto. */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title
  return "Palette knife (smear)"
::method drain
  return 0.0009
::method begin
  use strict arg ctx, stroke
  do b = 0 to stroke~brush~bristles
    stroke~setReservoir(b, .nil)
  end
::method paint
  use strict arg ctx, mark, s
  stroke = ctx~stroke
  b = mark~bristle
  x = mark~x
  y = mark~y
  grid = ctx~layer~grid
  cell = grid~colourAt(x, y)
  res = stroke~reservoirOf(b)
  if res == .nil then do
    if cell == .nil then return
    res = cell
  end
  if cell == .nil then do                                -- carried onto bare canvas, thinning out
    if \self~paints(ctx, stroke~loadOf(b), x, y) then return
    c = res
  end
  else do
    c = ctx~mixer~mix(res, cell, 0.5)
    res = ctx~mixer~mix(res, cell, 0.2)
  end
  stroke~setReservoir(b, res)
  ctx~mark(mark, c)
  grid~deposit(x, y, mark~r, c, max(0.5, grid~wetAt(x, y)), 0, 0.55, .nil)


::class Eraser subclass PaintMedium public
/* Takes the layer's paint away.  While the stroke is made it shows the lower
   layers at the grid's resolution; when it ends the picture is repainted. */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title
  return "Eraser"
::method drain
  return 0
::method needsRepaint
  return .true
::method paint
  use strict arg ctx, mark, s
  grid = ctx~layer~grid
  do i over grid~erase(mark~x, mark~y, mark~r)
    parse value grid~centreOf(i) with cx cy
    parse value grid~boxOf(i) with x1 y1 x2 y2
    ctx~box(x1, y1, x2, y2, ctx~below(cx, cy))
  end


/* ======================================================================
   Renderers
   ====================================================================== */
::class PaintRenderer public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method clear abstract            -- clear(colour, width, height)
::method disc abstract             -- disc(x, y, r, colour, rimColour or .nil)
::method line abstract             -- line(x1, y1, x2, y2, width, colour)
::method box abstract              -- box(x1, y1, x2, y2, colour)
::method text                      -- text(x, y, text): not every renderer has text
  nop
::method release
  nop


::class NullRenderer subclass PaintRenderer public   -- the model is worked, nothing is drawn
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method clear
  nop
::method disc
  nop
::method line
  nop
::method box
  nop


::class DCRenderer subclass PaintRenderer public
/* Draws on an ooDialog device context with GDI's own calls.  GDI has no
   alpha: transparency, glazing and soft edges are computed by the media and
   arrive here as plain colours.  Brushes and pens are made once a colour and
   kept until release, which puts the DC's own objects back. */
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-11"
::attribute draws get
::method init
  expose win dc brushes pens nullPen curBrush curPen oldBrush oldPen draws ox oy vw vh
  use strict arg win, dc
  ox = 0                                                 -- the view: what part of the document the window shows
  oy = 0
  vw = 100000
  vh = 100000
  brushes = .table~new
  pens = .table~new
  nullPen = win~createPen(1, "NULL", 0)
  oldPen = win~objectToDC(dc, nullPen)
  curPen = nullPen
  curBrush = .nil
  oldBrush = .nil
  draws = 0
::method view                      -- the window shows the document from ox, oy, vw by vh pixels
  expose ox oy vw vh
  use strict arg ox, oy, vw, vh
::method outside                   -- is a box wholly outside the view?
  expose ox oy vw vh
  use arg x1, y1, x2, y2
  if x2 < ox then return .true
  if y2 < oy then return .true
  if x1 > ox + vw then return .true
  if y1 > oy + vh then return .true
  return .false
::method useBrush
  expose win dc brushes curBrush oldBrush
  use arg ref
  b = brushes[ref]
  if b == .nil then do
    if brushes~items > 200 then self~trim
    b = win~createBrush(ref)
    brushes[ref] = b
  end
  if b \== curBrush then do
    old = win~objectToDC(dc, b)
    if oldBrush == .nil then oldBrush = old
    curBrush = b
  end
::method usePen
  expose win dc pens curPen
  use arg width, ref
  key = width ref
  p = pens[key]
  if p == .nil then do
    if pens~items > 200 then self~trim
    p = win~createPen(width, "SOLID", ref)
    pens[key] = p
  end
  if p \== curPen then do
    win~objectToDC(dc, p)
    curPen = p
  end
::method useNullPen
  expose win dc nullPen curPen
  if curPen \== nullPen then do
    win~objectToDC(dc, nullPen)
    curPen = nullPen
  end
::method trim                      -- the caches have grown: keep only what is selected
  expose win brushes pens curBrush curPen
  do key over brushes~allIndexes
    b = brushes[key]
    if b \== curBrush then do
      win~deleteObject(b)
      brushes~remove(key)
    end
  end
  do key over pens~allIndexes
    p = pens[key]
    if p \== curPen then do
      win~deleteObject(p)
      pens~remove(key)
    end
  end
::method disc
  expose win dc draws ox oy
  use arg x, y, r, colour, rim = .nil
  if self~outside(x - r - 1, y - r - 1, x + r + 1, y + r + 1) then return
  x = x - ox
  y = y - oy
  x1 = (x - r)~format(, 0)
  y1 = (y - r)~format(, 0)
  x2 = max(x1 + 1, (x + r)~format(, 0))
  y2 = max(y1 + 1, (y + r)~format(, 0))
  self~useBrush(colour~colorRef)
  if rim == .nil then self~useNullPen
  else self~usePen(1, rim~colorRef)
  win~drawPie(dc, x1, y1, x2, y2, x1, y1, x1, y1)     -- start and end radials the same: the whole ellipse
  draws = draws + 1
::method line
  expose win dc draws ox oy
  use arg x1, y1, x2, y2, width, colour
  h = width / 2 + 1
  if self~outside(min(x1, x2) - h, min(y1, y2) - h, max(x1, x2) + h, max(y1, y2) + h) then return
  x1 = x1 - ox
  y1 = y1 - oy
  x2 = x2 - ox
  y2 = y2 - oy
  self~usePen(max(1, width~format(, 0)), colour~colorRef)
  win~drawLine(dc, x1~format(, 0), y1~format(, 0), x2~format(, 0), y2~format(, 0))
  draws = draws + 1
::method box
  expose win dc draws ox oy
  use arg x1, y1, x2, y2, colour
  if self~outside(x1, y1, x2, y2) then return
  x1 = x1 - ox
  y1 = y1 - oy
  x2 = x2 - ox
  y2 = y2 - oy
  self~useBrush(colour~colorRef)
  self~useNullPen
  win~rectangle(dc, x1~format(, 0), y1~format(, 0), x2~format(, 0) + 1, y2~format(, 0) + 1, "FILL")
  draws = draws + 1
::method clear                     -- the document's paper, and the desk around it where the view is larger
  expose ox oy vw vh
  use arg colour, width, height
  if vw < 100000 then if ox + vw > width | oy + vh > height then self~box(ox, oy, ox + vw, oy + vh, .PaintColour~new(118, 118, 124))
  self~box(0, 0, width, height, colour)
::method text
  expose win dc
  use arg x, y, text
  win~transparentText(dc)
  win~writeDirect(dc, x~format(, 0), y~format(, 0), text)
::method release
  expose win dc brushes pens nullPen oldBrush oldPen curBrush curPen
  if oldBrush \== .nil then win~objectToDC(dc, oldBrush)
  win~objectToDC(dc, oldPen)
  do b over brushes~allItems
    win~deleteObject(b)
  end
  do p over pens~allItems
    win~deleteObject(p)
  end
  win~deleteObject(nullPen)
  brushes = .table~new
  pens = .table~new
  curBrush = .nil
  curPen = .nil


::class SvgRenderer subclass PaintRenderer public   -- the same marks, as an SVG file
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::attribute marks get
::method init
  expose marks width height
  marks = .array~new
  width = 0
  height = 0
::method attr                      -- one attribute: a blank, its name, = and its value in double quotes
  use strict arg name, value
  return " " || name || "=" || '"' || value || '"'
::method num                       -- a coordinate with one decimal
  use strict arg v
  return v~format(, 1)
::method clear
  expose marks width height
  use arg colour, width, height
  marks~append("<rect" || self~attr("x", 0) || self~attr("y", 0) || self~attr("width", width) || -
               self~attr("height", height) || self~attr("fill", colour~hex) || "/>")
::method disc
  expose marks
  use arg x, y, r, colour, rim = .nil
  stroke = ""
  if rim \== .nil then stroke = self~attr("stroke", rim~hex) || self~attr("stroke-width", 1)
  marks~append("<circle" || self~attr("cx", self~num(x)) || self~attr("cy", self~num(y)) || -
               self~attr("r", self~num(max(0.5, r))) || self~attr("fill", colour~hex) || stroke || "/>")
::method line
  expose marks
  use arg x1, y1, x2, y2, width, colour
  marks~append("<line" || self~attr("x1", self~num(x1)) || self~attr("y1", self~num(y1)) || -
               self~attr("x2", self~num(x2)) || self~attr("y2", self~num(y2)) || self~attr("stroke", colour~hex) || -
               self~attr("stroke-width", self~num(max(1, width))) || self~attr("stroke-linecap", "round") || "/>")
::method box
  expose marks
  use arg x1, y1, x2, y2, colour
  marks~append("<rect" || self~attr("x", x1) || self~attr("y", y1) || self~attr("width", x2 - x1) || -
               self~attr("height", y2 - y1) || self~attr("fill", colour~hex) || "/>")
::method saveAs
  expose marks width height
  use strict arg path
  file = .stream~new(path)
  if file~open("WRITE REPLACE") \== "READY:" then return .false
  file~lineOut('<?xml version="1.0" encoding="UTF-8"?>')
  file~lineOut("<svg" || self~attr("xmlns", "http://www.w3.org/2000/svg") || self~attr("width", width) || -
               self~attr("height", height) || self~attr("viewBox", "0 0" width height) || ">")
  file~lineOut("<!-- ooPaint: natural media on ooDialog. Architecture Tom Dyer; code Claude (Opus 5.5). -->")
  do m over marks
    file~lineOut(m)
  end
  file~lineOut("</svg>")
  file~close
  return .true


/* ======================================================================
   The canvas view: a document shown on a window through a DC
   ====================================================================== */
::class CanvasView public
/* Shows part of a document on one window (an owner-drawn ooDialog control):
   the document can be larger than the window, and ox, oy is the document
   point at the window's top left.  Its methods are guarded: a stroke, a
   repaint and a paint request never run at once.  It sends the window drawing
   calls only, never a window message, so it may be called from a mouse
   handler that the window waits on. */
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-11"
::attribute document
::attribute busy unguarded
::attribute lastDraws unguarded
::attribute ox unguarded           -- the document point at the window's top left
::attribute oy unguarded
::attribute viewWidth unguarded    -- the window's client area in pixels
::attribute viewHeight unguarded
::method init
  expose win document busy stroke lastDraws ox oy viewWidth viewHeight
  use strict arg win, document
  busy = .false
  stroke = .nil
  lastDraws = 0
  ox = 0
  oy = 0
  viewWidth = 0
  viewHeight = 0
  self~measure
::method window
  expose win
  return win
::method measure                   -- the window's size now; the view is kept on the document. Answers .true if it changed
  expose win viewWidth viewHeight
  r = win~clientRect
  w = max(1, r~right - r~left)
  h = max(1, r~bottom - r~top)
  changed = (w \= viewWidth) | (h \= viewHeight)
  viewWidth = w
  viewHeight = h
  self~scrollTo(self~ox, self~oy)
  return changed
::method maxX                      -- the furthest the view can scroll
  expose document viewWidth
  return max(0, document~width - viewWidth)
::method maxY
  expose document viewHeight
  return max(0, document~height - viewHeight)
::method scrollTo                  -- answers .true if the view moved
  expose ox oy
  use strict arg x, y
  nx = max(0, min(self~maxX, x~format(, 0)))
  ny = max(0, min(self~maxY, y~format(, 0)))
  moved = (nx \= ox) | (ny \= oy)
  ox = nx
  oy = ny
  return moved
::method docX                      -- a window point in the document
  expose ox
  use strict arg x
  return x + ox
::method docY
  expose oy
  use strict arg y
  return y + oy
::method renderer                  -- a DC renderer on dc for this view
  expose ox oy viewWidth viewHeight
  use strict arg drawWin, dc
  r = .DCRenderer~new(drawWin, dc)
  r~view(ox, oy, viewWidth, viewHeight)
  return r
::method beginStroke               -- x, y in the window; answers .false when the active layer is hidden
  expose win document stroke ctx dc renderer start
  use strict arg tool, x, y
  if stroke \== .nil then return .false
  L = document~activeLayer
  if \L~visible then return .false
  dc = win~getDC
  renderer = self~renderer(win, dc)
  start = document~clock
  stroke = .StrokeCommand~new(tool~brush, tool~size, tool~medium, tool~mixer, tool~colour, random(1, 999999), tool~tilt, start)
  ctx = .PaintContext~new(document, document~active, renderer)
  stroke~begin(ctx)
  stroke~addLive(ctx, self~docX(x), self~docY(y), 0)
  return .true
::method continueStroke
  expose document stroke ctx start
  use strict arg x, y
  if stroke == .nil then return
  stroke~addLive(ctx, self~docX(x), self~docY(y), document~clock - start)
::method endStroke                 -- answers the finished command, or .nil
  expose win document stroke ctx dc renderer start lastDraws
  use strict arg x, y
  if stroke == .nil then return .nil
  stroke~addLive(ctx, self~docX(x), self~docY(y), document~clock - start)
  stroke~finish(ctx)
  done = stroke
  stroke = .nil
  k = document~active
  document~record(.array~of(.array~of(document~activeLayer, done)))
  if done~needsRepaint | document~paintAbove(k) then          -- an eraser, or layers above that must cover it again
    document~repaintRegion(renderer, done~bbox, .set~of(k))
  lastDraws = renderer~draws
  renderer~release
  win~freeDC(dc)
  return done
::method stroking unguarded
  expose stroke
  return stroke \== .nil
::method repaint                   -- the whole picture again from the record: the paint is worked again
  expose win document busy lastDraws
  use arg progress = .nil
  busy = .true
  dc = win~getDC
  renderer = self~renderer(win, dc)
  document~replay(renderer, progress)
  lastDraws = renderer~draws
  renderer~release
  win~freeDC(dc)
  busy = .false
::method redraw                    -- the view again from the marks each command recorded (after a scroll or a resize)
  expose win busy lastDraws
  busy = .true
  dc = win~getDC
  lastDraws = self~drawView(win, dc)
  win~freeDC(dc)
  busy = .false
::method drawView                  -- answers the number of marks drawn
  expose document
  use strict arg drawWin, dc
  renderer = self~renderer(drawWin, dc)
  if \document~redrawMarks(renderer) then document~replay(renderer)   -- a command not yet worked: work them all
  n = renderer~draws
  renderer~release
  return n
::method repaintRegion             -- only what touches region (document coordinates); dirty: indexes of layers whose grids changed
  expose win document busy lastDraws
  use strict arg region, dirty = (.set~new), low = .nil
  busy = .true
  dc = win~getDC
  renderer = self~renderer(win, dc)
  n = document~repaintRegion(renderer, region, dirty, low)
  lastDraws = renderer~draws
  renderer~release
  win~freeDC(dc)
  busy = .false
  return n
::method paintInto                 -- for the control's draw event: the DC it is given
  expose busy
  use strict arg drawWin, dc
  busy = .true
  self~measure                                           -- the control may have been laid out again since it was measured
  self~drawView(drawWin, dc)
  busy = .false
::method pick                      -- the colour shown at a window point
  expose document
  use strict arg x, y
  return document~compositeAt(self~docX(x), self~docY(y))


/* ======================================================================
   Pigments: a palette of real paints' colours
   ====================================================================== */
::class PaintPigments public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method standard class            -- .array of .array(name, colour)
  list = .array~new
  list~append(.array~of("Titanium White", .PaintColour~new(250, 249, 242)))
  list~append(.array~of("Cadmium Yellow", .PaintColour~new(250, 204, 20)))
  list~append(.array~of("Yellow Ochre", .PaintColour~new(204, 150, 58)))
  list~append(.array~of("Cadmium Red", .PaintColour~new(214, 42, 32)))
  list~append(.array~of("Alizarin Crimson", .PaintColour~new(150, 22, 48)))
  list~append(.array~of("Ultramarine Blue", .PaintColour~new(30, 46, 160)))
  list~append(.array~of("Phthalo Blue", .PaintColour~new(14, 56, 112)))
  list~append(.array~of("Sap Green", .PaintColour~new(80, 112, 34)))
  list~append(.array~of("Burnt Sienna", .PaintColour~new(142, 70, 34)))
  list~append(.array~of("Burnt Umber", .PaintColour~new(86, 56, 36)))
  list~append(.array~of("Payne's Grey", .PaintColour~new(54, 62, 76)))
  list~append(.array~of("Ivory Black", .PaintColour~new(32, 30, 30)))
  return list


/* ======================================================================
   The demo picture: made from commands alone, as a program would
   ====================================================================== */
::class PaintDemo public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method paint class               -- adds the demo's strokes to a document with two or more layers
  use strict arg doc
  pig = .directory~new
  do p over .PaintPigments~standard
    pig[p[1]~space(0)~changeStr("'", "")~upper] = p[2]
  end
  sky = .PaintColour~new(96, 152, 212)                   -- a cerulean wash
  t = doc~clock
  ground = doc~layer(1)
  paint = doc~layer(min(2, doc~layers~items))
  seed = 7001
  -- the sky: wet washes, left to right and back
  y = 0.05
  dir = 0
  do while y < 0.46
    if dir == 0 then path = "0.02" y "0.98" (y + 0.01)
    else path = "0.98" y "0.02" (y + 0.01)
    self~add(doc, ground, "Round", 64, "Watercolour", "KM", sky, seed, .false, t, path, 0.9)
    seed = seed + 1
    t = t + 300
    y = y + 0.08
    dir = 1 - dir
  end
  -- the hills: green washes, the canvas tilted for the last so it runs
  self~add(doc, ground, "Round", 56, "Watercolour", "KM", pig~SapGreen, seed, .false, t, "0.02 0.62 0.3 0.52 0.6 0.6 0.98 0.55", 0.8)
  t = t + 300
  self~add(doc, ground, "Round", 64, "Watercolour", "KM", pig~SapGreen, seed + 1, .false, t, "0.98 0.72 0.5 0.7 0.02 0.76", 0.8)
  t = t + 300
  self~add(doc, ground, "Round", 40, "Watercolour", "KM", pig~SapGreen~shade(-0.2), seed + 2, .true, t, "0.05 0.88 0.5 0.86 0.95 0.9", 0.6)
  t = t + 2000
  -- clouds and the sun in chalk, over the dry wash
  self~add(doc, paint, "Round", 14, "Chalk", "KM", pig~TitaniumWhite, seed + 3, .false, t, "0.25 0.14 0.31 0.11 0.37 0.15 0.33 0.18 0.27 0.17 0.24 0.14 0.32 0.13 0.36 0.16", 0.5)
  t = t + 300
  self~add(doc, paint, "Round", 12, "Chalk", "KM", pig~CadmiumYellow, seed + 4, .false, t, "0.82 0.12 0.86 0.15 0.84 0.2 0.79 0.21 0.76 0.17 0.78 0.13 0.83 0.13 0.85 0.17 0.81 0.19 0.79 0.16", 0.4)
  t = t + 300
  -- pigment against light: yellow, then blue laid over it while wet; left mixed as pigment, right as light
  self~add(doc, paint, "Bristle", 34, "Oil", "KM", pig~CadmiumYellow, seed + 5, .false, t, "0.06 0.36 0.44 0.37", 0.5)
  t = t + 300
  self~add(doc, paint, "Bristle", 34, "Oil", "KM", pig~UltramarineBlue, seed + 6, .false, t, "0.1 0.45 0.4 0.3", 0.5)
  t = t + 300
  self~add(doc, paint, "Bristle", 34, "Oil", "RGB", pig~CadmiumYellow, seed + 7, .false, t, "0.56 0.36 0.94 0.37", 0.5)
  t = t + 300
  self~add(doc, paint, "Bristle", 34, "Oil", "RGB", pig~UltramarineBlue, seed + 8, .false, t, "0.6 0.45 0.9 0.3", 0.5)
  t = t + 300
  -- a tree: a flat-brush trunk and bristle foliage that runs dry
  self~add(doc, paint, "Flat", 14, "Oil", "KM", pig~BurntUmber, seed + 9, .false, t, "0.16 0.95 0.165 0.75 0.16 0.6", 0.4)
  t = t + 300
  k = 0
  do spot over .array~of("0.1 0.62 0.15 0.58", "0.13 0.55 0.2 0.56", "0.17 0.6 0.23 0.62", "0.11 0.66 0.19 0.67", "0.14 0.52 0.18 0.5")
    k = k + 1
    self~add(doc, paint, "Bristle", 22, "Oil", "KM", pig~SapGreen~mix(pig~CadmiumYellow, 0.15 * (k // 3)), seed + 10 + k, .false, t, spot, 0.6)
    t = t + 200
  end
  -- the palette knife drags the wet green into the yellow
  self~add(doc, paint, "Flat", 16, "Knife", "KM", pig~TitaniumWhite, seed + 20, .false, t, "0.22 0.38 0.32 0.4", 0.3)
  doc~continueClockFrom(t + 1000)
::method add class                 -- one stroke along a path of fractions of the canvas, at a speed in pixels a millisecond
  use strict arg doc, layer, brush, size, medium, mixer, colour, seed, tilt, t0, path, speed
  w = doc~width
  h = doc~height
  scale = min(w / 600, h / 400, 1.4)                     -- a larger picture gets more strokes' worth of room, not giant brushes
  cmd = .StrokeCommand~new(brush, max(2, (size * scale)~format(, 0)), medium, mixer, colour, seed, tilt, t0)
  dt = 0
  px = .nil
  py = .nil
  parse var path fx fy rest
  do while fx \== ""
    x = fx * w
    y = fy * h
    if px \== .nil then do                               -- points every 6 pixels or so, as a pointer gives them
      dx = x - px
      dy = y - py
      dist = paintSqrt(dx * dx + dy * dy)
      n = max(1, (dist / 6) % 1)
      do i = 1 to n
        dt = dt + dist / n / speed
        cmd~points~append((px + dx * i / n)~format(, 1) (py + dy * i / n)~format(, 1) dt~format(, 0))
      end
    end
    else cmd~points~append(x~format(, 1) y~format(, 1) 0)
    px = x
    py = y
    parse var rest fx fy rest
  end
  doc~record(.array~of(.array~of(layer, cmd)))
  return cmd
