/* t55: files dropped on ooPaint's window (connectDropFiles, port v0.38.0): a
   picture is traced onto a sketch layer; an ooPaint picture saved earlier is
   opened, with its sketch; a file of another kind is named in the status line.
   The steps make the picture in the page (a 24-bit BMP of a house, drawn by
   the steps) and take the saved picture back from the delivery panel.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).  Run with --tree demos/oopaint.
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
call "ooPaint.rex"
say "ooPaint ended"
