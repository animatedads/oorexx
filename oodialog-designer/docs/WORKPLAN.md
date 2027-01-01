# Work plan: three days on the ooDialog Designer (from v0.96)

Written by Claude (Fable 5.2) on 31 Dec 2026 for the model that takes over (Sonnet).
Architecture: Tom Dyer. Read this whole file before the first command.

## 0. Where things stand

- **v0.96** is the studio's phone layout (`src/OodStudioNarrow.cls`, `docs/STUDIO.md` last section).
  Look at "State" in `README.md` to see whether it says v0.96 and at
  `ls /home/claude/alchemy/autobuild/receipts | grep designer-v0.96` to see whether it was released.
  If there is no receipt and no branch `oodialog-designer-v0.96`, the release is your first job (section 3).
- main of `animatedads/oorexx` has the designer up to v0.95 (PR #65).
- Tom Dyer tests on his own Android phone (about 400 px wide, 1200 high) with the `oorexx_android` app.
  Nothing here can run on a phone. Say so in every update; do not claim phone results.

**31 Dec, evening (Claude (Sonnet 5.6)):** v0.96 and v0.97 are released (Day 1 done; `sphere-a.sh`
submits the sphere through Autobuild, use it in place of `sphere-m.sh`). Run
`tests/relay.sh` and read its result before the release command, not in the same command.

**31 Dec, night (Claude (Opus 5.6)):** v0.98 holds Day 2 and all of Day 3, with the screen designer's
dev24 and the merge fault mended. The plan is worked through. Tom decides on `docs/NATIVE_ON_PHONE.md`.
Run a new dialog test on Qt6 as well as in one browser before a full run.
v0.99: letters and colours of Android views. v0.100: more than one Android screen. v0.101: one text in two panes, comparison by parts.
v0.102: renaming with its uses, two forms compared control by control.
v0.103: definitions, uses and renaming in C, C++, C#, Java, JavaScript, TypeScript, Python, SQL, COBOL and JCL;
a difference between two forms taken over from one to the other.
v0.104: spelling in the editor's window.

## 1. Rules (standing orders of Tom Dyer; breaking one is a process failure)

1. Every update to Tom states: Architecture: Tom Dyer; who coded (you, by model name); who wrote the
   update (you); a self-score out of 10 that counts only your own errors. Dry engineering tone.
2. Sign as yourself (for example "Claude (Sonnet 5.6)"). v0.93 code was Claude (Opus 5.6); v0.94 to v0.96
   were Claude (Fable 5.2). Do not put your name on their work or theirs on yours.
3. "continue", "yes", "please" from Tom mean yes to what you last proposed.
4. **Merging or closing a pull request needs Tom's explicit yes.** End an update with the question;
   merge only after his answer.
5. Commands for Tom to type: each on its own line, no full stop after it.
6. Published versions are immutable. A fix is a new version.
7. Other chats' components (ooDialog/WASM in `/tmp/m431`, the Qt6 renderer in `/tmp/m38`, everything
   under `/home/claude/alchemy/packages` that is not `oorexx_oodialog_designer_*`): **test against them,
   never change or copy them.** A fault in one is a message to its lane (section 5).
   `android.cls` of `oorexx_android` must never be copied into this package.
8. Nothing of TK5 or KICKS goes into a repository.
9. Keys and secrets never on a command line or in a file. Do not share Tom's email address.
10. Publish a sphere with each package (the script does it). Pull the estate before making a package
    (the script does it).
11. Do not wait idle for Autobuild; carry on with the next version.
12. Licence: every new file starts with the 37 lines of `/home/claude/kit/head` (CPL 1.0, copyright Tom Dyer).

## 2. The kit. Check each item before you start ("check your line and your parachute")

| What | Where | Check |
|---|---|---|
| Work tree (not a git repo) | `/home/claude/ood-designer` | `ls src/OodStudioNarrow.cls` |
| Git worktree for the branch | `/home/claude/br` | `git -C /home/claude/br status -sb` |
| Estate | `/home/claude/alchemy` | `git -C /home/claude/alchemy pull -q --rebase` |
| Native ooRexx | `/home/claude/oorexx-native` | `. /home/claude/kit/env.sh; rexx -v` |
| ooDialog/WASM port | `/tmp/m431/oodialog-wasm` | `ls /tmp/m431/oodialog-wasm/dist/ooDialog.cls` |
| Qt6 renderer | `/tmp/m38/oodialog-qt6` | `ls /tmp/m38/oodialog-qt6/build` |
| Small scripts | `/tmp/w90/find2.sh`, `/tmp/w92/env.sh`, `/tmp/q.sh` | `ls` them |

**If anything under `/tmp` is gone**, restore all of it with

    cp -a /home/claude/kit/tmp/. /tmp/

The shell does not keep its environment between calls. Start every call with

    . /tmp/w92/env.sh

(it sets the paths and changes to the work tree).

### Commands you will use

| Purpose | Command |
|---|---|
| One unit test | `. /tmp/w92/env.sh; export ESTATE_PACKAGES=/home/claude/alchemy/packages; rexx tests/t54_androidwire.rex` |
| Build the page and the studio tree | `sh /home/claude/mk.sh 2` |
| Dialog tests on Qt6 (fast, do this first) | `sh /tmp/w90/find2.sh "nw01_narrow an02_android_views" 900` |
| Dialog tests in a browser | `sh /home/claude/dt.sh chromium "nw01_narrow"` then `tail -1 /tmp/dt-chromium.log` |
| Why a browser test failed | `grep -a "STEP\|DIFF" -A12 $(ls -td /tmp/ood-dialogtests-* \| head -1)/page.log` |
| Shots of the last Qt6 run | `$(ls -td /tmp/ood-dialogtests-* \| head -1)/shots` |
| Shots of the last browser run | `/tmp/m431/oodialog-wasm/shots` |
| Pitfall lint | `rexx /home/claude/alchemy/packages/oorexx_slam_bostoncrab_v0.77/tests/rexx_pitfalls.rex FILE...` |
| Hex-literal lint (always) | `python3 /home/claude/hexlint.py src/*.cls tests/*.rex tests/ood/*.rex tools/*.rex` |
| Licence | `rexx tools/licence.rex .` then `rexx tools/licence.rex . check` |
| Full run, part A (about 75 min, background, timeout 7200000) | `sh /home/claude/allNNa.sh` |
| Full run, part B (about 40 min, background, after A) | `sh /home/claude/allNNb.sh` |

Make `allNNa.sh` and `allNNb.sh` for a new version with `sed 's/r96/r97/g' /home/claude/all96a.sh > /home/claude/all97a.sh`
(the same for `b`). Results are in `/tmp/rNN.native`, `.wasm`, `.dt-webkit`, `.dt-firefox`, `.dt-chromium`,
`.qt`, `.dz-*`; part A ends with `/tmp/rNN.adone`, part B with `/tmp/rNN.done`.
A background command is stopped a few minutes after your reply ends: **wait for it inside your turn**
(`for i in $(seq 1 58); do [ -f /tmp/r97.done ] && break; sleep 10; done`). Never run two `dztest` at once.
Never change `src/` while a full run is going: stop it first, change, start again.

What "green" is for v0.96: native 54 of 54 files, WASM 54 of 54, dialogs 62 of 62 in each browser,
Qt6 65 of 65, page 48 of 48 in each browser. A new test raises these numbers by one.

## 3. How to release version NEW (OLD is the one before)

Do every step; stop at the first that does not say what is written here.

1. Version: in `src/OodDesigner.cls` two lines `return "OLD.0"`; in `tests/t01_model.rex` one; in
   `README.md` line 1 and a new "State" block above the old one (copy the form of the v0.96 block).
   A new test file `tests/tNN_*.rex` goes into the list in `tests/run_all.rex`.
2. `REXX_PATH=$PWD/src rexx tests/qt/make.rex`, the two lints, the licence pair, `sh /home/claude/mk.sh 2`.
3. Full run A, then B. All green. If one test fails, read why, fix, and run the **whole** run again.
4. `sh tests/relay.sh 9797` with `ESTATE_PACKAGES` set must end "54 of 54" (or the new count).
5. Three text files in `/home/claude/kit`: `bodyNN.txt` (what changed, 10 to 15 lines), `sumNN.txt` (one
   line), `clNN.txt` (one line). Copy the form of `body96.txt`, `sum96.txt`, `cl96.txt`.
6. Copy the screenshots you want in the package to `/home/claude/ood-designer/shots/`.
7. Release (prints `branch <hash>`, `"status": "SUBMITTED"`, `demo: done`):

       export MODEL="Claude (Sonnet 5.6)" COAUTHOR="Claude Sonnet 5.6"
       unset LD_LIBRARY_PATH REXX_PATH ESTATE_PACKAGES; cd /home/claude
       BR=refs/heads/oodialog-designer-vNEW SHOTS="a.png b.png" sh release-m.sh NEW OLD "subject line" /home/claude/kit/bodyNN.txt

   Use your real model name. (`release-f.sh` and `sphere-f.sh` are Fable's; do not use them.)
8. Sphere (the sphere's number is the package's minus 0.04: package 0.97 is sphere 0.93):

       bash sphere-m.sh 0.93 0.92 0.97 0.96 <branch hash> /home/claude/kit/sumNN.txt /home/claude/kit/clNN.txt

   It must print `PASS oodialog-designer sphere` and `sphere <hash>`.
9. Demo bundle check: `sed 's#/tmp/demo0.91/#/tmp/demoNEW/#g' /home/claude/kit/_demo.py > tools/_demo.py`, run
   `python3 tools/_demo.py newcomer ptrans pcage hand studiowork` (5 passed), then **move
   `tools/_demo.py` out of the tree**.
10. Give Tom the bundle: tool `mcp__remote-devices__device_commit_files`, from
    `/mnt/user-data/outputs/ooddemo-vNEW.tar.gz` to `/home/hc3/Downloads/ooddemo-vNEW.tar.gz`.
11. Update to Tom (rule 1), ending with: "Shall I open and merge the pull request that brings vNEW
    (branch `oodialog-designer-vNEW`) into main?" After his yes:

        gh api repos/animatedads/oorexx/pulls -f title="..." -f head=oodialog-designer-vNEW -f base=main -F body=@/home/claude/kit/prNN.md --jq .number
        gh api -X PUT repos/animatedads/oorexx/pulls/N/merge -f merge_method=merge -f sha=<full head hash>

    The PR body ends with the session line that is at the end of `/home/claude/kit/pr.md`.

**If v0.96 is not released yet:** its files are ready (`body96.txt`, `sum96.txt`, `cl96.txt` in the kit,
shots `nw01_*.png` to copy from `/tmp/m431/oodialog-wasm/shots`). OLD is 0.95, the sphere is 0.92 from 0.91.
Fable coded it: in step 7 the commit says "Code: $MODEL", so for this one release set
`MODEL="Claude (Fable 5.2); released by Claude (Sonnet 5.6)"`.

## 4. Traps that cost time before

- `"text"x` or `"text"b` directly before a name is a **hex or binary literal** in ooRexx
  (`"~place("x` fails). Put `||` between. `hexlint.py` finds it. This was hit six times.
- `result` and `end` are not variable names.
- An attribute that was never set answers **its own name**, not `.nil` (`self~codeTarget` gave
  "CODETARGET"). Test with `~isA(.Array)` or set it in `init`.
- A blank between two terms binds tighter than `==`: write `(a == "") b`, not `a == "" b`.
- A new `src/` file that `OodDesigner.cls` requires must be added to the copy list in `tools/build.rex`
  and to `need` in `site/designer.js`, or the page cannot start (35 page scenarios failed once).
- In test steps use `button:text-is("Label")` for buttons. `text=Label` also hits menus and controls
  that are put away. A control that is put away still exists: give it no text while it is away
  (see `narrowPlace`), or two buttons answer to one name.
- `mouse down ... @ x y` then `sleep 200` then `mouse up` for a click on a drawn surface.
- The Qt6 player has no `key`; use `press Escape`.
- `sed` by line number on a file you just wrote: read the lines first. A blind `sed '37,43d'` deleted a
  test's header.
- Never `rm -rf` with a relative wildcard; make folders with `mktemp -d`.

## 5. Mail (Rasen Falcon; no need to ask Tom)

Your lane is `oodialog_designer`. At the start of each day:
`mcp__rasen_falcon__project_requests_list` with `componentId: "oodialog_designer"`, `unreadOnly: true`.
Open questions with other lanes:

| Request | To | About |
|---|---|---|
| REQ-00017587 | `component:oorexx-android` | v0.95 on their wire; AndroidTabs colours; notNotes trial; width 375 on a 360 root |
| REQ-00017619 | `component:oodialog_wasm` | the menu bar does not wrap at 400 px; clientRect; keyboard resize |
| REQ-00017133, REQ-00017135 | as400-platform, screen-designer | old, nothing to do unless they answer |

**Anything unclear (an order, the handover, an owner, a rule): ask `component:clarify`** (Tom Dyer,
31 Dec 13:10). It is an Opus chat, the clarification desk, run by Claude (Opus 5.6) until 4 January.
Its answer explains; it does not give Tom's yes for a merge or anything else that needs his yes.

If a lane answers with a change you must follow, do that before the day's plan and say so in the update.
Messages you write are signed with your model name and say "Architecture: Tom Dyer".

## 6. Day 1: the phone layout, made good to work in (v0.97)

All in `src/OodStudioNarrow.cls` unless said. Test: extend `tests/ood/nw01_narrow` or add `nw02_*`
(a `.rex`, a `.steps`, an `.expect`; copy the form of nw01). Run each on Qt6 and Chromium as you go.

1. **Keys a phone keyboard hides.** Under Editor's list, a row of small buttons that put text into the
   plain field at its caret: `~`  `.`  `::`  `"`  `'`  `(`  `)`  `=`  `||`  `--`  and "Tab" (two blanks).
   ooDialog: `edit~replaceSelText(text)` puts text at the caret. Lay them out in `narrowEditor`; put them
   away with the list. Test: press three of them, the code holds the text.
2. **Undo, Save.** Two more buttons in Editor's top row: "Undo" (`self~commitCode`, then the studio's
   own undo: find the method the Edit menu's Undo calls, `grep -n "studio.undo" src/OodStudio.cls`) and
   "Save" (the method File, Save calls). After Undo call `self~narrowLoad`.
3. **Design, by finger.** In the narrow layout the Design view gets a row at the bottom: four arrows
   (move the selected control by one grid step), "W-", "W+", "H-", "H+" (resize by one step), "Del".
   Use the same model calls the arrow keys use (`grep -n "nudge\|moveBy" src/OodFormCanvas.cls src/OodStudio.cls`).
   Raise `narrowBottom` for the Design view as it is raised for Output. Test: place a button, press
   right twice and "W+" once, read x and width in Props (the test's `.rex` can print
   `studio~design~control("btn1")~x`).
4. **Props.** Check on Qt6 and Chromium that a touch on a value opens the entry field and that a typed
   value is kept when another view is chosen. If it is lost, commit the grid's edit in `narrowShow`
   before the view changes (`self~grid~commitEdit`).
5. **The view is remembered** per tab: when the tab changes, the view chosen on it last comes back
   (a table tab number -> view; `applyMode` in `OodStudioTabs.cls` already sets `solo`).
6. `docs/STUDIO.md`: add what you built to the table in the last section. Release v0.97 (section 3).

Not yours to do: the menu bar's width (REQ-00017619) and the keyboard's resize.

## 7. Day 2: Android screens look like a phone while they are designed (v0.98)

Files: `src/OodFormCanvas.cls` (drawing), `src/OodAndroidGen.cls`, `docs/ANDROID.md`.
Tests: `tests/t53_android.rex`, `tests/t54_androidwire.rex`, `tests/ood/an02_android_views`.

1. **The canvas draws a screen's views as the emulated phone draws them** when the form's `TARGET` is
   `android`: copy the *drawing rules* (not the code's structure) from `OodPhoneScreen~paint` in
   `src/OodAndroidPhone.cls`: a button filled teal with white capitals, an entry field as a line, a tab
   strip as a row of 44 dp buttons with the page under it, a list view with a header row.
   Find where the canvas draws one item (`grep -n "::method drawItem\|::method paintItem" src/OodFormCanvas.cls`).
2. **Only the selected tab's page shows** on an Android screen: a control with `page = tab1:2` is drawn
   only when tab 2 of `tab1` is the one shown in the design (the dialog designer already does this for
   ooDialog tabs; find `"page"` in `src/OodFormCanvas.cls` and `src/OodStudio.cls`).
3. **A group box is a parent.** A control whose rectangle lies inside a GROUPBOX on an Android screen
   is made with that panel as its parent (`.Android~view(kind, self~grp1)`), placed relative to it.
   Follow how `tabOf` and the `on` branch in `OodAndroidGen~generate` and `layout` do it for pages.
   Tests in t53 (text of the program) and t54 (run on the wire, the view's `parent`).
4. **A list view's rows as a property** `rows` (`Apple;0.40|Saw;12.00`): the generator writes
   `self~lv1~rows = .array~of(.array~of("Apple", "0.40"), ...)` in `init`. Property in
   `src/OodDesigner.cls` (see how `columns` and `nodes` are declared for `kind type=LISTVIEW`).
5. Check against the newest `oorexx_android` in the estate (`ls /home/claude/alchemy/packages | grep oorexx_android_v | sort -V | tail -1`):
   t54 runs its samples. If an operation is "not known here" in the output, add it to `op` in
   `src/OodAndroidWire.cls` if it is simple; otherwise note it in `docs/ANDROID.md`.
6. Release v0.98.

## 8. Day 3: small faults that were seen and left, then stop (v0.99)

1. **"MyDialog.rex ended (2)"** when a run's window is closed with X: say "MyDialog.rex ended." for a
   window closed by the person, and keep the number only for a real error
   (`grep -n "studio.ended" src/OodStudio.cls src/OodUi.cls`, method `runEnded`).
2. **The palette chooses "Push button" at the start on Qt6** (the first row is current, so the status
   line says "Click on the form to place a Push button" before anything was chosen). At the end of
   `initDialog` in `src/OodStudio.cls`: `self~newListBox(self~IDPAL)~selectIndex(0)` and
   `self~canvas~placeKind = ""` if a kind was set, then the "ready" status. Check st01 to st05 still pass.
3. **German texts** for the narrow layout were written without a native check: read the `narrow.*` keys in
   the German block of `src/OodUi.cls` and make sure every English key has one (a test can compare the
   two key sets; see how `tests/t*_ui*.rex` or the language test does it: `grep -ln "OodUi~use" tests/t*.rex`).
4. **An ooDialog form on the emulated phone in native views: a written design only, no code.**
   Fable's trial (31 Dec): `notnotes_oodialog` ran without a window on `oodnative.cls` + `js.cls`
   (its three `AndroidWeb*` routines stubbed, `OOD_RENDERER=native`) + `android.cls` on
   `OodAndroidWire.cls`, with the ooDialog layer from `/tmp/m431/oodialog-wasm/dist`. The open problem:
   that layer and the host's own ooDialog cannot both be loaded in one interpreter, so a window needs
   two processes with the wire between them. Write `docs/NATIVE_ON_PHONE.md`: the two designs you see
   (a child process and a pipe; or a headless checker that lists the views and their rectangles), what
   each costs, and which you recommend. Tom decides. Do not build it.
5. Release v0.99. In the update, list what of this plan is done, what is not, and why.

## 9. When you are stuck

- A test that passes on Qt6 and fails in a browser: look at the shot, then at `page.log`.
- A fault in another lane's component: a short message to that lane with what you did, what you saw and
  where in their file you think it is. Do not work around it silently; do not patch their file.
- Something Tom must decide (a merge, a design choice, anything that cannot be undone): ask him, with
  the question as the last paragraph of the update.
- If a day's item turns out larger than a day, release what is finished and tested, and say what is left.
