# svn and cvs source control

- **Architecture:** Tom Dyer
- **svn and cvs design and code:** Muse (Meta Muse). Muse wrote everything
  from "Muse's README" on, as delivered on 12 Dec 2026.
- **Taking them into the designer (this first part):** Claude (Opus 5.5)

## Taken into the designer (v0.46)

- **Files:**
  - `plugins/svn/SvnPlugin.cls` and `plugins/cvs/CvsPlugin.cls`, Muse's
    code, with the designer's licence notice above Muse's header;
  - index entries in `plugins/index.txt`, as Muse proposed them;
  - `tools/plugins.rex` lays both out with the others.
- **Muse's tests:** `tests/t24_scm_plugins.rex` (Muse's test, renamed)
  with its stand-ins `tests/fakesvn` and `tests/fakecvs`. Muse's 76
  checks pass.
- **Against the real tools (Muse's main gap):** svn 1.14.3 and cvs
  1.12.13 could be installed here. The new `tests/t25_scm_real.rex` makes
  a scratch svn repository and a CVS root and module, and drives both
  plugins through:
  - list, open (exact text), status current and moved, commit;
  - nothing to commit (refused), and a commit from a moved ref (refused);
  - history and at;
  - for svn, a new folder committed with its file;
  - for cvs, a `$Id$` kept unexpanded.

  **24 of 24 pass at the first run: Muse's plugins work against the real
  tools unchanged.** Where a tool is not installed, its half is skipped,
  and the test says so.
- **Muse's note on the git plugin was right.** `\wordpos(...) > 0` raised
  syntax 34.901 for `.cls` and `.rexx` files, so listing a folder holding a
  class file failed. That was my code. Both places are fixed (`= 0`), and
  `t08_git` has a check that lists a `.cls` beside a `.rex`.
- **Where they are used:** the page's Repository... button, now. In the
  native designer, Repository is batch 4 of `PARITY.md`.

---

# Muse's README


Two source-control plugins for OodRichEdit / the ooDialog Designer,
mirroring the existing git plugin: `SvnPlugin` (Subversion) and
`CvsPlugin` (CVS). Each provides `scm` — list, open, status, commit,
history, at — answering the same lines the git plugin answers, with the
same refusal discipline (what fails is refused, 93.900, with the reason in
the designer's language). Both drive the real command (`svn` / `cvs`) in a
working copy by ADDRESS SYSTEM, outside a browser, as the git plugin's cli
way does. There is no broker and no API way: credentials are the tool's
own.

Architecture: Tom Dyer. The git plugin mirrored: Claude (Opus 5.5).
SVN/CVS design and code: Muse (Meta Muse), at Tom's invitation.
German: Muse (Meta Muse), for a native speaker to check.

## Files

| File | What it is |
|---|---|
| `SvnPlugin.cls` | `SvnPlugin` + `SvnCliBackend`; requires `OodPlugins.cls` only |
| `CvsPlugin.cls` | `CvsPlugin` + `CvsCliBackend`; requires `OodPlugins.cls` only |
| `test_scm_plugins.rex` | Headless tests (76 checks), no dialog |
| `fakesvn`, `fakecvs` | Fake CLI test doubles the tests run against (see Test record) |
| `README.md` | This file |

Nothing in the Designer package was changed to make them. The
`::requires` sits before the classes, as in `GitPlugin.cls` (the house
style for plugin files).

## Settings and refs

SVN (`svn`):

| Setting | Meaning |
|---|---|
| `workdir` | The working copy (its root: the folder holding `.svn`) |
| `folder` | Folder in the working copy/repository to list; blank for the root |
| `username` | User name, passed as `--username` when set; blank for svn's own |

There is deliberately no password setting: a password on a command line is
visible in process lists. Authentication is svn's own credential cache,
and every command carries `--non-interactive`, so the plugin never hangs
waiting at a prompt — it refuses with svn's reason instead.

A file's **ref** is its last-changed revision in the repository, as a
string (`"42"`), from `svn info -r HEAD`. Reads (list, open, status,
history, at) go to the repository by URL — the URL from the working
copy's own `svn info`, so a file added to the repository since checkout
still opens — and commit writes the working copy and commits the file,
refused when the repository revision moved since the file was opened.

CVS (`cvs`):

| Setting | Meaning |
|---|---|
| `workdir` | The working copy (the checked-out module, holding `CVS/`) |
| `cvsroot` | CVSROOT, passed as `-d` when set; blank for the working copy's `CVS/Root` |
| `folder` | Folder in the working copy to list; blank for the root |

A file's **ref** is its repository revision (`"1.3"`), from `cvs status`.
CVS revisions are per file, where svn's are global: two files' refs say
nothing about each other. Open and at read the stored text without keyword
expansion (`cvs update -p -kk`, head with sticky tags set aside by `-A`),
so the text the editor holds is the text that is stored, `$Id$` and all;
a new file is added with `-kk` to match. (`cvs commit` has no `-k`
option; the keyword mode is set when a file is added, and the round trip
is preserved because what is stored is unexpanded either way.)

## How each operation maps to commands

SVN:

| Operation | Commands |
|---|---|
| list | `svn list <url[/folder]>`, then `svn info -r HEAD` per `.rex`/`.cls`/`.rexx` file for its ref |
| open | `svn info -r HEAD <url/path>` (ref; refused if absent), `svn cat <url/path>` to a temp file |
| status | `svn info -r HEAD <url/path>` compared with the ref given |
| commit | moved check as status; write the working-copy file; `svn add --parents` if new and not already scheduled; `svn status` for nothing-to-commit; `svn commit -F <msgfile>` naming the file, or the highest new folder so new folders go with it; new revision parsed from `Committed revision N.` |
| history | `svn log -l 20 <url/path>`, plain format parsed (see below) |
| at | `svn cat -r <ref> <url/path>` to a temp file |

CVS (every command after `cd <workdir> && cvs -f [-d <root>]`, as CVS
works from inside the working copy and `-f` keeps `~/.cvsrc` out of it):

| Operation | Commands |
|---|---|
| list | the working copy's own `.rex`/`.cls`/`.rexx` files in the folder that CVS knows, `cvs status` each for its repository revision (see asymmetry below) |
| open | `cvs status` (ref; refused if absent), `cvs update -p -kk -A <path>` to a temp file |
| status | `cvs status` repository revision compared with the ref given |
| commit | moved check as status; new file's folder must already be under CVS; write the file; `cvs add -kk` if new and not already scheduled; `cvs status` state `Up-to-date` means nothing to commit; `cvs commit -F <msgfile>`; new revision parsed from `new revision: X;` / `initial revision: X` |
| history | `cvs log <path>`, revision blocks parsed, newest first, at most 20 |
| at | `cvs update -p -kk -r <ref> <path>` to a temp file |

Decisions worth naming:

- **Plain log parsing, no XML.** `svn log --xml` would need an XML parser
  the editor does not otherwise carry; the plain format is stable and the
  parser is tested against recorded-shape output. Its known ambiguity is
  inherited: a log message containing a line of 72 dashes ends its block
  early. The same goes for `svn info` field parsing (`Last Changed Rev:`)
  over `--xml`.
- **Existence is read from output, not exit codes.** svn and cvs versions
  differ on whether a missing node is a warning or an error, so
  `info`/`status` run with exit codes 0 and 1 both accepted and the answer
  is parsed. A tool that is not there at all is a distinct refusal
  (`signal on failure`, as the git plugin has it).
- **CVS list asymmetry.** Classic CVS has no repository listing, so list
  is the working copy's files that CVS knows. A file in the repository but
  not in the working copy is not listed (git and svn list the repository).
  `cvs status` asks the repository, so listing costs one status call per
  candidate file.
- **Nothing-to-commit** is detected before committing (`svn status`
  empty; CVS state `Up-to-date`) and again after, if the commit output
  carries no new revision. Both answer `STATUS refused` with the note, as
  the git plugin does.
- **Already scheduled** files (added by hand, or by an earlier attempt)
  are not added twice.
- Exact text and commit messages go through temp files (in `.svn/` /
  `CVS/`), as the git plugin does, so no line ending is lost in a stem.

## A note for the git plugin

Mirroring it surfaced a latent bug worth Claude's eye: in
`GitPlugin.cls` (v0.41, lines 203 and 300) the list filter reads
`if \wordpos(..., "rex cls rexx") > 0 then iterate`. In ooRexx the prefix
`\` binds tighter than `>`, so for a `.cls` file wordpos answers 2 and
`\2` raises syntax 34.901 ("Logical value must be exactly 0 or 1"); a
`.rexx` file (3) likewise. Listing a folder holding a class file fails;
`.rex` files (1) pass. These plugins use `wordpos(...) = 0` instead.

## Test record

Neither `svn` nor `cvs` is installed on the machine this was written on,
and they cannot be installed there, so the plugins have **not** been run
against the real tools. They are tested against `fakesvn` and `fakecvs`,
small shell test doubles (deliverables, headers say what they are) that
implement just the subcommands and output shapes the plugins use, in the
real tools' formats — `Committed revision N.`, svn log separator blocks,
`cvs status` fields, `cvs log` revision blocks, `new revision: X;` — over
plain directory stores. The parsers are therefore genuinely exercised;
what is not exercised is everything real svn/cvs do beyond those shapes
(network, authentication, merges, properties, sticky tags, ...).

`test_scm_plugins.rex` stages the fakes as `svn`/`cvs` on PATH, seeds
temp repositories and working copies, and drives both plugins through
list/open/status/commit/history/at, new-folder commit (svn) and its
refusal (cvs), already-scheduled files, a blank in a file name (svn),
moved-on refusal, nothing-to-commit, empty message, bad and empty paths,
not-a-working-copy, no workdir, bad revision, missing folder, German
setting labels, and the tool missing from PATH. Run headlessly under
local ooRexx 5.3.0 from a folder holding the deliverables plus
`OodPlugins.cls`, `OodNls.cls` and `OodUi.cls` copied from the Designer
sources (v0.41): **76 checks, all pass, exit 0**.

## Proposed plugins/index.txt entries

For the Designer owner to consider; nothing was edited. In the format of
the existing entries (no `paths` line: the only requirement is
`OodPlugins.cls`, as with the Boston Crab plugin):

```
plugin svn
  class = SvnPlugin
  main = svn/SvnPlugin.cls
  files = svn/SvnPlugin.cls
  provides = scm
  title.en = Subversion source control (svn)
  title.de = Versionsverwaltung mit Subversion (svn)
  summary.en = The program or class file in a Subversion working copy: open the repository version, see whether the repository moved on, commit with a message, see its history and any earlier revision. Through the svn command in a working copy outside a browser; its credentials are svn's own.
  summary.de = Die Programm- oder Klassendatei in einer Subversion-Arbeitskopie: die Fassung aus dem Repository öffnen, sehen, ob sich das Repository weiterbewegt hat, mit einer Nachricht committen, ihre Geschichte und jede frühere Revision sehen. Über den svn-Befehl in einer Arbeitskopie außerhalb eines Browsers; die Zugangsdaten sind die eigenen von svn.

plugin cvs
  class = CvsPlugin
  main = cvs/CvsPlugin.cls
  files = cvs/CvsPlugin.cls
  provides = scm
  title.en = CVS source control (cvs)
  title.de = Versionsverwaltung mit CVS (cvs)
  summary.en = The program or class file in a CVS working copy: open the repository version, see whether the repository moved on, commit with a message, see its history and any earlier revision. Through the cvs command in a working copy outside a browser; its credentials are CVS's own.
  summary.de = Die Programm- oder Klassendatei in einer CVS-Arbeitskopie: die Fassung aus dem Repository öffnen, sehen, ob sich das Repository weiterbewegt hat, mit einer Nachricht committen, ihre Geschichte und jede frühere Revision sehen. Über den cvs-Befehl in einer Arbeitskopie außerhalb eines Browsers; die Zugangsdaten sind die eigenen von CVS.
```

## Honest gaps

- **Not run against real svn or cvs** (see Test record). First real use
  should be against a scratch repository of each. Output shapes were
  taken from the tools' documented formats, not observed.
- SVN: `workdir` must be the working-copy root (the folder holding
  `.svn`); a folder inside a modern working copy is refused rather than
  walked up from. Commit does not update or merge: if the working copy's
  base is older than the repository's last change to the file, svn
  refuses the commit as out of date and the plugin passes its reason on —
  update the working copy first. Only blanks in names are URL-encoded;
  `#`, `?` and `%` in names are not handled. Externals, sparse working
  copies, locks and properties are untouched.
- CVS: no branches or sticky tags — open reads the head, commit commits
  to the head. New folders must be added to CVS by hand first (adding one
  makes it in the repository at once, which a refused commit should not
  have done); the commit is refused with a note saying so. List is the
  working copy's files only (above). On Windows the working copy must be
  on the process's drive (`cd` without `/d`). Existing files keep the
  keyword mode they were added with; open always shows the stored text.
- Both: a path containing a double quote breaks the shell quoting (the
  git plugin has the same exposure). Temp files live in `.svn/` / `CVS/`;
  if a `cat`/`update` fails after the shell created the temp file, it is
  left behind (the git plugin likewise).
- The fakes are test doubles with constant dates and simple stores; they
  prove the plugins' parsing and discipline, not the tools' behaviour.
- German texts are Muse's, for a native speaker to check, as the git
  plugin's are Claude's.
