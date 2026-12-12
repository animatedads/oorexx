# The native designer against the page: every feature

- **Architecture:** Tom Dyer. The brief (12 Dec 2026): make sure every
  feature of the earlier designer (the page) is in the native designer
  (OodStudio).
- **Code:** Claude (Opus 5.5)
- **Written by:** Claude (Opus 5.5), 12 Dec 2026

## Method

This list was taken from the page itself (`site/designer.html`, all its
controls; `site/designer.js`, all its sections and handlers), not from
memory. Each row says:
- what the page does;
- where it is in the studio, or "missing";
- the version it came in, or the batch it is planned for.

## The table

| # | Page feature | Studio | State |
|---|---|---|---|
| 1 | New, Open, Save .rex | File: New, Open, Save, Save as | done (v0.37) |
| 2 | Start from an example (8 examples) | File, Open an example... | **done (v0.45)** |
| 3 | Program: the ooRexx the design writes | Code, Program... (read-only editor, Rexx colours) | **done (v0.45)** |
| 4 | Palette: click to add | click a kind, then the form | done (v0.37) |
| 5 | Palette: drag onto the form | missing (click, then place) | batch 2 |
| 6 | Select, move, resize; arrows, Shift+arrows, Delete | form canvas | done (v0.36) |
| 7 | Properties | property grid | done (v0.37) |
| 8 | Variables (the dialog's attributes) | Project, Variables... | **done (v0.45)** |
| 9 | Libraries (::requires) | Project, Libraries (::requires)... | **done (v0.45)** |
| 10 | Shared scope (expose sharedScope) | Project, Shared scope... | **done (v0.45)** |
| 11 | Events and methods tree, code marks | tree, with pictures, bold and line counts | done (v0.38, v0.40, v0.41) |
| 12 | Code editor | OodRichEdit: colours, completion, tooltips | done (v0.38) |
| 13 | Runs on: the dialog's thread or its own | Code, Event on its own thread (on/off); shown in the code's header and in All code | **done (v0.45)** |
| 14 | Insert... an action on a control | Code, Insert an action...: opens on the open event's control; inserted as a line | **done (v0.45)** |
| 15 | All the code in one place | Code, All code... | **done (v0.45)** |
| 16 | Graph view | the flow chart beside the editor | done (v0.39) |
| 17 | Code / Graph / Both | both always; the splitter sets their widths | partial: batch 2 |
| 18 | Run, Trace | Run menu, in this interpreter; also breakpoints (not on the page) | done (v0.39) |
| 19 | Trace bar: step slider, variables table | < Step, Step >, the variables in the grid | partial: slider in batch 2 |
| 20 | Stop a run | missing | batch 2 |
| 21 | The program's output | missing: say goes to the console | batch 2 |
| 22 | Non-visual controls (timer, menu item) in a tray | missing from the form: the tree only | batch 2 |
| 23 | Code mark on a control (DrDialog's count; click opens its events) | missing | batch 2 |
| 24 | The menu bar drawn on the form from the menu items | missing | batch 2 |
| 25 | Texts too long for their controls, marked | missing | batch 2 |
| 26 | Plugins... (switch on, settings) | missing | batch 3 |
| 27 | Findings under the code (Boston Crab), with fixes | missing | batch 3 |
| 28 | Ask... (code assistance plugin) | missing | batch 3 |
| 29 | Repository... (git, SSC; svn and cvs from Muse since v0.46) | missing; the plugins it uses are in (v0.46) | batch 4 |
| 30 | Strings... (languages, keys, export, import) | missing | batch 5 |
| 31 | Show and run the design in a language | missing | batch 5 |
| 32 | The designer's own language | at start only | batch 5 |
| 33 | Libraries... (install from a provider) | missing | batch 6 |
| 34 | A bound design's run: data files, Database Lab graph | missing | batch 6 |
| 35 | Graph editing: block palette, Wrap in do...end, Delete | missing (the chart is read only) | batch 6 |
| 36 | Autosave | missing (a recovery file in the native one) | batch 6 |
| — | Class explorer | the studio only | done (v0.42) |
| — | JSON, XML and Markdown documents (Muse) | the editor; a document for them comes with batch 2's documents | v0.43, v0.46 |

## Batches

1. **v0.45 (this one):** rows 2, 3, 8, 9, 10, 13, 14 and 15. These are the
   page's panels and buttons that the model already serves.
2. **The form and the run:**
   - drag from the palette;
   - the tray, code marks, menu bar and overflow marks;
   - Stop;
   - the output pane;
   - Code/Graph/Both;
   - the trace slider.
3. **Plugins:** the Plugins dialog, the findings under the code with their
   fixes, and Ask.
4. **Repository**, over the scm plugins (git, SSC, and Muse's CVS and SVN
   when they come).
5. **Languages:** Strings, the design in a language, and the designer's
   own language.
6. **The rest:**
   - Libraries from providers;
   - a bound design's run;
   - graph editing;
   - a recovery file.

Each batch has `tests/ood` steps that run on both runners, as v0.45's
`st05_project` does.
