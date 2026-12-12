# ooDialog Fluent Estate Contract v0.1-dev1

Architecture: Tom Dyer. Implementation/tests and this document: ChatGPT (GPT-6).

This is the estate-side, **headless** qualification adapter for the Windows ooDialog
Fluent control catalogue at `animatedads/oorexx` branch
`feature/oodialog-fluent-controls-20261115` (catalogue `controls.tsv`).
It is **not** a Windows WinUI renderer or an alternative ooDialog implementation.
The adapter verifies that the handed-in catalogue has seven fields per type,
that stable/experimental labels are recognised, and that distributed audit
parts recombine deterministically in ooRexx without a shell or native module.

`sh tests/run_rexx.sh` runs the 83-entry catalogue with the real interpreter,
checking 83 entries/79 stable/4 experimental and malformed-entry rejection.
`sh tests/run_emulator.sh` executes the accepted Grid emulator dev17 with
four UK MUs and a US MU, places a UK-RESIDENT two-part job, kills its live
MI during the run, checks promotion, output and that no UK-resident storage
is present on US MIs. The emulator's own EXPECT decides the exit code.
The wrapper refuses to skip when emulator, packages or `rexx` are missing.

The class uses only the MI's supplied `data` and `rows`, and defines the
Grid Job interface: `init`, `steps`, `zero`, `add`, `compute`, `report`.
No file, network, shell or host coordinates are accessed from the job.
It can run in process-mode MI security confinement; a process-mode grid
scenario is a separate qualification still to add, not claimed here.

A Git branch, local Rexx test, or Windows GitHub Actions job is **not** an
Autobuilder acceptance. Acceptance requires a PASS receipt at
`autobuild/receipts/<submission-id>.json` on `animatedads/alchemy` main.
