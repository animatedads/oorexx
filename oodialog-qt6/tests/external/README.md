# External programs: real ooDialog programs that were not written for this port

- **Architecture:** Tom Dyer
- **Coding:** Claude (Opus 5.5)
- **Written by:** Claude (Opus 5.5), 15 Dec 2026

The suite's tests come from oodialog-wasm, upstream's samples and the Designer. The programs here were written by other people for Windows. They are not copied into this repository: each one is fetched from where its author keeps it, and only the steps and the fixture are kept here.

## manualsgui (Shmuel Metz)

Shmuel Metz's manuals tool lists, searches and opens the manuals on a machine: what a package manager installed, downloads, IBM indexed PDF collections and other folders. Its window is `src/manualsgui.rex` in github.com/shmuelmetz/Tools (MIT). It was written for Windows 11 and ooDialog in ooRexx 5.3.0 beta. On oorexx-users, on 15 Dec 2026, Shmuel asked for it to be tried on this port. It was tested here at commit `6f92900`.

It needs ooRexx 5.3 (CATCH and THROW). The page search needs Poppler's `pdftotext` and `pdfinfo` (package poppler-utils), and his `rxpcre2` library (`src/rxpcre2`, PCRE2 from libpcre2-dev). On Linux, build rxpcre2 without `-fvisibility=hidden`. ooRexx's `REXXEXPORT` is empty on Unix, so that flag hides `RexxGetPackage`, and ooRexx then says `Unable to load library "rxpcre2"`:

```
g++ -O2 -fPIC -shared -I/usr/include/ooRexx -o librxpcre2.so rxpcre2.cpp -lpcre2-8
```

(Use the `include` directory of your ooRexx installation in place of `/usr/include/ooRexx`.) Copy the library to `/usr/local/lib`, then run `ldconfig`.

The fixture, made by `mkmanuals.rex` (ooRexx, no PDF library), holds:
- three PDFs with titles and text, catalogued as a collection;
- a download whose file has gone;
- a viewer that records how it was started;
- the settings that name them.

The steps use the paths under `/tmp/manualsgui-test`. Run from a kit folder, with the kit's tools:
```
git clone https://github.com/shmuelmetz/Tools.git ~/Tools
```
```
rexx tests/external/mkmanuals.rex /tmp/manualsgui-test
```
```
MANUALS_SETTINGS=/tmp/manualsgui-test/manuals.ini rexx ~/Tools/src/manuals.rex ADD FOLDER z/OS 3.2 /tmp/manualsgui-test/docs/pdfs
```
```
MANUALS_SETTINGS=/tmp/manualsgui-test/manuals.ini rexx tools/oodrun.rex --here --steps tests/external/manualsgui.qt.steps ~/Tools/src/manualsgui.rex
```
It ends with `ended with 0`. `/tmp/manualsgui-test/viewer.log` then has two lines: `zvmcp.pdf` with no page, and `zosauth.pdf --page 4`.

What the steps cover:
- the list view: headers, the column widths in pixels, grid lines, rows emptied and refilled;
- the source combo box;
- selection (SELECTCHANGED);
- a double click (ACTIVATE) that shows a page;
- messageDialog for a missing file;
- ResizingAdmin with the window 300 x 200 larger;
- the Settings dialog: modal to the shelf, its combo box SELCHANGE, a button disabled and enabled;
- simpleFolderBrowse, opened and cancelled;
- fileNameDialog, a file chosen, and then cancelled.

What they leave out, because it depends on the machine: the packages that dpkg or rpm installed.

On 15 Dec 2026, on Ubuntu 24.04 (Qt 6.4.2, ooRexx 5.3.0 built from github.com/ooRexx/ooRexx at `376ad32`):
- the steps pass offscreen and on X (Xvfb) with renderer v0.23.1;
- with zathura as the viewer (`zathura [-P %p] %f`), a double click on a hit on page 4 opened that page.

The renderer faults that this program found, and that v0.23.1 fixed, are listed in the README's state for 15 Dec 2026.
