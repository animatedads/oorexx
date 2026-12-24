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
| 5 | Palette: drag onto the form | click a kind, then the form; or double-click a kind | **not ported, by choice (v0.52):** a native list box is no drag source on all three runners, and an owner-drawn palette would replace a working list for a second way to do the same thing |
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
| 17 | Code / Graph / Both | Code: Show the code only, the graph only, code and graph | **done (v0.52)** |
| 18 | Run, Trace | Run menu, in this interpreter; also breakpoints (not on the page) | done (v0.39) |
| 19 | Trace bar: step slider, variables table | the step slider beside < Step, Step >; the variables in the grid | **done (v0.52)** |
| 20 | Stop a run | Run, Stop: the run's next step raises HALT (a probe at every step, as the trace's), and its dialog ends | **done (v0.52)** |
| 21 | The program's output | the output pane under the code: its say and its errors | **done (v0.52)** |
| 22 | Non-visual controls (timer, menu item) in a tray | the tray under the form; a chip chosen shows its properties | **done (v0.52)** |
| 23 | Code mark on a control (DrDialog's count; click opens its events) | the count at its top right; a click opens its first event with code | **done (v0.52)** |
| 24 | The menu bar drawn on the form from the menu items | under the form's title | **done (v0.52)** |
| 25 | Texts too long for their controls, marked | a red line under the control | **done (v0.52)** |
| 26 | Plugins... (switch on, settings) | Tools, Plugins...: each plugin on or off, its summary, its settings; a secret from a password field into the host's secret store, never shown again | **done (v0.54)** |
| 27 | Findings under the code (Boston Crab), with fixes | the findings pane beside the output, on opening and keeping code; Code, Fix a finding (or a double-click); Code, Check the code | **done (v0.54)** |
| 28 | Ask... (code assistance plugin) | Code, Ask...: any plugin that assists (the agent box too, natively), its proposal beside the code, Apply only when the plugin passed it | **done (v0.54)** |
| 29 | Repository... (git, SSC; svn and cvs from Muse since v0.46) | File, Repository...: status, diff against the last commit, commit, log, through the source-control plugins | **done (v0.55)** |
| 30 | Strings... (languages, keys, export, import) | Project, Strings... | **done (v0.55)** |
| 31 | Show and run the design in a language | Project, Show in the next language; Run runs in the language shown | **done (v0.55)** |
| 32 | The designer's own language | Help, Designer language: the menu, palette, tree, grid and step buttons relabelled in place | **done (v0.55)** |
| 33 | Libraries... (install from a provider) | Tools, Libraries from providers...: this computer's files, the Alchemy estate on this computer (ESTATE_PACKAGES), and the Alchemy catalogue over the network where ADDRESS FETCH is; Read the whole tree from GitHub (the estate's discovery) and Add a GitHub repository; Install, and Use (its ::requires in the design); installed in lib/ beside the design | **done (v0.56)** |
| 34 | A bound design's run: data files, Database Lab graph | Run makes its databases from .sql beside it; Tools, Database Lab (ChatGPT's native lab) | **done (v0.51)** |
| 35 | Graph editing: block palette, Wrap in do...end, Delete | Code, Insert a block... (the palette's kinds), Change the block..., Wrap the block in do...end, Delete the block: on the block chosen on the graph, else the caret's line; the caret follows the change. Drag and drop is not ported (as for the palette, v0.53) | **done (v0.56)** |
| 36 | Autosave | <file>.recovery (or one in the temporary folder for a design with no file), written 1.5 s after a change; File, Recover unsaved work; gone on Save or a clean exit. The page writes its last design to the browser's storage and never reads it back | **done (v0.56)** |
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
