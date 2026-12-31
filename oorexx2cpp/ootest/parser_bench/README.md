# Rexx Parser benchmark and end-to-end check

`pbench2.rex` (Josep Maria Blasco, 2026-10-23) parses the Rexx Parser's own sources (Rexx.Parser.cls and
parser/*.cls) and counts the elements. Put it in the bin/ directory of Rexx-Parser-latest.zip and run from there.

Interpreted:

```
rexx pbench2.rex 3
```

Compiled (first argument: passes; a second argument writes one line per element there before timing):

```
oorexx2cpp/native/compile_program.sh pbench2.rex OUT
LD_LIBRARY_PATH=OUT rexx OUT/pbench2.rex 1 dump.comp
rexx pbench2.rex 1 dump.interp
cmp dump.interp dump.comp
```

The two dumps must be identical (class, category, from, to and value of every element).

## Results

| Date, commit | Measured by | Interpreted | Compiled | Notes |
|---|---|---|---|---|
| 2026-10-23, d9a3834 | Claude (rx2cpp CI machine, idle) | dump pass 40.8 s; 3 passes 127.6 s | dump pass 19.3 s; 3 passes 55.4 s (2.3x) | dumps identical; 107k crossings |
| 2026-10-23, ca25535 | Josep Maria Blasco (his machine) | level | level | dumps identical over 171,372 elements; 114,327 crossings |
| 2026-10-26, e3d8d00 (main) | Claude (rx2cpp CI machine, idle) | dump pass 50.5 s; 3 passes 144.8 s | dump pass 17.7 s; 3 passes 54.1 s (2.68x) | dumps identical over 162,260 elements; 79,398 crossings |
| 2026-10-27, 59d2019 (wip) | Claude (rx2cpp CI machine, idle) | 3 passes 114 s | 3 passes 39.0 / 39.8 s (2.9x) | dumps identical; cycle leak closed (peak 315 MB); 65.6 G instructions a pass (callgrind) |
| 2026-10-27, d43c058 (main, merge of 59d2019) | Claude (rx2cpp CI machine, idle) | dump pass 41.0 s; 3 passes 117.5 s | dump pass 12.1 s; 3 passes 38.0 s (3.09x) | merge gate; dumps identical over 162,260 elements; 71,087 trips a pass |
| 2026-10-28, 35f3315 (main, merge of 17dc90f) | Claude (rx2cpp CI machine after a container restart: a slower host, compare the ratio) | dump pass 63.0 s; 3 passes 193.5 s | dump pass 18.5 s; 3 passes 54.2 s (3.57x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-10-28, 9850473 (main, merge of 642b413) | Claude (the slower host; compare the ratio) | dump pass 72.5 s; 3 passes 236.7 s | dump pass 21.2 s; 3 passes 67.2 s (3.52x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-10-29, 1fd2193 (main, merge of 8c5cb30: compact strings) | Claude | dump pass 38.6 s; 3 passes 117.3 s | dump pass 10.8 s; 3 passes 32.5 s (3.61x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-10-30, aa736e4 (main, merge of a833519: dead code removed) | Claude | dump pass 39.1 s; 3 passes 120.5 s | dump pass 10.9 s; 3 passes 33.1 s (3.65x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-10-31, 37d344c (wip: SLAM groups compiled; no compiler or runtime change) | Claude (a slower host; compare the ratio only between runs on one host) | 3 passes 190.4 s | 3 passes 49.6 s (3.84x) | dumps identical; 71,087 trips a pass |
| 2026-10-31, 2899c1f (main, merge of 37d344c) | Claude (the slower host) | dump pass 60.4 s; 3 passes 205.5 s | dump pass 16.2 s; 3 passes 51.4 s (4.00x) | merge gate; dumps identical; 71,087 trips a pass; the rise from 3.65x is the host, not the code |
| 2026-10-31, 2adce52 (wip: test selection tools; no compiler or runtime change) | Claude (the slower host) | 3 passes 206.7 s | 3 passes 51.6 s (4.00x) | dumps identical; 71,087 trips a pass |
| 2026-10-31, 6c6d420 (main, merge of 2adce52) | Claude (the slower host) | dump pass 62.9 s; 3 passes 220.2 s | dump pass 17.6 s; 3 passes 54.9 s (4.01x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-11-02, e39d0a2 (wip: selection by function; no compiler or runtime change) | Claude (a faster host again) | 3 passes 135.2 s | 3 passes 39.2 s (3.45x) | dumps identical; 71,087 trips a pass |
| 2026-11-02, 3c21ded (main, merge of e39d0a2) | Claude | dump pass 49.4 s; 3 passes 153.1 s | dump pass 12.8 s; 3 passes 43.2 s (3.54x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-11-04, 45f122a (wip: BIF dispatch without strlen chains) | Claude | dump pass 47.8 s; 3 passes 145.9 s | dump pass 11.3 s; 3 passes 31.9 s (4.57x) | dumps identical; 71,087 trips a pass |
| 2026-11-04, a388f54 (main, merge of 45f122a) | Claude | dump pass 48.3 s; 3 passes 143.7 s | dump pass 10.9 s; 3 passes 32.8 s (4.38x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-11-04, 56dea1a (wip: ~SUBSTR fast path reachable; slot vectors reserved) | Claude | dump pass 49.8 s; 3 passes 146.6 s | dump pass 10.1 s; 3 passes 32.8 s (4.48x) | dumps identical; 71,087 trips a pass |
| 2026-11-04, 8f5133a (main, merge of 56dea1a) | Claude | dump pass 49.8 s; 3 passes 152.6 s | dump pass 11.2 s; 3 passes 32.9 s (4.64x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-11-05, 5ac7c97 (wip: Frame exposed bits; string methods skip the number parse) | Claude | dump pass 35.4 s; 3 passes 96.2 s | dump pass 7.1 s; 3 passes 21.6 s (4.46x) | faster host after a container restart: compare by ratio; dumps identical; 71,087 trips a pass |
| 2026-11-05, 3d57776 (main, merge of 5ac7c97) | Claude | dump pass 30.2 s; 3 passes 96.4 s | dump pass 6.9 s; 3 passes 22.3 s (4.32x) | merge gate; faster host; dumps identical; 71,087 trips a pass |
| 2026-11-05, 31ae690 (wip: USE ARG into the frame slot; omitted EXPOSEd argument dropped) | Claude | dump pass 31.8 s; 3 passes 96.4 s | dump pass 7.6 s; 3 passes 23.1 s (4.17x) | dumps identical; 71,087 trips a pass; A/B against 5ac7c97 on this host: 22.79 s against 23.16 s |
| 2026-11-05, bd70b08 (main, merge of 31ae690) | Claude | dump pass 34.5 s; 3 passes 99.4 s | dump pass 7.2 s; 3 passes 23.8 s (4.18x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-11-05, 2fdc0af (wip: message sends without throwaway strings; ARG(n, 'E'/'O') in place) | Claude | dump pass 32.9 s; 3 passes 96.6 s | dump pass 7.3 s; 3 passes 22.7 s (4.25x) | dumps identical; 71,087 trips a pass; rexxcps compile 3,418 M instructions (-14.4% from 31ae690) |
| 2026-11-05, 2ae1c73 (main, merge of 2fdc0af) | Claude | dump pass 31.5 s; 3 passes 99.6 s | dump pass 7.4 s; 3 passes 22.8 s (4.37x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-11-05, f3f1934 (wip: Frame owner slot cache; rx::sendSubstr / sendLength) | Claude | dump pass 33.1 s; 3 passes 100.9 s | dump pass 7.1 s; 3 passes 22.8 s (4.43x) | dumps identical; 71,087 trips a pass; rexxcps compile 2,968 M instructions (-13.2% from 2fdc0af) |
| 2026-11-05, 0caa741 (main, merge of f3f1934) | Claude | dump pass 33.1 s; 3 passes 98.5 s | dump pass 7.6 s; 3 passes 22.0 s (4.47x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-11-05, 0caa741, **Release interpreter** de1db87 | Claude | dump pass 17.6 s; 3 passes 59.5 s | dump pass 7.2 s; 3 passes 21.8 s (2.73x) | Release interpreter for both columns; dumps identical (and identical to the oracle's). The rows above use the unoptimized oracle (r13196, -g, no -O) |
| 2026-11-05, 288be4b (wip: class scope without the lock; rx::sendContains / sendIsA / string[i]) | Claude | dump pass 32.9 s; 3 passes 96.7 s | dump pass 6.9 s; 3 passes 20.0 s (4.83x) | dumps identical; 71,087 trips a pass; one pass under callgrind 44.35 G instructions (-12.9% from 0caa741's 50.94 G) |
| 2026-11-05, 288be4b, **Release interpreter** de1db87 | Claude | dump pass 17.9 s; 3 passes 48.7 s | dump pass 6.4 s; 3 passes 17.7 s (2.76x) | Release interpreter for both columns; dumps identical |
| 2026-11-05, 204b570 (main, merge of 288be4b) | Claude | dump pass 34.1 s; 3 passes 98.2 s | dump pass 6.6 s; 3 passes 20.7 s (4.73x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-11-05, 204b570, **Release interpreter** de1db87 | Claude | dump pass 17.9 s; 3 passes 49.6 s | dump pass 6.1 s; 3 passes 19.5 s (2.55x) | merge gate; Release interpreter for both columns; dumps identical |
| 2026-11-06, 0573b73 (wip: native-reference tests by a virtual; leaner ActivationScope; build in parts; TRUNC natively) | Claude | dump pass 36.3 s; 3 passes 110.6 s | dump pass 6.5 s; 3 passes 22.0 s (5.02x) | dumps identical; 71,087 trips a pass; one pass under callgrind at fbdce14 40.88 G instructions (-7.8% from 288be4b) |
| 2026-11-06, 0573b73, **Release interpreter** de1db87 | Claude | dump pass 19.1 s; 3 passes 57.2 s | dump pass 6.8 s; 3 passes 21.6 s (2.65x) | Release interpreter for both columns; dumps identical |
| 2026-11-06, 7e9d696 (main, merge of 0573b73) | Claude | dump pass 35.3 s; 3 passes 107.5 s | dump pass 7.8 s; 3 passes 20.9 s (5.15x) | merge gate; dumps identical; 71,087 trips a pass |
| 2026-11-06, 7e9d696, **Release interpreter** de1db87 | Claude | dump pass 18.7 s; 3 passes 57.1 s | dump pass 6.7 s; 3 passes 20.3 s (2.82x) | merge gate; Release interpreter for both columns; dumps identical |
| 2026-11-20, b446fae (wip; **reference now trunk r13550**, Debug build) | Claude (after a container restart: compare ratios within a run) | dump pass 38.0 s; 3 passes 126.5 s | dump pass 9.2 s; 3 passes 24.8 s (5.10x) | dumps identical over 162,260 elements; Rexx Parser from GitHub JosepMariaBlasco/rexx-parser 3c7208c (the zip was lost in a restart), parser/Elements.cls CRLF stripped (its last line ends in a bare CR: error 13 in both lanes) |
| 2026-11-20, b446fae, **Release interpreter** trunk r13550 | Claude | 3 passes 51.3 s | 3 passes 25.4 s (2.02x) | Release interpreter for both columns; trunk has #2106 fixed (r13267), so the interpreter's API calls are cheaper than de1db87's: the ratio is not comparable with 2.65x |
| 2026-11-20, 677177a (main, merge of b446fae; oorexx2cpp/ identical to b446fae, same library) | Claude | dump pass 41.9 s; 3 passes 122.3 s | dump pass 8.7 s; 3 passes 26.0 s (4.70x) | merge gate; Debug r13550; dumps identical over 162,260 elements |
| 2026-11-20, 677177a, **Release interpreter** trunk r13550 | Claude | 3 passes 55.4 s | 3 passes 24.1 s (2.29x) | merge gate; Release interpreter for both columns |
| 2026-11-21, ea5e323 (wip; FINALLY and THROW, Debug r13550) | Claude | dump pass 41.3 s; 3 passes 122.4 s | dump pass 9.4 s; 3 passes 28.0 s (4.37x) | dumps identical over 162,260 elements |
| 2026-11-21, ea5e323, **Release interpreter** trunk r13550 | Claude | 3 passes 61.0 s | 3 passes 26.3 s (2.32x) | Release interpreter for both columns; the interpreted lane moved 51.3 -> 61.0 s with the interpreter unchanged: container spread |
| 2026-11-21, 090559a (main, merge of ea5e323; oorexx2cpp/ identical to ea5e323, same library) | Claude | dump pass 42.8 s; 3 passes 119.1 s | dump pass 8.8 s; 3 passes 27.1 s (4.40x) | merge gate; Debug r13550; dumps identical over 162,260 elements |
| 2026-11-21, 090559a, **Release interpreter** trunk r13550 | Claude | 3 passes 50.2 s | 3 passes 23.3 s (2.15x) | merge gate; Release interpreter for both columns |
| 2026-11-21, e92d96a (wip; ::OPTIONS condition SYNTAX, Debug r13550) | Claude | dump pass 41.3 s; 3 passes 122.3 s | dump pass 8.8 s; 3 passes 26.8 s (4.57x) | dumps identical over 162,260 elements |
| 2026-11-21, e92d96a, **Release interpreter** trunk r13550 | Claude | 3 passes 56.6 s | 3 passes 24.8 s (2.28x) | Release interpreter for both columns |
| 2026-11-21, 95d566d (main, merge of e92d96a; oorexx2cpp/ identical to e92d96a, same library) | Claude | dump pass 40.5 s; 3 passes 126.5 s | dump pass 9.2 s; 3 passes 27.8 s (4.55x) | merge gate; Debug r13550; dumps identical over 162,260 elements |
| 2026-11-21, 95d566d, **Release interpreter** trunk r13550 | Claude | 3 passes 52.1 s | 3 passes 24.8 s (2.10x) | merge gate; Release interpreter for both columns |
| 2026-12-04, db29905 (wip; **reference now trunk r13762**, Debug build; INTERPRET traps, #2202, FR #892, #1743) | Claude | dump pass 32.6 s; 3 passes 101.9 s | dump pass 8.3 s; 3 passes 24.8 s (4.11x) | dumps identical over 162,260 elements; new baseline: r13640 changed the interpreter's memory allocator, so these rows are not comparable with the r13550 rows |
| 2026-12-04, db29905, **Release interpreter** trunk r13762 | Claude | 3 passes 33.9 s | 3 passes 23.1 s (1.47x) | Release interpreter for both columns; the interpreted lane moved ~52-61 s (r13550) -> 33.9 s with the r13640 allocator, the compiled lane 24.8 -> 23.1 s |
| 2026-12-04, 43e0018 (main, merge of db29905; oorexx2cpp/ identical to db29905, same library) | Claude | dump pass 32.3 s; 3 passes 102.2 s | dump pass 7.9 s; 3 passes 25.2 s (4.05x) | merge gate; Debug r13762; dumps identical over 162,260 elements |
| 2026-12-04, 43e0018, **Release interpreter** trunk r13762 | Claude | 3 passes 33.9 s | 3 passes 23.0 s (1.48x) | merge gate; Release interpreter for both columns |
| 2026-12-05, 0286bf6 (wip; **reference now trunk r13811**, Debug build; INTERPRET labels, implicit EXIT, 98.918) | Claude | dump pass 30.0 s; 3 passes 94.6 s | dump pass 7.4 s; 3 passes 22.2 s (4.25x) | dumps identical over 162,260 elements |
| 2026-12-05, 0286bf6, **Release interpreter** trunk r13811 | Claude | 3 passes 32.8 s | 3 passes 21.1 s (1.56x) | Release interpreter for both columns |
| 2026-12-05, d511d6e (main, merge of 0286bf6; oorexx2cpp/ identical to 0286bf6, same library) | Claude | dump pass 30.9 s; 3 passes 93.4 s | dump pass 7.9 s; 3 passes 22.8 s (4.10x) | merge gate; Debug r13811; dumps identical over 162,260 elements |
| 2026-12-05, d511d6e, **Release interpreter** trunk r13811 | Claude | 3 passes 32.2 s | 3 passes 19.8 s (1.63x) | merge gate; Release interpreter for both columns |
| 2026-12-05, 3463038 (wip; INTERPRET in FINALLY, internal EXIT in a clause, ICALL conditions; Debug r13811) | Claude | dump pass 27.8 s; 3 passes 85.6 s | dump pass 6.9 s; 3 passes 21.0 s (4.07x) | dumps identical over 162,260 elements; every lane faster than at 0286bf6 (container) |
| 2026-12-05, 3463038, **Release interpreter** trunk r13811 | Claude | 3 passes 29.2 s | 3 passes 20.3 s (1.44x) | Release interpreter for both columns |
| 2026-12-05, 787eba2 (main, merge of 3463038; oorexx2cpp/ identical to 3463038, same library) | Claude | dump pass 27.5 s; 3 passes 87.3 s | dump pass 6.9 s; 3 passes 21.5 s (4.07x) | merge gate; Debug r13811; dumps identical over 162,260 elements |
| 2026-12-05, 787eba2, **Release interpreter** trunk r13811 | Claude | 3 passes 28.7 s | 3 passes 19.8 s (1.44x) | merge gate; Release interpreter for both columns |
| 2026-12-07, 52a4d5e (wip; trampoline INTERPRET, CALL ON boundary, command trace; Debug r13811) | Claude | dump pass 31.6 s; 3 passes 99.8 s | dump pass 8.0 s; 3 passes 24.7 s (4.05x) | dumps identical over 162,260 elements; every lane slower than at 3463038 (container) |
| 2026-12-07, 52a4d5e, **Release interpreter** trunk r13811 | Claude | 3 passes 33.2 s | 3 passes 21.9 s (1.52x) | Release interpreter for both columns |
| 2026-12-07, a1db875 (main, merge of 52a4d5e; oorexx2cpp/ identical to 52a4d5e, same library) | Claude | dump pass 30.8 s; 3 passes 91.5 s | dump pass 7.5 s; 3 passes 22.4 s (4.09x) | merge gate; Debug r13811; dumps identical over 162,260 elements |
| 2026-12-07, a1db875, **Release interpreter** trunk r13811 | Claude | 3 passes 29.6 s | 3 passes 20.3 s (1.46x) | merge gate; Release interpreter for both columns |
| 2026-12-08, 055329a (wip; INTERPRET: kept translations, released references; Debug r13811) | Claude | dump pass 29.4 s; 3 passes 91.9 s | dump pass 7.7 s; 3 passes 23.6 s (3.90x) | dumps identical over 162,260 elements |
| 2026-12-08, 055329a, **Release interpreter** trunk r13811 | Claude | 3 passes 32.1 s | 3 passes 22.1 s (1.45x) | Release interpreter for both columns |
| 2026-12-08, 4c6d02d (main, merge of 055329a; oorexx2cpp/ identical to 055329a, same library) | Claude | dump pass 29.5 s; 3 passes 89.5 s | dump pass 6.9 s; 3 passes 22.5 s (3.98x) | merge gate; Debug r13811; dumps identical over 162,260 elements |
| 2026-12-08, 4c6d02d, **Release interpreter** trunk r13811 | Claude | 3 passes 34.1 s | 3 passes 24.7 s (1.38x) | merge gate; Release interpreter for both columns |
| 2026-12-11, 451b4db (wip; INTERPRET: RC/SIGL on a trapped path, internal-routine trap; Debug r13929) | Claude | dump pass 35.3 s; 3 passes 109.3 s | dump pass 8.8 s; 3 passes 26.7 s (4.09x) | dumps identical over 162,260 elements; reference now r13929 |
| 2026-12-11, 451b4db, **Release interpreter** trunk r13929 | Claude | 3 passes 35.9 s | 3 passes 24.4 s (1.47x) | Release interpreter for both columns |
| 2026-12-11, 2fe9638 (main, merge of 451b4db; oorexx2cpp/ identical to 451b4db, same library) | Claude | dump pass 35.5 s; 3 passes 108.5 s | dump pass 9.4 s; 3 passes 26.7 s (4.06x) | merge gate; Debug r13929; dumps identical over 162,260 elements |
| 2026-12-11, 2fe9638, **Release interpreter** trunk r13929 | Claude | 3 passes 35.2 s | 3 passes 24.5 s (1.44x) | merge gate; Release interpreter for both columns |
| 2026-12-11, 9e52944 (wip; INTERPRET cost: only named variables transfer, one .local box, helper text cached; Debug r13929) | Claude | dump pass 33.7 s; 3 passes 103.9 s | dump pass 8.3 s; 3 passes 24.8 s (4.19x) | dumps identical over 162,260 elements |
| 2026-12-11, 9e52944, **Release interpreter** trunk r13929 | Claude | 3 passes 33.3 s | 3 passes 23.1 s (1.44x) | Release interpreter for both columns |
| 2026-12-11, 71335f0 (main, merge of 9e52944; oorexx2cpp/ identical to 9e52944, same library) | Claude | dump pass 33.6 s; 3 passes 102.6 s | dump pass 8.1 s; 3 passes 25.4 s (4.04x) | merge gate; Debug r13929; dumps identical over 162,260 elements |
| 2026-12-11, 71335f0, **Release interpreter** trunk r13929 | Claude | 3 passes 32.8 s | 3 passes 22.2 s (1.48x) | merge gate; Release interpreter for both columns |
| 2026-12-11, 3a5ee9c (wip; trunk r13934 #2217 port; reference moves to Debug r13949) | Claude | dump pass 36.0 s; 3 passes 111.5 s | dump pass 9.3 s; 3 passes 26.6 s (4.19x) | dumps identical over 162,260 elements; both columns slower than on r13929, ratio unchanged |
| 2026-12-11, 3a5ee9c, **Release interpreter** trunk r13949 | Claude | 3 passes 35.8 s | 3 passes 25.4 s (1.41x) | Release interpreter for both columns |
| 2026-12-11, ad06df9 (main, merge of 3a5ee9c; oorexx2cpp/ identical to 3a5ee9c, same library) | Claude | dump pass 35.5 s; 3 passes 110.3 s | dump pass 9.1 s; 3 passes 26.9 s (4.10x) | merge gate; Debug r13949; dumps identical over 162,260 elements |
| 2026-12-11, ad06df9, **Release interpreter** trunk r13949 | Claude | 3 passes 35.1 s | 3 passes 25.1 s (1.40x) | merge gate; Release interpreter for both columns |
| 2026-12-11, 5918790 (wip; CALL ON set by INTERPRET) | Claude | dump pass 41.3 s; 3 passes 130.5 s | dump pass 10.8 s; 3 passes 33.1 s (3.94x) | dumps identical over 162,260 elements; the machine was slower in this sitting: the 3a5ee9c build, run beside it, took 33.8 s and 32.2 s against 32.4 s and 31.6 s |
| 2026-12-11, 5918790, **Release interpreter** trunk r13949 | Claude | 3 passes 42.7 s | 3 passes 31.0 s (1.38x) | Release interpreter for both columns |
| 2026-12-19, ac93f94 (main, merge of 5918790; oorexx2cpp/ identical to 5918790) | Claude (a new host after a container restart; library rebuilt from main's tree) | dump pass 31.4 s; 3 passes 96.6 s | dump pass 7.5 s; 3 passes 23.6 s (4.10x) | merge gate; Debug r13949; dumps identical over 162,260 elements |
| 2026-12-19, ac93f94, **Release interpreter** trunk r13949 | Claude | 3 passes 35.7 s | 3 passes 23.4 s (1.53x) | merge gate; Release interpreter for both columns |
| 2026-12-19, 91276c9 (wip; TRACE work, reference trunk r14150) | Claude | dump pass 27.7 s; 3 passes 97.9 s | dump pass 7.5 s; 3 passes 29.6 s (3.31x) | dumps identical over 162,260 elements; Debug r14150; the compiled pass was slow in this sitting: ac93f94 and 91276c9 alternated took 22.1-25.0 s (HANDOFF) |
| 2026-12-19, 91276c9, **Release interpreter** trunk r14150 | Claude | 3 passes 39.7 s | 3 passes 26.4 s (1.50x) | Release interpreter for both columns |
| 2026-12-19, fee227f (wip; interpreter mixins, INTERPRET RAISE HALT) | Claude | dump pass 33.9 s; 3 passes 100.2 s | dump pass 8.4 s; 3 passes 23.3 s (4.30x) | dumps identical over 162,260 elements; Debug r14150 |
| 2026-12-19, fee227f, **Release interpreter** trunk r14150 | Claude | 3 passes 37.4 s | 3 passes 21.8 s (1.71x) | Release interpreter for both columns |
| 2026-12-19, cb8fbe3 (main, merge of fee227f; oorexx2cpp/ identical to fee227f) | Claude | dump pass 26.0 s; 3 passes 85.9 s | dump pass 7.7 s; 3 passes 21.5 s (3.99x) | merge gate; Debug r14150; dumps identical over 162,260 elements |
| 2026-12-19, cb8fbe3, **Release interpreter** trunk r14150 | Claude | 3 passes 33.4 s | 3 passes 20.8 s (1.61x) | merge gate; Release interpreter for both columns |
| 2026-12-22, a2e20a3 (wip; trunk r14244 port, 11.1 stack check) | Claude | dump pass 29.1 s; 3 passes 90.7 s | dump pass 7.8 s; 3 passes 26.3 s (3.44x) | dumps identical over 162,260 elements; Debug r14244; slow sitting: cb8fbe3 and a2e20a3 alternated ran 22.6-24.9 s (HANDOFF) |
| 2026-12-22, a2e20a3, **Release interpreter** trunk r14244 | Claude | 3 passes 36.4 s | 3 passes 21.9 s (1.66x) | Release interpreter for both columns |
| 2026-12-22, 93b277c (main, merge of a2e20a3; oorexx2cpp/ identical to a2e20a3) | Claude | dump pass 26.6 s; 3 passes 85.4 s | dump pass 7.1 s; 3 passes 24.9 s (3.43x) | merge gate; Debug r14244; dumps identical over 162,260 elements |
| 2026-12-22, 93b277c, **Release interpreter** trunk r14244 | Claude | 3 passes 31.1 s | 3 passes 20.5 s (1.52x) | merge gate; Release interpreter for both columns |
| 2026-12-24, f6ca550 (wip; source lines in tracebacks) | Claude | dump pass 48.6 s; 3 passes 141.1 s | dump pass 12.4 s; 3 passes 39.3 s (3.59x) | dumps identical over 162,260 elements; Debug r14244; slow, unsteady machine; +0.7% instructions against 93b277c (HANDOFF) |
| 2026-12-24, f6ca550, **Release interpreter** trunk r14244 | Claude | 3 passes 43.5 s | 3 passes 41.2 s (1.06x) | same sitting: 93b277c ran 37.2-43.9 s, f6ca550 35.9-46.0 s, interpreted 43.6-51.5 s |
| 2026-12-24, 81849f2 (main, merge of f6ca550; oorexx2cpp/ identical to f6ca550) | Claude | dump pass 41.1 s; 3 passes 132.6 s | dump pass 11.0 s; 3 passes 33.5 s (3.95x) | merge gate; Debug r14244; dumps identical over 162,260 elements; alternated with 93b277c: 33.1 / 30.5 s against 32.3 / 34.6 s |
| 2026-12-24, 81849f2, **Release interpreter** trunk r14244 | Claude | 3 passes 36.2 s | 3 passes 30.5 s (1.19x) | merge gate; Release interpreter for both columns; unsteady machine |
| 2026-12-24, 5b459c2 (wip; NOMETHOD, trunk r14327) | Claude | dump pass 44.7 s; 3 passes 146.5 s | dump pass 14.5 s; 3 passes 35.8 s (4.09x) | dumps identical over 162,260 elements; Debug r14327; alternated with 81849f2: 40.5 / 42.5 s against 36.2 / 43.9 s |
| 2026-12-24, 5b459c2, **Release interpreter** trunk r14327 | Claude | 3 passes 45.7 s | 3 passes 36.6 s (1.25x) | Release interpreter for both columns; unsteady machine |
| 2026-12-24, 940b575 (main, merge of 5b459c2; oorexx2cpp/ identical to 5b459c2) | Claude | dump pass 46.6 s; 3 passes 159.9 s | dump pass 14.2 s; 3 passes 40.5 s (3.94x) | merge gate; Debug r14327; dumps identical over 162,260 elements; +0.3% instructions against 81849f2 |
| 2026-12-24, 940b575, **Release interpreter** trunk r14327 | Claude | 3 x 3 passes 41.7 / 41.0 / 63.7 s | 3 x 3 passes 30.4 / 40.6 / 37.1 s (1.35x of the sums) | merge gate, alternated; the first single run was 34.5 s interpreted against 46.1 s compiled (0.75x): noise, see HANDOFF |
| 2026-12-25, 75fd102 (wip; X = X \|\| a in place; generated by the compiled compiler) | Claude | dump pass 56.4 s; 3 passes 164.6 s | dump pass 16.0 s; 3 passes 38.5 s (4.28x) | dumps identical over 162,260 elements; Debug r14327; -0.5% instructions against 940b575 |
| 2026-12-25, 75fd102, **Release interpreter** trunk r14327 | Claude | 3 x 3 passes 37.5 / 37.5 / 44.8 s | 3 x 3 passes 34.9 / 31.9 / 33.2 s (1.20x of the sums) | alternated; 940b575 34.4 / 31.7 / 29.9 s; one pass: 37.9e9 instructions interpreted, 38.9e9 compiled; last-level misses 248 M against 41 M |
| 2026-12-25, f506843 (main, merge of 75fd102; oorexx2cpp/ identical to 75fd102) | Claude | dump pass 49.5 s; 3 passes 158.1 s | dump pass 12.9 s; 3 passes 37.3 s (4.24x) | merge gate; Debug r14327; dumps identical over 162,260 elements |
| 2026-12-25, f506843, **Release interpreter** trunk r14327 | Claude | 3 x 3 passes 40.4 / 40.2 / 40.3 s | 3 x 3 passes 40.1 / 33.3 / 37.9 s (1.09x of the sums) | merge gate, alternated; 940b575 38.0 / 33.2 / 33.7 s (1.15x); order balanced, 6 runs each: 34.3 s against 35.6 s, see HANDOFF |
| 2026-12-26, f79d9f7 (wip; calls on the hot paths) | Claude | 2 x 3 passes 140.9 / 122.8 s | 2 x 3 passes 26.8 / 30.7 s (4.58x of the sums) | dumps identical, 162,286 lines; Debug r14383 |
| 2026-12-26, f79d9f7, **Release interpreter** trunk r14383 | Claude | 3 x 3 passes 42.4 / 41.0 / 47.9 s | 3 x 3 passes 24.4 / 25.8 / 26.7 s (1.71x of the sums) | order turned each round; f506843 30.1 / 35.1 / 29.6 s (1.39x); one pass 33.27e9 instructions against 38.79e9 |
| 2026-12-26, 3d7b113 (main, merge of f79d9f7; oorexx2cpp/ identical to f79d9f7) | Claude | 2 x 3 passes 116.1 / 119.3 s | 2 x 3 passes 28.3 / 27.0 s (4.25x of the sums) | merge gate; Debug r14383; dumps identical, 162,286 lines |
| 2026-12-26, 3d7b113, **Release interpreter** trunk r14383 | Claude | 3 x 3 passes 33.0 / 33.1 / 32.8 s | 3 x 3 passes 21.0 / 21.4 / 20.0 s (1.59x of the sums) | merge gate, order turned; f506843 23.7 / 23.5 / 22.8 s (1.41x) |
| 2026-12-27, b7a5dbe (wip; loops of INTERPRETs) | Claude | 2 x 3 passes 105.2 / 99.5 s | 2 x 3 passes 29.2 / 25.3 s (3.76x of the sums) | dumps identical, 162,286 lines; Debug r14383 |
| 2026-12-27, b7a5dbe, **Release interpreter** trunk r14383 | Claude | 3 x 3 passes 34.6 / 36.6 / 33.4 s | 3 x 3 passes 20.1 / 24.5 / 19.1 s (1.64x of the sums) | order turned each round; 3d7b113 20.5 / 17.8 / 21.2 s (1.76x) |
| 2026-12-27, df68a45 (main, merge of b7a5dbe; oorexx2cpp/ identical to b7a5dbe) | Claude | 2 x 3 passes 106.3 / 86.1 s | 2 x 3 passes 20.0 / 25.7 s (4.21x of the sums) | merge gate; Debug r14383; dumps identical, 162,286 lines |
| 2026-12-27, df68a45, **Release interpreter** trunk r14383 | Claude | 5 x 3 passes 32.1 / 31.0 / 34.0 / 34.9 / 34.9 s | 5 x 3 passes 19.6 / 19.3 / 20.0 / 21.5 / 20.1 s (1.66x of the sums) | merge gate, order turned; 3d7b113 18.2 / 23.4 / 21.0 / 19.2 / 19.2 s (1.65x) |
| 2026-12-27, 6a64653 (wip; plain INTERPRETs, errors) | Claude | 2 x 3 passes 97.0 / 100.6 s | 2 x 3 passes 23.5 / 23.4 s (4.22x of the sums) | dumps identical, 162,286 lines; Debug r14383 |
| 2026-12-27, 6a64653, **Release interpreter** trunk r14383 | Claude | 3 x 3 passes 33.1 / 32.9 / 33.0 s | 3 x 3 passes 22.4 / 20.7 / 20.0 s (1.57x of the sums) | order turned each round; df68a45 19.6 / 21.4 / 19.8 s (1.63x) |
| 2026-12-27, b96f403 (main, merge of 6a64653; oorexx2cpp/ identical to 6a64653) | Claude | 2 x 3 passes 91.0 / 91.2 s | 2 x 3 passes 21.5 / 20.4 s (4.35x of the sums) | merge gate; Debug r14383; dumps identical, 162,286 lines |
| 2026-12-27, b96f403, **Release interpreter** trunk r14383 | Claude | 5 x 3 passes 32.4 / 34.3 / 33.7 / 32.3 / 32.6 s | 5 x 3 passes 20.5 / 18.2 / 19.4 / 19.0 / 18.3 s (1.73x of the sums) | merge gate, order turned; df68a45 19.8 / 19.2 / 19.8 / 19.3 / 18.7 s (1.71x) |
| 2026-12-29, 812f965 (wip; INTERPRET strings share their level, RAISE operands) | Claude | 2 x 3 passes 87.6 / 86.8 s | 2 x 3 passes 20.3 / 19.9 s (4.34x of the sums) | gate; Debug r14383; dumps identical, 162,286 lines |
| 2026-12-29, 812f965, **Release interpreter** trunk r14383 | Claude | 3 x 3 passes 32.1 / 33.1 / 32.0 s | 3 x 3 passes 18.3 / 18.4 / 19.2 s (1.74x of the sums) | order turned each round; b96f403 18.4 / 18.2 / 22.2 s (1.65x) |
| 2026-12-29, db5f0fc (main, merge of 812f965; oorexx2cpp/ identical to 812f965) | Claude | 2 x 3 passes 90.6 / 86.8 s | 2 x 3 passes 20.6 / 22.8 s (4.09x of the sums) | merge gate; Debug r14383; dumps identical, 162,286 lines |
| 2026-12-29, db5f0fc, **Release interpreter** trunk r14383 | Claude | 5 x 3 passes 30.3 / 32.4 / 32.4 / 33.1 / 33.7 s | 5 x 3 passes 17.3 / 18.5 / 18.1 / 19.6 / 19.4 s (1.74x of the sums) | merge gate, order turned; b96f403 19.1 / 17.0 / 20.1 / 19.5 / 19.6 s (1.70x) |
| 2026-12-29, 5fc97a8 (wip; RAISE PROPAGATE operands, wrong arguments) | Claude | 2 x 3 passes 94.8 / 93.0 s | 2 x 3 passes 20.7 / 21.0 s (4.50x of the sums) | gate; Debug r14383; dumps identical, 162,286 lines |
| 2026-12-29, 5fc97a8, **Release interpreter** trunk r14383 | Claude | 3 x 3 passes 34.4 / 35.2 / 32.9 s | 3 x 3 passes 18.7 / 17.1 / 20.2 s (1.83x of the sums) | order turned each round; db5f0fc 19.7 / 19.9 / 20.1 s (1.72x) |
| 2026-12-29, 917a1da (main, merge of 5fc97a8; oorexx2cpp/ identical to 5fc97a8) | Claude | 2 x 3 passes 88.3 / 90.8 s | 2 x 3 passes 22.3 / 21.6 s (4.07x of the sums) | merge gate; Debug r14383; dumps identical, 162,286 lines |
| 2026-12-29, 917a1da, **Release interpreter** trunk r14383 | Claude | 5 x 3 passes 34.3 / 28.6 / 31.1 / 30.9 / 32.8 s | 5 x 3 passes 19.6 / 18.8 / 17.1 / 17.1 / 17.8 s (1.74x of the sums) | merge gate, order turned; db5f0fc 16.9 / 16.7 / 16.8 / 18.0 / 18.9 s (1.81x); ten more rounds: 19.0 s on average, db5f0fc 19.7 s |
| 2026-12-31, 3066ae3 (wip; .CONTEXT, STACKFRAMES, frames of routines) | Claude | 2 x 3 passes 83.4 / 86.4 s | 2 x 3 passes 20.3 / 20.2 s (4.19x of the sums) | gate; Debug r14482; dumps identical, 162,286 lines |
| 2026-12-31, 3066ae3, **Release interpreter** trunk r14482 | Claude | 3 x 3 passes 31.2 / 30.7 / 28.7 s | 3 x 3 passes 18.7 / 19.0 / 18.5 s (1.61x of the sums) | order turned each round; 917a1da 18.7 / 19.6 / 18.6 s (1.59x) |
| 2026-12-31, b150cf41 (main, merge of 3066ae3; oorexx2cpp/ identical to 3066ae3) | Claude | 2 x 3 passes 86.3 / 88.9 s | 2 x 3 passes 20.1 / 20.8 s (4.29x of the sums) | merge gate; Debug r14482; dumps identical, 162,286 lines |
| 2026-12-31, b150cf41, **Release interpreter** trunk r14482 | Claude | 5 x 3 passes 29.4 / 33.3 / 28.8 / 28.7 / 31.0 s | 5 x 3 passes 18.9 / 17.6 / 18.6 / 17.7 / 19.0 s (1.65x of the sums) | merge gate, order turned; 917a1da 18.6 / 18.7 / 18.7 / 19.0 / 19.1 s (1.61x) |

Crossings are calls between compiled code and the interpreter (RX2CPP_BIF_STATS=1 reports them).
