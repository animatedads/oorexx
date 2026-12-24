# Alchemy Wire in the ooDialog Designer

Architecture: Tom Dyer. Wire, Wire Direct Linux and Wire's ooRexx runtime:
ChatGPT. The ooDialog port, the wire plugin, these notes: Claude (Opus 5.5).

## Why

Alchemy Wire describes an application as a semantic tree (Window, Stack,
Split, Label, Button, TextInput, Scroll, VirtualList, Document), with its
behaviour in ordinary ooRexx bound to element events. It was built for the
web (the Wire UI server and the JS renderer) and then for the Linux desktop as
Wire Direct Linux, a GTK4 renderer under the same contract, with a
VisPro/REXX-style Builder: choose an element, choose an event, write the
behaviour, bind it.

Wire Direct Linux stalled at its own acceptance list (its sphere, "Next
acceptance work"): the native GTK4 build and interactive viewport tests were
never run (no GTK4 in the environment that wrote it), and the Builder's
behaviour drafts never reached a real source editor. Tom asked for the Wire
designer in the ooDialog Designer, and for the GTK functionality to be ported
to ooDialog.

Porting the renderer to ooDialog answers both stalls. The designer already
has two runners that drive real dialogs (ooDialog/WASM in a page, and the
Linux Qt6 renderer). It also has a source editor (OodRichEdit) and the
studio's event-and-code model, which is the VisPro pattern the Builder
follows.

## What there is (v0.47): phase 1, the renderer

| Piece | Where | What |
|---|---|---|
| `OodWireDefinition` | `src/` | The `.wire` and XML definition formats: read, checked, written back, and loaded into a renderer exactly as Wire Direct Linux's C loader (`wire_ui_loader.c`) loads it into GTK. Nodes are numbered in document order; `id` is set first, then the other properties except `source`/`start`/`count`; an `ENOTSUP` answer is skipped; a VirtualList is bound to its source by name and shown at its declared window. |
| `OodWireRenderer` | `src/` | The renderer contract of `wire_renderer.h` (ABI 4) in ooRexx, on plain upstream ooDialog: `create`, `setProperty`, `remove` (ENOTSUP, as in GTK), `setDispatch`, `bindList`, `showListRange`, `setListRowProperty`, `run`. |
| `WirePlugin`, `OodWireApp` | `plugins/wire/` | The plugin `wire` (`provides = wire`). It brings in all of Wire's own ooRexx runtime from the estate package `wire_direct_linux_v0.1-dev45/rexx`, unchanged; the composition uses WireApplicationModel, WireApplicationController, WireRendererEventPort, WireBuilderSession, WireBehaviourRegistry and WireBindingCompiler. `OodWireApp` is the composition root that the C demo host was. |
| MailReader | `examples/wire/mailreader/` | ChatGPT's MailReader definition, unchanged (12 mailboxes, 200,000 messages). A message chosen goes to Wire's own `WireMailReaderBehaviour` (with `WireSelectionProjection`, `WireEventSubjectProjection` and `WireElementTarget`), unchanged; the designer adds only a resolver that answers the C demo's text by identity, and the mailbox heading. |
| Greeter | `examples/wire/greeter/` | A second definition with a TextInput and a Button. |

### The projection, kind by kind

| Wire | GTK4 (Wire Direct Linux) | ooDialog |
|---|---|---|
| Window | GtkWindow | the dialog (title; width and height in pixels, about 2/3 and 8/13 to dialog units) |
| Split | GtkPaned | OodSplit with a bar the user drags. Horizontal means side by side; position is in pixels. |
| Stack | GtkBox (vertical) | its children one under another. A Label is 22 px high, a Button 28 and a TextInput 24; `expand` children, Scrolls and lists share the rest. |
| Scroll | GtkScrolledWindow + private virtual scrollbar | passes its place to its child |
| Label / Button / TextInput | GtkLabel / GtkButton / GtkEntry | static text / push button / edit |
| Document | GtkTextView (read-only) | multi-line read-only edit |
| VirtualList | GtkListView over the resident window, with a scrollbar over the backing count | a report list view (Subject, From, Date) over the resident window, and beside it a scroll bar whose range is the backing count (scaled to 16 bits when that count is past 65,535) |

Events are semantic, as in GTK; no toolkit object leaves the renderer:

- `Click` comes from a Button.
- `SelectionChanged(identity)` comes when a row is chosen, with the row's stable application identity.
- `RangeRequested(start)` comes when the list's scroll bar is moved. It is demand, not a decision. The application's window authority (`OodWireApp`) answers with `showListRange` at the list's declared resident count, and the event then goes to its bindings through Wire's own `captureRange`.
- `Changed(value)` comes from a TextInput. This is an addition: GTK reports none. `OodWireApp` puts the typed text into the element's state, without projecting it back, so behaviours read it with `event~ui~byId(id)~value`.

Behaviour changes made through `event~ui` reach the renderer through the model's projection (`OodWireProjection`).

### Limits of this cut

- A Split is placed as the Window's child or as a Split's part, not inside a Stack or a Scroll.
- `setListRowProperty` changes only rows already shown (answers `ESTATE` otherwise), and `remove` answers `ENOTSUP`, both as the GTK renderer does.
- Non-ASCII text in a definition shows as the platform's ooDialog shows it. The MailReader's heading has an em dash, which the page shows as mojibake; the behaviours here use ASCII.

## Tests

- `tests/t26_wire.rex` (20 checks, native and WASM, in `run_all`):
  - both forms of the MailReader and their round trip;
  - the C loader's call order, through a recording renderer;
  - SelectionChanged to Wire's own WireMailReaderBehaviour, and from there to the model and the renderer;
  - RangeRequested answered at the resident count;
  - Wire's port refusing an empty identity;
  - the Builder session's symbolic specs;
  - the plugin itself.
- `tests/ood/wi01_mailreader` (page and Qt6):
  - a mailbox chosen changes the heading;
  - a message chosen fills the document by its stable identity;
  - the next page of the 200,000 messages is asked for (`scrollEvent` with SB_PAGEDOWN, from F5 in the test) and shown;
  - a message chosen in the new window.
- `tests/ood/wi02_greeter` (page and Qt6): Greet with nothing typed, then with a name typed; the answer reaches a Label and the log a Document.
- The dialog tests need a tree holding the designer, the plugin, Wire's runtime and the examples:

  ```
  rexx tools/wiretree.rex DESIGNER_ROOT ESTATE_PACKAGES_DIR OUT_DIR
  ```

## Phase 2 (v0.50): the Wire studio

| Piece | Where | What |
|---|---|---|
| `OodWireDesign` | `plugins/wire/` | The design, with no dialog. It holds the definition and its elements (tree order and depth). It knows each kind's events (Button: Click; TextInput: Changed; VirtualList: SelectionChanged, RangeRequested) and editable properties, and checks a value before setting it. It drafts behaviour from Wire's own scaffold (`WireBuilderSession~newBehaviourDraft`), commits through Wire's checks (`acceptEditorSource`: the same entry point, no other directive) and checks that the method compiles. It saves and reads the behaviour class file, and builds the application for Run. |
| `OodWireStudio` | `plugins/wire/` | The dialog: tree, property grid, events, OodRichEdit, and the buttons Commit, Remove, Run and Save. |
| File > Open a Wire application | `src/OodStudio.cls` | Loads `OodWireStudio.cls` only when it is chosen. |

The behaviour file (`greeter.wire` gives `greeter_behaviour.cls`) is ordinary ooRexx:

    -- wire.bind greet.Click greet Click on_greet_Click

    ::class GreeterWireBehaviour public
    ::method on_greet_Click
      use strict arg event
      event~ui~byId("answer")~text = "Hello from the studio"

At Run, each committed method is defined on a new class (`.Method~new`) and bound through WireBindingCompiler. What runs is what passed Wire's checks.

Found in Wire's runtime, reported (REQ-00010885), and worked around here:
- `WireBuilderSession~commitBehaviourDraft` cannot succeed. `WireBuilderBindingSpec` makes its metadata with `.collection~new`, which is abstract, so the commit raises "Method []= is ABSTRACT". `t28` reports on each run whether this is still so.
- `WireApplicationController~dispatch` keeps each behaviour's result, and Wire's scaffold has no RETURN, so a behaviour as drafted would raise. The run appends `return .nil` to the committed source.

## Next phases

1. **Done in v0.50** (see above): the Wire design mode. Not yet in it: tree icons per kind, completion in the behaviour editor, and the switch to `commitBehaviourDraft` once Wire fixes it.
2. **Structure editing:** add, move and remove elements, and Split inside Stack.
3. **The web path:** the same design published to the Wire UI server (WIRE-UI/0.1) and shown by its JS renderer, so one definition runs on ooDialog (Windows, page, Qt6) and in a browser.
4. **Qualification against Wire's own conformance package** (`wire_ui_renderer_conformance`), and reconciliation with the Wire UI Builder's model (WIRE-UI-DESIGN/0.7: drafts and published releases).
