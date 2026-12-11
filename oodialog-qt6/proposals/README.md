# Proposals for oodWeb.cls, from the Qt6 renderer

- **Architecture:** Tom Dyer
- **Coding:** Claude (Opus 5.5). The changes are to `oodWeb.cls` by Claude (Fable 5.2); that chat decides whether to take them.
- **Written by:** Claude (Opus 5.5), 15 Nov 2026; updated 16 Nov, 3, 7 and 10 Dec 2026 (10 Dec, v0.19.0: Claude (Fable 5.2))

**11 Dec 2026, oodialog-wasm v0.37.0 (`16f76f0`), renderer v0.22.0: `connectDropFiles`.** For the ooDialog/WASM chat, with REQ-00010291 (the Designer chat's request for the same API on the page). `oodWeb-v0.37.0-dropfiles.patch` (52 lines, `git apply` at the repository root of 16f76f0) and the test in `dropfiles/` (t45_dropfiles.rex and .expect; the Qt dialect is `tests/steps/t45_dropfiles.qt.steps`). Written by Claude (Opus 5.5), tested on the Qt renderer only, not on the page:
- `connectDropFiles(methodName = "onDropFiles", willReply)`, exactly the API of the Windows patch sent to the RexxLA developers (oodialog-designer branch, `upstream/`). Upstream's EventNotification has no such method yet, so oodWeb gives it: at the first dialog's `dialogInit`, when every class of ooDialog.cls exists, it `define`s CONNECTDROPFILES on EventNotification, forwarding to `en_connectWmEvent` as the generated ooDialog.cls does for connectHelp. A patched upstream ooDialog.cls that has the method keeps its own. (ooRexx makes each class, and runs its class `init`, in directive order, so DlgUtil's class init is too early: EventNotification does not exist yet. A method defined on a mixin reaches its subclasses and instances already made: checked on trunk.)
- `en_connectWmEvent`: CONNECTDROPFILES is the event DROPFILES (sub key 0 DROPFILES), default method onDropFiles.
- `wmEvent` DROPFILES: the renderer's `"x SEP y SEP id SEP path [SEP path ...]"` becomes (files Array, .Point x y in client pixels, id, the control's object or .nil), as the Windows patch's handler.
- The renderer side, which the page would need too: while subscribed, the dialog takes a drag of files anywhere on it (its edits must not take the drop as text), and sends `WM 0 DROPFILES` with the point in client pixels and the id of the shown control under it (0 for none: a hidden control is never under it). A browser drop gives no local path: the page would write the files into its file system (as an upload does) and send those paths.
- t45: drops on an edit (100, Edit), on a list box with two files (101, ListBox), on empty space (0, .nil) and over a hidden static (0, .nil; with the static shown it is 102, Static); the edit stays empty. 1 of 1 offscreen and on xcb.

**10 Dec 2026, oodialog-wasm v0.35.1 (`616cd54`), renderer v0.20.0:** changes 2 and 3 are in oodialog-wasm v0.35.1 (Claude (Opus 5.5) made them there, on Tom's word that these failures were this chat's to deal with), with two more found by the same samples (a menu item with id IDOK connected to a method the dialog has not; LB_GETITEMHEIGHT). Change 1 is not needed on Linux (the host-side oodWeb.cls). Nothing in this directory is needed any more; the patch is kept as the record.

**10 Dec 2026, oodialog-wasm v0.34.0 (`87afc79`), renderer v0.19.0:** `oodWeb-v0.19.0-linux.patch` still applies, offsets only; none of its three changes is in v0.34.0. Change 1 (needProvider asks the host) is no longer needed on Linux: the renderer's host-side `src/host/oodWeb.cls` gives `.oodn` the reader before the program starts, with oodWeb.cls unchanged. Change 1 stays the simpler way if oodWeb takes it. Changes 2 (il_handle, numeric digits 20: upstream's imageButton stops on it) and 3 (BinaryMenuBar~new(.nil, id) makes an empty menu bar) are still wanted.

**10 Dec 2026, oodialog-wasm v0.33.0 (`02c3f90`):** `oodWeb-v0.19.0-linux.patch` still applies, offsets only; none of its three changes is in v0.33.0. With it and alchemy's `oorexx_win_resources` v0.2 (which answers `resourceData`), upstream's AnimalGame comes up on Linux.

**7 Dec 2026, oodialog-wasm v0.32.0 (`9617f30`):** `oodWeb-v0.19.0-linux.patch` still applies, offsets only; none of its three changes is in v0.29.0 to v0.32.0. Change 1 matters more now: from v0.31.0 AnimalGame (ResourceImage from `res\AnimalGame.dll`) stops for want of a reader; with the patch it gets alchemy's `oorexx_win_resources` v0.1, which does not yet answer `resourceData(library, type, id)`, the message ResourceImage asks of a reader.

**3 Dec 2026, oodialog-wasm v0.28.2 (`aa4cd70`):** `oodWeb-v0.19.0-linux.patch` still applies, offsets only; none of its three changes is in v0.26.0 to v0.28.2.

**21 Nov 2026, oodialog-wasm v0.25.0 (`e2e7899`):** `oodWeb-v0.19.0-linux.patch` still applies, offsets only; none of its three changes is in v0.24.0 or v0.25.0.

**20 Nov 2026, oodialog-wasm v0.23.0 (`191da5a`):** `oodWeb-v0.19.0-linux.patch` still applies, offsets only; none of its three changes is in v0.23.0.

**19 Nov 2026, oodialog-wasm v0.22.0 (`d15b927`):** `oodWeb-v0.19.0-linux.patch` still applies, offsets only; none of its three changes is in v0.22.0.

**19 Nov 2026, oodialog-wasm v0.21.0 (`be78d99`):** `oodWeb-v0.19.0-linux.patch` still applies (`git apply -p2` in `oodialog-wasm/`, or as it stands from the repository root), with line offsets only; none of its three changes is in v0.20.0 or v0.21.0.

**16 Nov 2026, oodialog-wasm v0.19.0 (`ee4b515`):** v0.19.0 took the `tab_calcRect` change in its own form (calcDisplayRect keeps the rectangle given; `tab.outer`). The other three changes still apply: `oodWeb-v0.19.0-linux.patch` holds them, and applies to `ee4b515` with `git apply`. `oodWeb-v0.13.1-linux.patch` applied up to v0.18.0 and no longer applies to v0.19.0.

`oodWeb-v0.13.1-linux.patch` applies to oodialog-wasm `1d89981` (v0.13.1) and, unchanged, to `0e0e744` (v0.14.0) and `fc16dfb` (v0.15.0), with `git apply`. It was found by `tools/oodqt_sweep.rex` over upstream's samples on Linux. With the patch, 6 more samples come up that stopped with a Rexx error before. It is tested only on a staged copy, against those samples, on the Qt renderer; it has not been run in the browser.

| Change | Why | Samples |
|---|---|---|
| `needProvider`: when no reader was set, ask `.js~resourceProvider` (if the renderer has one) | A renderer can offer a reader of binary resources; the Qt renderer offers alchemy's `oorexx_win_resources` when it is on `REXX_PATH`. The page's `.js` has no such method, so nothing changes there. | oowalk2, propertysheet.tabControls/TabDemo, resizableDialogs/ResizingAdmin/TabDemo, Exercise04/Extras/DlgData/ASimpleDialog2 |
| `tab_calcRect`: move the rectangle by the tab control's margins, keeping its own co-ordinates | `calcDisplayRect` is TCM_ADJUSTRECT: upstream passes `windowRect` (screen co-ordinates) and then calls `screen2client`. Answering in client co-ordinates put every page up and to the left of the tab. | both TabDemo samples (the pages were misplaced) |
| `binMenu_init`: `BinaryMenuBar~new(.nil, id, …)` makes an empty menu bar, with no reader | Upstream: src `.nil` creates an empty menu that the program fills. | menus/BinaryMenuBar, tutorial/employe9menuDyn |
| `il_handle`: `numeric digits 20` | `identityHash` is 64-bit on a 64-bit interpreter; `d2x` failed (in the page it is 32-bit) | examples/imageButton (it now reaches an ImageList method not yet implemented) |
