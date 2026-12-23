# The database side in the native designer

Architecture: Tom Dyer.
- The Database Lab, its native host and NoSQLServer: ChatGPT.
- The mapped objects: Claude (Opus 5.5) and the estate.
- The database plugin and these notes: Claude (Opus 5.5).

The page designer has had the Database Lab and bound dialogs for a while.
From v0.51 the native studio has both, and Wire applications (`docs/WIRE.md`)
can be fed from a table. All of it comes through one optional plugin,
`database` (`plugins/database/DatabasePlugin.cls`). It brings in the estate's
packages unchanged:
- `oorexx_oodialog_database_lab_native` v0.2 (ChatGPT's native lab);
- `oorexx_oodialog_database_lab` v0.1.3 (its model);
- `oorexx_mapped_objects` v0.1;
- `nosqlserver` v0.92-dev1;
- `alchemy_objects` v0.8;
- `oorexx_crypto` v0.1.

The studio loads the plugin only when it is wanted, so NoSQLServer never
enters the design's own editing session (the lab's own rule). The plugin
is for test databases only: NoSQLServer's FILE engine, not production
data.

## Tools > Database Lab

This opens ChatGPT's native Database Lab (`OodDatabaseLabNativeDlg`) on a
disposable root: one per studio session, under `TMPDIR` (a test sets
`studio~labRoot`). The lab does what its README says: databases, tables and
their columns, relationships drawn and dragged, and a row preview. Its
README asked for this Tools launcher and for end-to-end qualification on
both runners. `tests/ood/db01_lab` opens it from the menu, creates a
database and closes it, on ooDialog/WASM and Qt6. The deeper flows (tables,
relationships) are the lab's own to qualify; what was seen is reported to
its lane.

## A bound design run from the studio

Run (or Trace) on a bound design first gets it ready, through
`prepareBound`:
- Its object class file (`objectfile`, e.g. `People.cls`) must be beside
  the design. If it is not, the run is refused, saying so.
- Each of its databases (`databases`, e.g. `ent=ent`) must be there. One
  that is missing is made from `<folder>.sql` beside it (one statement a
  line, as the page's example is made by `tools/data.rex`). With no such
  file, the run is refused, pointing to the Database Lab.

The program is then run under its full name beside the design. Its own
`oodBeside` finds its databases there, and its `::requires` finds its class.
`tests/ood/db02_bound` runs the People example (a Person over five tables)
from the studio: the database `ent` is made from `ent.sql`, and Tom Dyer is
shown with his phone, employer and addresses.

## Wire lists fed from a table

In the Wire studio, a VirtualList has six more rows in the property grid:
- **Data: database folder** (beside the `.wire` file unless absolute);
- **table**;
- **key column**;
- **subject column**;
- **from column** and **date column** (optional).

When the folder, table, key and subject are set, the list is fed from the
table at Run: `OodWireTableSource` (`count`, and `range` in key order with
`LIMIT`/`OFFSET`). Each row's stable identity is `table:key`, so a selection
reaches the behaviour as, for example, `per:2`. A database that is not there
yet is made from `<folder>.sql` beside it. The setting is saved in the
behaviour file:

    -- wire.source people ent per per_id per_name - -

The example is `examples/wire/people` (the list of `ent.per`).
`tests/ood/wi04_dbwire` runs it in the Wire studio on both runners.

## Tests

- `t29_database` (21 checks, native and WASM):
  - seeding, and its refusals;
  - a bound design made ready, and its refusals;
  - the table source (count, pages, identities, names refused);
  - a Wire design's feed read, checked, saved and run through Wire's
    runtime.
- `tests/ood/db01_lab`, `db02_bound` and `wi04_dbwire`, on both runners.

## Not yet

- The lab's deeper flows on both runners (the lab's lane).
- A bound design's run from the page studio still uses the page's own
  example data.
- Writing back to a table from a Wire application (Wire's lists are read
  only).
