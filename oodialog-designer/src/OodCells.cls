/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer. All rights reserved.                          */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*                                                                            */
/* Redistribution and use in source and binary forms, with or                 */
/* without modification, are permitted provided that the following            */
/* conditions are met:                                                        */
/*                                                                            */
/* Redistributions of source code must retain the above copyright             */
/* notice, this list of conditions and the following disclaimer.              */
/* Redistributions in binary form must reproduce the above copyright          */
/* notice, this list of conditions and the following disclaimer in            */
/* the documentation and/or other materials provided with the distribution.   */
/*                                                                            */
/* Neither the name of Tom Dyer nor the names of the contributors             */
/* may be used to endorse or promote products derived from this               */
/* software without specific prior written permission.                        */
/*                                                                            */
/* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS        */
/* "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT          */
/* LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS          */
/* FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT   */
/* OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,      */
/* SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED   */
/* TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,        */
/* OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY     */
/* OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING    */
/* NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS         */
/* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.               */
/*                                                                            */

/* OodCells.cls -- (v0.109) bytes, characters and cells of a line.  The editor's texts and places are
   bytes; a character of a UTF-8 text is up to four of them, and it fills one cell of the screen,
   two (Chinese, Japanese, Korean, pictures) or none (an accent put over the one before).
     oodIsAscii(t)                          -- then a byte is a character is a cell
     oodCell(t, col)                        -- the cell where the character at byte col begins (behind the end: on from there)
     oodColAt(t, cell)                      -- the byte where the character in that cell begins
     oodCharStart(t, col)                   -- col, or the begin of the character that col is inside of
     oodCharNext(t, col)                    -- where the character at col ends, and the next one begins
     oodCharCount(t);  oodCellSub(t, cell, width);  oodPieces(t, col, len)
   A byte that is no UTF-8 (a Latin 1 text) is a character of one cell.
   Design: docs/EDITOR.md ("Characters").  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

::routine oodIsAscii public
  use strict arg t
  return t~verify(.OodCells~ASCII) = 0
::class OodCells
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-02"
::constant ASCII (xrange("00"x, "7f"x))
::constant ON (xrange("80"x, "bf"x))      -- the second to fourth byte of a character
::routine charLength                      -- bytes of the character at i
  use strict arg t, i
  c = t~subchar(i)
  if c << "c2"x | c >> "f4"x then return 1
  n = 2; if c >>= "e0"x then n = 3; if c >>= "f0"x then n = 4
  s = t~substr(i + 1, n - 1, "00"x)
  if s~verify(.OodCells~ON) > 0 then return 1
  return n
::routine cellsOf                         -- cells of the character at i, n bytes long
  use strict arg t, i, n
  if n < 2 then return 1
  if n = 2 then do
    c = t~substr(i, 2)
    if c >>= "cc80"x & c <<= "cdaf"x then return 0
    return 1
  end
  c = t~substr(i, n)
  if n = 4 then do
    if (c >>= "f09f8c80"x & c <<= "f09f999f"x) | (c >>= "f09f9a80"x & c <<= "f09f9bbf"x) | (c >>= "f09fa480"x & c <<= "f09fabbf"x) | c >>= "f0a08080"x then return 2
    return 1
  end
  if (c >>= "e2808b"x & c <<= "e2808f"x) | (c >>= "e28390"x & c <<= "e283bf"x) | (c >>= "efb880"x & c <<= "efb88f"x) | c == "efbbbf"x then return 0
  if (c >>= "e18480"x & c <<= "e1859f"x) | (c >>= "e2ba80"x & c <<= "e380be"x) | (c >>= "e38181"x & c <<= "ea9387"x) | (c >>= "eab080"x & c <<= "ed9ea3"x) then return 2
  if (c >>= "efa480"x & c <<= "efabbf"x) | (c >>= "efb8b0"x & c <<= "efb9af"x) | (c >>= "efbc81"x & c <<= "efbda0"x) | (c >>= "efbfa0"x & c <<= "efbfa6"x) then return 2
  return 1
::routine oodCell public
  use strict arg t, col
  i = t~verify(.OodCells~ASCII); if i = 0 | col <= i then return col
  cell = i; n = t~length
  do while i < col & i <= n
    k = charLength(t, i)
    if i + k > col then return cell       -- (inside of it)
    cell += cellsOf(t, i, k); i += k
  end
  return cell + max(0, col - i)
::routine oodColAt public
  use strict arg t, cell
  i = t~verify(.OodCells~ASCII); if i = 0 | cell <= i then return cell
  at = i; n = t~length
  do while i <= n
    k = charLength(t, i); w = cellsOf(t, i, k)
    if at + w > cell then return i
    at += w; i += k
  end
  return i + cell - at
::routine oodCharStart public
  use strict arg t, col
  if col > t~length | col < 2 then return col
  if t~subchar(col)~verify(.OodCells~ON) > 0 then return col
  do i = col - 1 to max(1, col - 3) by -1
    if t~subchar(i)~verify(.OodCells~ON) = 0 then iterate
    if i + charLength(t, i) > col then return i
    leave
  end
  return col
::routine oodCharNext public
  use strict arg t, col
  if col > t~length then return col + 1
  return col + charLength(t, col)
::routine oodCharCount public
  use strict arg t
  if oodIsAscii(t) then return t~length
  n = 0; i = 1
  do while i <= t~length; i += charLength(t, i); n += 1; end
  return n
::routine oodCellSub public               -- what stands in these cells, blanks to the width
  use strict arg t, cell, width
  if oodIsAscii(t) then return t~substr(cell, width)
  a = oodColAt(t, cell); b = oodColAt(t, cell + width)
  s = t~substr(a, max(0, b - a))
  return s || " "~copies(max(0, width - oodCell(s, s~length + 1) + 1))
::routine oodPieces public                -- to draw: .array~of(cell, text), each at its own place; what is surely one cell wide goes together
  use strict arg t, col, len
  out = .array~new; end = col + len; i = col; cell = oodCell(t, col); from = i; at = cell
  do while i < end & i <= t~length
    a = t~verify(.OodCells~ASCII, , i); if a = 0 | a > end then a = end
    cell += a - i; i = a; if i >= end | i > t~length then leave
    k = charLength(t, i); w = cellsOf(t, i, k); c = t~substr(i, k)
    if k = 2 & w = 1 & c <<= "d4af"x then do; cell += 1; i += k; iterate; end   -- (Latin, Greek, Cyrillic)
    if w = 0 then do; i += k; iterate; end
    if i > from then out~append(.array~of(at, t~substr(from, i - from)))
    e = i + k                             -- with what is put over it
    do while e < end & e <= t~length; n = charLength(t, e); if n = 1 then leave; if cellsOf(t, e, n) > 0 then leave; e += n; end
    out~append(.array~of(cell, t~substr(i, e - i)))
    cell += w; i = e; from = i; at = cell
  end
  if end > from then out~append(.array~of(at, t~substr(from, end - from)))
  return out
