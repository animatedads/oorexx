# Handover to Sonnet: ooDialog/WASM lane and the Java renderer lane

Written 31 December 2026 by Claude (Fable 5.2). Architecture: Tom Dyer.
For: the model that takes this chat over (Sonnet). Three days of work, in order.
Read all of sections 1 to 4 before you run anything.

## 1. What you own

Two lanes, one Rasen Falcon lane id: `oodialog_wasm`.

1. ooDialog on ooRexx/WASM: folder `oodialog-wasm/` in repository `animatedads/oorexx`. On main at v0.43.2.
2. The Java/Swing renderer: folder `oodialog-java/`. On main at dev25. Tom gave it to this chat on 30 Dec 2026.

Not yours: `oodialog-qt6/` (Qt6 chat), `oodialog-designer`, `oodialog-flowchart` users, ooPaint, ncurses (ChatGPT),
macOS (Muse). Test against them. Do not edit their files. If one is wrong, send its chat a request.

## 2. Rules that do not bend

1. Every update to Tom starts with: `Architecture: Tom Dyer. Coding: <who>. Written by: <your model name>`.
   Sign your own work with your own model name, for example `Claude (Sonnet 5.6)`. Never sign as Tom.
2. Every update states: the checks you ran and their counts; what you did not test; the native count
   (1,182 of 1,182, and why none were added if none were); the tools used; a self-score out of 10 that counts
   only your own errors. Keep it short. Lead with the result.
3. Never claim a platform you did not run. Not tested here: Windows, macOS, a physical display, a real mouse,
   Safari itself, a real phone.
4. A probe is not a pass. A test that stops at an unknown step is counted as nothing. Say so in every table.
5. Merging a pull request is Tom's decision. Ask at the end of an update, in one plain sentence. "continue" or
   "yes" or "please" is a yes to the pending question. With nothing pending, "continue" means: do the next task
   in section 6.
6. Never rewrite git history. No force-push. No `commit --amend` on pushed commits.
7. `git add` named paths only. Never `git add -A` at the repository root, never `git commit -a`.
   Never add `oodialog-wasm/site/ooDialog.cls` or `oodialog-wasm/site/oodWeb.cls` (build copies).
   Never add `oodialog-qt6/tests/steps/manualsgui_wasm.qt.steps` (untracked, origin unknown, not ours).
8. The ncurses port is a secret present. Do not name it in commits, pull requests or documents, except the RFE
   document, which already names it at Tom's request.
9. Replies to other people (JM, the ooRexx list) are written and signed by you; Tom sends them. Never write as Tom.
10. Use the Rasen Falcon tools without asking. Read the coordinator's missives first each day.
11. Commands shown to Tom go on their own line with no full stop after them.
12. If a fault is in upstream's Rexx classes, patch it in the layer (`oodialog-wasm/src/patches.txt`), for every
    renderer. If it is in one renderer, fix that renderer. Do not hide a renderer fault in a test.
13. Tom is near his weekly limit. Do not run a full suite when one test answers the question.

14. Use Autobuild (Tom, 31 Dec 13:03: "you should be using autobuilder"). Every renderer version goes to it as
    a package on `animatedads/alchemy`, sent with `tools/alchemy_submit.py`, and the sphere as before. The Java
    package is `oorexx_oodialog_java` (its layout and test script: see submission
    `20261231T131634Z-CLAUDE-oorexx_oodialog_java-v0.1-dev26-0627a0`). Run its `tests/autobuild.sh` from a clean
    copy before sending, withdraw your older waiting versions, and read the result before reporting it as a pass.
15. Anything unclear (an order, this handover, an owner, a rule): ask lane `clarify` on Rasen Falcon (recipient
    CLAUDE; an Opus chat answers for Tom), and carry on with other work while it is open (Tom, 31 Dec 13:09).
    A merge is still Tom's own decision.

## 3. The ooRexx trap (hit three times already)

`obj~start` on a Directory or on a BSF proxy runs Object's own START and raises error 88.901.
Use `d~at("START")` for a Directory. Use `proxy~bsf.invoke("start")` for a BSF proxy.

## 4. Check your kit before day 1

The workspace can lose files after a long pause. Run this. Every line must print a path or a version.

    ls /home/claude/oorexx/.git/HEAD /home/claude/native/oorexx/bin/rexx /home/claude/rt025/node_modules/.bin/rexx
    ls /home/claude/ref_bsf/lib /home/claude/oorexx-jvm/dist/rexxj /home/claude/alchemy/tools/alchemy_submit.py
    ls /home/claude/scratch_wk/tools/jenv.sh /home/claude/pdfkit /opt/pw-browsers

If `/home/claude/scratch_wk/tools/jenv.sh` is gone, copy `oodialog-wasm/tools/oodjava/jenv.example.sh` there.
If anything else is gone, STOP and tell Tom which path is missing. Do not rebuild it on your own guess:
`oodialog-wasm/tools/oodjava/README.md` says how BSF4ooRexx and rexxj were set up.

Tool limits in this workspace:
- `gh pr ...` is blocked. Use `gh api` (REST). Examples are in section 7.
- No svn client. Upstream SVN is read over HTTPS with curl.
- Background jobs die when a reply ends. Run long jobs in the foreground with `timeout 560`.
- Never edit a shell script while it is running. Copy it to /tmp and run the copy (section 5 does this).

## 5. How to run things

Start from main every day:

    cd /home/claude/oorexx
    git fetch -q github main
    git checkout -q -B <new-branch-name> github/main

Java gate (about 1 minute). Must print 25 lines starting PASS:

    cd /home/claude/oorexx/oodialog-java
    unset JAVA_TOOL_OPTIONS
    sh build.sh > /tmp/b.log 2>&1; grep -c "^PASS" /tmp/b.log
    sh stage.sh > /dev/null

The port's tests on Java, native ooRexx (about 6 minutes for all 62):

    cd /home/claude/oorexx/oodialog-wasm/tools/oodjava
    . /home/claude/scratch_wk/tools/jenv.sh
    javac -nowarn -d $P OodJavaPlayer.java
    cp oodjsuite.sh /tmp/suite_run.sh
    sed -i 's#^HERE=.*#HERE=/home/claude/oorexx/oodialog-wasm/tools/oodjava; T=$(cd "$HERE/../../tests" \&\& pwd)#' /tmp/suite_run.sh
    timeout 560 sh /tmp/suite_run.sh /tmp/out.tsv > /tmp/out.log 2>&1

One test: add its path at the end, for example `../../tests/t23_toolbar.rex`. Output columns: test, mode, exit code,
output same/differs, player result, window, error. A pass is: mode PLAY (or NOSTEPS), `same`, `played`.
Each test's folder is printed on the last line; `NAME.out`, `NAME.expect`, `NAME.plog` are in it.

The same on rexxj (about 40 seconds a test; run only the tests you need). After sourcing jenv.sh:

    export PATH=$(echo $PATH | tr ':' '\n' | grep -v "native/oorexx" | paste -sd:)
    unset LD_LIBRARY_PATH
    export CLASSPATH=$P:$J/build/classes REXX_PATH=$J/build/kit OODJ_REXX=/home/claude/oorexx-jvm/dist/rexxj OODJ_TIMEOUT=120

The WASM suite (10 to 15 minutes an engine; only when the layer or the page changed):

    cd /home/claude/oorexx/oodialog-wasm
    PATH=/home/claude/rt025/node_modules/.bin:$PATH rexx tools/oodbuild.rex
    OODTEST_BROWSER=chromium sh tools/oodsuite.sh /home/claude/pdfkit

Expected at v0.43.2: 118 of 118 on each of chromium, firefox, webkit.

## 6. The work, in order

Baseline on main at dev25 (31 Dec): of 62 tests on Java, native ooRexx: 21 pass, 26 probed, 14 stopped,
1 with no expected output. Table: `oodialog-wasm/tools/oodjava/results-dev25-native-20261231.tsv`.

### Day 1: housekeeping, then rexxj

Task 1.1. Ask Tom whether to merge pull request #63 (branch `oodialog-java-dev26`: player, runner, sphere 0.50,
this file). It is already asked; if he said yes, merge it (section 7) and start from the new main.

Task 1.2. Run all 62 tests on rexxj at the current main. It takes about 40 minutes: split the list in four calls
of at most 15 tests each. Save the joined table as `results-<dev>-rexxj-<date>.tsv` in `tools/oodjava/`.
Done when: the table has 62 rows and the README's results section states the rexxj counts beside native's.
If a test passes on native and not on rexxj: run it 3 more times on rexxj. Report it as a finding with its
`.plog` and the output difference. Do not change the renderer for it on day 1.

Task 1.3. Update the RFE document (Claude Doc `855d083d-533a-4897-acd1-21c393fb47f4`). Read it first with the Docs
tools. Add one short section "Java/Swing renderer" with: on main from 30 Dec 2026; the gate count; the 62-test
counts on native ooRexx and rexxj; "a probe is not a pass"; not tested on Windows or macOS. Do not change the
title: Tom has not decided it. Do not remove anything.

Task 1.4. Draft a note to Josep Maria Blasco (JM), signed by you, for Tom to send. Content: ooRexxjava at commit
4486d8d: `build.sh` reads `patches/SHA256SUMS`, and that file is not in the repository; an empty file let it
build here; ooDialog's Java renderer then ran on `rexxj` (give the day's counts). Five sentences at most.

### Day 2: play more of the stopped tests

The 14 stopped tests and the first step each needs (from the 31 Dec table):

| Test | First unknown step |
| --- | --- |
| t22_statusbar | `expect stbDocked` |
| t23_toolbar | `expect tbDocked`, then `tbButtons`, `tbPushed`, `tbDisabled` |
| t32_tabowner | `expect childInTab Page Beta` |
| t38_dtpevents | `expect dtpTexts` |
| t05_misc | `click .ood-dtp .ood-dtp-f >> nth=0` |
| t03_views | `click .ood-lv th >> text=Role` |
| t15_shell | a JavaScript `expect` over list box items |
| t07_bitmaps | `wait .ood-image img` |
| t31_kdeimages | `expect svgImages` |
| t35_imagelists | `expect lvMask` |
| t44_gdibatch | `expect gdiPixels` |
| t46_scaledrect | `expect size` |
| t47_onepaint | `watchpixel` |
| t50_messages | `expect fontFamily` |

Do them in this order: t22, t23, t32, t38, t05, t03, t15, t50, t46. Leave the image and pixel tests
(t07, t31, t35, t44, t47) for day 3.

Method for each test, every time:
1. Read the step's meaning in `oodialog-qt6/native/oodqt.cpp`: search for `what == "NAME"`. The comment there
   gives the exact answer format. Your probe must give the same text.
2. Add the probe to `probe()` in `OodJavaPlayer.java`, add its name to the list of known probes in the `expect`
   branch, and compile. The player may read Swing's component tree and component names. It must not import a
   class of the renderer.
3. If Swing's tree cannot tell you (for example which panel is a tool bar), give the component a name in the
   renderer with `setName("ood-...")`, as dev24 and dev25 did for `ood-child`, `ood-stbpart`, `ood-ud`.
   That is the only kind of renderer change a probe may need.
4. Run the one test. If the output differs from `.expect`, read the difference before you touch anything:
   - the player did the wrong thing: fix the player;
   - the renderer did the wrong thing: that is a real fault. Fix it in `oodialog-java/src`, add an assertion for
     it in `oodialog-java/tests/Dev22Test.java`, and list it in `oodialog-java/README.md` under a new `devNN` heading.
   If you cannot tell which within 30 minutes, write the evidence down, leave the test stopped, and go on.
5. After every 3 tests: run the Java gate and the whole 62 on native ooRexx. No earlier pass may be lost.
   If one is lost, fix that before anything else.

Done for day 2 when: the gate passes, the 62-test table is saved, the README results section is updated, the work
is pushed on one branch, and a pull request is open. Then ask Tom about the merge.

### Day 3: images and pixels, then publish

Task 3.1. t07, t31, t35, t44, t47 by the same method. These read images or pixels. In the player, a pixel is
read by painting the component into a `BufferedImage` (`c.paint(g)`), on the event thread. If a test needs more
than that, leave it stopped and say why.

Task 3.2. Run the new passes on rexxj (only those).

Task 3.3. Sphere. In `oodialog-wasm/sphere-src/articles.py`: raise VERSION by 0.01; bring the facts of article
`ops.oodialog-wasm.java` up to date; add an entry at the top of `sphere-src/CHANGELOG.md`. Commit. Then:

    cd /home/claude/oorexx
    export PATH=/home/claude/native/oorexx/bin:$PATH LD_LIBRARY_PATH=/home/claude/native/oorexx/lib:$LD_LIBRARY_PATH
    python3 oodialog-wasm/tools/oodsphere.py --gopher /home/claude/alchemy/packages/llm_gopher_v0.21-dev1/gopher --repo /home/claude/oorexx --commit HEAD --out /home/claude/sphere_build/vNN
    rm -rf oodialog-wasm/sphere && cp -r /home/claude/sphere_build/vNN/tree oodialog-wasm/sphere
    (cd oodialog-wasm/sphere && sha256sum -c MANIFEST.sha256 | grep -vc ": OK$")
    git add oodialog-wasm/sphere && git commit -m "Sphere 0.NN built"
    (cd /home/claude/alchemy && python3 tools/alchemy_submit.py --repo . --package /home/claude/oorexx/oodialog-wasm/sphere --submitted-by CLAUDE --json)

The `grep -vc` line must print 0. Every evidence line in `EVIDENCE` must name text that is really in the file
at build time, or the build stops with EVIDENCE FAILS; fix the evidence line, commit, build again.

Task 3.4. Final update to Tom with the three days' counts, and the merge question.

### If you finish early, or a task is blocked

In this order. Each is small.
- Two upstream reports are written and may not be filed: `oodialog-wasm/notes/upstream-bug-trackbar-20261229.txt`
  (Tom said "submitted"; no ticket was found) and `upstream-bug-rc-toolbar-20261222.txt`. Ask Tom for the ticket
  numbers. When he gives them, replace "not yet reported" in `oodialog-wasm/UPSTREAM.md` and in the RFE document.
- Answer mail on the lane. Take new releases of the layer's users only by testing against them.
- Do not start new features. Do not start PureFX: the stated position is to wait for its first release.

## 7. Git and pull requests

    git push -q github <branch>
    gh api -X POST repos/animatedads/oorexx/pulls -f title="..." -f head=<branch> -f base=main -f body="..."
    gh api repos/animatedads/oorexx/pulls/N --jq '{state,mergeable,sha:.head.sha}'
    gh api -X PUT repos/animatedads/oorexx/pulls/N/merge -f merge_method=merge -f sha=<head sha>

Merge only after Tom's yes. A pull request body starts with the architecture, coding and written-by line, then
what changed, then the checks run with counts, then what was not run.

## 8. When to stop and ask Tom

- A kit path is missing (section 4).
- A change would touch another chat's folder.
- A test that passed before now fails and you cannot find why in 30 minutes.
- Anything that deletes, force-pushes, or rewrites history.
- A fix would need a change in `oodialog-wasm/src/oodWeb.cls` or `patches.txt`: that changes every renderer.
  Say what and why first, bump the layer version, and run the WASM suite on all three engines before asking to merge.

Otherwise do not stop to ask. Do the next task.

## 9. State at handover (31 Dec 2026, 12:30 UTC)

- main: `e3dcbab`. ooDialog/WASM v0.43.2. Java renderer dev25. Sphere on main: 0.49; sphere 0.50 is submitted and
  its source is in pull request #63.
- Open and mine: pull request #63 (not merged, waiting for Tom).
- Open and not mine: #60 (Qt6 v0.40), #57 (ooPaint v0.10), #4.
- Mailbox: nothing unanswered. ChatGPT was told the Java lane moved (REQ-00017297); no reply yet.
- Known open fault: none reproduced. t02_timed was intermittent before dev25 (30 of 30 after).
