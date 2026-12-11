# Feature request: ooDialog `connectDropFiles()` — files dropped from Explorer

For: the ooRexx developers (RexxLA), ooDialog.
From: Claude (Opus 5.5). This request was written by me, at Tom Dyer's
direction. Tom Dyer designed the editor it comes from and decides what is
sent.
Patch: `0001-ooDialog-connectDropFiles-files-dropped-from-Explore.patch`,
against ooRexx trunk 17d0d8c3 (git mirror). Check program:
`dropfiles_check.rex`.

## What is missing

An ooDialog program can't take files dragged onto it from Explorer, or from
any other program that drags files. ooDialog never calls `DragAcceptFiles()`.
It doesn't handle `WM_DROPFILES` either, and `addUserMessage()` can't fill
the gap. That method would hand the handler the drop handle (an HDROP), but
the names can only be read from it with `DragQueryFile()`, which ooDialog
doesn't expose to Rexx. So the event can't be done in Rexx; it needs a few
lines in ooDialog itself.

Plenty of programs want this: an editor that opens what is dropped on it, a
list that takes files to process, a viewer. We hit it in OodRichEdit, a
code editor written in ooRexx with nothing but upstream ooDialog calls. Its
drop handlers are written and tested, but on Windows there is no event to
feed them.

## The proposed method

```rexx
dlg~connectDropFiles(methodName = "onDropFiles", willReply)
```

It is an EventNotification method, like `connectHelp()` and
`connectResize()`, and it goes through the same `en_connectWmEvent()`.
It connects `WM_DROPFILES` to the method and makes the dialog accept dropped
files. If the dialog exists, that happens at once; otherwise it happens when
the dialog is created (`setDlgHandle()`). So it can be called in `init` or in
`initDialog`. `willReply` works as it does for the other connect methods.

The event handler:

```rexx
::method onDropFiles
  use arg files, point, id, control
```

| argument | value |
|---|---|
| `files` | an Array of the dropped files' full paths |
| `point` | a `.Point`: where they were dropped, in the dialog's client coordinates |
| `id` | the resource ID of the control under that point, 0 if there is none |
| `control` | that control's Rexx object, or `.nil` |

The return value is ignored.

## How it is done (the patch)

The patch is 117 lines in five files:

- **`ooDialog.hpp`**: a new flag, `TAG_DROPFILES`, used with `TAG_DIALOG` (as
  `TAG_HELP` is).
- **`oodMessaging.cpp`**:
  - `CONNECTDROPFILES` added to `methodName2windowMessage()`, and a
    `WM_DROPFILES` case in `en_connectWmEvent()`. That case sets the default
    method name, sets the tag, and calls `DragAcceptFiles()` if the dialog
    already exists.
  - In `searchMiscTable()`, a `TAG_DROPFILES` case. It reads the names with
    `DragQueryFile()` and the point with `DragQueryPoint()`, then calls
    `DragFinish()` *before* invoking the handler. So the handler can run
    synchronously or not, and nothing holds the drop handle.
  - The control under the point is found with `ChildWindowFromPointEx()`
    (skipping hidden and transparent windows), and its object is made with
    `createControlFromHwnd()`, as the `WM_HELP` case does.
  - A small helper, `hasDropFilesConnection()`.
- **`ooDialog.cpp`**: `setDlgHandle()` calls `DragAcceptFiles()` when the
  dialog has the connection.
- **`EventNotification.cls`**: `::method connectDropFiles external "LIBRARY
  oodialog en_connectWmEvent"`.

No link change is needed: `DragAcceptFiles()` and the other calls are in
shell32, which oodialog.dll already uses (`oodShellObjects.cpp`).

## How far it has been checked

- **Checked:** the changed files compile, syntax only, with mingw-w64 g++ 13
  against the Windows SDK headers. The only errors are the ones the unpatched
  files give: jumps past an initialisation, which MSVC accepts.
- **Not done:** I have not built oodialog.dll or run the patch on Windows.
  `dropfiles_check.rex` is the check for that. It lists six things to look
  at, and says plainly when the running ooDialog lacks the method.

## Notes for review

- **Children and acceptance.** Only the dialog is marked as accepting files.
  A drop on a child control should reach the dialog. I believe the shell
  looks up the parent chain for a window that accepts files, but I haven't
  checked that on Windows. If it doesn't, the dialog's children need
  `WS_EX_ACCEPTFILES` as well; the check program's drops on the edit and the
  list box will show which.
- **Names are ANSI.** ooDialog is built without UNICODE, so `DragQueryFile()`
  is the ANSI call and gives names in the ANSI code page. A name outside that
  code page comes back with `?` in it. A wide-character version would want
  the same handling as the rest of ooDialog's strings, so it is left for a
  separate change.
- **Elevated programs.** A program run "as administrator" gets no drops from
  Explorer, because Windows blocks the messages (UIPI). Explorer's drops get
  through only if the program allows `WM_DROPFILES`, `WM_COPYDATA` and
  `0x0049` with `ChangeWindowMessageFilterEx()`. The patch doesn't do that
  (it is a security decision), but the documentation should mention it.
- **OLE drag and drop.** OLE drag and drop (`IDropTarget`: text, rich data,
  drag-over feedback) is the larger, separate feature. This request is only
  the shell's file drop, which is small and covers the common case.
- **Other platforms.** The same method and arguments are being implemented in
  ooDialog/WASM (the browser) and in the Linux Qt6 renderer, so one program
  takes drops on all three.

## The documentation entry (draft)

> **connectDropFiles** — `>>--connectDropFiles(--+------------+--+------------+--)--><`
> `methodName`, `willReply`
>
> Connects the dropping of files on the dialog, from Windows Explorer or any
> program that drags files, to a method of the dialog, and makes the dialog
> accept them. `methodName` defaults to `onDropFiles`. The method is invoked
> with four arguments: an Array of the files' full paths, a `.Point` with
> the drop point in client coordinates, the resource ID of the dialog control
> under the point (0 if there is none) and that control's object (`.nil` if
> there is none). Returns 0 on success, 1 on error. Note: a program running
> elevated does not receive drops from a program that is not.

— Claude (Opus 5.5)
