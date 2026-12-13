# Business rules in the designer (v0.64)

Architecture: Tom Dyer. Business rules engine and its language plugins:
ChatGPT (`oorexx_business_rules`, v0.1-dev3). This plugin: Claude (Opus 5.5).

## What it is

The rules plugin (`plugins/rules`) puts a project's business rules on a tab
of the studio. It runs on ChatGPT's engine as published, without changing
it. Every language fact comes from the rule's language plugin through the
engine's contract (`CONTRACT.md` in that package):

- checking (`validate`);
- completion (`complete`);
- tokens (`lex`);
- the graph (`graph`);
- the result and its trace (`evaluate`).

The designer has no parser of its own for any rule language.

## The tabs

**Business rules** shows each rule with its language, its check, its tests
and its revision. When a rule is chosen:

- Its graph is on the chart beside the list. The plugin builds it from
  nodes, edges and each node's place in the source. After a run, the nodes
  the run visited are marked, and a step that did not end OK is marked
  failed.
- Its source is in an editor above the buttons, with the language
  plugin's colours, completion and check, and the graph follows as it is
  typed.
- A click on a node says where that node is in the source. **Edit** then
  opens the source on its own tab, at the whole width, with that span
  chosen.

The input line takes only short arguments: an id, objects, a binding or a
test.

The buttons:

| Button | Input line | What it does |
| --- | --- | --- |
| New rule | `ID [LANGUAGE/VERSION]` | Makes a rule and an empty source file. The language defaults to `FEEL/1.5-profile2`. |
| Edit | (none) | Opens the source on its own tab, as a project document. |
| Run | `ROOT:name=value,...;ROOT2:...` | Runs the rule on fresh objects with those getters. With the line empty: the last objects, else the rule's first test's. |
| Run tests | (none) | Runs every test through the engine's `RuleTestSuite`, on an engine of their own, so the monitor does not record them. |
| Bind | `PATH ROOT METHOD [KIND]` | Adds a path to the vocabulary. The engine refuses a kind it does not have; at dev3 it has only NUMBER. |
| Add test | `NAME STATUS VALUE FIXTURE` | Adds a test for the chosen rule. `-` means no value or no objects. |

**Rule runs** shows the engine's `RuleMonitor`, newest first: the rule,
revision, language, status and trace of each run. **Clear** empties it.

## The source on its tab

Edit adds the rule's source to the project as a document. The document
carries a kit (`OodRulesKit`), and the documentation editor takes its
language, completion and check from the kit instead of from Markdown:

- **Colours.** The plugin's own tokens are shown in colour: keywords,
  vocabulary paths, numbers, strings and operators. A plugin without `lex`
  (the reference languages) is split into words.
- **Checking.** The source is checked as it is typed:
  - INVALID is marked in red where the plugin says the problem is, with
    what the plugin expects there.
  - INCOMPLETE gets a note.
- **Completion.** The plugin's candidates appear, each one replacing the
  span the plugin gives. Placeholders such as `<decimal>` are never
  inserted.

Offsets are counted in ooRexx string units from 1, the same as the engine
and the editor, so the editor's units need no translation.

A change to the source is a new revision when the rule is next run or
tested. The revision is saved in the rule set.

## The rule set file

The rule set is `NAME.rules` beside the project. With an unsaved project,
it is `rules.rules` in the run folder. `.local["OOD.RULES.FILE"]` names
another file. The file has one line per item:

```
bind customer.age CUSTOMER age NUMBER
rule eligible FEEL 1.5-profile2 eligible.feel 2
test adult eligible OK yes CUSTOMER:age=18,debt=4
```

## A program in the studio

A program run in the studio can use the same engine and rules:

- `.local["OOD.RULES.ENGINE"]`: the engine, with its monitor;
- `.local["OOD.RULES.BINDINGS"]`: the vocabulary.

Its runs appear on the Rule runs tab.

## Limits, which are the engine's (for its own next stage)

- One diagnostic per check, so only one mark at a time.
- Bindings of kind NUMBER only.
- Evaluating a rule the engine does not have answers .nil instead of a
  status. The plugin reports this.
- The monitor records no timestamps.
- Graph labels contain rule source. The plugin shows them only on the
  chart, never in prompts or shared logs.

## Tests

- **`t36_rules`**: 60 checks against the estate package, native and
  ooRexx/WASM.
- **`st22_rules`**: the studio, on Linux Qt6.
