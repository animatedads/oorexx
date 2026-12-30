# Portability: Windows, Linux and the page

- **Architecture:** Tom Dyer. The brief (12 Dec 2026):
  - Linux in the estate has D-Bus, and Windows ooDialog has DDE and OLE.
  - Where the names differ, a plugin should find the platform-bound calls
    and their equivalents, so that a program moves between Windows and
    Linux reasonably easily.
  - Look at ooRexx's Windows extensions and its Unix extensions. Many Unix
    extensions could be ported to Windows, and some Windows ones to Linux
    and WASM.
  - Compatibility classes (the clipboard and more) should sit beside
    ooDialog's classes as a library.
- **Design, code and table:** Claude (Opus 5.5)
- **Written by:** Claude (Opus 5.5), 12 Dec 2026
- **Package:** designer v0.52 (`plugins/portable`, `tools/portcheck.rex`,
  Code, Portability... in the studio)

## The map: `plugins/portable/portable.txt`

There are 60 entries, each covering one or more names. Each entry says:
- where the item exists;
- what it does;
- what each other platform (Windows, Linux, the page on ooRexx/WASM) has
  instead;
- whether one class could give the same calls on all three (`portable =
  yes | partly | no`, with the proposed class);
- for a few items, a call that is the same everywhere, which the plugin can
  substitute (`fix`).

What it covers, and where each part was checked:

| part | source |
|---|---|
| ooRexx's Windows extensions: `winsystm.cls` (WindowsRegistry; WindowsProgramManager, the DDE conversation with the Windows shell; WindowsEventLog; WindowsManager, WindowObject, MenuObject; WindowsClipboard; VirtualKeyCodes) and `orexxole.cls` (OLEObject, OLEVariant) | ooRexx git HEAD, `extensions/platform/windows/rxwinsys` and `ole` |
| RexxUtil's Windows-only functions (31) and Unix-only functions (6) | the two `SysRexxUtilFunctions.h` tables in ooRexx git |
| ooRexx's Unix extensions, `rxunixsys` (all 50 functions) | `unixextensions.pdf` of ooRexx 5.3.0 r13938 |
| SysQueryProcess choices that exist on one platform only (`TID`, `TPRIO` and `TTIME` on Windows; `PPID` and `PGID` on Unix) | the two `SysRexxUtil.cpp` files |
| `::requires` of the platform libraries, `ADDRESS CMD` and the Unix shells, Windows drive paths and Unix root paths | |

The Linux column names D-Bus where D-Bus is the answer:
- Klipper for the clipboard;
- dconf for settings;
- logind for shutdown;
- AT-SPI for driving other programs' windows;
- the estate's dbusoorexx connector as OLE's counterpart for programs that
  publish themselves on the bus.

`t30_portable` checks the map against the ooRexx it runs on:
- every routine the map puts on this platform is registered;
- every routine it puts only on the other platform is not;
- every fix's call is registered.

On Linux (r13938) all pass. Run on Windows, the same test checks the other
half. Checking this way found one error before it was published: Linux's
SysQueryProcess has no `TID` choice. The map now says so, and it flags
`SysQueryProcess("TID")` as Windows-only code.

## The plugin: `portable`

It provides `diagnose fix port`.
- **Findings.** The first use of an item gets one finding: what it is, where
  it exists, and what each target has instead. Later uses get "X again: see
  line N".
- **Severity.** A finding is a note when a counterpart exists, and a warning
  when the map says no portable form can exist.
- **Targets.** A setting, `windows linux wasm` by default. Code meant only
  for Windows and Linux can drop `wasm`.
- **Fixes.** Only where the same call exists everywhere:
  - `SysWinVer` becomes `SysVersion` (RexxUtil registers the one as the
    other);
  - `SysGetpid()` becomes `SysQueryProcess("PID")`.

  A fix is made only if the use is still at the same place.
- **How it reads code.** It reads code as ooRexx does:
  - names in comments (nested, across lines) and in strings are not uses;
  - nor is `x.WindowsRegistry` (a compound variable's tail) or
    `obj~SysKill` (a message).
- **`report(text)`.** A whole program's items, the lines where each is used,
  and the library plan.

The page shows its findings as it shows Boston Crab's. In the studio,
**Code, Portability...** shows the report for the generated program. Its
line numbers are the program's lines, as Code, Program... shows them.

## The command line: `tools/portcheck.rex`

```
REXX_PATH=plugins/portable rexx tools/portcheck.rex --to linux --plan FILE ...
```

The exit code is the number of items found.

Run on upstream's own Windows samples (`samples/windows/ole`, `rexutils`,
`misc`; 48 programs), it found 52 items:
- OLEObject 44 times and OLEVariant twice;
- `ADDRESS CMD` twice;
- the four drive functions of `drives.rex`.

Each of these checks out against the source. In comments and strings it
found nothing.

## The library it points to

The map's `portable` lines are the plan for the compatibility library. Each
proposed class keeps the Windows class's own method names, so moving a
program is a change of class name.

**Yes: one class can do it everywhere.**
- Clipboard (copy, paste, empty, isDataAvailable):
  - Windows: WindowsClipboard;
  - Linux: wl-clipboard or xclip, or Klipper over D-Bus;
  - the page: `navigator.clipboard`.
- Desktop (addDesktopIcon, deleteDesktopIcon, addShortCut), in place of
  WindowsProgramManager's DDE: a shortcut on Windows, a `.desktop` file on
  Linux.
- Printers (list, default, setDefault): RexxUtil on Windows, CUPS on Linux.
- Ini: SysIni's file format in plain ooRexx.
- VirtualKeyCodes: copied as it is.
- System: hostName, plus what `.RexxInfo` and SysVersion already give.
- Functions that already have a portable form: SysAccess (`.File~canRead`),
  SysGetDirList (SysFileTree, `.File~list`), SysUnLink (SysFileDelete),
  SysMkdirUnix and SysRmdirUnix, SysGetsizeofptr (`.RexxInfo~architecture`),
  SysCreatePipe (ADDRESS WITH), SysGetMessage (`::RESOURCE`),
  SysGetservbyname (the services file), SysPulseEventSem (post, then reset).

**Partly.**
- Settings, for WindowsRegistry: an application's own keys in the registry,
  a file, or `localStorage`.
- Process: kill, parentId, threadId; start and wait in place of fork.
- Volumes, for the drive functions: mount points on Linux.
- Console: cursor and screen size, over ncurses on Linux.
- Event logging through oorexx_logging, for WindowsEventLog.
- Files: link, symlink, read-only, extended attributes as NTFS streams.
- Shutdown through logind.
- Text encodings: UTF-8 and UTF-16 in ooRexx; other code pages need iconv.
- A local channel: a named pipe on Windows, a Unix socket on Linux.
- User name and home directory.

**No.** These have no portable form:
- OLE/COM against D-Bus or UNO: different object models, so an adapter per
  program;
- other programs' windows (WindowsManager);
- Unix signals, sessions and process groups;
- owners, chroot and umask;
- NTFS attributes and EFS;
- curses on Windows.

## Not done, and why

- **The library itself is not written.** The plugin and the map are what
  was asked for, and the map is the library's specification. Its classes
  sit beside ooDialog's classes, and on Linux and in the page they reach
  into the Qt6 renderer and ooDialog/WASM. Those are other chats'
  components (Claude (Opus 5.5), lane oodialog_qt6; Claude (Fable 5.2),
  lane oodialog_wasm). So the clipboard there is their call to add.
- **The D-Bus routes** (Klipper, dconf, logind, AT-SPI) are named, not run.
  The estate's dbusoorexx connector is still in qualification (sphere
  `oo-rexx-dbus`: native build NOT_RUN), so nothing here calls it.
- **The map's text is in English.** The plugin's own texts are in English
  and German.
- **Not run here:** Windows (the map's other half in `t30`), and the page's
  browser tests.
