# ooDialog for ooRexx/java — v0.1-dev21

Architecture: Tom Dyer, Alchemy project. This is an incremental Java renderer
implementation, written against the existing ooDialog/WASM v0.42.1
renderer seam. It is not a second implementation of the upstream 1,182
native methods.

## dev36 (2 January 2027, Claude (Opus 5.6))

The renderer is that of dev35; the tests reach further.

- All 65 of the port's tests were run on ooRexxjava's `rexxj`, for the first
  time since dev25: each ends in the same class as on native ooRexx.
- t31_kdeimages and t35_imagelists are played to the end, by reading the pixels
  of the pictures. So 37 of 65 pass in full, 26 are only probed, 2 have nothing
  to compare, and no test stops at an unknown step.
- t35 shows what had not been checked here: the icon, small icon, list and
  report views, masked pictures, and the state pictures of lists and trees.

## dev35 (2 January 2027, Claude (Opus 5.6))

The count of a track bar's tick marks is now the Windows one, by the ruling of
the clarify chat (REQ-00019193):

| a track bar from 0 to 100 | dev34 | dev35 |
| --- | --- | --- |
| NOTICKS, with marks set by the program | 4 | 0 |
| NOTICKS, after TBM_CLEARTICS | 2 | 0 |
| a frequency of 25 without AUTOTICKS | 5 | 2 |
| a frequency of 5 without AUTOTICKS, range 0 to 15 | 5 | 2 |
| the marks drawn after TBM_CLEARTICS | none | the first and the last |

From Microsoft's documentation and Wine, not measured on Windows. Microsoft's
page also gives the count as the range over the frequency, plus 2. Taken to the
letter that is one more than the marks that show when the frequency divides the
range (0 to 50 by 10: 7, and there are 6). This renderer gives 6, as Wine and
the page do.

The old numbers were expectations in TrackbarPaintTest and Layer411Test, both
ChatGPT's. The changed ones are my change: each is marked `dev35` with the name
of the page it follows, and every other check there is as it was. New in
TrackbarPaintTest: TBM_GETNUMTICS (which counts the two ends) and TBM_GETTIC
(which leaves them out) are checked together for 15 sets of marks.

The player of the port's tests knows two more steps, `mouse click` at a place
of a control and the colour at a place of the dialog, so t60, t61 and t62 are
played to the end and compared: 35 tests of 65 now pass in full, 2 have nothing
to compare, 2 stop at a step the player does not know, and 26 are only probed (a
window shows and closes), which is not a pass. t61 needs a sound device or a
null sink, so the package does not expect it.

## dev34 (2 January 2027, Claude (Opus 5.6))

- A vertical track bar was upside down: the low end is now at the top, as on
  Windows, Qt6 and, from layer v0.45.0, the page.
- A list box with MULTI turns one item on or off with a click or the space bar
  and leaves the others; the arrows move the caret only (`ToggleList`). EXTSEL
  was not known by that name, so such a list took one item only.
- A tab control with FOCUSNEVER never takes the focus.

New: StylesTest, 20 assertions. Its mouse and key part needs a display that
answers and says so when there is none.

## dev33 (1 January 2027, Claude (Opus 5.6))

Sound was cut short or lost in dev32, and pan did nothing. Recorded by lane
game-mobile (REQ-00018667) and recorded again here. dev32 opened a line for each
sound; its tests saw sounds start and stop but never what came out. Now one
thread adds up all that sounds on one stereo line, as GameMixer.java of
oorexx_game_mobile does (Claude (Opus 5.6), CPL 1.0); written anew for the
page's calls and formats. The line closes after five seconds of silence.

Measured from a PulseAudio null sink: six sounds, among them two at once, a loop
of 1.5 s and sounds to the left and right only, each of its right length and on
its right side; six openings of the line, nothing lost. Not heard by a person
yet, and not run with a real sound card.

SoundTest now checks the mixed samples themselves, without a device.

## dev32 (1 January 2027, Claude (Opus 5.6))

Sound, for `Play()` of layer v0.44.0: `Sounds.java`, by Java's own sound system,
with the page's four calls (soundLoad, soundPlay, soundStop, soundCount). Where
the machine has no sound device `Play()` answers 1, failure, as Windows does; it
answered 0 and played nothing before. Each sound has a line and a thread of its
own: with Java's `Clip` a new sound waited two seconds for the end of one that
was cut short (measured on Java 21 with ALSA's null device).

A rare hang is mended: Java's event thread and its X11 thread could wait for each
other for ever, when the pointer entered a window just as the first mouse event
was made by a program. Seen once, in the test player; the threads' stacks show it.

New: SoundTest, 28 assertions, run without a device and with the null device.
Not heard by anybody yet, and not run with a real sound card.

## dev31 (1 January 2027, Claude (Opus 5.6))

A dialog's picture without TILE fills the client area and is never smaller than
itself, as the page does from layer v0.43.3. It was repeated. Fault named by
the Qt6 chat for the page (REQ-00018163); the same was here. With layer v0.43.3,
tree items inserted with SORT and FIRST go to their places here too.

## dev30 (1 January 2027, Claude (Opus 5.6))

The renderer is dev29's. dev29 failed on Autobuild: its machine has British
settings, and three of the port's tests (t05, t34, t38) expect American dates.
`oodjsuite.sh` now runs the tests as en_US. Cause found by the clarify chat,
Claude (Opus 5.6), REQ-00018373. dev29 was not published.

## dev29 (1 January 2027, Claude (Opus 5.6))

Found by lane notnotes-oodialog, REQ-00018273: text that a person must read was cut.

- A static text wraps at words in its rectangle and starts at the top, as on
  Windows. Until dev28 it was one line in the middle, ended with dots. One line
  only for SIMPLE, LEFTNOWRAP and CENTERIMAGE, and where the rectangle is less
  than two lines high (the page's rule, so that a slightly wider font does not
  lose a whole word). Dots only for the three ellipsis styles; PATHELLIPSIS
  puts them at the end here, Windows puts them in the middle.
- A multi-line edit control wraps unless it has AUTOSCROLLH or HSCROLL. The
  line calls (getLine, lineIndex and the like) still count hard lines; on
  Windows they count the lines shown.
- A push button has no margin of Swing's own, so a short button shows its label.

New: WrapTest, 22 assertions. Not measured against real Windows: these three,
and two points of dev28 (31 typed in February gives day 1; Left and Right stop
at the ends of the date).

## dev28 (31 December 2026, Claude (Sonnet 5.6))

A date picker is now edited field by field for every format, as Windows' is.
Ruling of the clarify chat, Claude (Opus 5.6), REQ-00018001, on a question
from this lane. Also: the spinner's arrows step the selected field, a change
by the program ends a half-typed field, and the picker sends its own
SETFOCUS and KILLFOCUS (it sent none before). Its parts are named for tests.

ChatGPT's contract tests reached the picker's text through Swing's text
editor, which is gone. By the same ruling the way of reading changed
(`shownText()`), not what is checked: CommonControlsTest now checks the whole
text for 2024-02-29T13:14:15 (it checked only the month), and
RegionalDateTest and DateCallbackTest keep their expected values. New:
DateFieldTest, 13 assertions on impossible days, the ends, a half-typed field,
range limits and the "none" box.

Not compared with real Windows: day 31 typed in February starts the field again
(1), and Left and Right stop at the ends; both follow this project's page.

## dev27 (31 December 2026, Claude (Sonnet 5.6))

A bitmap button is named `ood-bmp` when its picture decoded, so that the
port's test t07 can find it. No change in what is shown.

## dev26 (31 December 2026, Claude (Sonnet 5.6))

The tool bar, its separators and the status bar are named `ood-tb`, `ood-tbsep` and `ood-stb`, so a test can
find them in Swing's tree. Nothing else in the renderer changed.

## dev25 (30 December 2026, Claude (Fable 5.2))

Four faults, each found by playing one of the port's own tests on this renderer:

1. connectNotifyEvent produced nothing. Every control now sends NM_CLICK, NM_DBLCLK, NM_RCLICK, NM_SETFOCUS,
   NM_KILLFOCUS and NM_RETURN when connected, as the page does (t30_usermsg).
2. A static text with NOTIFY sends its click and double click (STN_CLICKED, STN_DBLCLK).
3. childWindowFromPoint for a point outside the dialog answered the dialog's handle; it answers 0 (t28_scattered).
4. A message box owned by a dialog that was ending was closed with it and answered as if chosen (Yes for a
   Yes/No box): about 1 run in 10 of t02_timed. A box closed by its owner's disposal is shown again without an
   owner. The cause is read from the code and from the fix's effect (30 of 30 afterwards); the owner was not
   observed directly.

Also: a status bar part is named `ood-stbpart` and an up-down control `ood-ud`, for tests.
Gate: 25 programs pass.

## dev24 (30 December 2026, Claude (Fable 5.2))

A child dialog's root is named `ood-child`, as the page names it, so a test can find it in Swing's tree.
Nothing else in the renderer changed. The port's own tests: 16 pass (`oodialog-wasm/tools/oodjava/README.md`).

## dev23 (30 December 2026, Claude (Fable 5.2))

Architecture: Tom Dyer. Coding: Claude (Fable 5.2). The lane passed to this chat on 30 December.

1. `clipboard(op, text)`: the call `winsystm.cls`'s WindowsClipboard makes on a renderer (get, set, empty, has),
   on the system clipboard; a headless JVM keeps the text itself. `js.cls` answers "function" for it, and
   `stage.sh` stages the layer's `winsystm.cls`.
2. An edit control's WM_COPY, WM_CUT and WM_PASTE use that one clipboard. Before, they used a text of the
   renderer's own, so text copied by WindowsClipboard could not be pasted into an edit control.
3. A scroll bar control's keys send their code and then SB_ENDSCROLL without looking at the position, as Windows
   does (Wine, dlls/win32u/scroll.c handle_kbd_event): also at the range's ends; Home is 6, End is 7. Before,
   a key that could not move the bar sent nothing.

Gate: 25 programs pass; `tests/Dev22Test.java` now holds 45 assertions for dev22 and dev23.
The port's own tests: `oodialog-wasm/tools/oodjava/README.md` (11 pass on native ooRexx and on rexxj).

## dev22 (30 December 2026, Claude (Fable 5.2))

First run under a real interpreter off Tom's desktop: native ooRexx 5.3 with BSF4ooRexx, and Josep Maria
Blasco's ooRexxjava (`rexxj`), both on Linux with a virtual display, on layer v0.43.2 (this branch is
merged with main). Tools, tables and how to run it again: `oodialog-wasm/tools/oodjava/`.

- Of the port's 52 tests that were probed, all show their dialog and end cleanly on both interpreters
  (one on `rexxj` only when the probe waits for the program's drawing to finish).
- Two faults found and fixed: a date-time picker's range given as dates without a time
  (`CommonControls.DateTime.date`), and a bar created with its style where the rectangle would be
  (`SwingRenderer.barRecord`). Test: `tests/Dev22Test.java`, 14 assertions, in `build.sh`.
- Gate: 25 programs, 1,885 assertions.
- Still to do: `clipboard(op, text)` and staging `winsystm.cls`; Windows file names; Java dialects of
  the port's steps, so that its tests are played and not only probed.

## Design

```
existing Rexx dialog application  (::requires "ooDialog.cls")
                 |
oodialog-wasm/dist/ooDialog.cls   (unchanged)
                 |
oodialog-wasm/dist/oodWeb.cls     (unchanged native layer)
                 |
oodialog-java/rexx/js.cls         (the four js.cls host services)
                 | BSF4ooRexx already built into ooRexxjava
org.alchemy.oodialog.SwingRenderer
                 | Swing / AWT (Java Desktop)
                 |
            OS desktop
```

Source base: animatedads/oorexx, oodialog-wasm-v0.42, exact source
commit 1712a5b1ce6e3d3b8b9913acd4e50403a16574c1 (v0.42.1, upstream r14160).
The v0.42.0 renderer changes are from code commit 0499749bc4dde9756014ee6181199127557f7be8;
v0.42.1 adds a Rexx-only folder-browser fix. Dev13 is unchanged at
8c926a86fa2b4af6ed1796a2efff314189218ab0.
Dev11 remains at 61ae010fc459f14dba20adb2f529c0336c507dbe. Java runtime target:
[JosepMariaBlasco/ooRexxjava](https://github.com/JosepMariaBlasco/ooRexxjava),
whose `tests/bsf/basics.rex` demonstrates `.bsf~new()` on the host JVM.
No new native extension, browser or JavaScript engine is required.
Swing uses the JDK's normal OS desktop libraries.

All widget mutations and reads run on the Swing event-dispatch thread.
Swing listeners enqueue the existing five-field ooDialog event records.
The Rexx interpreter pumps and dispatches those records on its own thread,
including nested dialog loops; no Swing listener calls back into Rexx.
Modal windows are displayed asynchronously on the EDT, so the Rexx pump
can continue. Each bridge instance owns its own renderer, dialogs and queue.
Control records and arguments cross BSF as UTF-8 hex tokens, preserving
empty values and embedded 1D/1E/1F control separators.

## Build/test and run

From this directory, with Java 21:

```sh
sh build.sh
sh stage.sh
```

The first command compiles production Java and the headless contract suite.
The second stages the existing Rexx artifacts unchanged beside the host
`js.cls` from this directory. No generation of upstream classes is needed.

On a desktop, install an ooRexxjava distribution with BSF4ooRexx as described
by its upstream README; use its `rexxj` launcher, not a native interpreter.
Set the renderer's classes directory on its Java classpath and the staged
kit on its Rexx search path. Example for a POSIX shell:

```sh
export CLASSPATH="$PWD/build/classes${CLASSPATH:+:$CLASSPATH}"
export REXX_PATH="$PWD/build/kit${REXX_PATH:+:$REXX_PATH}"
# Copy witnesses beside js.cls/ooDialog.cls to avoid package path ambiguity.
cp tests/bridge.rex tests/ooDialogWitness.rex build/kit/
cp ../oodialog-wasm/tests/t01_simple.rex build/kit/
(cd build/kit && rexxj bridge.rex)
(cd build/kit && rexxj ooDialogWitness.rex)
(cd build/kit && rexxj t01_simple.rex)
```

The bridge witness checks BSF class creation, setting/getting text (including
embedded separators), BM_CLICK, nextEvent and Rexx dispatch. The existing
t01_simple.rex is the first unchanged ooDialog application witness: enter a
name, click Greet, then OK, and compare output against its upstream .expect
and .steps files. For graphical verification, copy and run the unchanged t03_views.rex and
t04_menu.rex as well, using their .steps and .expect files. The new
ooDialogWitness.rex is an automated end-to-end native-layer witness.
For just the two automated bridge/ooDialog witnesses, a launcher can set
`JAVA_TOOL_OPTIONS="-Doodialog.java.headlessTest=true -Djava.awt.headless=true"`.
Headless mode is opt-in and never silently substituted for a graphical run.
It does not qualify physical window behaviour.

## Qualification

dev21 implements the 3STATE checkbox's actual indeterminate drawing and
accessible state. Its checked model bit is true only for state 1, and
the action cycles 0/1/2/0. BM_GETCHECK preserves the distinct third state;
BM_GETSTATE follows the shared WASM checked-bit convention. Programmatic
state changes do not generate commands; clicks do. Disabled mixed controls
retain their mark and do not cycle. LTEXT places text before checkbox/radio
glyphs. 46 new assertions inspect actual offscreen pixels, state/readback,
accessibility, command records and disabled behaviour. Native look-and-feel
visual parity and physical input still require graphical qualification.


dev20 fixes the actual BSF/rexxj failure reported by Tom when starting the
unchanged christmas_colour.rex example: the color operation used
Color.decode on the shared Rexx layer's rgb(0,64,0) value. It now uses the
existing Gdi.color parser (palette hex or CSS rgb), including independent
background and foreground updates, scroll viewport colour, editable combo
colour and group title colour. A decorated control remains transparent for
its bitmap/SVG backdrop. 44 additional assertions cover the exact reported
wire value, actual offscreen pixels, ordinary controls and invalid input.
Tom's local temporary one-line parser fix on dev19 opened the unchanged
Christmas dialog under real rexxj/BSF; dev20 itself still requires live
qualification. The shared Rexx classes are unchanged.

The calendar and date/time picker also use the JVM FORMAT locale rather
than defaulting to US dates. The calendar footer uses the regional short
date with a four-digit year, day/month labels follow the locale, and the
first weekday follows regional week rules unless explicitly set. Short/long
date and time picker default patterns come from the JDK locale data;
setFormat overrides them and an empty format restores the regional default.
ISO wire values are unchanged. 69 new assertions cover en-GB, en-US, de-DE,
explicit overrides and ISO round trips. This uses Java locale defaults, not
custom OS-specific date pattern overrides; untranslated Today label and
non-Gregorian calendar/editor parity are not qualified.


dev19 extends bitmap/SVG backdrops into ReBar band hosts. The decoration
is transferred with the real Swing control on insertion, programmatic
reorder, band replacement, hide/show, and release to the dialog; the
original opacity and content-fill flags are restored if a control leaves
all supported hosts. No extra input widget is introduced. 59 new assertions
verify actual pixels, text, button event, scroll viewport flags and cleanup.
Arbitrary nested Swing containers and exact look-and-feel coverage remain
unsupported; this gate is offscreen rather than a live desktop witness.


dev18 adds interactive Swing ReBar grip dragging within a row. A five-pixel
threshold distinguishes a click from a drag; the target band is outlined
and the visible band order changes on release, without replacing or
reparenting its hosted controls. Hidden slots and row BREAK positions
remain stable. A drop outside the source row is cancelled; FIXEDORDER
prevents drag reorder but does not change the existing programmatic move
contract. NOGRIPPER removes the grip. Existing NCHITTEST and RELEASED
notifications are retained. The 45 new assertions exercise dispatched
Swing mouse events and actual offscreen target pixels. Physical mouse
capture, cross-row dragging, native band resizing and exact Windows
behaviour are not qualified.


dev17 paints explicit and periodic trackbar ticks, AUTOTICKS and NOTICKS,
vertical and horizontal ticks, opposite-side and BOTH placement, and the
ENABLESELRANGE highlight independent of the thumb position. Automatic tick
painting is bounded by track pixel length. The existing Wasm message return
values, selection queries and TRACK event protocol are retained. The Swing
BasicSliderUI geometry is an approximation (small controls may clip ticks);
this is pixel-tested offscreen, not native Windows or live desktop parity.


dev16 implements bitmap/SVG control backdrops for directly hosted Swing
controls, including tile, natural-size and stretch modes. Painting uses the
original control bounds and Z-order, with text and borders drawn over the
backdrop and no extra input-intercepting widget. Hidden controls are not
painted; movement, size changes and replacement preserve control handles
and input. Dev19 extends this to ReBar band children; unsupported nested
containers still reject backdrop calls. Look-and-feel
subcomponents such as opaque item renderers, scrollbars and calendar cells
may cover the backdrop. Background decoration intentionally removes the
standard button content fill. The 46 new control assertions check actual
pixels, overlapping controls, hide/show, move/resize, image replacement,
button event dispatch and edit contents.

PDF delivery can show page previews using the optional installed Poppler
`pdftoppm`, without adding a JVM dependency. The preview is asynchronous,
cancellable when the delivery window closes or the document changes, and
does not alter original PDF bytes or the existing print-service path.
The executable is selected by JVM property `oodialog.java.pdfRenderer`
(default `pdftoppm` on PATH; set to `off` to disable or a configured
executable path). At most the first 12 pages, 1400 pixels per edge and a
32 MiB input are previewed; the subprocess timeout is 20 seconds. Temporary
files use a private directory, arguments are passed directly without a
shell, and missing/failed/disabled renderer falls back to Open/Save.
This is an optional external native PDF reader: only use a maintained
Poppler installation for documents you trust. It is not a PDF parser in
the Java renderer and is not bundled. The 7 portable PDF assertions check
disabled, invalid and missing renderer behavior. The additional optional
real Poppler gate (`java -Djava.awt.headless=true -cp build/classes:build/tests
org.alchemy.oodialog.PdfPreviewTest --real`, from oodialog-java) ran 12
assertions: real multi-page PDF pixels, page size, 12-page cap, malformed
PDF rejection, and original bytes. This does not exercise the graphical
delivery window, physical printing or real rexxj t19.


dev15 implements a dependency-free Java2D SVG image subset at the existing
image registration/decoding seam. It handles static paths (all SVG path
command families, including elliptical arcs), common shapes, transforms,
viewBox scaling, inherited presentation attributes, simple class and inline
styles, local use references, fill rules, linear gradients, and stroke
styles. All twenty original KDE Breeze system icons are supported.
The original staged oodKdeIcons.txt base64 assets are verified byte-for-byte
against the upstream SVG sources. The four message-box image kinds use the
registered KDE art when available, with Swing's default icon as fallback.
The document-delivery preview also accepts supported SVG and keeps the
original document bytes intact for Save.

The decoder is intentionally not a full browser SVG implementation.
No scripting, external references, external CSS, text, filters, masks,
clipping paths, nested SVG viewports, group opacity, radial gradients,
arbitrary CSS selectors, or general SVG percentage-based geometry are
qualified. Unsupported drawable tags/paint references and malformed XML
fail explicitly; unsupported CSS rules are not applied. It rejects DTDs
and external entities, limits source size to 2 MiB, output to 4096 pixels
per dimension and 16 megapixels, and bounds traversal, path/gradient
complexity and raster work. SVG preview fails back to the existing
unavailable-preview panel rather than executing active content.

The Java gate adds 236 assertions (SVG geometry/pixels, transforms, arcs,
curves, cache replacement, delivery preview, malformed-input rejection,
all 20 original KDE assets, table identity, and message-box icon lookup).
An independent local Inkscape raster comparison, at the assets' native
16/64-pixel sizes, measured the mean absolute premultiplied RGBA channel
error for each image: 0.00 to 0.27 on a 0-255 scale, rounded to two decimals.
Inkscape is a comparison tool only, not a build/runtime dependency.
The original t31_kdeimages and other UI witnesses still require rexxj and
real display qualification. No downstream Rexx file has been altered.


dev14 responds to Rasen Falcon REQ-00013709 and REQ-00013723.
The Java renderer implements the v0.42 toolbar/rebar/calendar delta:
toolbar button removal by zero-based index, RELEASED before the button's
CMD before TBCLICK on physical clicks, right-release and second right-press
notifications, and unconditional TBCUSTOMIZE on a blank-area double click
for CCS_ADJUSTABLE. The existing Rexx layer owns the customization dialog.
Rebar sends rate-limited NCHITTEST (client coordinates, one-based band) and
RELEASED on gripper release. Toolbar/rebar CCS_BOTTOM docks at the bottom;
CCS_NOPARENTALIGN or CCS_NORESIZE preserves its rectangle. Calendar
mc.view supports month, year, decade and century, with title and cell
navigation, period paging and paired new/old VIEWCHANGE notices; selected
date remains unchanged until a day is selected. Grid/hit details outside
the monthly calendar are not fully implemented.

The 109 new headless checks drive actual Swing component mouse events,
verify queue ordering, subscriptions, coordinates, throttle, deletion,
docking, and calendar state changes. The new original upstream t52_barevents
and up17/customizeToolBarRc are included unchanged, but have not been run
through the real ooRexxjava bridge here. Physical window, pointer-capture
and customization-dialog behaviour require graphical qualification.

The file-drop gate retains the original Unicode filename when the JVM
filesystem encoding permits it, otherwise reports an explicit ASCII path
fallback; Unicode control text is still tested. Delivery's Save chooser
uses a safe ASCII default if its suggested filename cannot be represented
by the filesystem encoding. Real Unicode filesystem paths require a
UTF-8-compatible OS/JVM environment. Independent dev13 evidence from Claude:
1,125/1,125 under C.UTF-8, POSIX locale stopped the previous FileDropTest.


dev13 adds the standby-printer delivery operation already used by
`oodPrint.cls` and ooPaint. The JVM accepts the original four parameters
(name, MIME, hex bytes, title), returns the exact byte count, and presents
a modeless Swing panel with Print, Open, Save and Close. A replacement
delivery closes the previous panel. The original bytes are kept intact;
only the user's action writes a selected file, opens a temporary file or
prints. Malformed hex and payloads above 64 MiB return -1. Text preview is
literal, with a 2 MiB display limit; raster decoding has a 16 megapixel
preview limit. Save retains all the accepted bytes. PDF printing requires
a PDF-capable Java print service, otherwise the user can print from their
chosen viewer. Dev15 adds static SVG preview; dev16 adds optional Poppler PDF preview. No external
PDF or SVG reader is bundled and no file is automatically opened or printed.

`stage.sh` includes the unmodified upstream `oodPrint.cls`. To qualify its
real Rexx PDF path, collect the external estate PDF/font classes using
`../oodialog-wasm/tools/oodpdfkit.rex ALCHEMY_CLONE build/kit` with native
ooRexx, then copy and run `tests/print/t19_print.rex` from the WASM tree
using rexxj and the staged kit. The upstream .expect and .steps files are
the acceptance guide: list, text and report return their expected sizes;
missing returns -1; compare the saved PDF contents. Real print service,
desktop Open/Save and the t19 application have not been run here.
The 37 local document-delivery checks use the real dispatch, byte decoder,
file writes, Swing text/image previews and cleanup in headless mode.


dev12 imports the unchanged WASM v0.41.1 source tree. Rasen Falcon
REQ-00013699 specifies the delta from v0.40: reposition, new callers
of pointFont and tv.select, nine new named notifications, additional
statusbar, tree, tab and trackbar notifications and new numeric messages.
The renderer implements reposition within the display work area (embedded
dialogs left alone), paired selection notifications in either direction,
all nine notification names and the associated event records, plus the
new message handlers for edit, combo, list, trackbar, list/tree views,
date/time, month calendar and common controls. A 142-assertion Java
witness covers that new contract, including veto round-trip event order.

Limitations: KEYDOWNEX lock state is host-dependent; modifier-side state
is tracked within each view. Swing geometry, event timing and focus
are still desktop-qualification items. Combo horizontal extent and
date-picker month-calendar font retain the value; rendering those values
is partial. List-view icon spacing follows the browser values; page counts
are geometry-derived. Track ticks retain explicit positions for queries;
arbitrary individual tick drawing is not implemented. The edit undo
tracks one typing run, and clipboard operations are scoped to this renderer.
The original t50_messages and t51_events programs and expectations are
included unchanged; neither has been run under rexxj with dev12 here.

The real dev11 testing report from Tom (21 Dec): Java 946/946; editor
model t12-t15 214/214; original applications 1/101 (t01_simple, 100 unrun);
editor GUI 3/3 including real re03 drag/drop. ooDialogWitness passed with
a temporary gdiShow fix; bridge.rex failed because its setHandler call
passed two arguments instead of one handler object. dev12 applies Tom's
exact gdiShow nonempty argument array fix, the same no-argument precaution
for screen, and corrects the separate bridge witness. These fixes have not
been run on a real rexxj here. Do not transfer dev11 passes to dev12
without rerunning. Previously published dev11 test kit remains untouched.


dev10 adds standard-control renderer operations: font, group caption alignment,
grandchild key/focus dispatch, parent-relative overlay placement, padding,
tab stops, stable list/combo item identities and hit testing, and edit line
queries/tab size. Win32-compatible edit limits, password characters, scroll
messages, combo selection, list horizontal extent and progress colours now
have handlers. The four list-view, three trackbar and one edit message that
are inert in the WASM implementation retain that behaviour.

dev11 closes both outstanding named handlers, `dtp.cb` and `dtp.cbSize`.
The date picker requests unique callback fields in format order, deduplicates
FORMAT events by date and format, re-requests text on programmatic set, and
retains the original Rexx FORMATQUERY, FORMAT, WMKEYDOWN and USERSTRING wire
events. Callback values and minimum widths are rendered on Swing labels,
with field navigation and keyboard-driven answers. CANPARSE supports
commit/cancel without speculative date changes. The standard Swing date
editor is retained for ordinary formats.

ICO/CUR image containers now decode the largest supported embedded image:
PNG or uncompressed 1/4/8/24/32-bit DIB with palette, alpha and AND mask.
The test reads the original t36 resource icon and exercises the existing
renderer image action. Other icon encodings and CUR hotspot semantics
are not implemented. Dev15 adds SVG decoding for the documented static subset, including the upstream KDE system art.

Historical dev11 structural audit against WASM v0.40.0: 22/22 control kinds, 241/241 named
operations and 102/102 numeric message-family entries have handlers
(343/343). This counts handler presence, not behavioural or source-line
coverage. It includes messages deliberately inert in the WASM seam.
Combo popup hit testing, date field UI, tab-stop typography, native focus,
overlay geometry, and desktop scrolling need graphical qualification.
Password masking uses the Java echo character rather than WASM's fixed 42
response. Full ooRexxjava launch qualification remains outstanding. The
original Rexx OO layer and custom rich editor have not been replaced.


dev9 extends the renderer with AWT file-drop targets and the existing
`DROP` event / `dropPath`, `dropName`, `dropSize`, `dropFile`, `dropFree`
protocol. The normal route returns absolute local file paths; the optional
bounded chunk route uses base64 and does not copy files into a drop directory.
The witness exercises the same receiver using real files and a Java
Transferable, including 2,000,000 binary bytes, non-ASCII filenames, folder
filtering, nested dialog routing, disconnect, and registry cleanup. It also
checks list double-clicks, MULTI selection, dropdown LIST style, height,
selection and command notifications needed by the original file chooser.
For graphical qualification run the unchanged `t09_filedialog.rex`,
`t15_shell.rex` and `t45_dropfiles.rex` in the staged kit on ooRexxjava
with a desktop display. The file chooser is still the original POSIX-oriented
OodFileDialog Rexx implementation; Windows path semantics are not qualified.
Native AWT drag/drop on a real display is unqualified.

dev8 implements the existing view-edit and custom-draw wire protocols.
The new witness exercises program-controlled label editing, F2, Enter, Escape,
focus loss, veto, item deletion and reordering, visible-row custom draw with
serialized requests, UID/handle-based paint, colour/font overrides, drag
thresholds, scroll start/end and timer cleanup. The unchanged graphical
witnesses are `t37_lvtvevents.rex`, `up10/customDrawListview.rex` and
`up10/treeViewCustomDraw.rex` with their original resources.

dev7 adds a shared raster image-list decoder for list views, tree views, tabs,
toolbars and push buttons. The new witness checks crop pixels, exact RGB-mask
transparency, missing/invalid slots, list layout transitions, persistent row
IDs and selection, tree state and selected-node icons, tab insertion and
button states/margins. For graphical qualification use the unchanged upstream
`t35_imagelists.rex` and its original resources with the staged kit.

Local execution: OpenJDK 21.0.13.1, headless Swing; **1,523 assertions passed** (51 original + 115 view/menu + 71 GDI + 89 input/resize + 114 common controls + 80 editor/rebar/tooltip + 73 image-list/layout + 101 view interaction/custom draw + 82 file delivery/file dialog controls + 86 standard-control + 61 date callback + 23 ICO + 142 v0.41.1 layer compatibility + 37 document delivery + 109 v0.42 toolbar/rebar/calendar + 236 SVG + 46 control backdrop + 7 portable PDF preview assertions).
The test uses actual Swing components on the EDT, not a mock renderer:
geometry factor shape, dialog lifecycle, Unicode/embedded separators, text,
selection, check state, lists, combo boxes, progress bar messages, synchronous
and queued operations, unsupported operation exceptions, and event cleanup.
The new suite covers report-view columns and rows, stable row IDs, selection,
checks, focus, find/wrap, ordering, tree handles and hierarchy, expansion,
deletion, tab selection and menu parsing/command listeners. It directly
exercises JTable/JTree/JTabbedPane listeners on the EDT, including incremental
model insertion of 1,501 rows and 1,001 tree nodes.

dev3 tests real Java2D pixels and Swing component-tree composition: BGR
readback, transparent pixels, batch ordering, invisible back buffers,
publication counts, two independent DC surfaces, raster blit and clipping,
hatch brushes, text, flood fill, clipped scroll, tiled backdrop, resize reset,
destroyed-dialog skipping, and the 250 ms automatic publication timer.
No graphical desktop is required for these checks. To qualify the end-to-end
Rexx drawing path, run the existing t44_gdibatch.rex and t47_onepaint.rex
with their upstream witnesses on ooRexxjava, alongside the prior tests.

dev4 exercises actual Swing component geometry, synthetic AWT keyboard and
mouse events through the production routing functions, Windows virtual key
codes, modifier state, control and dialog event records, mouse capture and
release, hover timer, wheel delta, screen/client coordinate translation,
hit testing, trackbar change listeners, stationary and proportional edge pins,
control-relative pins, fixed width/height, minimum and maximum sizes,
tab-page client rectangles and the debounced size-move-ended events.
The hardware input path and window manager interactions still require a
display and the ooRexxjava runtime. Run the unchanged t08_keys.rex and
t13_resize.rex with their .steps and .expect in addition to prior witnesses.

dev5 checks five new control families using Swing controls and listeners:
toolbar insert/order/command IDs, enable/hide/check/check-group state,
raster image-list crop pixels, status parts and simple mode, docking and
resize, up-down buddy/range/wrap and accelerated repeat on a real Swing
timer (including release stopping repeats), calendar leap dates, day-state
mask, range, grid/hit-test geometry and notifications, and date/time
formatting, range clamping, none state and user notification records.
End-to-end desktop witnesses include t22_statusbar.rex, t23_toolbar.rex,
t38_dtpevents.rex and t41_udaccel.rex; the latter two have remaining
contract/presentation gaps listed below. They have not been executed here.

The ooRexxjava runtime and a display were not present in the qualification
environment. The BSF adapter, physical screen presentation, native-layer integration,
modality, keyboard interaction and unchanged ooDialog program are therefore
**not yet qualified**. The witnesses above are provided for the next gate.

dev6 adds the existing designer editor to the staging kit. The editor is
**OodRichEdit**, authored in Rexx in ../oodialog-designer/src, not a native
RichEdit or a replacement Java editor. stage.sh copies the existing
OodEdit*.cls and OodRichEdit*.cls byte-for-byte, plus the real
re01_editor.rex witness. The runtime must supply rxregexp.cls and its
implementation (OodEditSearch requires it). The editor model, guards,
provenance, assist, undo, language plug-ins and painting are not translated.

The Java witness checks the real text component used as the input proxy,
select-all and replacement, WANTRETURN delivery, NOTAB and owner-drawn
pixels, fixed-width font fallback for Courier New, program-owned scrollbar
range/position and drag/release events, ReBar band order/rows/child
reparenting/visibility, property-page embedding and parent default command,
tooltip fixed and callback text, title, measurement, show/pop/needtext and
list-row GETINFOTIP. These are renderer witnesses, **not** the Rexx editor's
end-to-end tests. With a desktop and ooRexxjava, execute the staged
re01_editor.rex and follow ../oodialog-designer/tests/ood/re01_editor.steps
and .expect; also run the unchanged t10_propsheet.rex, t12_tips.rex and
t25_rebar.rex. No native interpreter or mock editor is a substitute for this
qualification.

## Implementation scope and gaps

* Implemented first slice: dialogs, basic push buttons, two-state check/radio,
  static labels, frames, edit fields, list and combo boxes, progress bars,
  basic text/geometry/visibility/enable operations, message box answer routing,
  raster image loading, dialog destruction and command event delivery.
* dev2: report-mode JTable list-view, JTree tree-view, JTabbedPane tabs,
  JMenuBar and JPopupMenu, basic column/row/tree operations and event
  routing. The popup result is single-shot (selection or cancellation).
  The tree/list model handles and ordering live in Java, not a stand-in.
* dev3: Java2D GDI surfaces per dialog/control, lines, rectangles, arcs,
  pies, AngleArc, pixels, extent, multiline text, solid and hatch brushes,
  flood, raster BitBlt, clipped scroll, clear and owner-draw text suppression.
  gdiBatch preserves order and separators; gdiShow publishes all pending
  surfaces on the EDT, with the same 250 ms fallback as Wasm.
  It includes raster static images, dialog backdrops and bitmap buttons
  (normal/focused/pressed/disabled, frame, position, stretch).
  The surface limit is 16,777,216 pixels per target (two ARGB buffers);
  this is a Java-side memory guard, not a Win32/API limit. Java2D font
  selection and antialiasing may differ from Canvas/Win32; exact pixel
  equivalence and live focus/pressed bitmap-state presentation are unqualified.
  Direct control backdrops were added in dev16 and ReBar band children in dev19; arbitrary nesting and some look-and-feel details remain partial. ICO decoding was added in dev11 and static SVG in dev15.
* dev4: keyboard and mouse routing over the existing five-field event
  queue, virtual key state, focus ID in KEY, dialog Help/default/cancel,
  context menu and activation records, capture within the JVM, standard
  cursor mapping, windowAt, trackbar position/range/line/page/selection
  messages and TRACK notifications. ResizingAdmin uses the Wasm JSON wire
  schema and ordered proportional/stationary/relative pins, min/max limits,
  tab-page geometry and end timers. Programmatic size changes are synchronous
  in headless mode; desktop layout depends on Swing and the window manager.
  Native window resize proposals use BOTTOMRIGHT (the Wasm convention),
  rather than detecting platform-specific resize edges. System-wide mouse
  capture, custom cursors, exact cursor help/no glyphs, non-client events,
  physical interaction remains partial
  or unsupported. Real native geometry and overlapping-window ordering
  have not been qualified.
* dev5: toolbar buttons/separators, command routing and checks, raster
  image-list cells (normal/disabled/hot/pressed), docked status parts,
  text/tooltips/icons, simple mode, background and height, up-down
  position/range/base, buddy edit and acceleration, one-month calendar
  with first day, range, day-state masks, date selection and grid/hit
  queries, and date/time picker using JSpinner with basic Windows date
  format translation, standard date/time styles, range and SHOWNONE.
  The dropdown uses the same Month control; its live popup has not been
  qualified. Remaining limitations: toolbar image masks and indeterminate
  presentation, rebar, week numbers/multiple-month layouts, up-down
  buddy arrow keys, exact Windows date-field editing/wrapping, single-letter
  AM/PM rendering in the standard spinner. Callback fields and CANPARSE
  USERSTRING handling were added in dev11. Calendar/date-time style, focus and OS-specific rendering may
  differ; no complete Win32 or upstream ooDialog suite claim.
* dev6: OodRichEdit integration prerequisites, including program-controlled
  Swing scrollbar events (SB codes 0–8), owner-draw stacking and an accessible
  original caption, Courier-family monospace fallback, embedded child
  z-order and ancestor default/cancel handling. ReBar bands support layout,
  size, row breaks, movement, style, child ownership and release; ToolTip
  supports delayed fixed/NEEDTEXT, show/pop/relay and tree/list GETINFOTIP
  dispatch plus sizing and styling. The Java tooltip uses Swing popups only
  on a real display; headless tests cover logical visibility and events.
  ToolTip LINKCLICK, multi-tooltip overlap precedence, exact tooltip
  placement and live popup presentation remain unqualified/unsupported.
  ReBar drag handles support same-row reorder since dev18; programmatic
  move works across rows. Native cross-row dragging and exact sizing parity
  remain outstanding.
  Property-sheet page activation/apply/veto are already in the Rexx layer;
  live end-to-end sheet and editor semantics remain unqualified.
* dev7: four real Swing list layouts (REPORT, ICON, SMALLICON, LIST) share
  stable row models. Raster image strips support named lists, cropping,
  RGB masking, per-item normal/state images, tree selected images, tab
  images and push-button normal/hot/pressed/disabled/focus/default states.
  Layout/hit-test and button sizing are Swing approximations, not exact
  Win32 or browser pixel equivalence.
* dev8: in-place list/tree label editing through the existing BEGINEDIT and
  ENDEDIT notifications and editCancel veto. Only the existing Rexx handler
  can commit changed text. Custom draw supports the existing CD/ROWS and
  cd.paint protocol, one outstanding request per view, persistent row/node
  paint and subitem font/colour overrides. Left/right drag-start and list
  begin/end-scroll notifications are emitted with original wire arguments.
  This is notification support, not a complete OS drag/drop provider.
* dev9: local-file drops through AWT with the unchanged Rexx DROP event
  contract, direct path delivery, bounded binary reads, innermost subscribed
  dialog/control targeting and disconnect/destruction cleanup. List-box
  double-clicks and MULTI style, dropdown LIST style and size, plus selection
  commands needed by the existing Rexx file and folder dialogs. Headless
  protocol witnesses only; no end-to-end desktop claim.
* Partial: nested dialogs, fonts, focus,
  editable combo, scrollbar (widget only), image rendering
  (ImageIO raster, supported ICO/CUR frames and static SVG subset), message-box close behaviour.
  Views are partial: all four list modes and raster item image lists are
  implemented, alongside label editing, simple custom draw, drag-start and
  scroll notifications. Exact hit-test/size parity, tab-owner layout and
  native drag/drop completion remain outstanding.
  Physical mouse/keyboard interaction, menu accelerator and popup behaviour
  need graphical qualification.
* Outstanding: complete Win32 message subset, view refinements listed above,
  rebar and common-control refinements listed above, advanced resizing and tab-owner refinements,
  OodRichEdit runtime qualification, remaining GDI/bitmap and input refinements, resource provider,
  property sheets, full file/shell and physical drop qualification, real PDF preview window and printer/delivery qualification, accessibility parity
  and the full upstream sweep. This release must not be called a complete port.

Unsupported controls and operations fail explicitly with an exception
identifying the missing operation rather than silently reporting success.
Known shared-layer issue (v0.42.1): OodFileDialog~onSelect iterates the space-separated
selectedIndexes string as if it were an array. ncurses reproduced the multi-file selection
error; Java has confirmed the source mismatch, not reproduced it under rexxj.
Await the canonical WASM-layer fix rather than changing the shared files locally.

The next gate is real BSF and t01 execution, then renderer contract expansion
against the existing Wasm tests (101 groups reported by the upstream port),
with test counts tracked separately from the upstream native method count.

Licence: CPL v1.0, as with ooDialog/WASM. See LICENSE. The pre-existing Wasm
and Qt6 sources retain their own notices and are not modified.
