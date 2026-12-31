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
| Group box | panel | |

Every other control (list view, tree, tab strip, date picker, menu, timer, components) is not on a phone
yet: the program says `-- NOT ON ANDROID` for it and leaves it out, and Run names it.

An event's code is a method of the screen's class. `use arg view, extra` gives what `.Android` hands over.
Every view is an attribute: `self~lbl1~text = self~txt1~text`. `self~close` ends the program. The form's
INIT code runs when the screen is up.

## The emulated phone

`OodAndroidPreview.cls` is `.Android`, `.AndroidView` and `.AndroidEvent` with the messages of `android.cls`,
drawn in an ooDialog window (`OodAndroidPhone.cls`). The studio puts it in the place of `android.cls` when
it runs a screen anywhere but on a phone. **Turn** turns it, **Keyboard** shows and hides its keyboard
(tapping an entry field shows it too), and the list has five sizes from a small phone to a tablet. A real
keyboard types into the field that was tapped. `OOD_PHONE_SCALE=0.6` in the environment sets its size.

It emulates what a program sees, not Android. A view is drawn to look like a phone's; how a real phone
draws it is the phone's. Not in it: `post`, `ask` and the wire, `nextEvent` (use `pump`), a canvas's
`savePicture` and `pixel`, pictures in image views, scrolling in a list or a scroll view. Density is 1.

## How it was checked

- `tests/t53_android.rex`, 23 checks: the program written, read back to the same design, and run on the
  emulated phone without a window: typing, a list, a check, a slider, the keyboard, the phone turned and a
  larger phone. The android package's own `nativehello.rex` runs on the emulated phone unchanged, and its
  `tools/rxa.rex check` passes the application made here.
- By hand, 31 Dec 2026, against `oorexx_android` 0.1-dev14: its `nativekit.rex` (every kind of view, the
  message box, the file picker) and `nativepaint.rex` run on the emulated phone with only the `::requires`
  line changed; a scripted finger worked every view, no error.
- `tests/ood/an01_android`: in the studio on Qt6 and in Chromium, Firefox and WebKit: run, a name typed,
  greeted, turned, closed; a new screen made.
- **Not run: a phone.** The program was written to `android.cls` as its text and its samples say; whether a
  screen made here looks right on Android is for the phone to say.

## Not yet

A view inside a panel (the design is flat); a phone's look on the design canvas (it shows the designer's
own boxes, at the phone's proportions); a label's alignment and fonts as properties; menus, tabs, tables;
a second screen and the way between them.
