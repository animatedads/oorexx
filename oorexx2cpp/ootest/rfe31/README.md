# RFE #31 ooTest groups against compiled code (gate step 2)

Architecture: Tom Dyer. Coding: Claude (Opus 5.5). Test groups: Josep Maria Blasco (RFE #31, CATCH / FINALLY /
THROW; Rexx Language Association, CPL 1.0).

`run_group.sh GROUP.testGroup OUTDIR` runs one group with the reference interpreter and again compiled by rx2cpp
(the ooTest framework stays interpreted: `RX2CPP_KEEP_INTERPRETED="ooTest.frm ooTestShim.cls FileUtils.cls"`),
then prints both totals, each run's failures by name, and the names failing in one run only.

    export OO_ROOT=/path/to/reference OOTEST_ROOT=/path/to/ooTest-4.2.0-snapshot06
    ootest/rfe31/run_group.sh CATCH.testGroup   /tmp/rfe31/catch
    ootest/rfe31/run_group.sh FINALLY.testGroup /tmp/rfe31/finally
    ootest/rfe31/run_group.sh THROW.testGroup   /tmp/rfe31/throw

Read the names, not only the totals: a total can stay the same while its failures change (FINALLY stayed 186/204
while four failures turned into a new 44.1 defect, fixed in db29905). Every compiled-only failure is either a
recorded gap (HANDOFF_2026-10-13.md, rx2cpp sphere article rx2cpp.conditions) or a defect to fix.

## The group files

The groups are not copied into this repository. The gates since 2026-11-19 used these copies (they ::require
'ooTestShim.cls' after FileUtils.cls; the CATCH copy is lines 6-1578 of patches/rfe-31-catch/test.patch of
github.com/JosepMariaBlasco/oorexx-bugs with the leading '+' removed, see HANDOFF '## CATCH (RFE #31)'):

| group | tests | sha256 |
|---|---|---|
| CATCH.testGroup | 148 | 4320cf1ff7e45cb2f75d2afbd56de23927530b2474d074957edee4a43ed7c120 |
| FINALLY.testGroup | 204 | dbce633a4a7fc605bd2d01e7f3859f36157dc849b8214956a8f371ff8be7b85e |
| THROW.testGroup | 37 | 6287a0bae93c0f4f4ca75db53dc4499797bfd51bf356785ffe2947674ee585cc |

Since 2026-12-19 (the gate of the TRACE work, reference trunk r14150), newer copies from ooRexx test/trunk
(ooRexx/base/keyword/, fetched by Tom Dyer; THROW unchanged), with the shim line added:

| group | tests | sha256 |
|---|---|---|
| CATCH.testGroup | 172 | fdd5acb9b68ea03d1199c74d7bb0635c496be73a8a1a68315c281029729bc39d |
| FINALLY.testGroup | 222 | d396b99ffcd4b6bc1a81c7fbac8ade11bd8e3534abf17a9cb0002d53297979a8 |

A newer copy (from ooRexx test/trunk or a newer patch) is fine: add `::requires 'ooTestShim.cls'` after the
FileUtils.cls line, record its sha256 and test count here, and run the interpreted side first.

## ooTestShim.cls

ooTest 4.2.0 snapshot06 lacks `assertSyntaxError` and `.TemporaryTestFile`, which test/trunk's framework has. The
shim is a stand-in written from their use in the groups (Claude (Opus 5.5), 2026-11-15), not the framework's code.

## Results (compiled, against the reference named)

| date | commit | reference | CATCH | FINALLY | THROW |
|---|---|---|---|---|---|
| 2026-11-21 | e92d96a | trunk r13550 | 145/148 | 186/204 | 36/37 |
| 2026-12-04 | db29905 | trunk r13762 | 146/148 | 188/204 | 36/37 |
| 2026-12-05 | 0286bf6 | trunk r13811 | 146/148 | 200/204 | 36/37 |
| 2026-12-05 | 3463038 | trunk r13811 | 146/148 | 203/204 | 36/37 |
| 2026-12-07 | 52a4d5e | trunk r13811 | 146/148 | 203/204 | 36/37 |
| 2026-12-08 | 055329a | trunk r13811 | 146/148 | 203/204 | 36/37 |
| 2026-12-11 | 451b4db | trunk r13929 | 146/148 | 203/204 | 36/37 |
| 2026-12-11 | 9e52944 | trunk r13929 | 146/148 | 203/204 | 36/37 |
| 2026-12-11 | 3a5ee9c | trunk r13949 | 146/148 | 203/204 | 36/37 |
| 2026-12-11 | 5918790 | trunk r13949 | 146/148 | 203/204 | 36/37 |
| 2026-12-19 | ac93f94 (main) | trunk r14150 | 168/172 | - | - |
| 2026-12-19 | 91276c9 | trunk r14150 | 169/172 | build failed (MessageNotification) | 36/37 |
| 2026-12-19 | fee227f | trunk r14150 | 170/172 | 218/222 | 36/37 |
| 2026-12-22 | a2e20a3 | trunk r14244 | 170/172 | 218/222 | 36/37 |
| 2026-12-23 | f6ca550 | trunk r14244 | 171/172 | 222/222 | 36/37 |
| 2026-12-24 | 5b459c2 | trunk r14327 | 171/172 | 222/222 | 36/37 |
| 2026-12-25 | 75fd102 | trunk r14327 | 171/172 | 222/222 | 36/37 |
| 2026-12-26 | f79d9f7 | trunk r14383 | 171/172 | 222/222 | 36/37 |
