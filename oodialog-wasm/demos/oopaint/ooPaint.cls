/* ooPaint.cls -- natural-media painting: the model, the brushes, the media,
   the pigment mixers and the renderers of the ooPaint demo.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5); v0.11.0 and v0.12.0
   Claude (Sonnet 5.6); v0.12.1 (these credits) Claude (Opus 5.6).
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
.PaintRegistry~registerMedium("Pencil", .Pencil)
.PaintRegistry~registerKernels("JavaScript", .JsKernels)
.PaintRegistry~registerKernels("ooRexx", .RexxKernels)
.PaintRegistry~registerImageReader("BMP", .BmpImageReader)
.PaintRegistry~registerImageReader("PNM", .PnmImageReader)
.PaintRegistry~registerImageReader("JPEG, PNG, GIF, WebP (browser)", .HostImageReader)
.PaintRegistry~registerCommand("STROKE", .StrokeCommand)
.PaintRegistry~registerCommand("DRY", .DryCommand)
.PaintRegistry~registerCommand("CLEAR", .ClearCommand)


/* ======================================================================
   Registry: brushes, media, mixers and commands by name
   ====================================================================== */
::class PaintRegistry public
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-11"
::method init class
  expose brushes brushOrder media mediaOrder mixers mixerOrder commands readers kernels
  readers = .array~new
  kernels = .array~new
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
::method registerImageReader class -- a reader of a picture format: a class with accepts(bytes) and read(bytes)
  expose readers
  use strict arg name, readerClass
  readers~append(.array~of(name, readerClass))
::method registerKernels class     -- a provider of raster kernels: the first registered that loads is used
  expose kernels
  use strict arg name, kernelClass
  kernels~append(.array~of(name, kernelClass))
::method kernelProviders class     -- .array of .array(name, class), most preferred first
  expose kernels
  return kernels~copy
::method imageReaders class        -- .array of .array(name, class), in registration order
  expose readers
  return readers~copy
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
::constant module_version "0.4.0"
::constant module_lastChanged "2026-12-31"
::attribute cell get
::attribute cols get
::attribute rows get
::method init
  expose cell cols rows colour wet thick wetCells discs
  use strict arg width, height, cell
  cols = (width + cell - 1) % cell
  rows = (height + cell - 1) % cell
  discs = .table~new
  self~clear
::method startJournal              -- from now each cell's state before its first change is kept
  expose journal
  journal = .table~new
::method stopJournal               -- the cells changed since startJournal, each as it was: for restore
  expose journal
  j = journal
  journal = .nil
  return j
::method note private              -- cell i is about to change: keep what it was, once
  expose journal colour wet thick wetCells
  use arg i
  if journal~hasIndex(i) then return
  journal[i] = .array~of(colour[i], wet[i], thick[i], wetCells~hasIndex(i))
::method restore                   -- the cells of a journal as they were
  expose colour wet thick wetCells
  use strict arg j
  do i over j~allIndexes
    was = j[i]
    if was[1] == .nil then colour~remove(i)
    else colour[i] = was[1]
    if was[2] == .nil then wet~remove(i)
    else wet[i] = was[2]
    if was[3] == .nil then thick~remove(i)
    else thick[i] = was[3]
    if was[4] then wetCells~put(i)
    else wetCells~remove(i)
  end
::method snapshot                  -- the whole grid as it is: for restoreSnapshot (a Clear has no journal)
  expose colour wet thick wetCells
  return .array~of(colour~copy, wet~copy, thick~copy, wetCells~copy)
::method restoreSnapshot
  expose colour wet thick wetCells journal
  use strict arg s
  journal = .nil
  colour = s[1]~copy
  wet = s[2]~copy
  thick = s[3]~copy
  wetCells = s[4]~copy
::method clear
  expose cols rows colour wet thick wetCells journal
  journal = .nil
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
::method cellsIn                   -- the cells within r of the cell under x, y, centre to centre (at least that cell)
/* The cells of a disc are kept by radius, to the half pixel, as offsets from
   the centre cell: the same disc is never measured twice.  Away from the
   edges the offsets are added as they are; near an edge each is checked. */
  expose cell cols rows discs
  use arg x, y, r
  cx = x % cell
  if x < 0 then cx = cx - 1
  cy = y % cell
  if y < 0 then cy = cy - 1
  key = (r * 2 + 0.5) % 1
  d = discs[key]
  if d == .nil then d = self~disc(key)
  reach = d[1]
  found = .array~new
  if cx >= reach then if cy >= reach then if cx + reach < cols then if cy + reach < rows then do
    at = cy * cols + cx + 1
    do o over d[2]
      found~append(at + o)
    end
    return found
  end
  dxs = d[3]
  dys = d[4]
  do k = 1 to dxs~items
    nx = cx + dxs[k]
    if nx < 0 | nx >= cols then iterate
    ny = cy + dys[k]
    if ny < 0 | ny >= rows then iterate
    found~append(ny * cols + nx + 1)
  end
  if found~items == 0 then do
    i = self~index(x, y)
    if i > 0 then found~append(i)
  end
  return found
::method disc                      -- the offsets of the disc of radius key / 2 pixels: .array(reach in cells, linear offsets, dxs, dys)
  expose cell cols discs
  use strict arg key
  r = key / 2
  limit = (r + cell / 2) * (r + cell / 2)
  reach = (r + cell / 2) % cell + 1
  lin = .array~new
  dxs = .array~new
  dys = .array~new
  do dy = -reach to reach
    do dx = -reach to reach
      if (dx * cell) ** 2 + (dy * cell) ** 2 > limit then iterate
      lin~append(dy * cols + dx)
      dxs~append(dx)
      dys~append(dy)
    end
  end
  d = .array~of(reach, lin, dxs, dys)
  discs[key] = d
  return d
::method deposit                   -- paint on the cells under a mark
  expose colour wet thick wetCells journal
  use arg x, y, r, c, wetness, thickAdd, thickScale, base
  do i over self~cellsIn(x, y, r)
    if journal \== .nil then self~note(i)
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
  expose colour wet thick wetCells journal
  use arg x, y, r
  gone = self~cellsIn(x, y, r)
  do i over gone
    if journal \== .nil then self~note(i)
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
  expose wet wetCells journal
  use arg factor
  do i over wetCells~allItems
    if journal \== .nil then self~note(i)
    w = wet[i] * factor
    if w < 0.03 then do
      wet~remove(i)
      wetCells~remove(i)
    end
    else wet[i] = w
  end
::method dryAll
  expose wet wetCells journal
  do i over wetCells~allItems
    if journal \== .nil then self~note(i)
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
/* A layer of paint, or a sketch: a sketch layer lies over the painting like
   a tracing on a light box.  It is always above the paint layers, it is drawn
   through its opacity over whatever is painted under it, and it takes no part
   in the paint: nothing mixes with it and the eyedropper does not see it. */
::constant module_version "0.3.0"
::constant module_lastChanged "2026-12-11"
::attribute name
::attribute visible
::attribute opacity                -- 0 to 100
::attribute kind get               -- PAINT or SKETCH
::attribute grid get
::attribute commands get           -- .List of PaintCommand, oldest first
::attribute lastTime               -- the document clock of its last command, for drying
::method init
  expose name visible opacity kind grid commands lastTime
  use strict arg name, width, height, cell, kind = "PAINT"
  visible = .true
  if kind == "SKETCH" then opacity = 70
  else opacity = 100
  grid = .PigmentGrid~new(width, height, cell)
  commands = .list~new
  lastTime = 0
::method isSketch
  expose kind
  return kind == "SKETCH"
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
::constant module_version "0.5.0"
::constant module_lastChanged "2026-12-31"
::attribute width get
::attribute height get
::attribute cell get
::attribute paper
::attribute layers get             -- .array, bottom first; the sketch layers, if any, are the top ones
::attribute history get            -- .List of steps; a step is an .array of .array(layer, command)
::attribute active                 -- index of the layer painted on
::attribute changed                -- .true when there is work that is not saved
::method init
  expose width height cell paper layers history active startTime clockBase changed undoKept
  use strict arg width, height
  changed = .false
  undoKept = .queue~new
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
::method addLayer                  -- it becomes the active layer
/* A paint layer goes above the active layer, but below the sketch layers; a
   sketch layer goes on top of everything. */
  expose width height cell layers active changed
  use strict arg name, kind = "PAINT"
  new = .PaintLayer~new(name, width, height, cell, kind)
  at = layers~items                                      -- the new layer goes after this index
  if kind \== "SKETCH" then do
    at = min(active, layers~items)
    do while at > 0
      if \layers[at]~isSketch then leave
      at = at - 1
    end
  end
  rebuilt = .array~new
  if at == 0 then rebuilt~append(new)
  k = 0
  do L over layers
    k = k + 1
    rebuilt~append(L)
    if k == at then rebuilt~append(new)
  end
  layers = rebuilt
  active = at + 1
  changed = .true
  return new
::method firstSketch               -- the index of the lowest sketch layer; 0 if there is none
  expose layers
  k = 0
  do L over layers
    k = k + 1
    if L~isSketch then return k
  end
  return 0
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
  self~changed = .true
  return .true
::method moveLayer                 -- delta +1 up, -1 down
  expose layers active
  use strict arg k, delta
  j = k + delta
  if j < 1 | j > layers~items then return .false
  if layers[k]~kind \== layers[j]~kind then return .false     -- sketches stay above the paint
  self~changed = .true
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
  self~changed = .true
::constant UNDO_KEPT 16             -- live commands whose grid journals are kept: undoing one of them puts its cells back
::method keepUndo                  -- cmd was made live; state is its undoState
  expose undoKept
  use strict arg cmd, state
  cmd~undoState = state
  undoKept~queue(cmd)
  do while undoKept~items > self~UNDO_KEPT
    undoKept~pull~undoState = .nil
  end
::method undoInPlace               -- after undo: put back the cells of a command it took back; .false if they cannot be
/* Possible when the command was made live (its journal is kept) and it was the
   last command on its layer: its layer's grid is then just as the journal left
   it.  The grid's changed cells and the layer's drying clock go back to what
   they were before the command. */
  use strict arg layer, cmd
  state = cmd~undoState
  if state == .nil then return .false
  if layer~commands~items \== state[3] - 1 then return .false
  if state[1]~isA(.Array) then layer~grid~restoreSnapshot(state[1])     -- a Clear: the whole grid
  else layer~grid~restore(state[1])                                     -- a journal of changed cells
  layer~lastTime = state[2]
  cmd~undoState = .nil
  return .true
::method undo                      -- answers the step taken back, or .nil
  expose history
  if history~items == 0 then return .nil
  step = history~remove(history~last)
  do pair over step
    cmds = pair[1]~commands
    cmds~remove(cmds~last)
  end
  self~changed = .true
  return step
::method compositeBelow            -- the paint that shows under layer k at x, y: sketches are not paint
  expose layers paper
  use arg k, x, y
  c = paper~colour
  do j = 1 to k - 1
    L = layers[j]
    if \L~visible then iterate
    if L~isSketch then iterate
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
  k = 0
  do L over layers
    k = k + 1
    if \L~visible then iterate
    do cmd over L~replayList
      self~drawRecorded(cmd, k, renderer)
    end
  end
  return .true
::method drawRecorded              -- a command's recorded marks; a sketch's through its opacity over the paint as it is now
  use strict arg cmd, k, renderer
  blender = .nil
  if self~layer(k)~isSketch then blender = .PaintContext~new(self, k, renderer)
  cmd~drawMarks(renderer, blender)
::method overlaySketch             -- the visible sketches drawn again where box is: after paint has been laid there
  expose layers
  use strict arg renderer, box
  if box == .nil then return
  k = 0
  do L over layers
    k = k + 1
    if \L~isSketch then iterate
    if \L~visible then iterate
    do cmd over L~replayList
      if paintMeets(cmd~bbox, box) then self~drawRecorded(cmd, k, renderer)
    end
  end
::method hasSketch                 -- is there a visible sketch with lines on it?
  expose layers
  do L over layers
    if L~isSketch then if L~visible then if L~hasPaint then return .true
  end
  return .false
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
  fresh = .array~new
  k = 0
  do L over layers
    k = k + 1
    if \L~visible then iterate
    do cmd over L~replayList
      if cmd~bbox \== .nil then entries~append(.array~of(k, cmd))
      else fresh~append(.array~of(k, cmd))                 -- never run: no box yet
    end
  end
  found = .identityTable~new
  rebuild = .set~new
  do k over dirty
    rebuild~put(k)
  end
  holds = .set~new
  do e over fresh                                        -- a command never run is worked and drawn: the caller's region covers it
    found[e[2]] = .true
    holds~put(e[1])
    rebuild~put(e[1])
  end
  grown = .true
  do while grown
    grown = .false
    do e over entries
      if found~hasIndex(e[2]) then iterate
      if \paintMeets(e[2]~bbox, region) then iterate
      found[e[2]] = .true
      holds~put(e[1])
      if e[1] > low then if \layers[e[1]]~isSketch then rebuild~put(e[1])   -- a sketch's marks never mixed with what lay under it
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
        if found~hasIndex(cmd) then self~drawRecorded(cmd, k, renderer)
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
::method paintAbove                -- is there visible paint above layer k? (a sketch is laid over again by overlaySketch)
  expose layers
  use arg k
  do j = k + 1 to layers~items
    if layers[j]~isSketch then iterate
    if layers[j]~visible then if layers[j]~hasPaint then return .true
  end
  return .false
::method dryAll                    -- the Dry command on every layer, as one step
  expose layers
  pairs = .array~new
  states = .array~new
  do L over layers
    cmd = .DryCommand~new
    prior = L~lastTime
    L~grid~startJournal                                    -- the water that goes, kept for undo
    cmd~execute(.PaintContext~new(self, 1, .NullRenderer~new)~forLayer(L))
    journal = L~grid~stopJournal
    pairs~append(.array~of(L, cmd))
    states~append(.array~of(journal, prior))
  end
  self~record(pairs)
  do i = 1 to pairs~items
    L = pairs[i][1]
    self~keepUndo(pairs[i][2], .array~of(states[i][1], states[i][2], L~commands~items))
  end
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
    if L~isSketch then lines~append("SKETCH" k (L~visible == 1) L~opacity L~name)
    else lines~append("LAYER" k (L~visible == 1) L~opacity L~name)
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
  self~changed = .false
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
      when key == "LAYER" | key == "SKETCH" then do
        parse var rest k visible opacity name
        if key == "SKETCH" then L = doc~addLayer(name, "SKETCH")
        else L = doc~addLayer(name)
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
  if doc \== .nil then do
    doc~continueClockFrom(last + 1000)
    doc~active = 1
    doc~changed = .false
  end
  return doc


/* ======================================================================
   The context a command runs in
   ====================================================================== */
::class PaintContext public
::constant module_version "0.3.0"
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
::attribute fresh                  -- the box of what was drawn since it was last set to .nil
::method init
  expose document layerIndex layer renderer paper mixer bbox marks fresh
  use strict arg document, layerIndex, renderer
  layer = document~layer(layerIndex)
  paper = document~paper
  mixer = .PaintRegistry~mixer("KM")
  bbox = .nil
  marks = .nil
  fresh = .nil
::method extend
  expose bbox fresh
  use arg x1, y1, x2, y2
  fresh = paintUnion(fresh, x1 y1 x2 y2)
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
  expose renderer marks layer
  use arg x, y, r, colour, rim = .nil
  self~extend(x - r - 1, y - r - 1, x + r + 1, y + r + 1)
  c = self~seen(colour, x, y)
  rc = self~seen(rim, x, y)
  renderer~disc(x, y, r, c, rc)
  if marks == .nil then return
  if layer~isSketch then marks~append(.array~of("D", x, y, r, colour, rim))   -- a sketch keeps its own colour: it is seen through again when drawn
  else marks~append(.array~of("D", x, y, r, c, rc))
::method line
  expose renderer marks layer
  use arg x1, y1, x2, y2, width, colour
  h = width / 2 + 1
  self~extend(min(x1, x2) - h, min(y1, y2) - h, max(x1, x2) + h, max(y1, y2) + h)
  c = self~seen(colour, x2, y2)
  renderer~line(x1, y1, x2, y2, width, c)
  if marks == .nil then return
  if layer~isSketch then marks~append(.array~of("L", x1, y1, x2, y2, width, colour))
  else marks~append(.array~of("L", x1, y1, x2, y2, width, c))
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
::constant module_version "0.4.0"
::constant module_lastChanged "2026-12-29"
::attribute bbox                   -- what it drew when it last ran, "x1 y1 x2 y2"; .nil if nothing or not yet run
::attribute marks                  -- the marks it drew when it last ran, with their colours; .nil if not yet run
::method init                      -- both start empty: an object variable never set answers its own name, not .nil
  expose bbox marks
  bbox = .nil
  marks = .nil
::method kind abstract
::method drawMarks                 -- draw again what it drew, without working the paint
  expose marks                     -- blender: a context whose seen() gives the colours (a sketch's), or .nil
  use strict arg renderer, blender = .nil
  if marks == .nil then return
  if blender == .nil then do m over marks
    select
      when m[1] == "D" then renderer~disc(m[2], m[3], m[4], m[5], m[6])
      when m[1] == "L" then renderer~line(m[2], m[3], m[4], m[5], m[6], m[7])
      otherwise renderer~box(m[2], m[3], m[4], m[5], m[6])
    end
  end
  else do m over marks
    select
      when m[1] == "D" then renderer~disc(m[2], m[3], m[4], blender~seen(m[5], m[2], m[3]), blender~seen(m[6], m[2], m[3]))
      when m[1] == "L" then renderer~line(m[2], m[3], m[4], m[5], m[6], blender~seen(m[7], m[4], m[5]))
      otherwise renderer~box(m[2], m[3], m[4], m[5], m[6])
    end
  end
::method execute abstract          -- execute(context)
::attribute undoState              -- for a command made live: .array(journal of its layer's grid, the layer's lastTime before it, the layer's command count with it); not saved
::method makeString
  return self~kind
::method fromString class
  return self~new


::class DryCommand subclass PaintCommand public   -- the hair dryer: the layer's paint stops being wet
::constant module_version "0.3.0"
::constant module_lastChanged "2026-12-11"
::method kind
  return "DRY"
::method execute
  use strict arg ctx
  ctx~layer~grid~dryAll
  self~marks = .array~new


::class ClearCommand subclass PaintCommand public
::constant module_version "0.3.0"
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
   the stroke tapers in, and flicks out along its last direction.  A point's
   time is when the program took the event; points taken less than MIN_GAP
   apart queued while it was busy, so the brush keeps its last speed (v0.4.0:
   before, such a burst read as a flick and laid thin paint). */
::constant module_version "0.4.0"
::constant module_lastChanged "2026-12-24"
::constant MIN_GAP 6                -- milliseconds: pointer moves come at the display's frame rate, never closer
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
  gap = dt - lastDt                                      -- the time is when the program took the event: a gap under
  if gap >= self~MIN_GAP then speed = dist / gap         -- a frame means the events queued while it was busy, and says
                                                         -- nothing of the hand: the brush keeps its last speed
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


::class Pencil subclass PaintMedium public
/* A sepia or graphite pencil: a thin line from sample to sample, darker the
   harder it is pressed and broken by the paper's grain.  It draws once a
   sample whatever the brush, and nothing mixes with it.  Made for sketch
   layers; on a paint layer it marks over the paint. */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method title
  return "Pencil (sketch)"
::method drain
  return 0
::method spacingFactor
  return 2
::method begin
  expose lastX lastY lastSample
  use strict arg ctx, stroke
  lastX = .nil
  lastY = .nil
  lastSample = .nil
::method paint
  expose lastX lastY lastSample
  use strict arg ctx, mark, s
  if s == lastSample then return                         -- one line a sample, however many marks the brush made
  lastSample = s
  x = s~x
  y = s~y
  stroke = ctx~stroke
  width = max(1, min(3, stroke~size / 8)) * (0.6 + 0.4 * s~pressure)
  strength = (0.35 + 0.65 * s~pressure) * (0.55 + 0.45 * ctx~paper~grain(x, y))
  if ctx~layer~isSketch then c = stroke~colour~shade((1 - strength) * 0.5)   -- the sketch is seen through again when drawn
  else c = ctx~under(x, y)~mix(stroke~colour, strength)
  if lastX == .nil then ctx~disc(x, y, width / 2, c)
  else ctx~line(lastX, lastY, x, y, width, c)
  ctx~layer~grid~deposit(x, y, width / 2, c, 0, 0, 1, .nil)
  lastX = x
  lastY = y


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
   kept until release, which puts the DC's own objects back.  Where the view
   reaches past the paper (a picture smaller than the window), release lays
   the desk over everything right of and below the paper, so a stroke carried
   off the edge shows only on the paper. */
::constant module_version "0.3.0"
::constant module_lastChanged "2026-12-24"
::attribute draws get
::method init
  expose win dc brushes pens nullPen curBrush curPen oldBrush oldPen draws ox oy vw vh paperW paperH
  use strict arg win, dc
  ox = 0                                                 -- the view: what part of the document the window shows
  oy = 0
  vw = 100000
  vh = 100000
  paperW = .nil                                          -- no desk until view gives the paper's size
  paperH = .nil
  brushes = .table~new
  pens = .table~new
  nullPen = win~createPen(1, "NULL", 0)
  oldPen = win~objectToDC(dc, nullPen)
  curPen = nullPen
  curBrush = .nil
  oldBrush = .nil
  draws = 0
::method view                      -- the window shows the document from ox, oy, vw by vh pixels; the paper is paperW by paperH
  expose ox oy vw vh paperW paperH
  use strict arg ox, oy, vw, vh, paperW = .nil, paperH = .nil
::method desk                      -- the desk beside and below the paper, where the view shows it
  expose ox oy vw vh paperW paperH
  if paperW == .nil then return
  grey = .PaintColour~new(118, 118, 124)
  if ox + vw > paperW then self~box(paperW, oy, ox + vw, oy + vh, grey)
  if oy + vh > paperH then self~box(ox, paperH, min(paperW, ox + vw), oy + vh, grey)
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
  self~desk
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
::constant module_version "0.4.0"
::constant module_lastChanged "2026-12-29"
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
  expose ox oy viewWidth viewHeight document
  use strict arg drawWin, dc
  r = .DCRenderer~new(drawWin, dc)
  r~view(ox, oy, viewWidth, viewHeight, document~width, document~height)
  return r
::method beginStroke               -- x, y in the window; answers .false when the active layer is hidden
  expose win document stroke ctx dc renderer start priorTime
  use strict arg tool, x, y
  if stroke \== .nil then return .false
  L = document~activeLayer
  if \L~visible then return .false
  dc = win~getDC
  renderer = self~renderer(win, dc)
  start = document~clock
  stroke = .StrokeCommand~new(tool~brush, tool~size, tool~medium, tool~mixer, tool~colour, random(1, 999999), tool~tilt, start)
  ctx = .PaintContext~new(document, document~active, renderer)
  priorTime = L~lastTime                                 -- for undo: the layer as it was before this stroke
  L~grid~startJournal
  stroke~begin(ctx)
  ctx~fresh = .nil
  stroke~addLive(ctx, self~docX(x), self~docY(y), 0)
  self~overlay
  return .true
::method overlay                   -- the sketch laid over again where this stroke has just painted
  expose document ctx renderer
  if ctx~layer~isSketch then return
  if \document~hasSketch then return
  document~overlaySketch(renderer, ctx~fresh)
  ctx~fresh = .nil
::method continueStroke
  expose document stroke ctx start
  use strict arg x, y
  if stroke == .nil then return
  stroke~addLive(ctx, self~docX(x), self~docY(y), document~clock - start)
  self~overlay
::method endStroke                 -- answers the finished command, or .nil
  expose win document stroke ctx dc renderer start lastDraws priorTime
  use strict arg x, y
  if stroke == .nil then return .nil
  stroke~addLive(ctx, self~docX(x), self~docY(y), document~clock - start)
  stroke~finish(ctx)
  done = stroke
  stroke = .nil
  k = document~active
  L = document~activeLayer
  journal = L~grid~stopJournal
  document~record(.array~of(.array~of(L, done)))
  document~keepUndo(done, .array~of(journal, priorTime, L~commands~items))
  if done~needsRepaint | document~paintAbove(k) then          -- an eraser, or layers above that must cover it again
    document~repaintRegion(renderer, done~bbox, .set~of(k))
  else if \ctx~layer~isSketch then if document~hasSketch then   -- the stroke's last marks (a flick, a wash's rims) under the sketch
    document~overlaySketch(renderer, done~bbox)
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
::constant module_version "0.2.0"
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
  list~append(.array~of("Sepia", .PaintColour~new(112, 66, 22)))
  return list


/* ======================================================================
   Pictures from files, and the tracer that makes a sketch of one
   ====================================================================== */
::routine paintLE public              -- a little-endian unsigned number from bytes
  use arg bytes
  numeric digits 12
  return bytes~reverse~c2d

::class PaintImage public
/* A raster picture as a reader decoded it: rgb(x, y) answers "r g b", grey(x, y)
   0 (black) to 255.  read(path) asks each registered reader in turn whether
   the file's bytes are its format: the content decides, not the name. */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::attribute width get
::attribute height get
::attribute format get
::method init
  expose width height format source
  use strict arg width, height, format, source           -- source answers rgb(x, y) for this picture
::method rgb
  expose source
  use arg x, y
  return source~rgb(x, y)
::method layout                    -- where the pixels are in the file's bytes, for a kernel: a Directory
  expose source
  return source~layout
::method grey
  expose source
  use arg x, y
  parse value source~rgb(x, y) with r g b
  return (r * 30 + g * 59 + b * 11) % 100
::method read class                -- a PaintImage, or a string saying why not
  use strict arg path
  file = .stream~new(path)
  if file~open("READ") \== "READY:" then return "cannot read" path
  bytes = file~charIn(1, file~chars)
  file~close
  names = ""
  do entry over .PaintRegistry~imageReaders
    names = names entry[1]
    if entry[2]~accepts(bytes) then return entry[2]~read(bytes)
  end
  return "not a picture ooPaint can read (it reads" names~strip~changeStr(" ", ", ")")"


::class BmpImageReader public
/* Windows bitmaps, uncompressed: 8 bits with a palette, 24 and 32 bits. */
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-12"
::method accepts class
  use strict arg bytes
  return bytes~left(2) == "BM"
::method read class
  use strict arg bytes
  numeric digits 12
  offset = paintLE(bytes~substr(11, 4))
  dib = paintLE(bytes~substr(15, 4))
  width = paintLE(bytes~substr(19, 4))
  height = paintLE(bytes~substr(23, 4))
  if height >= 2 ** 31 then height = height - 2 ** 32    -- negative: the rows run top down
  bpp = paintLE(bytes~substr(29, 2))
  compression = paintLE(bytes~substr(31, 4))
  if compression \= 0 & compression \= 3 then return "a compressed BMP: save it uncompressed"
  if bpp \= 8 & bpp \= 24 & bpp \= 32 then return "a" bpp"-bit BMP: ooPaint reads 8, 24 and 32 bits"
  palette = .nil
  if bpp == 8 then do
    count = paintLE(bytes~substr(47, 4))
    if count == 0 then count = 256
    palette = .array~new(count)
    at = 15 + dib
    do k = 1 to count
      palette[k] = bytes~substr(at + 2, 1)~c2d bytes~substr(at + 1, 1)~c2d bytes~substr(at, 1)~c2d
      at = at + 4
    end
  end
  src = self~new(bytes, offset, width, abs(height), height > 0, bpp, palette)
  return .PaintImage~new(width, abs(height), "BMP", src)
::method init
  expose bytes offset width height bottomUp step rowSize palette
  use strict arg bytes, offset, width, height, bottomUp, bpp, palette
  step = bpp % 8
  rowSize = ((bpp * width + 31) % 32) * 4
::method layout
  expose bytes offset width height bottomUp step rowSize palette
  d = .directory~new
  d~bytes = bytes
  d~offset = offset + 1                                  -- of the first pixel byte, from 1
  d~rowSize = rowSize
  d~step = step
  d~bottomUp = bottomUp
  d~width = width
  d~height = height
  d~palette = ""
  if step == 1 then do
    d~order = "PAL"
    buf = .mutableBuffer~new
    do entry over palette
      parse var entry r g b
      buf~append(r~d2c || g~d2c || b~d2c)
    end
    d~palette = buf~string
  end
  else d~order = "BGR"
  return d
::method rgb
  expose bytes offset height bottomUp step rowSize palette
  use arg x, y
  if bottomUp then row = height - 1 - y
  else row = y
  at = offset + row * rowSize + x * step + 1
  if step == 1 then return palette[bytes~substr(at, 1)~c2d + 1]
  return bytes~substr(at + 2, 1)~c2d bytes~substr(at + 1, 1)~c2d bytes~substr(at, 1)~c2d


::class HostImageReader public
/* JPEG, PNG, GIF and WebP, decoded by the platform rather than in ooRexx: on
   the Qt6 renderer QImage does it (PaintKernels~decode asks the renderer's
   imagePPM); in the browser the worker's createImageBitmap does it (through JsKernels), with
   the picture's own orientation and colour space, drawn on white so that a
   transparent PNG is not black, and fitted within 1200 x 800 (the tracer can
   use no more).  The result is a binary PPM, read by PnmImageReader.  Where
   there is no decoder (Windows) the reader says so. */
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-30"
::constant MAX_WIDTH 1200
::constant MAX_HEIGHT 800
::method kind class                -- the format of these bytes, or ""
  use strict arg bytes
  select
    when bytes~left(3) == "FFD8FF"x then return "JPEG"
    when bytes~left(8) == "89504E470D0A1A0A"x then return "PNG"
    when bytes~left(4) == "GIF8" then return "GIF"
    when bytes~left(4) == "RIFF" & bytes~substr(9, 4) == "WEBP" then return "WebP"
    otherwise return ""
  end
::method accepts class
  use strict arg bytes
  return self~kind(bytes) \== ""
::method read class
  use strict arg bytes
  kind = self~kind(bytes)
  k = .PaintKernels~best
  ppm = k~decode(bytes, self~MAX_WIDTH, self~MAX_HEIGHT)
  if ppm~left(2) == "P6" then return .PnmImageReader~read(ppm, kind)
  if ppm \== "" then return "a" kind "picture that could not be decoded ("ppm")"
  return "a" kind "picture, and there is no decoder for it here (the browser and the Qt6 renderer have one); save it as BMP"

::class PnmImageReader public
/* Netpbm pictures in binary form: P5 (grey) and P6 (colour), 8 bits. */
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-12"
::method accepts class
  use strict arg bytes
  m = bytes~left(2)
  return m == "P5" | m == "P6"
::method read class
  use strict arg bytes, format = "PNM"                   -- format: the name the picture goes by (a decoded JPEG is handed on as PNM)
  fields = .array~new                                    -- magic, width, height, maxval
  at = 1
  do while fields~items < 4
    c = bytes~substr(at, 1)
    select
      when c == "#" then at = bytes~pos("0a"x, at) + 1   -- a comment, to the end of the line
      when c~verify(" " || "090a0d"x) == 0 then at = at + 1
      otherwise do
        e = at
        do while bytes~substr(e, 1)~verify(" #" || "090a0d"x) \== 0
          e = e + 1
        end
        fields~append(bytes~substr(at, e - at))
        at = e
      end
    end
  end
  if fields[4] > 255 then return "a 16-bit PNM: ooPaint reads 8 bits"
  colour = (fields[1] == "P6")
  src = self~new(bytes, at + 1, fields[2], colour, fields[3])
  return .PaintImage~new(fields[2], fields[3], format, src)
::method init
  expose bytes offset width colour height
  use strict arg bytes, offset, width, colour, height
::method layout
  expose bytes offset width colour height
  d = .directory~new
  d~bytes = bytes
  d~offset = offset
  d~bottomUp = .false
  d~width = width
  d~height = height
  d~palette = ""
  if colour then do
    d~order = "RGB"
    d~step = 3
  end
  else do
    d~order = "GREY"
    d~step = 1
  end
  d~rowSize = width * d~step
  return d
::method rgb
  expose bytes offset width colour
  use arg x, y
  if colour then do
    at = offset + (y * width + x) * 3
    return bytes~substr(at, 1)~c2d bytes~substr(at + 1, 1)~c2d bytes~substr(at + 2, 1)~c2d
  end
  v = bytes~substr(offset + y * width + x, 1)~c2d
  return v v v


::class PaintKernels public
/* Raster work done a whole grid at a time: a picture sampled to greys, the
   histogram, the crop of dark edges, the ink mask, the solid areas and the
   thinning.  A raster is a byte string, one byte a cell, row by row.
   A call from ooRexx into another language costs about 70 microseconds on
   ooRexx/WASM, more than many small sums, so nothing smaller than a grid is
   sent: one call, one grid.  Each provider gives the same bytes; sample
   positions are worked in whole numbers so that a provider counting in binary
   floating point and one counting in Rexx decimals cannot disagree.
   .PaintKernels~best is the first registered provider that loads here
   (.PaintRegistry~registerKernels; JavaScript first, ooRexx last). */
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-30"
::method best class                -- the fastest provider this platform has, chosen once
  expose best
  if var("BEST") then return best
  do entry over .PaintRegistry~kernelProviders
    k = entry[2]~tryNew
    if k \== .nil then do
      best = k
      return best
    end
  end
  best = .RexxKernels~new
  return best
::method tryNew class              -- a provider, or .nil when this platform cannot run it
  return self~new
::method name abstract
::method passes abstract           -- thin: the passes made by the last call
::method sample abstract           -- sample(image, ix, iy, iw, ih, cols, rows[, sub]): greys, cols x rows; each cell the darkest of sub x sub points (default 1)
::method histogram abstract        -- histogram(greys): .array of 256 counts, grey 0 at 1
::method cropBox abstract          -- cropBox(greys, cols, rows, threshold, percent): "x1 y1 x2 y2"
::method paper abstract            -- paper(greys, cols, rows, block, percent, threshold): one byte a block, its percent-th grey, 0 where that is darker than threshold (no paper)
::method grow abstract             -- grow(ink, w, h): the ink and every cell touching it (8 ways), the border kept empty
::method decode                    -- decode(bytes, maxWidth, maxHeight): a JPEG, PNG, GIF or WebP file as binary PPM (P6) on white, fitted within the size; "" where the platform has no decoder
/* A provider with no decoder of its own asks the renderer: the Qt6 renderer
   answers imagePPM (from v0.38.0) with QImage, on white, turned by the EXIF
   orientation, in sRGB, fitted within the size, or a line "error: ...".  It is
   reached through js.cls as .js~page["__ood"]; on the page that object has no
   imagePPM (typeof answers "undefined"), and on Windows js.cls does not load:
   both answer "".  JsKernels has its own decoder, the worker's. */
  use strict arg bytes, maxWidth, maxHeight
  signal on syntax name none
  signal on novalue name none
  if .context~package~loadPackage("js.cls") == .nil then return ""
  r = .js~page["__ood"]
  if r~typeof("imagePPM") \== "function" then return ""
  return r~imagePPM(bytes, maxWidth, maxHeight)
none:
  return ""
::method flatten abstract          -- flatten(greys, cols, rows, block, levels): greys divided by the paper's level, levels (no 0) spread by a box of radius block
::method inkMask abstract          -- inkMask(greys, cols, x1, y1, x2, y2, threshold): ink, (x2-x1+3) x (y2-y1+3), border 0
::method solid abstract            -- solid(ink, w, h): cells with ink three away all round (and two on the diagonals)
::method thin abstract             -- thin(ink, w, h): the Zhang-Suen skeleton


::class RexxKernels subclass PaintKernels public
/* The kernels in ooRexx: always there. */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-12"
::attribute passes get
::method name
  return "ooRexx"
::method sample
  use strict arg image, ix, iy, iw, ih, cols, rows, sub = 1
  numeric digits 12
  buf = .mutableBuffer~new(, cols * rows)
  if sub == 1 then do
    do y = 0 to rows - 1
      py = iy + ((2 * y + 1) * ih) % (2 * rows)
      do x = 0 to cols - 1
        buf~append(image~grey(ix + ((2 * x + 1) * iw) % (2 * cols), py)~d2c)
      end
    end
    return buf~string
  end
  n2 = 2 * sub
  do y = 0 to rows - 1
    do j = 1 to sub
      pys.j = iy + ((n2 * y + 2 * j - 1) * ih) % (n2 * rows)
    end
    do x = 0 to cols - 1
      dark = 255
      do i = 1 to sub
        px = ix + ((n2 * x + 2 * i - 1) * iw) % (n2 * cols)
        do j = 1 to sub
          g = image~grey(px, pys.j)
          if g < dark then dark = g
        end
      end
      buf~append(dark~d2c)
    end
  end
  return buf~string
::method paper
  use strict arg greys, cols, rows, block, percent, threshold
  numeric digits 12
  bc = (cols + block - 1) % block
  br = (rows + block - 1) % block
  buf = .mutableBuffer~new(, bc * br)
  do brow = 0 to br - 1
    do bcol = 0 to bc - 1
      count. = 0
      n = 0
      do y = brow * block to min(rows, (brow + 1) * block) - 1
        at = y * cols + bcol * block + 1
        do x = bcol * block to min(cols, (bcol + 1) * block) - 1
          g = greys~substr(at, 1)~c2d
          count.g = count.g + 1
          n = n + 1
          at = at + 1
        end
      end
      want = min(n - 1, (n * percent) % 100)          -- the place of the percent-th grey, from 0, in ascending order
      seen = 0
      do level = 0 to 255
        seen = seen + count.level
        if seen > want then leave
      end
      if level < threshold then level = 0
      buf~append(level~d2c)
    end
  end
  return buf~string
::method grow
  use strict arg ink, w, h
  zero = "00"x
  one = "01"x
  out = .mutableBuffer~new(ink)
  at = 0
  do forever
    at = ink~pos(one, at + 1)
    if at == 0 then leave
    q = at - 1
    x = q // w
    y = q % w
    do dy = max(1, y - 1) to min(h - 2, y + 1)
      do dx = max(1, x - 1) to min(w - 2, x + 1)
        out~overlay(one, dy * w + dx + 1)
      end
    end
  end
  return out~string
::method flatten
  use strict arg greys, cols, rows, block, levels
  numeric digits 12
  bc = (cols + block - 1) % block
  sums = .array~new((rows + 1) * (cols + 1))      -- the sums of the paper levels above and left of each corner
  w = cols + 1
  do x = 1 to w
    sums[x] = 0
  end
  do y = 1 to rows
    run = 0
    row = (y - 1) % block * bc + 1
    sums[y * w + 1] = 0
    do x = 1 to cols
      run = run + levels~substr(row + (x - 1) % block, 1)~c2d
      sums[y * w + x + 1] = sums[(y - 1) * w + x + 1] + run
    end
  end
  buf = .mutableBuffer~new(, cols * rows)
  at = 0
  do y = 0 to rows - 1
    y0 = max(0, y - block)
    y1 = min(rows, y + block + 1)
    do x = 0 to cols - 1
      x0 = max(0, x - block)
      x1 = min(cols, x + block + 1)
      total = sums[y1 * w + x1 + 1] - sums[y0 * w + x1 + 1] - sums[y1 * w + x0 + 1] + sums[y0 * w + x0 + 1]
      bg = max(1, total % ((y1 - y0) * (x1 - x0)))
      at = at + 1
      buf~append(min(255, greys~substr(at, 1)~c2d * 255 % bg)~d2c)
    end
  end
  return buf~string
::method histogram
  use strict arg greys
  hist = .array~new(256)
  do v = 1 to 256
    hist[v] = 0
  end
  do i = 1 to greys~length
    g = greys~substr(i, 1)~c2d + 1
    hist[g] = hist[g] + 1
  end
  return hist
::method cropBox
  use strict arg greys, cols, rows, threshold, percent
  x1 = 0
  y1 = 0
  x2 = cols - 1
  y2 = rows - 1
  do while y1 < y2
    if \self~darkLine(greys, cols, threshold, percent, x1, y1, x2, y1) then leave
    y1 = y1 + 1
  end
  do while y2 > y1
    if \self~darkLine(greys, cols, threshold, percent, x1, y2, x2, y2) then leave
    y2 = y2 - 1
  end
  do while x1 < x2
    if \self~darkLine(greys, cols, threshold, percent, x1, y1, x1, y2) then leave
    x1 = x1 + 1
  end
  do while x2 > x1
    if \self~darkLine(greys, cols, threshold, percent, x2, y1, x2, y2) then leave
    x2 = x2 - 1
  end
  return x1 y1 x2 y2
::method darkLine                  -- is a row or column (x1, y1 to x2, y2) percent dark or more?
  use strict arg greys, cols, threshold, percent, x1, y1, x2, y2
  dark = 0
  count = 0
  do y = y1 to y2
    do x = x1 to x2
      count = count + 1
      if greys~substr(y * cols + x + 1, 1)~c2d < threshold then dark = dark + 1
    end
  end
  return dark * 100 >= count * percent
::method inkMask
  use strict arg greys, cols, x1, y1, x2, y2, threshold
  w = x2 - x1 + 3
  zero = "00"x
  one = "01"x
  buf = .mutableBuffer~new(, w * (y2 - y1 + 3))
  buf~append(zero~copies(w))
  do y = y1 to y2
    buf~append(zero)
    do x = x1 to x2
      if greys~substr(y * cols + x + 1, 1)~c2d < threshold then buf~append(one)
      else buf~append(zero)
    end
    buf~append(zero)
  end
  buf~append(zero~copies(w))
  return buf~string
::method solid
  use strict arg ink, w, h
  one = "01"x
  zero = "00"x
  buf = .mutableBuffer~new(zero~copies(w * h))
  do y = 4 to h - 5
    do x = 4 to w - 5
      i = y * w + x + 1
      if ink~substr(i, 1) \== one then iterate
      if ink~substr(i - 3, 1) \== one then iterate
      if ink~substr(i + 3, 1) \== one then iterate
      if ink~substr(i - 3 * w, 1) \== one then iterate
      if ink~substr(i + 3 * w, 1) \== one then iterate
      if ink~substr(i - 2 * w - 2, 1) \== one then iterate
      if ink~substr(i - 2 * w + 2, 1) \== one then iterate
      if ink~substr(i + 2 * w - 2, 1) \== one then iterate
      if ink~substr(i + 2 * w + 2, 1) \== one then iterate
      buf~overlay(one, i)
    end
  end
  return buf~string
::method thin
  expose passes
  use strict arg ink, w, h
  g = .array~new(w * h)
  cells = .array~new
  one = "01"x
  do i = 1 to w * h
    if ink~substr(i, 1) == one then do
      g[i] = 1
      cells~append(i)
    end
    else g[i] = 0
  end
  passes = 0
  do forever
    passes = passes + 1
    removed = 0
    do sub = 1 to 2
      gone = .array~new
      do i over cells
        p2 = g[i - w]
        p3 = g[i - w + 1]
        p4 = g[i + 1]
        p5 = g[i + w + 1]
        p6 = g[i + w]
        p7 = g[i + w - 1]
        p8 = g[i - 1]
        p9 = g[i - w - 1]
        b = p2 + p3 + p4 + p5 + p6 + p7 + p8 + p9
        if b < 2 | b > 6 then iterate
        a = (p2 < p3) + (p3 < p4) + (p4 < p5) + (p5 < p6) + (p6 < p7) + (p7 < p8) + (p8 < p9) + (p9 < p2)
        if a \= 1 then iterate
        if sub == 1 then do
          if p2 * p4 * p6 \= 0 then iterate
          if p4 * p6 * p8 \= 0 then iterate
        end
        else do
          if p2 * p4 * p8 \= 0 then iterate
          if p2 * p6 * p8 \= 0 then iterate
        end
        gone~append(i)
      end
      do i over gone
        g[i] = 0
      end
      removed = removed + gone~items
      kept = .array~new
      do i over cells
        if g[i] == 1 then kept~append(i)
      end
      cells = kept
    end
    if removed == 0 then leave
  end
  buf = .mutableBuffer~new("00"x~copies(w * h))
  do i over cells
    buf~overlay(one, i)
  end
  return buf~string


::class JsKernels subclass PaintKernels public
/* The kernels in JavaScript, through js.cls: on ooRexx/WASM, in the browser's
   worker (the same thread as Rexx, no trip to the page) and under Node.  The
   functions are made once; a raster goes over as bytes and comes back as bytes. */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-12"
::attribute passes get
::method tryNew class              -- only where js.cls loads and runs
  signal on syntax name none
  signal on novalue name none
  pkg = .context~package~loadPackage("js.cls")
  if pkg == .nil then return .nil
  k = self~new
  if k~selfTest then return k
  return .nil
none:
  return .nil
::method name
  return "JavaScript"
::method init
  expose fn passes
  passes = 0
  fn = .directory~new
  F = .environment~js~Function
  fn~sample = F~new("B", "P", "p", -
    "const un = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));" -
    "const bytes = un(B), pal = un(P);" -
    "const [off, rowSize, step, bottomUp, width, height, ix, iy, iw, ih, cols, rows, order, sub] = p.split(' ');" -
    "const o = +off - 1, rs = +rowSize, st = +step, bu = bottomUp === '1', H = +height;" -
    "const X0 = +ix, Y0 = +iy, IW = +iw, IH = +ih, C = +cols, R = +rows, S = +sub, N2 = 2 * S;" -
    "const grey = (px, py) => { const a = o + (bu ? H - 1 - py : py) * rs + px * st; let r, g, b;" -
    "  if (order === 'BGR') { b = bytes[a]; g = bytes[a + 1]; r = bytes[a + 2]; }" -
    "  else if (order === 'RGB') { r = bytes[a]; g = bytes[a + 1]; b = bytes[a + 2]; }" -
    "  else if (order === 'PAL') { const q = bytes[a] * 3; r = pal[q]; g = pal[q + 1]; b = pal[q + 2]; }" -
    "  else { r = g = b = bytes[a]; }" -
    "  return Math.floor((r * 30 + g * 59 + b * 11) / 100); };" -
    "const out = new Uint8Array(C * R); let i = 0;" -
    "for (let y = 0; y < R; y++) {" -
    "  const pys = []; for (let j = 1; j <= S; j++) pys.push(Y0 + Math.floor(((N2 * y + 2 * j - 1) * IH) / (N2 * R)));" -
    "  for (let x = 0; x < C; x++) { let dark = 255;" -
    "    for (let k = 1; k <= S; k++) { const px = X0 + Math.floor(((N2 * x + 2 * k - 1) * IW) / (N2 * C));" -
    "      for (const py of pys) { const g = grey(px, py); if (g < dark) dark = g; } }" -
    "    out[i++] = dark;" -
    "  }" -
    "}" -
    "return out;")
  fn~paper = F~new("G", "p", -
    "const un = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));" -
    "const g = un(G);" -
    "const [cols, rows, block, pc, t] = p.split(' ').map(Number); const bc = Math.floor((cols + block - 1) / block), br = Math.floor((rows + block - 1) / block);" -
    "const out = new Uint8Array(bc * br); const count = new Int32Array(256);" -
    "for (let by = 0; by < br; by++) for (let bx = 0; bx < bc; bx++) { count.fill(0); let n = 0;" -
    "  for (let y = by * block; y < Math.min(rows, (by + 1) * block); y++) for (let x = bx * block; x < Math.min(cols, (bx + 1) * block); x++) { count[g[y * cols + x]]++; n++; }" -
    "  const want = Math.min(n - 1, Math.floor((n * pc) / 100)); let seen = 0, level = 0;" -
    "  for (level = 0; level <= 255; level++) { seen += count[level]; if (seen > want) break; }" -
    "  out[by * bc + bx] = level < t ? 0 : level; }" -
    "return out;")
  fn~grow = F~new("K", "p", -
    "const un = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));" -
    "const k = un(K); const [w, h] = p.split(' ').map(Number); const out = Uint8Array.from(k);" -
    "for (let i = 0; i < k.length; i++) { if (!k[i]) continue; const x = i % w, y = Math.floor(i / w);" -
    "  for (let dy = Math.max(1, y - 1); dy <= Math.min(h - 2, y + 1); dy++) for (let dx = Math.max(1, x - 1); dx <= Math.min(w - 2, x + 1); dx++) out[dy * w + dx] = 1; }" -
    "return out;")
  fn~decode = F~new("B", "p", -
    "const un = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));" -
    "if (typeof createImageBitmap !== 'function' || typeof OffscreenCanvas !== 'function') return Promise.resolve(new Uint8Array(0));" -
    "const [mw, mh] = p.split(' ').map(Number);" -
    "return createImageBitmap(new Blob([un(B)])).then((bmp) => {" -
    "  const s = Math.min(1, mw / bmp.width, mh / bmp.height);" -
    "  const w = Math.max(1, Math.round(bmp.width * s)), h = Math.max(1, Math.round(bmp.height * s));" -
    "  const c = new OffscreenCanvas(w, h), g = c.getContext('2d');" -
    "  g.fillStyle = '#ffffff'; g.fillRect(0, 0, w, h); g.imageSmoothingQuality = 'high'; g.drawImage(bmp, 0, 0, w, h); bmp.close();" -
    "  const d = g.getImageData(0, 0, w, h).data, head = 'P6 ' + w + ' ' + h + ' 255' + String.fromCharCode(10);" -
    "  const out = new Uint8Array(head.length + w * h * 3); let o = 0;" -
    "  for (let i = 0; i < head.length; i++) out[o++] = head.charCodeAt(i);" -
    "  for (let i = 0; i < d.length; i += 4) { out[o++] = d[i]; out[o++] = d[i + 1]; out[o++] = d[i + 2]; }" -
    "  return out; }, (e) => { const m = 'error: ' + (e && e.message ? e.message : e); return Uint8Array.from(m, (ch) => ch.charCodeAt(0) & 255); });")
  fn~flatten = F~new("G", "L", "p", -
    "const un = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));" -
    "const g = un(G), lv = un(L);" -
    "const [cols, rows, block] = p.split(' ').map(Number); const bc = Math.floor((cols + block - 1) / block), w = cols + 1;" -
    "const sums = new Float64Array((rows + 1) * w);" -
    "for (let y = 1; y <= rows; y++) { let run = 0; const row = Math.floor((y - 1) / block) * bc;" -
    "  for (let x = 1; x <= cols; x++) { run += lv[row + Math.floor((x - 1) / block)]; sums[y * w + x] = sums[(y - 1) * w + x] + run; } }" -
    "const out = new Uint8Array(cols * rows); let at = 0;" -
    "for (let y = 0; y < rows; y++) { const y0 = Math.max(0, y - block), y1 = Math.min(rows, y + block + 1);" -
    "  for (let x = 0; x < cols; x++) { const x0 = Math.max(0, x - block), x1 = Math.min(cols, x + block + 1);" -
    "    const total = sums[y1 * w + x1] - sums[y0 * w + x1] - sums[y1 * w + x0] + sums[y0 * w + x0];" -
    "    const bg = Math.max(1, Math.floor(total / ((y1 - y0) * (x1 - x0))));" -
    "    out[at] = Math.min(255, Math.floor((g[at] * 255) / bg)); at++; } }" -
    "return out;")
  fn~histogram = F~new("G", -
    "const un = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));" -
    "const g = un(G);" -
    "const h = new Array(256).fill(0); for (let i = 0; i < g.length; i++) h[g[i]]++; return h.join(' ');")
  fn~cropBox = F~new("G", "p", -
    "const un = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));" -
    "const g = un(G);" -
    "const [cols, rows, t, pc] = p.split(' ').map(Number);" -
    "const dark = (x1, y1, x2, y2) => { let d = 0, n = 0; for (let y = y1; y <= y2; y++) for (let x = x1; x <= x2; x++) { n++; if (g[y * cols + x] < t) d++; } return d * 100 >= n * pc; };" -
    "let x1 = 0, y1 = 0, x2 = cols - 1, y2 = rows - 1;" -
    "while (y1 < y2 && dark(x1, y1, x2, y1)) y1++;" -
    "while (y2 > y1 && dark(x1, y2, x2, y2)) y2--;" -
    "while (x1 < x2 && dark(x1, y1, x1, y2)) x1++;" -
    "while (x2 > x1 && dark(x2, y1, x2, y2)) x2--;" -
    "return [x1, y1, x2, y2].join(' ');")
  fn~inkMask = F~new("G", "p", -
    "const un = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));" -
    "const g = un(G);" -
    "const [cols, x1, y1, x2, y2, t] = p.split(' ').map(Number); const w = x2 - x1 + 3, h = y2 - y1 + 3;" -
    "const out = new Uint8Array(w * h);" -
    "for (let y = y1; y <= y2; y++) for (let x = x1; x <= x2; x++) if (g[y * cols + x] < t) out[(y - y1 + 1) * w + (x - x1 + 1)] = 1;" -
    "return out;")
  fn~solid = F~new("K", "p", -
    "const un = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));" -
    "const k = un(K);" -
    "const [w, h] = p.split(' ').map(Number); const out = new Uint8Array(w * h);" -
    "for (let y = 4; y <= h - 5; y++) for (let x = 4; x <= w - 5; x++) { const i = y * w + x;" -
    "  if (k[i] && k[i - 3] && k[i + 3] && k[i - 3 * w] && k[i + 3 * w] && k[i - 2 * w - 2] && k[i - 2 * w + 2] && k[i + 2 * w - 2] && k[i + 2 * w + 2]) out[i] = 1; }" -
    "return out;")
  fn~thin = F~new("K", "p", -
    "const un = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));" -
    "const [w, h] = p.split(' ').map(Number); const g = un(K); let passes = 0;" -
    "for (;;) { passes++; let removed = 0;" -
    "  for (let sub = 1; sub <= 2; sub++) { const gone = [];" -
    "    for (let i = 0; i < g.length; i++) { if (!g[i]) continue;" -
    "      const p2 = g[i - w], p3 = g[i - w + 1], p4 = g[i + 1], p5 = g[i + w + 1], p6 = g[i + w], p7 = g[i + w - 1], p8 = g[i - 1], p9 = g[i - w - 1];" -
    "      const b = p2 + p3 + p4 + p5 + p6 + p7 + p8 + p9; if (b < 2 || b > 6) continue;" -
    "      const a = (p2 < p3) + (p3 < p4) + (p4 < p5) + (p5 < p6) + (p6 < p7) + (p7 < p8) + (p8 < p9) + (p9 < p2); if (a !== 1) continue;" -
    "      if (sub === 1) { if (p2 * p4 * p6 || p4 * p6 * p8) continue; } else { if (p2 * p4 * p8 || p2 * p6 * p8) continue; }" -
    "      gone.push(i); }" -
    "    for (const i of gone) g[i] = 0; removed += gone.length; }" -
    "  if (removed === 0) break; }" -
    "return [g, passes];")
::method selfTest                  -- the kernels run here and give what ooRexx gives on a small case
  ink = "00"x~copies(128)                                 -- 16 x 8 cells, a solid block of 5 x 3 in it
  ink = ink~overlay("0101010101"x, 3 * 16 + 4)~overlay("0101010101"x, 4 * 16 + 4)~overlay("0101010101"x, 5 * 16 + 4)
  return self~thin(ink, 16, 8) == .RexxKernels~new~thin(ink, 16, 8)
::method bytes private             -- a Rexx byte string for the kernels: Base64, decoded there
  use strict arg text              -- (js.cls's .js~bytes stops at the first byte "00"x, ooRexx/WASM 0.2.5)
  return text~encodeBase64
::method sample
  expose fn
  use strict arg image, ix, iy, iw, ih, cols, rows, sub = 1
  d = image~layout
  p = d~offset d~rowSize d~step (d~bottomUp == 1) d~width d~height ix iy iw ih cols rows d~order sub
  return fn~sample~call(.nil, self~bytes(d~bytes), self~bytes(d~palette), p)~js.byteString
::method paper
  expose fn
  use strict arg greys, cols, rows, block, percent, threshold
  return fn~paper~call(.nil, self~bytes(greys), cols rows block percent threshold)~js.byteString
::method grow
  expose fn
  use strict arg ink, w, h
  return fn~grow~call(.nil, self~bytes(ink), w h)~js.byteString
::method decode
  expose fn
  use strict arg bytes, maxWidth, maxHeight
  signal on syntax
  return fn~decode~call(.nil, self~bytes(bytes), maxWidth maxHeight)~await~js.byteString
syntax:
  return "error:" condition("O")~message
::method flatten
  expose fn
  use strict arg greys, cols, rows, block, levels
  return fn~flatten~call(.nil, self~bytes(greys), self~bytes(levels), cols rows block)~js.byteString
::method histogram
  expose fn
  use strict arg greys
  return fn~histogram~call(.nil, self~bytes(greys))~makeArray(" ")
::method cropBox
  expose fn
  use strict arg greys, cols, rows, threshold, percent
  return fn~cropBox~call(.nil, self~bytes(greys), cols rows threshold percent)
::method inkMask
  expose fn
  use strict arg greys, cols, x1, y1, x2, y2, threshold
  return fn~inkMask~call(.nil, self~bytes(greys), cols x1 y1 x2 y2 threshold)~js.byteString
::method solid
  expose fn
  use strict arg ink, w, h
  return fn~solid~call(.nil, self~bytes(ink), w h)~js.byteString
::method thin
  expose fn passes
  use strict arg ink, w, h
  r = fn~thin~call(.nil, self~bytes(ink), w h)
  passes = r[2]
  return r[1]~js.byteString


::class SketchTracer public
/* Turns a picture of a line drawing into pencil strokes on a sketch layer.
   1. A coarse look finds the drawing: edge rows and columns that are 85% dark
      (a letterbox) are cut off.  It also says whether the picture is a photo of
      paper: the paper's grey (its 90th percentile in each block) varies by more
      than PHOTO_SPREAD between its 10th and 90th percentile blocks (shadow,
      uneven light), or the paper's median grey is under PHOTO_PAPER (paper
      seen by a camera, not white).
   2. The drawing is sampled onto a grid at the document's scale (one cell per
      STEP pixels of the document), fitted and centred; its last dark edge rows
      are cut off too.  Each cell is the darkest of 2 x 2 points, so a line
      thinner than a cell is not missed.
   3. Ink is what is darker than Otsu's threshold of the grid's greys.  In a
      photo the greys are first divided by the paper's own grey around them
      (flattened), and ink is what is darker than the paper's median by five
      times its median deviation (24 at least): a pencil sketch has too little
      ink for Otsu's two classes.
   4. The ink is thinned to a skeleton one cell wide (Zhang and Suen, 1984).
   5. The skeleton is walked into lines between its ends and junctions; spurs
      are dropped; each line is simplified (Ramer, Douglas and Peucker) and
      becomes one stroke.
   6. Areas of solid ink (seven cells across or more) are hatched at 45 degrees.
   7. In a photo, the paper's edge and the shadow beside it trace as lines
      along the picture's side.  Where the lines lying wholly in a side's outer
      EDGE_BAND percent together run along EDGE_COVER percent of that side or
      more, they are left out, with the hatching there.  Lines that merely
      reach a side are kept: they do not run along it.
   The raster work (sampling, histogram, crop, ink mask, solid areas, thinning)
   is done by .PaintKernels~best: JavaScript where the platform has it, else
   ooRexx; both give the same bytes.  The strokes are ordinary StrokeCommands
   with the Pencil medium in the picture's own ink colour: the record needs no
   picture afterwards. */
::constant module_version "0.5.0"
::constant module_lastChanged "2026-12-31"
::constant STEP 2
::constant PHOTO_SPREAD 16
::constant PHOTO_PAPER 200
::constant EDGE_BAND 8
::constant EDGE_COVER 50
::attribute photo get              -- after trace: whether the picture was taken as a photo of paper
::attribute area get               -- after trace: "x y w h", where in the document the drawing was placed
::attribute log                    -- an object with say(text): progress, one line a stage; .nil for none
::attribute kernels                -- the PaintKernels used; .PaintKernels~best unless set
::attribute lines get              -- after trace: lines found
::attribute hatches get            -- after trace: hatching strokes
::method init
  expose log lines hatches kernels photo area
  log = .nil
  photo = .false
  area = "0 0 0 0"
  lines = 0
  hatches = 0
  kernels = .PaintKernels~best
::method note
  expose log
  use strict arg text
  if log \== .nil then log~say(text)
::method trace                     -- the picture as strokes on a new sketch layer of doc: one step of the history
  expose lines hatches kernels photo area
  use strict arg image, doc, name, t0
  numeric digits 12
  step = self~STEP
  k = kernels
  -- a coarse look first: the edges that are almost all dark (a letterbox) are cut off
  cc = min(160, image~width)
  cr = max(1, (cc * image~height / image~width) % 1)
  greys = k~sample(image, 0, 0, image~width, image~height, cc, cr)
  threshold = self~otsu(k~histogram(greys), cc * cr)
  flat = self~flattened(k, greys, cc, cr, 8, threshold)
  photo = flat \== .nil
  if photo then do
    greys = flat
    threshold = self~paperThreshold(k~histogram(greys), cc * cr)
  end
  parse value k~cropBox(greys, cc, cr, threshold, 85) with cx1 cy1 cx2 cy2
  ix = (cx1 * image~width / cc) % 1
  iy = (cy1 * image~height / cr) % 1
  iw = ((cx2 + 1) * image~width / cc) % 1 - ix
  ih = ((cy2 + 1) * image~height / cr) % 1 - iy
  kind = "a drawing"
  if photo then kind = "a photo of paper"
  self~note("Picture" image~width "x" image~height image~format", taken as" kind", drawing found at" ix"," iy "size" iw "x" ih "(kernels:" k~name || ")")
  -- then the drawing alone, fitted to the document
  scale = min(doc~width / iw, doc~height / ih)
  step = max(step, scale)          -- a picture smaller than the document: one cell a pixel (finer cells only make stairs of a diagonal)
  cols = (iw * scale / step) % 1
  rows = (ih * scale / step) % 1
  ox = (doc~width - cols * step) / 2
  oy = (doc~height - rows * step) / 2
  area = (ox % 1) (oy % 1) ((cols * step) % 1) ((rows * step) % 1)
  self~note("Sampling it onto" cols "x" rows "cells of" step~format(, 2) "pixels")
  if photo then do
    greys = k~sample(image, ix, iy, iw, ih, cols, rows, 2)
    flat = self~flattened(k, greys, cols, rows, 16, self~otsu(k~histogram(greys), cols * rows), .false)
    if flat \== .nil then greys = flat
    threshold = self~paperThreshold(k~histogram(greys), cols * rows)
  end
  else do
    greys = k~sample(image, ix, iy, iw, ih, cols, rows, 2)
    threshold = self~otsu(k~histogram(greys), cols * rows)
  end
  parse value k~cropBox(greys, cols, rows, threshold, 85) with cx1 cy1 cx2 cy2   -- the letterbox's last rows, at this scale
  self~note("Ink is darker than" threshold"; cells" cx1 cy1 "to" cx2 cy2)
  ink = k~inkMask(greys, cols, cx1, cy1, cx2, cy2, threshold)   -- with an empty border of one cell all round
  w = cx2 - cx1 + 3
  h = cy2 - cy1 + 3
  one = "01"x
  n = ink~countStr(one)
  if n == 0 then do
    self~note("No ink found")
    return .array~new
  end
  -- the ink's colour, from every seventh cell of ink
  sr = 0
  sg = 0
  sb = 0
  sv = 0
  m = 0
  at = 0
  do c = 1 to n
    at = ink~pos(one, at + 1)
    if c // 7 \= 1 then iterate
    q = at - 1
    x = q // w - 1 + cx1
    y = q % w - 1 + cy1
    parse value image~rgb(ix + ((2 * x + 1) * iw) % (2 * cols), iy + ((2 * y + 1) * ih) % (2 * rows)) with r g b
    v = greys~substr(y * cols + x + 1, 1)~c2d              -- the ink's grey as sampled (darkest point; flattened in a photo)
    sv = sv + v
    if photo then do
      r = v
      g = v
      b = v
    end
    sr = sr + r
    sg = sg + g
    sb = sb + b
    m = m + 1
  end
  colour = .PaintColour~new(sr / m, sg / m, sb / m)
  if \photo then do                                        -- the ink found, twice as far from white as it is (a guide must read), same hue
    grey = (sr * 30 + sg * 59 + sb * 11) / (100 * m)
    f = max(40, 2 * min(grey, sv / m) - 255) / max(1, grey)
    if f < 1 then colour = .PaintColour~new(sr / m * f, sg / m * f, sb / m * f)
  end
  if photo then do                                         -- the camera makes pencil faint: twice as far from the paper, graphite grey
    v = max(40, 2 * sg / m - 255)
    colour = .PaintColour~new(v, v, min(255, v + 4))
  end
  self~note(n "cells of ink, colour" colour~makeString)
  solid = k~solid(ink, w, h)
  ink = k~grow(ink, w, h)                                  -- bridge the gaps of a faint line before thinning
  skeleton = k~thin(ink, w, h)
  self~note("Thinned in" k~passes "passes to" skeleton~countStr(one) "cells")
  paths = self~walk(skeleton, w, h)
  self~note(paths~items "lines in the skeleton")
  -- the layer and the strokes
  keep = doc~active
  doc~addLayer(name, "SKETCH")
  layer = doc~activeLayer
  doc~active = keep
  pairs = .array~new
  seed = 31000
  t = t0
  bx = ox + (cx1 - 1) * step + step / 2                    -- document x of the grid's column 0 (the border)
  by = oy + (cy1 - 1) * step + step / 2
  lines = 0
  found = .array~new
  do p over paths
    pts = self~simplify(p, w, 0.8)
    if pts~items >= 2 then found~append(pts)
  end
  fill = self~hatch(solid, w, h)
  if photo then do                                         -- the paper's edge, not the drawing
    sides = self~edgeSides(found, w, h)
    if sides \== "" then do
      before = found~items + fill~items
      found = self~within(found, sides, w, h)
      fill = self~within(fill, sides, w, h)
      self~note(before - found~items - fill~items "strokes along the picture's edge left out (sides:" sides~strip || ")")
    end
  end
  do pts over found
    seed = seed + 1
    pairs~append(.array~of(layer, self~stroke(pts, w, bx, by, step, colour, seed, t)))
    lines = lines + 1
    t = t + 50
  end
  hatches = 0
  do p over fill
    seed = seed + 1
    pairs~append(.array~of(layer, self~stroke(p, w, bx, by, step, colour, seed, t)))
    hatches = hatches + 1
    t = t + 50
  end
  self~note(lines "lines and" hatches "hatching strokes on layer" name)
  if pairs~items > 0 then doc~record(pairs)
  return pairs
::method edgeSides private         -- which sides of the grid have lines running along them: any of L R T B
  use strict arg paths, w, h
  sides = ""
  do side over .array~of("L", "R", "T", "B")
    if side == "L" | side == "R" then len = h
    else len = w
    covered = .set~new                                     -- the places along the side that its strip's lines cover
    do pts over paths
      if \self~inStrip(pts, side, w, h) then iterate
      lo = len
      hi = 0
      do q over pts
        if side == "L" | side == "R" then v = (q - 1) % w
        else v = (q - 1) // w
        lo = min(lo, v)
        hi = max(hi, v)
      end
      do v = lo to hi
        covered~put(v)
      end
    end
    if covered~items * 100 >= len * self~EDGE_COVER then sides = sides side
  end
  return sides
::method inStrip private           -- whether every point of a stroke lies in the outer strip of that side
  use strict arg pts, side, w, h
  do q over pts
    x = (q - 1) // w
    y = (q - 1) % w
    select case side
      when "L" then if x > w * self~EDGE_BAND % 100 then return .false
      when "R" then if w - 1 - x > w * self~EDGE_BAND % 100 then return .false
      when "T" then if y > h * self~EDGE_BAND % 100 then return .false
      otherwise if h - 1 - y > h * self~EDGE_BAND % 100 then return .false
    end
  end
  return .true
::method within private            -- the strokes that are not in any of those sides' strips
  use strict arg paths, sides, w, h
  keep = .array~new
  do pts over paths
    inside = .false
    do side over sides~makeArray(" ")
      if side \== "" then if self~inStrip(pts, side, w, h) then inside = .true
    end
    if \inside then keep~append(pts)
  end
  return keep
::method stroke                    -- a pencil stroke through grid cells, drawn at a steady pace
  use strict arg cells, w, bx, by, step, colour, seed, t0
  cmd = .StrokeCommand~new("Round", 12, "Pencil", "KM", colour, seed, .false, t0)
  dt = 0
  px = .nil
  py = .nil
  do i over cells
    x = bx + ((i - 1) // w) * step
    y = by + ((i - 1) % w) * step
    if px \== .nil then dt = dt + max(1, paintSqrt((x - px) ** 2 + (y - py) ** 2) / 0.05)   -- slowly: a firm line, no flick past its end
    cmd~points~append(x~format(, 1) y~format(, 1) dt~format(, 0))
    px = x
    py = y
  end
  return cmd
::method flattened                 -- greys divided by the paper's grey around them; .nil if no paper is found, or, with test, if the paper is even and white
  use strict arg k, greys, cols, rows, block, threshold, test = .true
  levels = k~paper(greys, cols, rows, block, 90, threshold)
  bc = (cols + block - 1) % block
  br = (rows + block - 1) % block
  count. = 0
  n = 0
  do i = 1 to levels~length
    v = levels~substr(i, 1)~c2d
    if v == 0 then iterate
    count.v = count.v + 1
    n = n + 1
  end
  if n == 0 then return .nil
  if test then do
    p10 = self~nth(count., (n - 1) * 10 % 100)
    p50 = self~nth(count., (n - 1) * 50 % 100)
    p90 = self~nth(count., (n - 1) * 90 % 100)
    if p90 - p10 <= self~PHOTO_SPREAD & p50 >= self~PHOTO_PAPER then return .nil
  end
  -- blocks with no paper (all ink, or a dark edge) take their neighbours' level, ring by ring
  lv = .array~new(bc * br)
  do i = 1 to bc * br
    lv[i] = levels~substr(i, 1)~c2d
  end
  do forever
    next = lv~copy
    empty = 0
    do i = 1 to bc * br
      if lv[i] > 0 then iterate
      x = (i - 1) // bc
      y = (i - 1) % bc
      sum = 0
      n = 0
      if x > 0 then if lv[i - 1] > 0 then do; sum = sum + lv[i - 1]; n = n + 1; end
      if x < bc - 1 then if lv[i + 1] > 0 then do; sum = sum + lv[i + 1]; n = n + 1; end
      if y > 0 then if lv[i - bc] > 0 then do; sum = sum + lv[i - bc]; n = n + 1; end
      if y < br - 1 then if lv[i + bc] > 0 then do; sum = sum + lv[i + bc]; n = n + 1; end
      if n > 0 then next[i] = sum % n
      else empty = empty + 1
    end
    lv = next
    if empty == 0 then leave
  end
  filled = .mutableBuffer~new(, bc * br)
  do i = 1 to bc * br
    filled~append(lv[i]~d2c)
  end
  return k~flatten(greys, cols, rows, block, filled~string)
::method nth private               -- the grey at place want (from 0, ascending) of the counts in a stem
  use strict arg count., want
  seen = 0
  do v = 1 to 255
    seen = seen + count.v
    if seen > want then return v
  end
  return 255
::method paperThreshold            -- for flattened greys: the median less five median deviations, 24 at least
  use strict arg hist, total
  numeric digits 16
  seen = 0
  do median = 0 to 255
    seen = seen + hist[median + 1]
    if seen * 2 >= total then leave
  end
  dev = .array~new(256)
  do d = 1 to 256
    dev[d] = 0
  end
  do v = 0 to 255
    d = abs(v - median)
    dev[d + 1] = dev[d + 1] + hist[v + 1]
  end
  seen = 0
  do mad = 0 to 255
    seen = seen + dev[mad + 1]
    if seen * 2 >= total then leave
  end
  return max(1, median - max(24, 5 * mad))
::method otsu                      -- the grey that best splits the histogram in two
  use strict arg hist, total
  numeric digits 16
  sum = 0
  do v = 0 to 255
    sum = sum + v * hist[v + 1]
  end
  sumB = 0
  wB = 0
  best = 0
  threshold = 128
  do v = 0 to 255
    wB = wB + hist[v + 1]
    if wB == 0 then iterate
    wF = total - wB
    if wF == 0 then leave
    sumB = sumB + v * hist[v + 1]
    mB = sumB / wB
    mF = (sum - sumB) / wF
    between = wB * wF * (mB - mF) * (mB - mF)
    if between > best then do
      best = between
      threshold = v + 1
    end
  end
  return threshold
::method neighbours                -- the skeleton cells around i, sides first
  use strict arg skel, w, i
  out = .array~new
  one = "01"x
  do d over .array~of(-w, 1, w, -1, -w + 1, w + 1, w - 1, -w - 1)
    if skel~substr(i + d, 1) == one then out~append(i + d)
  end
  return out
::method walk                      -- the skeleton (bytes, one a cell) as lines: each from an end or a junction to the next
  use strict arg skel, w, h
  skel = self~unstair(skel, w)
  degree = .table~new
  cells = .array~new
  one = "01"x
  at = skel~pos(one)
  do while at > 0
    cells~append(at)
    degree[at] = self~neighbours(skel, w, at)~items
    at = skel~pos(one, at + 1)
  end
  seen = .set~new                                        -- cells of degree 2 already in a line
  paths = .array~new
  do i over cells                                        -- lines that start at an end or a junction
    if degree[i] == 2 then iterate
    do j over self~neighbours(skel, w, i)
      if degree[j] == 2 then if seen~hasIndex(j) then iterate
      path = self~follow(skel, w, degree, seen, i, j)
      if path~items < 3 then iterate
      first = degree[path[1]]
      last = degree[path[path~items]]
      if path~items <= 5 then if (first == 1 & last >= 3) | (first >= 3 & last == 1) then iterate   -- a spur the thinning left
      paths~append(path)
    end
  end
  do i over cells                                        -- what is left is closed loops
    if degree[i] \= 2 then iterate
    if seen~hasIndex(i) then iterate
    seen~put(i)
    nb = self~neighbours(skel, w, i)
    path = self~follow(skel, w, degree, seen, i, nb[1])
    if path~items >= 3 then paths~append(path)
  end
  return paths
::method unstair                   -- the skeleton without the cells its neighbours do not need: no stair step reads as a junction
/* Thinning leaves a diagonal as a staircase: at each step one cell touches
   both the cell before it and the two after it, so it counts three
   neighbours and the walk would cut the line there.  A cell with two or more
   neighbours that touch one another without it (one group, eight ways) is
   taken away, in raster order: what it joined stays joined, so no line is
   broken; ends (one neighbour) and the middle of a line (two neighbours apart)
   stay. */
  use strict arg skel, w
  one = "01"x
  zero = "00"x
  out = .mutableBuffer~new(skel)
  dxs = .array~of(-1, 0, 1, -1, 1, -1, 0, 1)
  dys = .array~of(-1, -1, -1, 0, 0, 1, 1, 1)
  at = skel~pos(one)
  do while at > 0
    nx = .array~new
    ny = .array~new
    do k = 1 to 8
      if out~substr(at + dys[k] * w + dxs[k], 1) == one then do
        nx~append(dxs[k])
        ny~append(dys[k])
      end
    end
    n = nx~items
    if n >= 2 then do
      group = .array~new(n)                               -- the neighbours reached from the first, eight ways
      group[1] = 1
      reached = 1
      grew = 1
      do while grew
        grew = 0
        do i = 1 to n
          if group[i] \== 1 then iterate
          do j = 1 to n
            if group[j] == 1 then iterate
            if abs(nx[i] - nx[j]) <= 1 then if abs(ny[i] - ny[j]) <= 1 then do
              group[j] = 1
              reached = reached + 1
              grew = 1
            end
          end
        end
      end
      if reached == n then out~overlay(zero, at)
    end
    at = skel~pos(one, at + 1)
  end
  return out~string
::method follow                    -- from a through b along cells of degree 2, to an end, a junction or a cell already taken
  use strict arg skel, w, degree, seen, a, b
  path = .array~of(a, b)
  if degree[b] \= 2 then return path
  seen~put(b)
  prev = a
  cur = b
  do forever
    next = 0
    do n over self~neighbours(skel, w, cur)
      if n == prev then iterate
      if degree[n] == 2 then if seen~hasIndex(n) then iterate
      next = n
      leave
    end
    if next == 0 then leave
    path~append(next)
    if degree[next] \= 2 then leave
    seen~put(next)
    prev = cur
    cur = next
  end
  return path
::method simplify                  -- Ramer-Douglas-Peucker on a line of cells, tolerance eps cells
  use strict arg path, w, eps
  n = path~items
  if n <= 2 then return path
  keep = .array~new(n)
  keep[1] = 1
  keep[n] = 1
  todo = .queue~new
  todo~queue(1 n)
  do while todo~items > 0
    parse value todo~pull with a b
    if b - a < 2 then iterate
    ax = (path[a] - 1) // w
    ay = (path[a] - 1) % w
    bx = (path[b] - 1) // w
    by = (path[b] - 1) % w
    dx = bx - ax
    dy = by - ay
    len = paintSqrt(dx * dx + dy * dy)
    far = 0
    at = 0
    do k = a + 1 to b - 1
      px = (path[k] - 1) // w
      py = (path[k] - 1) % w
      if len == 0 then d = paintSqrt((px - ax) ** 2 + (py - ay) ** 2)
      else d = abs(dy * px - dx * py + bx * ay - by * ax) / len
      if d > far then do
        far = d
        at = k
      end
    end
    if far > eps then do
      keep[at] = 1
      todo~queue(a at)
      todo~queue(at b)
    end
  end
  out = .array~new
  do k = 1 to n
    if keep[k] == 1 then out~append(path[k])
  end
  return out
::method hatch                     -- 45-degree hatching over the solid cells (bytes), every third diagonal
  use strict arg solid, w, h
  out = .array~new
  one = "01"x
  do d = 0 to w + h - 2 by 3                             -- cells with x + y = d
    run = .array~new
    do x = max(0, d - h + 1) to min(w - 1, d)
      i = (d - x) * w + x + 1
      if solid~substr(i, 1) == one then run~append(i)
      else do
        if run~items >= 3 then out~append(.array~of(run[1], run[run~items]))
        run = .array~new
      end
    end
    if run~items >= 3 then out~append(.array~of(run[1], run[run~items]))
  end
  return out


/* ======================================================================
   The demo picture: made from commands alone, as a program would
   ====================================================================== */
::class PaintDemo public
::constant module_version "0.2.0"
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
  t = t + 300
  -- a sepia sketch over it all: the next tree and a cottage, still to be painted
  k = doc~firstSketch
  if k == 0 then do
    keep = doc~active
    doc~addLayer("Sketch", "SKETCH")
    k = doc~firstSketch
    doc~active = keep
  end
  sketch = doc~layer(k)
  lines = .array~new
  lines~append("0.78 0.93 0.785 0.72 0.78 0.58")                                       -- the trunk
  lines~append("0.70 0.60 0.74 0.50 0.79 0.46 0.85 0.49 0.88 0.57 0.84 0.63 0.76 0.64 0.70 0.60")   -- the crown
  lines~append("0.55 0.80 0.55 0.68 0.62 0.62 0.69 0.68 0.69 0.80 0.55 0.80")           -- the cottage
  lines~append("0.60 0.80 0.60 0.74 0.63 0.74 0.63 0.80")                                -- its door
  lines~append("0.02 0.47 0.98 0.47")                                                    -- the horizon
  n = 0
  do path over lines
    n = n + 1
    self~add(doc, sketch, "Round", 4, "Pencil", "KM", pig~Sepia, seed + 30 + n, .false, t, path, 0.4)
    t = t + 200
  end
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
