# Option words: the page and the Qt6 renderer

Made 31 December 2026 by Claude (Sonnet 5.6) for renderer v0.42.0; brought up to v0.43.0 the same day by Claude (Opus 5.6). Architecture: Tom Dyer. Compared: `src/oodialog-web.js` of oodialog-wasm (main, e3dcbab) with `native/oodqt.cpp`.

"Yes" means the code tests the word for that kind of control. It does not mean each row was tried on screen: only the rows marked fixed have a new test (`tests/qt/t60_options`, `t61_leftovers`). Option words that neither side reads are not listed.

90 rows. 6 fixed in v0.42.0 (sorting, case and alignment) and 2 in v0.43.0. None left here. 5 are honoured here and not by the page.

| Control | Option | Page | Qt6 | Note |
|---|---|---|---|---|
| Dialog | NOMENU | yes | yes |  |
| Dialog | CENTER | yes | yes |  |
| Dialog | THICKFRAME | yes | yes |  |
| Any control | GROUP | yes | yes |  |
| Any control | HIDDEN | yes | yes |  |
| Any control | DISABLED | yes | yes |  |
| Any control | NOTAB | yes | yes |  |
| Push button | DEFAULT | yes | yes |  |
| Check box | 3STATE | yes | yes |  |
| Check box | LTEXT | yes | yes |  |
| Radio button | LTEXT | yes | yes |  |
| Static text | CENTER | yes | yes |  |
| Static text | RIGHT | yes | yes |  |
| Static text | BORDER | yes | yes |  |
| Static text | NOTIFY | yes | yes |  |
| Image | CENTERIMAGE | yes | yes |  |
| Image | SUNKEN | yes | yes |  |
| Image | BORDER | yes | yes |  |
| Image | STRETCH | yes | yes |  |
| Frame | WHITE | yes | yes |  |
| Frame | GRAY | yes | yes |  |
| Frame | ETCHED | yes | yes |  |
| Frame | RECT | yes | yes |  |
| Bitmap button | STRETCH | yes | yes |  |
| Bitmap button | FRAME | yes | yes |  |
| Background picture | STRETCH | yes | yes |  |
| Background picture | TILE | yes | yes |  |
| Edit, one line | PASSWORD | yes | yes |  |
| Edit, one line | NUMBER | yes | yes |  |
| Edit, one line | READONLY | yes | yes |  |
| Edit, one line | CENTER | yes | yes |  |
| Edit, one line | RIGHT | yes | yes |  |
| Edit, one line | NOBORDER | yes | yes |  |
| Edit, one line | UPPER | yes | yes |  |
| Edit, one line | LOWER | yes | yes |  |
| Edit, MULTILINE | MULTILINE | yes | yes |  |
| Edit, MULTILINE | HSCROLL | yes | yes |  |
| Edit, MULTILINE | AUTOSCROLLH | yes | yes |  |
| Edit, MULTILINE | NOWANTRETURN | yes | yes |  |
| Edit, MULTILINE | READONLY | yes | yes |  |
| Edit, MULTILINE | NOBORDER | yes | yes |  |
| Edit, MULTILINE | UPPER | yes | yes (fixed) | fixed in v0.42.0 |
| Edit, MULTILINE | LOWER | yes | yes (fixed) | fixed in v0.42.0 |
| Edit, MULTILINE | CENTER | yes | yes (fixed) | fixed in v0.42.0 |
| Edit, MULTILINE | RIGHT | yes | yes (fixed) | fixed in v0.42.0 |
| Edit, MULTILINE | NUMBER | yes | yes (fixed) | fixed in v0.43.0 |
| List box | MULTI | yes | yes |  |
| List box | KEYINPUT | yes | yes |  |
| List box | SORT | yes | yes (fixed) | fixed in v0.42.0: capitals came first |
| Combo box | LIST | yes | yes |  |
| Combo box | SIMPLE | yes | yes |  |
| Combo box | SORT | yes | yes (fixed) | fixed in v0.42.0: added items were not sorted |
| Progress bar | VERTICAL | yes | yes |  |
| List view | SINGLESEL | yes | yes |  |
| List view | EDIT | yes | yes |  |
| List view | REPORT | yes | yes |  |
| List view | SMALLICON | yes | yes |  |
| List view | LIST | yes | yes |  |
| Tree view | EDIT | yes | yes |  |
| Tree item | EXPANDED | yes | yes |  |
| Tree item | BOLD | yes | yes |  |
| Tree item | NOTBOLD | no | yes | the page tests BOLD first, which NOTBOLD contains, so it cannot take bold away |
| Tree item | NOTEXPANDED | yes | yes |  |
| Tree item | SORT | yes | yes (fixed) | fixed in v0.43.0 (`sortChildren`): capitals and small letters alike in any locale. On `insert` the word never arrives: see below |
| Scroll bar | VERTICAL | yes | yes |  |
| Track bar | VERTICAL | yes | yes |  |
| Month calendar | NOTODAY | yes | yes |  |
| Month calendar | WEEKNUMBERS | yes | yes |  |
| Month calendar | DAYSTATE | yes | yes |  |
| Date-time picker | LONG | yes | yes |  |
| Date-time picker | SHORT | yes | yes |  |
| Date-time picker | CENTURY | yes | yes |  |
| Date-time picker | TIME | yes | yes |  |
| Date-time picker | CANPARSE | yes | yes |  |
| Date-time picker | SHOWNONE | yes | yes |  |
| Date-time picker | UPDOWN | yes | yes |  |
| Date-time picker | RIGHT | yes | yes |  |
| Up-down | AUTOBUDDY | yes | yes |  |
| Up-down | BUDDYINT | yes | yes |  |
| Up-down | WRAP | yes | yes |  |
| Up-down | RIGHT | yes | yes |  |
| Up-down | LEFT | yes | yes |  |
| Tool bar and re-bar | CCS_NOPARENTALIGN | yes | yes |  |
| Tool bar and re-bar | CCS_NORESIZE | yes | yes |  |
| Tool bar and re-bar | CCS_BOTTOM | yes | yes |  |
| Tool bar | CCS_ADJUSTABLE | yes | yes |  |
| List box | EXTSEL | no | yes | Qt only: information for the page |
| Tab | FOCUSNEVER | no | yes | Qt only: information for the page |
| Track bar | AUTOTICKS | no | yes | Qt only: information for the page |
| Track bar | ENABLESELRANGE | no | yes | Qt only: information for the page |

## Seen on the way (not option words)

- A MULTILINE edit did not set its modified flag when the user typed (EM_GETMODIFY). Fixed in v0.43.0.
- `backgroundBitmap` with no option: Windows fills the dialog with the picture (`drawBackgroundBmp`, oodDeviceGraphics.cpp). The page and this renderer repeated it. Fixed here in v0.43.0; the page still repeats it. (The first version of this file said that the page draws it once. That was wrong.)
- A tree's `insert` with SORT or FIRST adds the item last, on the page and here: the layer (`tv_insert` in oodWeb.cls) tests `after~wordPos("FIRST LAST SORT ROOT")`, which has the two strings the wrong way round. Reported to the layer's chat.
