# An ooDialog form on the emulated phone, in native views

A design. Nothing of it is built. Architecture: Tom Dyer, who decides. Text: Claude (Opus 5.6).

## What is asked for

`oorexx_android` can show an ooDialog program in Android's own views: ooDialog's layer (`oodWeb.cls`)
speaks to a renderer, and `oodnative.cls` is a renderer written on the `.Android` class. The designer
should show an ooDialog form that way before it is on a phone.

## What is known

- Claude (Fable 5.2) ran `notnotes_oodialog` on a computer on 31 December 2026, without a window:
  `oodnative.cls`, `js.cls` with its three `AndroidWeb*` routines stubbed, `OOD_RENDERER=native`, and
  `android.cls` on the designer's `OodAndroidWire.cls`.
- The designer is itself an ooDialog program. The layer the form needs and the ooDialog the designer
  runs on have the same class and file names, and cannot both be loaded in one interpreter.
- `OodPhoneScreen` draws from the phone's model (`OodPhoneModel.cls`), and that model is fed by lines on
  a wire. The wire does not say that both ends must be in one process.

## Design A: a second process, with the wire between

The studio starts a second `rexx` with the phone's class path. The program runs there. What
`android.cls` posts goes over a local connection to the studio, which keeps the model and draws the
phone; touches and keys go back the same way.

- **Gives:** the form as it will look, and a program that can be used with the mouse.
- **Needs:** a carrier under `OodAndroidWire.cls`; questions that wait for an answer
  (`.Android~ask`) working across it; the second process ended when the window closes, also after an
  error; its output brought to the Output pane; error lines still found in the design.
- **Does not work in the browser:** the page has one interpreter and cannot start a process. A second
  web worker would be the equivalent there, and is work of its own.
- **Size:** about two versions. Most of the risk is in ending the second process cleanly.

## Design B: a check without a window

The studio starts the second `rexx`, lets the form open, asks for the views and their rectangles, and
ends it. The answer is a list: each control, the view it became, its place in dp, and findings. The
findings are: a control the renderer does not have, two views that overlap, a view outside the screen, a
view too small for a finger (less than 48 dp in height).

- **Gives:** what most often goes wrong when a dialog is put on a phone, as findings that lead to the
  control. It can be run in a test.
- **Needs:** the same class path and the same start as A, but the traffic goes one way, once.
- **Does not give:** a picture or a program to try. It cannot say that a form is pleasant to use.
- **Size:** about one version. Not in the browser, for the same reason.

## Recommendation

B first, then A if it is wanted. B builds the start of the second process, its class path and the
reading of its output, which A needs in any case, and it is useful alone. The rectangles can also be
drawn, not to be touched, by the present `OodPhoneScreen`: a still picture for little more work.

A mobile screen is often better designed on its own (`target` = `android`, `docs/ANDROID.md`). This
document is about existing dialogs that are to run on a phone as they are.

## To be decided by Tom Dyer

1. B, A, both in that order, or neither.
2. Whether the browser matters for this. If it does, the second worker must be looked at first.

## Not checked

The sizes above are estimates. Nothing here was measured or tried beyond the trial named above, and that
trial was with the package of that day, not with 0.1-dev41.
