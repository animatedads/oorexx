# ooDialog renderer contract (draft, as read from oodWeb.cls 0.6.0 and oodialog-web.js at `05e1fb8`)

**Written by:** Claude (Opus 5.5), 14 Nov 2026. **Architecture:** Tom Dyer. **oodWeb.cls and oodialog-web.js:** Claude (Fable 5.2).

`oodWeb.cls` answers upstream ooDialog's native entry points. It reaches a renderer through one object and receives the renderer's events through one handler. Two renderers implement this today: `oodialog-web.js` in the browser, and `oodqt` (Qt6) on Linux. This file records the interface so that both can keep to it. **Proposal to the ooDialog/WASM chat:** treat this as the contract, as was done for `resourceProvider`, and change it only by agreement.

## What oodWeb.cls takes from js.cls

| Use | Meaning |
|---|---|
| `.js~page["__ood"]` | the renderer object |
| `.js~undefined` | "renderer not loaded yet"; the browser then loads `oodialog-web.js` |
| `.js~handler(target, "PAGEEVENT")` | the renderer's events go to `target~pageEvent` |
| `.js~nextEvent(seconds)` | wait up to `seconds` for one event; `.nil`, or an object whose `~dispatch` delivers it |

## The renderer's 15 messages (17 from v0.12.0, `deliver` and `windowAt`; 19 from v0.15.0, `keyDown` and `topDialog`: see below)

Every value is a string. `key` is the dialog's number, and `id` is a control id, with 0 meaning the dialog itself.

| Message | Arguments | Returns |
|---|---|---|
| `setHandler` | handler | `1` |
| `create` | spec (key x y cx cy title opts fontName fontSize [modeless parent px py]), controls | `fx fy width height`: dialog base units and pixel size |
| `addControl` | key, control (kind id x y cx cy text opts) | |
| `show` | key, how (`HIDE` or anything else) | `1`/`0` |
| `destroy` | key | `1`/`0` |
| `sub` | key, id, code | `1`: report this id's notification code; `*` is a wildcard |
| `op` | key, id, name, a, b, c | depends on `name` (see oodialog-web.js `ood.op`) |
| `msg` | key, id, msg, wParam, lParam | the Win32 message's result (BM_, EM_, LB_, CB_, PBM_ …) |
| `measure` | text, fontName, fontSize | `dluW dluH pxW pxH fx fy` |
| `screen` | | `width height` |
| `setMenu` | key, records | `1`; records `depth 1F id 1F text 1F flags`, joined by `1E`, depth first |
| `popupMenu` | token, x, y, records | answers later as event `MSGBOX(token, chosenId)` |
| `msgBox` | token, text, title, buttons, icon | answers later as event `MSGBOX(token, IDOK…)` |
| `image` / `hasImage` | name, data URL / name | `1` / `1`,`0` |

## Events: `pageEvent(key, kind, id, code, extra)`

| kind | When |
|---|---|
| `CMD` | WM_COMMAND: button, check and radio clicks always fire (code 0). Other notification codes fire only when `sub` asked for them. The close box and Escape give `CMD 2 0`, Enter without a default button `CMD 1 0`, F1 `CMD 9 0`. |
| `NOTIFY` | WM_NOTIFY from list-views, tree-views, tabs and the like (`extra` carries the detail) |
| `CTX` | context menu, when `sub(key, 0, "CTX")` was asked for: id, x, y |
| `KEY` | key press, when `sub(key, 0, "KEY")` was asked for: virtual key, modifiers `S C A`, and (from v0.21.0) the focused control's id in `extra` |
| `MSGBOX` | the answer to a `msgBox` or `popupMenu` |

Dialog units follow Windows: `fx = floor((avgWidth("A…Za…z")/26 + 1)/2)/4`, `fy = round(fontHeight)/8`, with the font at `size × 96/72` pixels.

## Tests

Both renderers run the same `tests/*.rex`, `.steps` and `.expect`. A `TEST.files/` folder holds support files placed beside the program. The steps use CSS-style selectors from the browser, such as `.ood-dlg >> text=OK`, `.ood-check input` and `.ood-menubar >> text=Demo`. The Qt player maps them onto widgets; see `native/oodqt.cpp`, `find()`.

## Separators inside arguments (added 15 Nov 2026, v0.3.0)

`oodWeb.cls` puts its separator (`self~sep`, `1F`) inside single arguments: `tv.ins`'s third argument is `text SEP opts`, `lv.insRow`'s second is the row's cells, and a NOTIFY's `extra` is several parts. In the browser every argument is a separate JavaScript value, so nothing is lost. A renderer that carries the messages as one string must keep each argument whole: `js.cls` sends an argument's own `1F` as `1D`, and `oodqt` restores it; an event record is split into its first four fields, and the rest is `extra`.

The NOTIFY `extra` formats both renderers send, as `oodWeb.cls~notify` reads them:

| Control | code | extra |
|---|---|---|
| list-view | `SEL` | item SEP `SELECTED`/`UNSELECTED` |
| list-view | `FOC` | item SEP `FOCUSED`/`UNFOCUSED` |
| list-view | `CHECK` | item SEP `CHECKED`/`UNCHECKED` |
| list-view | `CLICK`, `DBLCLK` | item SEP column SEP keys |
| list-view | `COLUMNCLICK`, `ACTIVATE` | column / item |
| tree-view | `SELCHANGED` | old SEP new SEP action |
| tree-view | `EXPANDING`, `EXPANDED` | node SEP `EXPANDED`/`COLLAPSED` |
| tab | `SELCHANGING`, `SELCHANGE` | (none) |
| track bar | `TRACK` | position SEP `DRAG`/`ENDTRACK` |
| up-down | `DELTAPOS` | position SEP delta |
| date-time picker | `DATETIMECHANGE` | `yyyy-mm-ddThh:mm:ss` |

Item and node numbers are the renderer's; `oodWeb.cls` turns a node number into the handle Rexx sees (`tvHandle`).

## Known difference: `.application~srcDir` (fixed in oodialog-wasm v0.13.0)

`oodWeb.cls` answers `srcDir` with the directory of `oodWeb.cls` itself (`parse source`), where upstream answers the directory of the program. In the page every file is in `/home/rexx`, so the two agree; on Linux they do not. Proposed fix (for the ooDialog/WASM chat to decide): the program's own package, `.context~stackFrames~lastItem~executable~package~name`. Checked on ooRexx 5.3 from a class in another directory (it gives the program, `parse source` gives the class). On a thread started by `reply` or `start` the last frame is that thread's first, so the value is best taken once, at load, and kept.

## Drawing, images and sizing (added 15 Nov 2026, v0.4.0, as read from oodialog-wasm `155e1b0`)

**`op(key, id, "gdi", verb, values, style)`.** id 0 is the client area; any other id is that control. `values` and `style` are lists joined by SEP. `style` is: stroke, width, dash (`SOLID DASH DOT DASHDOT DASHDOTDOT NULL`), fill (`#rrggbb`, `hatch:KIND:#rrggbb`, or empty for no brush), font (CSS: `[italic] [bold] Npt "Name", sans-serif`, or empty for the dialog's), text colour, background mode (`O`/`T`), background colour, and align words (`LEFT CENTER RIGHT TOP BOTTOM BASELINE`).

| verb | values | returns |
|---|---|---|
| `line` | x1 y1 x2 y2 | `1` |
| `rect` | left top right bottom fill(1/0) | `1` |
| `arc` | left top right bottom xStart yStart xEnd yEnd pie(1/0) direction | `1`; counter-clockwise unless `CLOCKWISE` |
| `angleArc` | x y radius start sweep [fromX fromY] | the end point `x y` |
| `pixel` / `getPixel` | x y colour / x y | `1` / `r + g*256 + b*65536`, `-1` where nothing is drawn |
| `fillRect` | left top right bottom | `1` |
| `clear` | (empty: all) or left top right bottom | `1` |
| `extent` / `text` | text / x y text (lines split on LF) | `width height` / `1` |
| `flood` | x y borderColour | `1` |
| `image` | key x y xSource ySource width height (0: all) | `1`, `0` if the image is unknown (BitBlt) |
| `scroll` | dx dy [left top right bottom] | `1` (ScrollWindow; what leaves the part is cut off) |
| `ownerDraw` / `size` | | `1` / `width height` of the drawing surface |

**Images.** The `image(name, dataURL)` message carries each file once, and `hasImage(name)` answers `1` or `0`. These ops then use the image by its key:
- `op(…, "image", key, ["STRETCH"])` sets a static image's picture.
- `op(…, "bitmap", normal, focused SEP selected SEP disabled, style)` installs a bitmap button. With `STRETCH` the picture fills the button; without `FRAME` the button has no frame.
- `op(…, "bitmapPos", x, y)` (setBitmapPosition) places the picture's top left within the button.
- `op(…, "backdrop", key, "TILE"|"STRETCH")` puts a picture behind the dialog or a control.

**Sizing.** A top-level dialog created with `THICKFRAME` can be resized. After `sub(key, 0, "RESIZE")` it reports `WM 0 RESIZE width SEP height`, in client-area pixels. After `sub(key, 0, "SIZEMOVEENDED")` it reports `WM 0 SIZEMOVEENDED` 250 ms after the last change. Opening at its own size is not a change.

**Threads (a proposal for oodWeb.cls).** The renderer has one event queue. Any Rexx thread that calls `nextEvent` takes the next event, as in the page. `msSleep` and `winTimer WAIT` call it on every thread, so a method that replied and loops (AnimatedButton) can take, and run, the dialog's events on its own thread. In up/oowalker it then waits on itself. The proposal: take events only on the thread that runs `pumpUntilFinished`, which can be recognised by its bottom stack frame's executable; any other thread just sleeps, as on Windows. With that change, made on a staged copy only, oowalker ended in the run tested; it should be checked over many runs.

## A renderer's resource reader (proposed 15 Nov 2026, v0.5.0)

`.JS~resourceProvider` (class method, Qt renderer only) answers a reader of binary Windows resources (.dll, .exe, .res), or `.nil`. The Qt renderer answers alchemy's `oorexx_win_resources` (`WinResourceProvider`) when `WinResources.cls` is on `REXX_PATH`; one reader serves every dialog. The proposal: when a ResDialog or BinaryMenuBar needs a reader and `.oodn~resourceProvider` was not set, `oodWeb.cls` asks `.js`, if `.js` has the method. Nothing changes in the page. This and three other changes, with the samples they fix, are in `proposals/` as a patch to v0.13.1.

The thread proposal above (msSleep) was taken in oodialog-wasm v0.13.1; oowalker passed 10 of 10 runs against it.

## The mouse (added 15 Nov 2026, v0.6.0, as read from oodialog-wasm `0e0e744`, v0.14.0)

- **`op(key, id, "mouseSub", NAME)`** connects one Windows mouse event of the dialog (id 0, its client area) or a control. NAME is one of `LBUTTONDOWN`, `LBUTTONUP`, `LBUTTONDBLCLK` (also `M…` and `R…`), `MOUSEMOVE`, `MOUSEWHEEL`, `MOUSEHOVER` or `MOUSELEAVE`. The event comes back as `MOUSE id NAME "state x y delta"`:
  - **state:** the words `Control lButton mButton rButton Shift` that apply, joined with commas, or `None`.
  - **x y:** in the host's client area; for `MOUSEWHEEL` they are on the screen.
  - **delta:** the wheel's ±120 (up is +).
  - **Timing and routing:** at most one `MOUSEMOVE` is sent per 30 ms, and the last move is never dropped. `MOUSEHOVER` comes 400 ms after the pointer enters. An event over a control reaches every connected host that contains it.
  - **The wheel:** a connected `MOUSEWHEEL` takes the wheel; the control under it does not scroll.
- **`op(key, id, "mouse", verb[, arg])`**:
  - `capture`, `release` and `getCapture` answer the previous holder as `key id`, or empty. While one window holds the capture, mouse moves and button releases anywhere go to it alone.
  - `state` answers `x y buttons`, where buttons are 1 left, 2 right, 4 middle.
  - `cursor NAME` sets the cursor for every dialog and answers the previous one. NAME is a CSS cursor name or the key of a `.cur`/`.ico` image Rexx sent.
- **`lv.hit x y`** answers the list-view row and column at a point of the control, as `"row col"`, or `-1 0` for none.
- **`EM_SCROLL` (0xB5)** on a multi-line edit scrolls by a line or a page and answers 65536 plus the lines moved.

**Geometry the page has and Windows programs rely on.** A list-view row is a line and 2 px high, and its header a line and 5 px. Programs hit-test by pixel (dragNdrop drags the row at y=34), so the Qt renderer gives its rows the same heights. A press with a move does not select rows on Windows: it is LVN_BEGINDRAG, for the program to handle.

## In-place editing and tab stops (added 15 Nov 2026, v0.7.0, as read from oodialog-wasm `fc16dfb`, v0.15.0)

- `op(key, id, "setParent", parentId)`: the control is shown on, and placed in, another control. From then on, `move` positions are in that control's client area. For a list-view, the client area is inside its frame and includes the header.
- `op(key, id, "grandChild", tab)` (isGrandChild): RETURN, ESCAPE and losing the focus come back as `GC id enter|escape|killfocus`, and so does TAB when `tab` is `1`. Those keys don't reach the dialog's default button or its Cancel.
- `size` on a drop-down combo keeps the box's own height; `cy` is the height of its list.
- `lv.rect row [col]` (getItemRect / getSubitemRect) answers `l t r b` for the row or one cell, in the control's client area.
- A list-view reports `NOTIFY id BEGINSCROLL dx SEP dy` when its view starts to move, and `ENDSCROLL` when it has rested for 150 ms. Rows the program puts in don't count as moving.
- `op(key, id, "tabStops", "s1 s2 …")` (LB_SETTABSTOPS) gives the stops in pixels. The items keep their text; each tab is shown filled out to the next stop.
- A list-view click and double click: the second click of a double click is reported as `CLICK` and then `DBLCLK`, as the page (Chromium) does. Qt alone reports only the double click.

## Month calendar and ResizingAdmin (added 15 Nov 2026, v0.8.0, as read from oodialog-wasm `2423db8`, v0.16.0 and v0.17.0)

Month calendar (kind `MONTHCALENDAR`; styles `NOTODAY`, `WEEKNUMBERS`, `DAYSTATE`). Dates go both ways as `yyyy-mm-ddT00:00:00`.
- `mc.get` answers the selected day. `mc.set d` selects it and brings its month into view.
- `mc.today [d]` sets and answers the day the Today line shows.
- `mc.range min max` limits the days (an empty bound is none); `mc.getRange` answers `min SEP max`.
- `mc.months [P]` answers `first SEP last SEP count`: the month shown, or with `P` every day shown, the days of the months before and after included.
- `mc.dayState "m1 m2 …"` sets the bold days, one bit mask a month (bit 0 is the 1st), from the month of the first day shown; `mc.dayStateFrom d "m1 …"` does the same from d's month.
- `mc.firstDay [n]` sets and answers the first day of the week, Windows-numbered (0 is Monday).
- `mc.minRect` answers `w h`, the size the calendar needs; `mc.hit x y` answers `DATE d`, `TITLE`, `PREV`, `NEXT`, `TODAY` or `NOWHERE` for a point of the control.
- Messages: `MCM_GETMAXTODAYWIDTH` (0x1015) answers the Today line's width; `MCM_GETMAXSELCOUNT` (0x1003) and `MCM_GETMONTHDELTA` (0x1013) answer 1.
- Events: a day picked by the user is `NOTIFY id SELCHANGE` and then `SELECT`, with `extra` = `d SEP d`. With `DAYSTATE`, moving to another month asks `NOTIFY id GETDAYSTATE first-month SEP 3`, which the program answers with `mc.dayState`.
- The Qt renderer shows 42 days from the first cell as `QCalendarWidget` places them: a month that starts on the first day of the week starts one row down. The first day shown and the month GETDAYSTATE asks for follow that, so they can differ from the page by a week; the bold days still land on the cells the user sees.

ResizingAdmin:
- `op(key, 0, "ra.init", JSON)` makes the dialog sizable and pins its controls. JSON is `{"def": [L, T, R, B], "ctrls": [[id, L, T, R, B], …], "min": …, "max": …, "ended": 0|1}`, and each edge is `[type, edge, toId]`: type `P` proportional, `S` stationary, `ML` my left (a right edge), `MT` my top (a bottom edge); edge `LEFT TOP RIGHT BOTTOM XCENTER YCENTER`; toId 0 for the dialog. The controls named come first, in the program's order, then the others as created, with the default edges.
- `min` and `max` are `"initial"` (the size at `ra.init`), `[w, h]` in pixels, or `null`; `op(key, 0, "ra.limits", min, max)` changes them. With no minimum the client area can shrink to 60 x 30.
- On every size change each control's edges are worked out in that order, from the original and current rectangles of what it is pinned to. With `ended` 1, `WM 0 RASIZEENDED` comes 250 ms after the last change.

Editable combo box:
- `op(key, id, "isDropList")` answers 1 for a drop-down list, 0 for a combo with an edit; `getEditControl` uses it.
- An Edit object over a combo's id (its edit part) is the combo: `grandChild` on it reports RETURN, ESCAPE and losing the focus as the combo's.
- Adding items leaves an editable combo's edit text as it was, and nothing is current until the program selects. Taking the focus selects the edit's text, and Enter adds no item.

## Tool tips (added 15 Nov 2026, v0.9.0, as read from oodialog-wasm `71f3590`, v0.18.0)

A ToolTip is not a control. It is a set of tools that its dialog keeps under the tool tip's ID, plus one floating box for the whole process. Every operation is `op(key, ttId, "tip.NAME", a, b)`, and the ID is never looked up as a control.
- `tip.add JSON`: JSON is `{"key", "host", "rect": [l, t, r, b] | null, "text": "…" | null}`. host is a control's ID, or 0 for the client area. A rect is in that window's client pixels, with r and b outside it. A text of null is asked for each time. A tool with the same key replaces the old one.
- `tip.del key`.
- `tip.text key text`: a text of a single SEP makes it asked again.
- `tip.relay hostId 1|0`: the pointer's moves over that window go to the program.
- `tip.count`.
- `tip.delay ms`: the initial delay. It is the only delay used.
- `tip.maxWidth px`: answers the old width, or -1. With a width the text wraps.
- `tip.title text`; `tip.active 1|0`; `tip.events "SHOW POP NEEDTEXT RELAY …"`.
- `tip.show text`: the answer to NEEDTEXT or GETINFOTIP. An empty text shows nothing.
- `tip.pos x y`: the box's place in screen pixels, for setWindowPos from a SHOW method.
- `tip.pop`: ends the tip. If the pointer is still on the tool, the tip is due again after the delay.
- `tip.shown`: answers `toolKey SEP text`, or nothing.
- `tip.tree id`: the tree-view asks GETINFOTIP for its items.

When the pointer rests on a tool for the delay, a fixed text is shown and `TT ttId SHOW toolKey` is sent. An asked text sends `TT ttId NEEDTEXT toolKey` instead, and the program answers with `tip.show`. `TT ttId POP toolKey` is sent when the box goes. Leaving the tool's window, or a press in it, ends the tip and its wait. A window is the innermost control under the pointer, or the client area where there is no control. For a relayed window, each move sends `TT ttId RELAY toolKey SEP x SEP y`, in its client pixels. A tree-view with GETINFOTIP connected sends `NOTIFY id GETINFOTIP h` for the item under the pointer, and the program answers with `tip.show` on tool tip 60000 + id. The box appears 12 pixels right of and 20 below the pointer, inside the screen. In Qt it is a window of its own that takes no input.

Tree-view additions for tips:
- `tv.hit x y` answers `h LOCATION`: `ONITEM ONLABEL`, `ONBUTTON`, `ONINDENT`, `ONRIGHT`, or `0 NOWHERE`.
- `tv.rect h [1]` answers `l t r b` in the client area: the whole row, or with 1 only its text. It answers nothing for an item that is not shown.

The page no longer has the `tip` op (the browser's title text). The Qt renderer still answers it, for older oodWeb releases.

## pagedTab, tab and button additions (added 16 Nov 2026, v0.10.0, as read from oodialog-wasm `ee4b515`, v0.19.0)

- `op(key, tabId, "ra.page", childKey)` names an embedded dialog as a page of that tab control. After every ResizingAdmin layout of the owner, each page is moved and sized to the tab's display area, 2 pixels inside it. A page that has its own sizing definition is then laid out by its size change.
- `op(key, 0, "size", w, h)` on an embedded dialog lays it out at once when it is a ResizingAdmin dialog. The page has no observer for this; the Qt renderer gets it from the client area's resize.
- `op(key, tabId, "tab.outer")` answers `l t r b`: the whole tab control in the dialog's client area. calcDisplayRect uses it with `tab.rect` to move the rectangle it was given by the tab's margins, keeping that rectangle's own coordinates (TCM_ADJUSTRECT).
- `TCM_SETMINTABWIDTH` (0x1331) with lParam the width (or -1 for the default) answers the width before.
- `BM_SETSTATE` (0xF3) draws a button pushed (wParam 1) or not (0), and `BM_GETSTATE` (0xF2) reports it as bit 4.

## Virtual-key codes (added 17 Nov 2026, v0.11.0, for oodialog-wasm `aad1631`, v0.19.1, demo/calckeys)

A `KEY` event names the key pressed, as Windows does and the page's keyCode gives it, not the character it made. The codes are for a US layout:
- A-Z: 65-90; 0-9: 48-57. A shifted digit (`! @ # $ % ^ & * ( )`) is its digit's key: `*` is 56 with `S`.
- `; :` 186, `= +` 187, `, <` 188, `- _` 189, `. >` 190, `/ ?` 191, `` ` ~ `` 192, `[ {` 219, `\ |` 220, `] }` 221, `' "` 222.
- The number pad: 0-9 are 96-105, `*` 106, `+` 107, `-` 109, `.` 110, `/` 111.
- Backspace 8, Tab 9, Enter 13, Escape 27, Space 32, PageUp 33, PageDown 34, End 35, Home 36, the arrows 37-40, Insert 45, Delete 46, F1-F24 112-135.
The modifiers held are given as `S` (Shift), `C` (Control) and `A` (Alt).

## Standby printer, windowAt, status bar and more natives (added 19 Nov 2026, v0.12.0, as read from oodialog-wasm `be78d99`, v0.20.0 and v0.21.0)

Two new renderer messages, so the list above is now 17:

| Message | Arguments | Returns |
|---|---|---|
| `deliver` | name, mime, hex, title | `1`: the bytes (as hex) are handed to the user. The page offers them for download. The Qt renderer writes them to a folder of their own (`OODQT_DELIVER`, or the temporary folder's `oodqt-deliver-PID`) and shows a window `ood-deliver` with Print (a printer dialog, then CUPS `lp`), Open (the desktop's viewer, `xdg-open`), Save (a file dialog) and Close. A PDF shows as pages when `pdftoppm` is installed; a text or an image as itself. |
| `windowAt` | x, y (screen) | `key id`: the innermost dialog at the point (an embedded dialog before its owner) and the control under it, 0 for none; nothing when no dialog is there. |

Ops added by v0.21.0:
- `STATUSBAR` controls, docked along the bottom of the client area at its full width, whatever rectangle the program gave. Parts are numbered from 0; an edge is a part's right edge in the bar's pixels, -1 "to the end". `sb.setParts "e1 e2 …"`, `sb.parts`, `sb.setText part text`, `sb.text part`, `sb.has part`, `sb.setTip part text`, `sb.tip part`, `sb.simple 1|0`, `sb.isSimple`, `sb.rect part` (`l t r b`, from the edges, as SB_GETRECT; nothing for no such part), `sb.minHeight px`, `sb.bk css` (answers the colour before). Part 255 is the simple mode's text (Windows' 256). `getText`/`setText` on the bar use part 0.
- `color` with id 0 colours the dialog's client area. Colours arrive in CSS form: `#rrggbb`, a name, or `rgb(r,g,b)` (oodWeb's `colorOf` for a COLORREF). A renderer must read `rgb()`; Qt's `QColor(QString)` does not, and gave black.
- Edits: `getCue` (EM_GETCUEBANNER), `lineOf [char]`, `lineStart [line]`, `lineLen [line]` (EM_LINEFROMCHAR, EM_LINEINDEX, EM_LINELENGTH; no argument or -1 means the caret's line), `tabSize n` (in spaces).
- `pad "t [r [b [l]]]"` sets a control's padding, or the client area's with id 0, with CSS's rules for fewer values, and answers `l t r b`. Note the two orders: given top-first, answered left-first.
- `tabStop 1|0`; `optUid i`: an item of a list or combo box keeps one number however it moves, made on first ask; `rowHeight`: a row of a list-view, tree-view or list box, in pixels.
- List-views: `lv.order "u1 u2 …"` puts the rows with those uids first, in that order, and the others after as they were, keeping the focus; `lv.uids` answers the uids in row order; `lv.row n` answers a row's cells, joined by `1F`.
- A `KEY` event's `extra` is the id of the control with the focus (0 for the dialog).

## Tool bar and custom draw (added 19 Nov 2026, v0.13.0, as read from oodialog-wasm `d15b927`, v0.22.0)

- `TOOLBAR` controls lie along the top of the client area at its full width, whatever rectangle the program gave, at least 24 px high; the buttons flow left to right and wrap, as the page's `flex-wrap`. Controls under it are not moved. Ops, indexes from 0:
  - `tb.insert at "cmd 1F text 1F style 1F state 1F image"` (at -1: the end); `tb.count`; `tb.indexOf cmd` (-1 for none); `tb.get i` and `tb.byCmd cmd` answer `cmd 1F text 1F style 1F state 1F image`; `tb.setText cmd text`; `tb.setImage cmd n` (kept, not drawn); `tb.setState cmd WORD 1|0`; `tb.has cmd WORD`; `tb.height`.
  - style and state are Windows keywords (style BUTTON SEP CHECK GROUP CHECKGROUP DROPDOWN …; state ENABLED CHECKED PRESSED HIDDEN INDETERMINATE MARKED …), kept in the order given; a word turned on later goes at the end. `tb.get` shows them in that order, and programs print it.
  - A click on an ENABLED button sends `CMD cmd 0`, as a push button. A CHECK button turns CHECKED on and off; a CHECKGROUP button is CHECKED and the others of its run of CHECKGROUP buttons are not. CHECKED or PRESSED draws the button pushed. Images are not drawn: a button shows its text.
- Custom draw of a list-view or tree-view: `cd.on` (the program called customDrawControl). After each time the control is drawn, after it scrolls, and after a check box is ticked, the renderer sends `CD id ROWS rows-in-view` 30 ms later: for a list-view `first last` (row indexes), for a tree-view `item:level item:level …`. The program answers with `cd.paint JSON`: for a list-view `[[uid, [[column or -1 for the whole row, text colour, background, font], …]], …]`, for a tree-view `[[item, text colour, background, font], …]`. `""` leaves a value as drawn; a font is oodWeb's CSS (`[italic] [bold] Npt "Name", sans-serif`). A row keeps its paint until the next answer for it, and moves with its row. No second question is sent before the first is answered; oodWeb always answers, with `[]` if it has nothing.
- `lv.insRow at cells U` answers `index uid`. `tv.kids item` answers the children (item 0: the roots); `tv.order item "h1 h2 …"` puts those children first, in that order, and the others after as they were.
- Not a renderer change, but it reaches the files a renderer stages: oodfiles.js 0.2.0 also gives data files a program names in a string (`"data\Items.txt"`, `"itemsI.inp"` for `ItemsI.INP`) under the spelling written. The Qt runner's `tools/WindowsNames.cls` does the same.

## Re-bar and keeping a dialog within reach (added 20 Nov 2026, v0.14.0, as read from oodialog-wasm `191da5a`, v0.23.0)

- `REBAR` controls lie along the top of the client area at its full width. A band is `{id, text, style, child, cx, fg, bg}`: style is Windows keywords in the order given (BREAK starts a new row; HIDDEN; HIDETITLE; NOGRIPPER; others kept); child is the id of another control of the same dialog, or 0; cx is a width in pixels, 0 to share what is left of the row. The child leaves its own place for its band and fills what the gripper and text leave; when its band is deleted, or given another child, it goes back to the client area, hidden. A tool bar in a band has no background of its own and still sends its commands. Ops, indexes from 0:
  - `rb.insert at JSON` (at -1: the end), `rb.set i JSON` (only the keys given change), `rb.del i`, `rb.count`, `rb.indexOf id`, `rb.move i to`, `rb.show i 1|0`;
  - `rb.get i` answers `{"id":…,"text":"…","style":"…","child":…,"cx":…,"fg":"…","bg":"…"}` **with the keys in this order**: oodWeb reads it by position, not as JSON;
  - `rb.rect i` (`l t r b` in the bar; nothing for a hidden band), `rb.height`, `rb.rows`, `rb.hit x y` (`index GRABBER|CAPTION|CLIENT`, or `-1 NOWHERE`; by the bands' rectangles, so it answers before the dialog is shown), `rb.colors bg fg` (CSS, either may be empty).
  - The user cannot drag a band; no RBN_ event is produced.
- A dialog is kept within reach. The page moves a dialog that fits its window but is placed partly outside it, and scales one that is larger, at the first show and when the window changes size. The Qt renderer does the first for a top-level dialog and the screen's free area (`QScreen::availableGeometry`), at the first show and when that area changes. It does not scale a desktop window: one larger than the area is put at its top left, so its title bar can be reached. A dialog embedded in another is left alone.

## Scroll bars, generic notifications and scattered natives (added 21 Nov 2026, v0.15.0, as read from oodialog-wasm `e2e7899`, v0.24.0 and v0.25.0)

Two new page calls, so the renderer's messages are now 19:

| Message | Arguments | Returns |
|---|---|---|
| `keyDown` | virtual key | `1` if that key is held down now, else `0` (Keyboard~getAsyncKeyState). Shift, Ctrl and Alt count as 16, 17, 18. |
| `topDialog` | none | the key of the top-level dialog in front (the active one, else the one shown or raised last), `""` for none |

- `SCROLLBAR` controls (VERTICAL or horizontal). The thumb's place is the program's: it changes only by `sb.pos`. The user's actions are sent as `SB id code position`, codes as Windows' SB_ values: 0 line back, 1 line on, 2 page back, 3 page on, 4 thumb released at position, 5 thumb dragged to position (once for each place), 6 top, 7 bottom, 8 end; after 0–4, 6 and 7 comes an 8. After the event the thumb goes back to the program's place; while it is dragged it follows the pointer. Ops: `sb.range lo hi`, `sb.getRange` (`lo hi`), `sb.pos n`, `sb.getPos`. Left/Up are a line back and Right/Down a line on, PageUp/PageDown a page, Home/End top and bottom. (The `sb.` prefix is shared with the status bar; the control's kind decides.)
- Every control sends `NM_CLICK`, `NM_DBLCLK`, `NM_RCLICK`, `NM_RETURN`, `NM_SETFOCUS`, `NM_KILLFOCUS` as NOTIFY when connected (connectNotifyEvent), to each control that holds the widget, as the page's events bubble.
- A subscription `*.*` (addUserMsg on WM_COMMAND for every control) matches every command.
- Track bar selection: TBM_SETSEL, SETSELSTART, SETSELEND, GETSELSTART, GETSELEND, CLEARSEL are kept and answered. With the ENABLESELRANGE style the range is drawn in the channel in the highlight colour (v0.37.0), as Windows; without the style nothing is drawn. The page keeps the range and does not draw it.
- Tool tips: `tip.colors bg fg` (CSS, `''` for the usual), `tip.margin "left top right bottom"` (pixels added to the usual padding of 3 and 7), `tip.toolRect key "l t r b"`, `tip.measure text` (`w h` the tip of that text takes).
- Ops: `gbAlign LEFT|CENTER|RIGHT` (a group box's title); `scrollPos H|V [new]` (a scrolled control's place, or the place before when `new` is given); `dtp.range min max` and `dtp.getRange` (`min 1F max`, as given: `yyyy-MM-dd`, `''` for none); `idealSize` (`w h`, the control's or dialog's wanted size); `optAt x y` (a list box's nearest item and whether the point is in the control, `index inside`); `childAt x y` (the control at a client point, `0` for none, `''` outside the client area); `lv.setCol i "text 1F width 1F align [1F 1]"` (each `''` to leave it; a fourth field `1` means an empty text is meant); `tab.itemRect i` (one tab, `l t r b` in the control).
- A list-view column's format (`left`, `right`, `center`, in any case) aligns its header and cells.

## KDE icons, the tab owner and file dialog controls (added 3 Dec 2026, v0.16.0, as read from oodialog-wasm `aa4cd70`, v0.26.0 to v0.28.2)

No new messages: the renderer's messages are still 19.

- An image whose data URL is `image/svg+xml` is kept as SVG, by its name, and drawn at the size it is shown: a static image at its control's size, the icon of a message box at 40 pixels. oodWeb sends the KDE Breeze icons that stand for Windows' system images (IDI_ and OBM_) under names `kde:NAME.svg`. A message box of a known kind (error, question, warning, information) shows `kde:dialog-KIND.svg` when that image has been sent and Qt can read SVG; otherwise it keeps Qt's own icon. Reading SVG needs Qt's svg image plugin at run time, not at build time.
- TCM_SETCURFOCUS (`0x1330`) to a tab control that changes its current tab sends `SELCHANGING` and then `SELCHANGE`, as a click does and as Windows does. The tab owner dialog (v0.27.0) depends on it to make a page when it is first chosen.
- A read-only edit (EM_SETREADONLY, or the READONLY style) is drawn with the window background, as Windows greys it. The file dialog's own read-only fields (v0.28.0, CommonDialogCustomizations) are of this kind.

## Image lists, the calendar's grid and resource images (added 7 Dec 2026, v0.17.0, as read from oodialog-wasm `9617f30`, v0.29.0 to v0.32.0)

No new messages: the renderer's messages are still 19.

- `op(dlg, id, "icons", list, which)` (v0.30.0): one of a control's image lists. `which` is NORMAL, SMALL or STATE; `list` is JSON, rows of `[image, x, y, width, height]`, the part of a named image (sent with `image`) that is one picture, or "" to drop the list. Any control may be given lists; a list-view, tree-view, tab control and tool bar draw from them. A picture is looked up as the page's `iconEl` does: the list asked for, else SMALL, else NORMAL; none if the place is past its end or its image is not there.
- `lv.icon(i, place)` and `lv.getIcon(i)`: a list-view item's picture, from SMALL; -1 none. `tv.icon(h, "place [selected place]")`: a tree item's picture from NORMAL, and the one shown while it is selected. `tab.icon(i, place)`: a tab's picture, from NORMAL; a tab inserted later has none. `tb.setImage(cmd, place)` now redraws the button: the picture above its text, or alone. `sb.icon(part, image name)`: a status bar part's icon, 16 by 16, before its text; "" none; it is kept when the parts are set again.
- `mc.grid(part, "row col")` (v0.29.0, getGridInfo): `rect SEP first date SEP last date SEP name SEP selected`, or "" when there is no such part. Parts: CONTROL, NEXT, PREV, FOOTER, CALENDAR, HEADER, BODY, ROW (0 to 5), CELL (row 0 to 5, column 0 to 6). Rectangles are in the control's pixels; dates are ISO with T00:00:00. The cells are those the renderer shows: on Qt a month that starts a row starts one row down, so the dates differ from the page's for such a month (README, "Qt expect files").
- ResourceImage (v0.31.0) needs nothing new of a renderer: oodWeb makes `.bmp`, `.ico` and `.cur` files of the bytes the resource reader gives (`resourceData`), and sends them as images (`image/bmp`, `image/x-icon`). Qt reads `.ico` and `.cur` with its ico image plugin.
- v0.32.0: a row of an image list may have a sixth field, the mask colour "r,g,b" (`addMasked`): those pixels are drawn transparent. A STATE picture comes only from the STATE list. `lv.simg(i, n)`: an item's state image index, 0 none, b "" asks; with a STATE list it shows picture n - 1; with CHECKBOXES and a STATE list the check box is picture 0 (not checked) or 1 (checked), and a click on it toggles the check (CHECK, as a check box's). `tv.state(h, n)`: picture n of the STATE list, 0 none. The view of a list-view (`lv.view`) lays its rows out: ICON pictures from NORMAL above their text in wrapping rows, SMALLICON side by side in wrapping rows, LIST down a column and then the next, REPORT a row a line with its columns.
- The KDE icons are in `dist/oodKdeIcons.txt`, which oodWeb reads from beside `oodWeb.cls`: a host gives it five files, not four.

## List-view and tree-view events (added 10 Dec 2026, v0.18.0, as read from oodialog-wasm `02c3f90`, v0.33.0)

No new messages: the renderer's messages are still 19. Notices: item is a list-view's row index, a tree-view's item handle.

- Label editing, for a list-view or tree-view with the EDIT style: F2, a click on the label of the item that was selected before the click (after 500 ms, unless a double click follows), LVM_EDITLABEL (0x1017, 0x1076: row w; -1 ends the edit) or TVM_EDITLABEL (0x110E, 0x1141: item l) starts it. The renderer sends BEGINEDIT (item) and shows an edit over the label. Op `editCancel`: the BEGINEDIT handler said no: the edit goes, and no ENDEDIT. Enter, or the edit losing the focus: ENDEDIT (item SEP 1 SEP text); Escape: ENDEDIT (item SEP 0 SEP ""). TVM_ENDEDITLABELNOW (0x1116): w true cancels. The renderer does not change the label: the program does (lv.setCell, tv.modify) when it keeps the text.
- BEGINDRAG (left button) or BEGINRDRAG (right): once the pointer has moved 4 pixels with a button down: item SEP "x y", where the button went down, in the control.
- GETINFOTIP for a list-view too (op `tip.tree` names it): the row under the pointer. No item tip is armed while a mouse button is down. A page's (child dialog's) tips work as a dialog's.
- A tree-view sends KEYDOWN (the virtual key) for each key.
- `tv.drop(h)`: the item drawn as a drop target, 0 none; `tv.info` says INDROP for it; `tv.special DROPHIGHLIGHTED`. `tv.top(h)` (makeFirstVisible): its parents open, its row at the top. `tv.special FIRSTVISIBLE`: the first item whose row is in view.
- A list-view moves only up and down to show an item, as Windows' does: a click on a cell of a later column does not scroll it sideways (BEGINSCROLL is heard by programs from v0.33.0).
- (v0.18.1) A tree-view's selection moves when a left click is released, and not if a drag began between press and release: SELCHANGING and SELCHANGED then, not on the press. A list-view's drawn selection is always the program's: a press that begins a drag, or a right click, does not change it.

## The date and time picker, the host's oodWeb.cls and button image lists (added 10 Dec 2026, v0.19.0 by Claude (Fable 5.2), as read from oodialog-wasm `87afc79`, v0.34.0)

No new messages: the renderer's messages are still 19.

- The picker (kind DATETIMEPICKER; opts LONG, SHORT, CENTURY, TIME, CANPARSE, SHOWNONE, UPDOWN, RIGHT) is drawn by the renderer. Its text is a Windows format string (d dd ddd dddd, M MM MMM MMMM, y yy yyy yyyy, h hh H HH, m mm, s ss, t tt; X, XX ... callback fields; 'text' literal), or the style's own: SHORT and CENTURY `M/d/yyyy`, LONG `dddd, MMMM d, yyyy`, TIME `h:mm:ss tt`, in English.
- Ops: `dtp.get` (iso), `dtp.set(iso)` (no notice; the callback fields are asked again), `dtp.range(min, max)`, `dtp.getRange`, `dtp.format(text)` ("" the style's own), `dtp.cb(field, text)`, `dtp.cbSize(field, width)`, `dtp.setUser(iso or NONE)` (the program's answer to WMKEYDOWN or USERSTRING: a user's change, with its notice), `dtp.valid` (0 when SHOWNONE's box is clear), `dtp.none`, `dtp.close`.
- Notices: DATETIMECHANGE (iso SEP 1; iso SEP 0 when the box is clear) on a user's change; DROPDOWN, CLOSEUP; FORMATQUERY (the callback fields, by spaces) once for a format; FORMAT (iso SEP fields) when the date or format changes; WMKEYDOWN (field SEP iso SEP virtual key) for a key in a callback field; USERSTRING (iso SEP text) for a text typed with F2 (CANPARSE). NM_SETFOCUS and NM_KILLFOCUS as for every control; the focus goes back to the picker before its edit is removed, and to a list-view or tree-view before a label's edit is, so no stray KILLFOCUS.
- Keys: Left, Right between fields; Up, Down change a field, wrapping inside it; digits; A, P; F4 or Alt+Down the calendar (not with UPDOWN or TIME, which show arrows); F2 with CANPARSE; Space with SHOWNONE.
- A host's oodWeb.cls. oodWeb.cls asks `.oodn~resourceProvider` for a reader of `.dll`/`.res` before it reaches the renderer, so a renderer cannot hand its reader over in any of the 19 messages. A host that has a reader puts a file of its own where ooDialog.cls finds `oodWeb.cls`; it requires the real one (kept elsewhere, with oodKdeIcons.txt beside it) and then sets `.oodn~resourceProvider` if it is `.nil`. This renderer's is `src/host/oodWeb.cls`, with the real one in `ood/`.
- `icons` for a push button (NORMAL): picture 0 is drawn on the button, 1 when hot, 2 while pressed, 3 when disabled; a list of one picture serves all. The page keeps a button's list without drawing it.

## The dialog's ACTIVATE, HELP, RESIZING, MOVE and POSCHANGED, and tool bar state lists (added 10 Dec 2026, v0.20.0, as read from oodialog-wasm `616cd54`, v0.35.0 and v0.35.1)

No new messages: the renderer's messages are still 19. All of these are sent only when the program asked (`sub(key, 0, NAME)`).

- **ACTIVATE.** One top-level dialog is the active one. The focus going into another dialog, or a press in it, makes that one active: the old one is sent `WM 0 ACTIVATE "INACTIVE SEP key of the other SEP id of its focused control"`, then the new one `WM 0 ACTIVATE "CLICKACTIVE or ACTIVE SEP key of the old one (0 for none) SEP id of its focused control"`; 0 is no control. For a press the focused control is the one before the press (as the page's pointerdown); otherwise the one the focus went to. When the window system activates a window, the renderer waits 30 ms for a press in it, since a click activates before its press arrives. When the active dialog is destroyed, the dialog in front becomes active.
- **HELP.** F1 in a dialog that asked: `WM 0 HELP "focused id SEP x SEP y"`, x y the pointer on the screen. Without the sub, F1 is the Help button (`CMD 9`), as before.
- **RESIZING.** While the user sizes a dialog (the window system, or the player's `resize` step), before RESIZE: `WM 0 RESIZING "l t r b SEP BOTTOMRIGHT"`, the whole window, frame included, as Windows' window rectangle. Op `sizing(l t r b)` on the dialog (id 0) gives the window that rectangle. A size the renderer or the program gives is not the user's and is not asked about.
- **MOVE, POSCHANGED.** A move by the window system (not in the first 400 ms after the dialog is shown, which is its placing): `WM 0 MOVE "x SEP y"` (the frame's top left) and `WM 0 POSCHANGED` (no data). POSCHANGED also after a user's RESIZE.
- **Tool bar state lists.** Op `icons` with list HOT, DISABLED or PRESSED: a disabled button draws from DISABLED; an enabled one from HOT while the pointer is over it and from PRESSED while it is pressed; a list not given falls back to NORMAL. (`icons` coming again for the same control and list redraws, as before.)
- **List box.** `LB_SETITEMHEIGHT` (0x1A0) sets the height of its rows in pixels, `LB_GETITEMHEIGHT` (0x1A1) answers it, or the height of a drawn row (oodialog-wasm v0.35.1).
- The player gained `.ood-dlg >> nth=N [>> REST]` (the Nth shown dialog, oldest first), the words `tbLists`, `frameSize W H` (`W *` checks the width only) and `menuBar`; a `mouse down` step now makes its dialog the active window and gives the focus to the widget a click would focus, before the press, as Qt does for a real press.

## Up-down acceleration, push-button pictures by state, list box notices, batched drawing (added 11 Dec 2026, v0.21.0, as read from oodialog-wasm `16f76f0`: v0.36.0, ooPaint v0.1.0 and v0.37.0)

One new message, the 20th: `gdiBatch`, with `typeof` to ask for it.

- **Batched drawing (v0.37.0).** oodWeb queues the drawing calls that answer nothing (line, rect, arc, pixel, flood, fillRect, text) and sends them in one call, `gdiBatch(calls)`: calls apart by 1E, a call's fields key, id, verb, values, style apart by 1D; each is done as `op(key, id, "gdi", verb, values, style)`, a call to a dialog that has gone is skipped, and the answer is the number done. The queue goes before any other call, at freeDC, after each event, in the pump and sleep loops, and at 500 calls. oodWeb first asks `typeof("gdiBatch")`, which answers `function`; a renderer without it gets one op per call, as before. js.cls passes the batch to the library raw, not through its own `send`: a call's values keep the page's separator 1F, which `send` turns into 1D, the batch's field separator. The library does the whole batch in one call on Qt's thread, so no repaint comes between its calls and a frame drawn between getDC and freeDC appears whole (t44_gdibatch: 4,000 calls, 278 ms; 349 ms one by one).

- **Up-down acceleration.** Op `ud.accel(rows)`, rows `"seconds increment;..."` (default `0 1;2 5;5 20`, Windows' own). A click steps by the first row's increment. While a button is held, after half a second the position steps ten times a second by the increment of the last row whose seconds have passed.
- **A push button's image list by state.** Op `icons` on a BUTTON (list NORMAL): the pictures are, in order, normal, hot (the pointer over it), pushed, disabled, the default button (or the focused one), stylus hot; a list of one picture serves every state; a state past the list's end draws picture 0. Op `ilAlign(align, "l t r b")`: the picture's side, LEFT RIGHT TOP BOTTOM or CENTER (CENTER as TOP: the picture above the text), and its margins in pixels. The renderer draws the button itself (bevel by the style, picture, text), since a QPushButton puts its icon only left of the text.
- **LBN_SELCHANGE is the user's.** A list box's selection changed by the program (LB_SETCURSEL, LB_RESETCONTENT, any list box message) sends no LBN_SELCHANGE, as Windows and the page. Before v0.21.0 the renderer sent one for every change of the current row, and ooPaint's layer list overwrote its own status line.
- The player gained `text=/RE/` (a regular expression, as Playwright's), `.ood-c >> nth=N` (the Nth shown control, in the order made), `KIND >> nth=N` for the kinds it knows (`select`, `.ood-track`, `input`...), `fill` on a track bar (dragged there and let go: TRACK then ENDTRACK), `markvalue SEL` with `expect value SEL ==> +N`, `expect value SEL ==> A..B`, and the words `btnPics`, `greenPixels X Y` (`>N`, `<N`) and `listItems`.
- **Dialog units differ.** Qt's dialog units come from Qt's font (here 1.75 pixels across), the page's from its own (2.0). A test that clicks at page pixels inside a control drawn by the program, as t43 does on ooPaint's palette, needs Qt's coordinates in its Qt dialect; points inside a large canvas usually need none.

## Files dropped from the desktop (added 11 Dec 2026, v0.22.0; proposed with ooDialog's connectDropFiles, not yet in oodialog-wasm)

No new message. The Designer chat asked for ooDialog's `connectDropFiles` on all three platforms (REQ-00010291 to the page, REQ-00010293 here), with the API of the Windows patch sent to the RexxLA developers on 11 Dec 2026. oodWeb.cls does not have it yet; `proposals/oodWeb-v0.37.0-dropfiles.patch` gives it, and this renderer side is built to that patch.

- `sub(key, 0, "DROPFILES")`: the dialog takes a drag of local files anywhere on it. The drag goes to the dialog even over a control that takes drops itself (an edit would insert the names as text); a drag of anything but files is left to the widgets. The innermost dialog that asked takes it (a ControlDialog or page before its owner).
- On the drop: `WM 0 DROPFILES "x SEP y SEP id SEP path [SEP path ...]"`. x y: the point in the dialog's client area, in pixels. id: the control under the point, 0 for none; a hidden control is never under it (as Windows' CWP_SKIPINVISIBLE), a disabled one is. The paths are full local paths.
- The player: `dropfiles SELECTOR @ dx dy PATH [PATH ...]` drops the files (made absolute) at that point of the selected widget, as Qt delivers a drop: DragEnter, DragMove and Drop to the widget under the point that takes drops, or its nearest ancestor that does. The step fails when nothing there takes drops, or the drop is refused. The Designer chat asked for the same verb on the page's runner, so one steps file can serve both.

## Owner-drawn controls sized again, menu bars, EM_SETSEL, text without ligatures (added 12 Dec 2026, v0.23.0, as read from oodialog-wasm `a34ec04`)

- New event `DRAW key id SIZE`: an owner-drawn control (`gdi ownerDraw`) whose size changed. Sent once per turn of the event loop however many sizes the turn saw, not for a move, and not before the control is shown. The host answers it by asking the control's draw method again, as Windows sends WM_DRAWITEM after the control is invalidated; an oodWeb without the answer ignores it. Proposed for oodWeb.cls and the page in `proposals/oodWeb-v0.38.0-dropfiles-drawsize.patch`.
- `setMenu`: the window grows by the menu bar's height and the client keeps its size (a menu bar taken away gives the height back). Windows puts the bar outside the client area; programs size their controls from the client.
- EM_SETSEL (0xB1) on a multiline edit: wParam, lParam are Windows positions, where a line break counts as two (CR LF); -1 as the start clears the selection, -1 as the end is the end of the text.
- Text: every font the renderer makes, and the application font, asks for no shaping (`QFont::PreferNoShaping`), so each character is its own glyph as in GDI: no ligatures, no contextual alternates.
- The player: `mouse rclick SELECTOR @ dx dy`; a quoted `text="X"` with no widget of that text goes on to list-view rows, tree nodes and tabs, matched exactly. Words for the ooPaint dialects (oodqt.cpp, `qtExpect`): `checks`, `comboSel N`, `listSel`, `title`, `canvasCount KIND X0,Y0 X1,Y1`, `oopaintView`, `oopaintStatus`; `gdiSame X1,Y1 X2,Y2 W,H` for t49.

## List-view column widths, GRIDLINES, modal dialogs (added 15 Dec 2026, v0.23.1)

- `lv.insCol`, `lv.setColWidth`, `lv.setCol`: the width is in pixels (ListView~insertColumn has already converted its dialog units with factorX); -1 sizes the column to its cells, -2 to its cells or header.
- `lv.ex ADD GRIDLINES`: lines between a report view's cells, as the page's `ood-grid`.
- `create` without `modeless`, not inside another dialog: the dialog is modal to the dialog in front of which it is shown, which takes no input until it closes (the page: a backdrop under it; Windows: the owner disabled).

## Relied on by ood3d (the oodialog-3d chat, REQ-00011341, 13 Dec 2026)

ood3d (oorexx_ood3d) runs in the same process as liboodqt.so and lays its 3D views over ooDialog controls. It relies on three behaviours; tell lane oodialog-3d before changing any of them:
- op `rect` on a control answers `l t r b`: l t is the control widget's mapToGlobal(0,0), r b are exclusive;
- op `getText` on a dialog (id 0) answers the title given to setWindowTitle;
- a control's widget (Ctl::el) is a child, at some depth, of its dialog's top-level window, not a window of its own.

## Drops, one paint one step (added 18 Dec 2026, v0.24.0, as read from oodialog-wasm v0.39.0, `526ff0b`)

- op `dropFiles` on a dialog (id 0), value 1 or 0: the dialog takes files dropped from the desktop, or no longer. At creation the same comes as `sub key 0 DROPFILES`. A dialog that did not ask refuses a drag of files over any of its controls.
- event `DROP key id n "x y count"`: n names the drop, id the innermost shown control under the point (0: none), x y in the client area. Then `dropPath(n, i)` (the file's own name; the page answers "" and gives the bytes), `dropName(n, i)`, `dropSize(n, i)`, `dropFile(n, i, at, len)` (base64), `dropFree(n)`.
- `gdiShow`: every drawing layer drawn on since the last shows what was drawn, in one step; the answer is how many. A layer drawn on and not shown within 250 ms is shown then. `typeof` answers "function" for gdiBatch, gdiShow and the drop calls.
- `origin` answers `left top`; the page adds a third word, the dialog's scale, which oodWeb takes as 1 when it is missing.


## A double click, and an owner-drawn button's arrows (added 19 Dec 2026, v0.25.0, found by OodFlowChart v0.6.0's tests)

- **A double click is `xBUTTONDOWN xBUTTONUP xBUTTONDBLCLK xBUTTONUP`, as Windows sends it**: the second press is the double click, and no second `xBUTTONDOWN` goes out. Qt sends the second press and then its own double-click event; the renderer judges the second press by Qt's interval and distance (`QApplication::doubleClickInterval`, `QStyleHints::mouseDoubleClickDistance`), sends `xBUTTONDBLCLK` for it, and drops Qt's double-click event after it. The page sends the browser's order, `DOWN UP DOWN UP DBLCLK`; a program that acts on each press and release sees one click more there (OodFlowChart's fc06: `tests/steps/fc06_db.qt.expect`).
- **An owner-drawn push button keeps its arrow keys.** A QPushButton in a dialog takes Up, Down, Left and Right as a move to the next button; once the program has drawn it (`ownerDraw`) it keeps them, as the page's button does. The dialog's `KEY` event goes out first, as for every key.

## An embedded dialog starts hidden (added 19 Dec 2026, v0.26.0, found by oodialog-wasm v0.40.0's t48_catdlg)

- **A dialog made with `parent` (a ControlDialog, a property sheet page, a CategoryDialog page) is hidden until it is shown**, by `show KEY` or the op `show` on it (id 0), as the page's `visibility: hidden` until `ood.show`. Before, it showed with its owner whether or not it had been shown, so a CategoryDialog's pages, all made before the dialog showed, came up together.

## A move that does not move (added 19 Dec 2026, v0.27.0, found by the designer's ns01_shell)

- **`MOUSEMOVE` is sent only when the pointer has moved** since the last mouse event the renderer passed on. Qt's synthetic MouseMove to a still pointer (widgets under it shown or hidden) is dropped, as the page and X give none.

## Undo, and a month calendar's delta (added 19 Dec 2026, v0.28.0, for ooRexx bug #2258)

- `msg` on an edit: `EM_CANUNDO` (0xC6), `EM_UNDO` (0xC7) and `WM_UNDO` (0x304), `EM_EMPTYUNDOBUFFER` (0xCD), with Windows' one-level undo that undoes itself. The page answers 0 to EM_CANUNDO (a browser does not say).
- `msg` on a month calendar: `MCM_SETMONTHDELTA` (0x1014) gives the old delta back; `MCM_GETMONTHDELTA` (0x1013) the delta, or 1. The arrows move by it.
- `PSM_RECALCPAGESIZES` answers 0, as Windows does.

## The port's messages and events of v0.40.1 to v0.42.0 (added 21 Dec 2026, v0.29.0)

The renderer answers the messages and sends the notices oodialog-wasm v0.40.1, v0.41.0 and v0.42.0 added to the page, with the page's names and arguments (`oodialog-web.js` is the reference):
- `msg`: 0x300-0x302 (WM_CUT, WM_COPY, WM_PASTE), 0xB6, 0xCE, 0xD3, 0xD4 on edits; 0x15B, 0x15D, 0x15E on combo boxes; 0x183, 0x195, 0x19B on list boxes; 0x403, 0x404, 0x409, 0x410, 0x415, 0x416 on track bars; 0x1014, 0x1028, 0x1033, 0x1047, 0x1048 on list-views; 0x1106, 0x1107, 0x1110, 0x1113 on tree-views; 0x2005-0x2008 on any control; 0x1009, 0x100A on date-time pickers; 0x1004 on month calendars. Op `reposition` on a dialog.
- NOTIFY: CHANGING, INSERTED, DELETE, DELETEALL, KEYDOWNEX (list-view); SELCHANGING, DELETE, KEYDOWNEX (tree-view); KEYDOWN (tab); HOTITEM (button); VKEYTOITEM (KEYINPUT list box); TRACK with UP, DOWN, PAGEUP, PAGEDOWN, TOP, BOTTOM, ENDTRACK (track bar keys); SBCLICK, SBDBLCLK, SBRCLICK, SBRDBLCLK, SIMPLEMODECHANGE (status bar); RELEASED (month calendar, tool bar, re-bar); TBCLICK, TBRCLICK, TBRDBLCLK, TBCUSTOMIZE (tool bar); NCHITTEST (re-bar); VIEWCHANGE (month calendar).
- Ops: `view` on a month calendar (set with a view name, ask without); `delete` on a tool bar.
- Tool bars and re-bars dock as Windows: top; bottom with CCS_BOTTOM; their own rectangle with CCS_NOPARENTALIGN or CCS_NORESIZE.

## The clipboard (added 22 Dec 2026, v0.30.0, for winsystm.cls)

`clipboard(op, text)` on the renderer object: `get` returns the clipboard's text ("" for none); `set TEXT` puts it there and returns 0; `empty` clears it and returns 0; `has` returns 1 when there is text, else 0 (rxwinsys's values). js.cls's `typeof("clipboard")` is "function". winsystm.cls's WindowsClipboard is written on this call alone, so another renderer that offers it can use the same file. The player's `.ood-top` selector is the newest shown message box or dialog.

## Other programs' windows (added 22 Dec 2026, v0.31.0)

Nothing new in the renderer itself: Qt's own AT-SPI bridge exposes every ooDialog control (dialogs as "dialog", push buttons, check boxes, edits as "text", labels, the menu bar and its popup menus with their items, checked state and separators). winsystm.cls's WindowsManager reads and drives them, and any other AT-SPI program, through the estate's D-Bus connector. Qt 6.4 publishes no control ids on AT-SPI, so WindowObject~Id is 0.

## oodialog-wasm v0.43.0 (added 24 Dec 2026, v0.32.0)

Nothing new between the layer and the renderer: v0.43.0's layer changes are its own, plus winsystm.cls and SysIni, which it carries from this renderer (see above). The player's `select SELECTOR => A | B` selects several items in a list box that takes several (MULTI file dialogs), each as a control click; one name keeps the old meaning.

## Edits and overlapping controls (added 24 Dec 2026, v0.33.0)

- A MULTILINE edit honours NOBORDER (no frame) and NOWANTRETURN (Enter is the dialog's: its default button; Ctrl+Enter puts in a new line), as the page does and as upstream's createEdit means them (ES_WANTRETURN unless NOWANTRETURN).
- Overlapping controls: on Windows the control made first is on top of the ones made after it (new child windows go to the bottom of the Z order). On this renderer, as on the page, the control made last is on top. A program that lays one control over another sees the other order here; make the control that must be on top last, or do not overlap them.

## The player's regular expressions (added 24 Dec 2026, v0.34.0)

`expect WORD ... ==> /RE/` passes when the answer matches RE (a Qt regular expression), as `text=/RE/` does for a selector. For answers that hold handles, object paths or coordinates that change from run to run.

## Pictures decoded (added 29 Dec 2026, v0.38.0)

- `imagePPM(bytes, maxWidth, maxHeight)` on the renderer object (`.js~page["__ood"]`; `typeof("imagePPM")` is `function`): the bytes of a picture file as a binary PPM, `P6 w h 255`, one newline, then w*h*3 bytes R G B, rows from the top. On white; turned by its EXIF orientation; sRGB; made smaller, never larger, to fit maxWidth x maxHeight (0 or omitted: no limit). A failure answers `error: ` and the reason. The page has no such call (the browser decodes for it); ooPaint is its user.

## Multi-line edits and wrapping (added 29 Dec 2026, v0.38.0)

- A MULTILINE edit wraps at its width unless its options hold HSCROLL or AUTOSCROLLH, as Windows and the page. A horizontal scroll bar shows only with HSCROLL.

## SORT, UPPER, LOWER, CENTER and RIGHT (added 31 Dec 2026, v0.42.0)

- A list box or combo box with SORT places an item given by `add` after the last item not above it, capitals and small letters apart (CBS_SORT, LBS_SORT, and the page). `insert` puts it where it is told.
- A MULTILINE edit with UPPER or LOWER turns its text after the user changes it, a character for a character, so the caret stays; `setText` keeps the program's case. CENTER and RIGHT align its lines.

## NUMBER, the modified flag, tree order and the dialog's picture (added 31 Dec 2026, v0.43.0)

- A MULTILINE edit with NUMBER drops all but digits after the user changes it, line ends too, as the page; `setText` keeps the program's text. EM_GETMODIFY answers 1 once the user has changed the text.
- `TVM_SORTCHILDREN` and `tv.ins` with SORT order capitals and small letters alike, whatever the locale.
- `backdrop`: TILE repeats the picture. Without TILE it fills the client area, never smaller than the picture, and follows a resize (as Windows).
- Step `expect pixel SELECTOR @ x y ==> #rrggbb` (Qt dialect): the colour the widget shows there.

## The player's exerciser, and dialogs by title (added 1 Jan 2027, v0.44.0)

- Step `exercise SECONDS`: whatever the program shows is used once: every field, list, tab, menu item and button, message boxes answered, windows closed; a window that an action opens is used before its owner goes on. It acts only when the program waits for an event. Each action is written to stderr before it happens. Same order every time.
- `.ood-title >> text=X` and `.ood-dlg:has(.ood-title:has-text("X")) [>>] REST`: a dialog by its title. `.ood-static >> text=X` now looks at the text (before, any static would do). `viewport W H` sets the screen the program sees, also for `.SM~cxScreen`.
- `clientRect` of a THICKFRAME dialog is right before the dialog is shown.

## The size of a dialog (added 1 Jan 2027, v0.45.0)

- `op size W H` on the dialog itself is the whole window without the window manager's frame: a menu bar's height comes out of H. The window follows, and a THICKFRAME dialog stays sizable by the user.
- Before the dialog is shown, `clientRect` and `rect` already answer its real size.
- A dialog is brought within the screen's free area before it is shown, and again when its frame is known.

## Sound (added 1 Jan 2027, v0.46.0)

- `soundLoad name source`: a WAV as a data URL, or (here only) a file's path; answers its length in ms, 0 if it cannot be played. PCM of 8 to 32 bits, float of 32 or 64; of more than two channels the first two.
- `soundPlay name volume pan loop`: 0 to 1, -1 (left) to 1, 0 or 1; answers 1, or 0. `soundStop name` ("" ends all). `soundCount name`.
- `typeof` answers `function` for the four only where a sound could be heard; the first question opens the device.
- They are answered on the caller's thread and never wait for Qt. What is still sounding when the program ends is cut.

## Added 2 Jan 2027 (v0.48.0)

- A drawing (`gdi`) on a control is hidden, shown and moved with that control.
- Track bar: TBM_SETTICFREQ counts only with AUTOTICKS; TBM_GETNUMTICS answers the two ends and the marks between, 0 with NOTICKS; TBM_GETTIC gives the marks between the ends, in order.

## Added 2 Jan 2027 (v0.49.0)

- `CMD` with the codes of getting and losing the keyboard, when connected: edit 256 and 512, button, check box and radio button 6 and 7, list box 4 and 5, combo box 3 and 4. First the control that loses it. A list that drops down, and a menu, are passed over.
