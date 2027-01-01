# Screens for Android

- **Architecture:** Tom Dyer (31 Dec 2026: "a designer tool set, with drag and drop, for making an app
  which would run on Android. You will need to emulate a phone screen")
- **Design and code:** Claude (Fable 5.2), designer v0.94
- **Written by:** Claude (Fable 5.2), 31 Dec 2026
- **Stands on:** `oorexx_android` 0.1-dev11 to dev14 (lane oorexx-android, Claude (Fable 5.2)): its `.Android` class,
  `assets/rexx/android.cls`. Nothing of that package is copied or changed here.

## What it is

A form has a **target**. With none it is an ooDialog dialog, as always. With `android` it is a **screen**
for the ooRexx app on a phone: the same designer, palette, properties, code editor and flow chart, but

- its units are **dp** (a phone's own unit), not dialog units; a new screen is 360 x 568, a small phone
  less the app's bars;
- its controls are Android's **native views**; a new one has a size a finger can hit (a button 120 x 48);
- the program the designer writes uses `.Android`, not ooDialog;
- each view keeps its distance to the edges it is **anchored** to (the `anchor` property: LEFT TOP RIGHT
  BOTTOM), so the screen is laid out again when the phone is turned or its keyboard comes. LEFT and RIGHT
  together stretch it; neither keeps it in the middle.

| | |
|---|---|
| A new screen | **File, New Android screen** (or the form's `target` property: `android`) |
| Run | on a computer or in the browser: the **emulated phone**. In the studio on the phone itself: the Native tab |
| For the phone | **Tools, Make an Android application (.rxa)**: `Name.rxa` beside the form (it needs `zip`; without it the folder `Name.rxa.d`). Or save the program and open the `.rex` in the app |

## Which controls, which events

| In the palette | The view | The design's event is the view's |
|---|---|---|
| Push button | button | Click: click |
| Text | label | |
| Entry field (MULTILINE: a memo) | edit, memo | Change: change (its text) |
| Check box, Radio button | check, radio | Click: change (1 or 0) |
| List box, Combo box | list, combo | Selection changed: select (the item's number) |
| Progress bar, Track bar | progress, slider | Track bar: change (its value) |
| Drawing area | canvas | Draw: touch ("down x y", "move ...", "up x y") |
| Group box | panel; a view lying wholly inside it is made in it and placed within it (v0.98) | |

| List view (v0.95) | table: `columns` (title:width in dp), rows with `self~lv1~rows = .array~of(.array~of(...), ...)` | Item selected: select (the row's number) |
| Tab strip (v0.95) | `.AndroidTabs`: a strip of buttons, a panel for each tab | Selection changed: select (the tabs, the tab's number) |
| Tree view (v0.95) | `.AndroidTree`, on a list; `nodes` gives its first nodes | Selection changed: select (the tree, the node: `node~text`) |
| Date picker (v0.95) | a button with the date on it (yyyy-mm-dd); a touch opens Android's date picker | Date changed: (the view, the date) |
| Menu item (v0.95) | an entry of the app's menu, the three dots; a separator is left out | Click |

A text with the option CENTER or RIGHT is a label with that `gravity` (v0.95).

**A view on a tab's page.** Give the view the property `page` (`tab1:2`), as on a dialog. On a screen the
tab strip's rectangle is the whole of it: the strip of 44 dp and the page under it. The view is made in
the page and placed in it; when the tab strip is anchored to both sides, the page grows with the screen
and the view's own anchors hold in it.

The five rows marked v0.95 need `android.cls` of `oorexx_android` 0.1-dev21 or later.

Every other control (up-down, month calendar, timer, components) is not on a phone yet: the program says
`-- NOT ON ANDROID` for it and leaves it out, and Run names it.

An event's code is a method of the screen's class. `use arg view, extra` gives what `.Android` hands over.
Every view is an attribute: `self~lbl1~text = self~txt1~text`. `self~close` ends the program. The form's
INIT code runs when the screen is up.

## The emulated phone

Since v0.95 the emulated phone stands **under** the app's own `android.cls`, not in its place. That class
sends every operation through two routines of the app, `AndroidBatch` and `AndroidEvent` (the wire: records
apart by 1E, fields by 1F). `OodAndroidWire.cls` has two routines of those names. They keep the views in
`OodPhoneModel.cls`, and `OodAndroidPhone.cls` draws them in an ooDialog window. So the program runs on
the same `.Android`, `.AndroidTabs` and `.AndroidTree` as on the phone, and what the Android package adds
to its class is here the day it is added, as long as the wire's operation is known. An operation that is
not known here does nothing and is named once in the output.

The studio does this at Run: it reads `android.cls`, leaves out its two last lines (the external
routines), requires `OodAndroidWire.cls` in their place, and writes the result to a temporary file that
the program requires. Their file is not changed and is not in this package. It is looked for:

1. in the file named by `ANDROID_CLS`;
2. beside the designer's classes (the studio's page and the demo bundle have it there: their build takes
   the newest `oorexx_android` from the estate);
3. in the newest `oorexx_android_v*` under `ESTATE_PACKAGES`.

When it is nowhere, the studio falls back to `OodAndroidPreview.cls`: `.Android` with the messages it had
at 0.1-dev14. A screen with a v0.95 row of the table above is then not run; the status line says what to do.

The window runs on a thread of its own and the program's `pump` goes on beside it, as on the phone.
**Turn** turns it, **Keyboard** shows and hides its keyboard (tapping an entry field shows it too), and
the list has five sizes from a small phone to a tablet. A real keyboard types into the field that was
tapped. The three dots in the title open the program's menu. A date is asked for as a line of text.
Closing the window stops the program. `OOD_PHONE_SCALE=0.6` in the environment sets its size.

It emulates what a program sees, not Android. A view is drawn to look like a phone's; how a real phone
draws it is the phone's. Not in it: a canvas's `savePicture` and `pixel`, pictures (image views,
`.Android~image`), scrolling in a list or a scroll view, `compact`, `lines`, `toBack` and `toFront`
(taken, without effect). Density is 1. ooDialog's own native renderer (`oodnative.cls`) was not tried on it.

## How it was checked

- `tests/t54_androidwire.rex` (v0.95), 31 checks: the wire record by record (answers, errors, events asked
  for and not, a table, a panel, the menu, a box, a date, the phone turned); then `oorexx_android`
  0.1-dev24's own `android.cls` on it: its `nativehello`, `nativekit`, `nativepaint` and `nativeapp` with a
  finger on every view, unchanged; and a screen made here with a tab strip, a list view, a tree, a date
  and a menu: written, read back, run, every event seen.
- `tests/t53_android.rex`, 23 checks: the program written, read back to the same design, and run on the
  fallback (`OodAndroidPreview.cls`) without a window; the package's `tools/rxa.rex check` passes the
  application made here.
- `tests/ood/an01_android` and `an02_android_views` (v0.95): in the studio on Qt6 and in Chromium, Firefox
  and WebKit, on the wire: run, typed, greeted, turned, closed; the tabs, a row, the tree opened, the date,
  the menu, a box, the application made from the Tools menu.
- **Not run: a phone.** Whether a screen made here looks right on Android is for the phone to say.

## The design looks like the phone (v0.98)

A screen on the design canvas is drawn by the emulated phone's rules: teal buttons with capital
letters, entry fields as lines, a list view with its titles and its `rows` (`Apple;0.40|Saw;12.00`),
a tree with its nodes. Only the shown tab's page is drawn; a touch on the strip turns the page, and
choosing a control turns to its page. A group box is filled and drawn under what stands in it.
Code: Claude (Sonnet 5.6).

## Two screens and the way between them (v0.100)

Put both screens in one project. In an event of the first:

    .Second~new                            -- the second screen shows over this one
    d = .Second~new; d~lbl1~text = self~txt1~text      -- and is given something

- `self~close` in the second, or the phone's **Back** key, brings the first back as it was: its text, its
  chosen tab and its rows are kept. On the first screen Back is Android's own, and `self~close` ends the program.
- To know that a screen came back, give the first a method `returned` (Methods, New method): it is sent
  the screen that closed (`use arg screen`; `screen~txt1~text`).
- Each screen has its own title, menu, size events and background.
- The designer finds the screens a screen opens by `.Name~new` in its code, and adds the `::requires` for
  their programs when it saves the project, runs, or makes the application. **Run** takes every screen as
  it is in the project now, saved or not. **Make an Android application** puts them all in the `.rxa`.
- Each form is still one program and runs alone. When another program requires it, only its class is taken.
- The emulated phone has a **Back** button.
- The actions offered for an event are Android's on a screen (`text =`, `visible =`, "Open another screen
  of the project"); up to v0.99 they were ooDialog's, which a view does not understand.

A screen's views stand on a panel of its own (`self~oodRoot`), hidden while another shows. Code: Claude
(Opus 5.6).

## Letters and colours (v0.99)

| Property | On | In the program |
|---|---|---|
| `fontsize` (sp, 6 to 96), `bold` | text, button, entry field, check box, radio button, date | `font(size, bold)`; bold alone takes 14 sp |
| `fontsize` | list box, combo box, list view | `itemFont(size)`: the rows' letters, and the rows as high as they need |
| `colour`, `back` | text, button, entry field, check box, radio button, date | `color(letters, background)` |
| `back` | group box; the screen itself | `color` |

A colour is `#RRGGBB`; in the property grid a name (`teal`, `navy`) can be typed too. Nothing given means
Android's own look, and nothing is written. The design canvas and the emulated phone show them. On a phone
a background replaces the view's own: as `android.cls` does it, a button then loses its rounded shape and
an entry field its line, which neither picture here shows. Code: Claude (Opus 5.6).

## Not yet

An ooDialog form shown
through the app's `oodnative.cls` on the emulated phone.
