/* ooShapes.cls for ooRexx/WASM: .Point, .Size and .Rect in Rexx.
 * On Windows these classes are native (the ooShapes library); ooDialog.cls
 * requires them.  Architecture: Tom Dyer.  Code: Claude (Fable 5.2); the Size comparisons
 * and equateTo (v0.34.0): Claude (Opus 5.5).
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * This program and the accompanying materials are made available under the terms of the
 * Common Public License v1.0, which accompanies this distribution (file LICENSE), the
 * licence of ooDialog itself. A copy is also at https://www.oorexx.org/license.html */

::class 'Point' public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-11-14"
::attribute x unguarded
::attribute y unguarded
::method init
  expose x y
  use strict arg x = 0, y = (x)
::method copy unguarded
  expose x y
  return .Point~new(x, y)
::method "+" unguarded
  expose x y
  use strict arg other
  if other~isA(.Size) then return .Point~new(x + other~width, y + other~height)
  return .Point~new(x + other~x, y + other~y)
::method "-" unguarded
  expose x y
  use strict arg other
  if other~isA(.Size) then return .Point~new(x - other~width, y - other~height)
  return .Point~new(x - other~x, y - other~y)
::method incr unguarded
  expose x y
  use strict arg dx = 1, dy = (dx)
  x = x + dx
  y = y + dy
::method decr unguarded
  expose x y
  use strict arg dx = 1, dy = (dx)
  x = x - dx
  y = y - dy
::method inRect unguarded
  expose x y
  use strict arg r
  if x < r~left then return .false
  if x >= r~right then return .false
  if y < r~top then return .false
  if y >= r~bottom then return .false
  return .true
::method string unguarded
  expose x y
  return "a Point (" || x || "," y || ")"

::class 'Size' public
::method module_version class
  return "0.2.0"
::method module_lastChanged class
  return "2026-11-14"
::attribute width unguarded
::attribute height unguarded
::method init
  expose width height
  use strict arg width = 0, height = (width)
::method copy unguarded
  expose width height
  return .Size~new(width, height)
/* The comparisons and equateTo of upstream's native Size (ooDialog 4.2.2, size_compare and
   size_equateTo in oodUtilities.cpp; in ooRexx 5 the class is in the ooShapes library):
   = \= < <= > >= compare the areas (width * height); == << <<= >> >>= compare both
   sides, each must hold; \== is true only when both sides differ, as upstream's.
   Against an object that is not a Size (.nil, say) the answer is that of Object: = and ==
   are false, \= and \== true, the rest false.  Upstream's native class raised an error
   there; the port's own code and programs compare a Size with .nil.  equateTo still
   raises an error for an argument that is not a Size. */
::method "=" unguarded
  expose width height
  use strict arg other
  if \other~isA(.Size) then return .false
  return (width * height) = (other~width * other~height)
::method "\=" unguarded
  expose width height
  use strict arg other
  if \other~isA(.Size) then return .true
  return (width * height) \= (other~width * other~height)
::method "<" unguarded
  expose width height
  use strict arg other
  if \other~isA(.Size) then return .false
  return (width * height) < (other~width * other~height)
::method "<=" unguarded
  expose width height
  use strict arg other
  if \other~isA(.Size) then return .false
  return (width * height) <= (other~width * other~height)
::method ">" unguarded
  expose width height
  use strict arg other
  if \other~isA(.Size) then return .false
  return (width * height) > (other~width * other~height)
::method ">=" unguarded
  expose width height
  use strict arg other
  if \other~isA(.Size) then return .false
  return (width * height) >= (other~width * other~height)
::method "==" unguarded
  expose width height
  use strict arg other
  if \other~isA(.Size) then return .false
  return (width = other~width) & (height = other~height)
::method "\==" unguarded
  expose width height
  use strict arg other
  if \other~isA(.Size) then return .true
  return (width \= other~width) & (height \= other~height)
::method "<<" unguarded
  expose width height
  use strict arg other
  if \other~isA(.Size) then return .false
  return (width < other~width) & (height < other~height)
::method "<<=" unguarded
  expose width height
  use strict arg other
  if \other~isA(.Size) then return .false
  return (width <= other~width) & (height <= other~height)
::method ">>" unguarded
  expose width height
  use strict arg other
  if \other~isA(.Size) then return .false
  return (width > other~width) & (height > other~height)
::method ">>=" unguarded
  expose width height
  use strict arg other
  if \other~isA(.Size) then return .false
  return (width >= other~width) & (height >= other~height)
::method equateTo unguarded         -- the width and height of another Size
  expose width height
  use strict arg other
  other = self~sizeArg(other)
  width = other~width
  height = other~height
  return .true
::method sizeArg unguarded private
  use arg other
  if \other~isA(.Size) then raise syntax 88.914 array(1, "Size")
  return other
::method string unguarded
  expose width height
  return "a Size (" || width || "," height || ")"

::class 'Rect' public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-11-14"
::attribute left unguarded
::attribute top unguarded
::attribute right unguarded
::attribute bottom unguarded
::method init
  expose left top right bottom
  use strict arg left = 0, top = (left), right = (left), bottom = (left)
::method copy unguarded
  expose left top right bottom
  return .Rect~new(left, top, right, bottom)
::method string unguarded
  expose left top right bottom
  return "a Rect (" || left || "," top || "," right || "," bottom || ")"
