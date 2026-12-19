# Business rules in the designer (v0.64; v0.73 the engine's editor session)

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
| Run tests | (none) | Runs every test through the engine's `RuleTestSuite`, on an engine of their own, so the monitor does not record them. A changed source is saved first as a new revision. |
| Test draft | (none) | (v0.73) Runs the chosen rule's tests on its source **as it is typed**, through the engine's `RuleEditorSession~runTests` (dev13): in a temporary engine and library of the session's own. Nothing is saved, the rule's revision does not move, and the saved results stay as they were; each test shows its draft result beside its saved one. An invalid draft is not run, and its code is said. |
| Bind | `PATH ROOT METHOD [KIND]` | Adds a path to the vocabulary. The engine refuses a kind it does not have; at dev3 it has only NUMBER. |
| Add test | `NAME STATUS VALUE FIXTURE` | Adds a test for the chosen rule. `-` means no value or no objects. |

**Rule runs** shows the engine's `RuleMonitor`, newest first: the rule,
revision, language, status and trace of each run. **Clear** empties it.

## The engine's editor session (v0.73)

From `oorexx_business_rules` v0.1-dev12 the engine publishes
`RuleEditorSession`, a headless model of a rule's draft for an editor, and
from dev13 it runs tests on that draft. The designer consumes it as
published; it does not keep a draft model of its own:

- **Each rule's kit holds a session** of its draft (`OodRulesKit~session`).
  As the editor's text changes, only the changed span is sent with
  `edit(revision, start, length, replacement)`, so the session's revision
  counts the edits. A text the same as the draft is `UNCHANGED` and makes no
  revision.
- **The check is the session's `inspect`** (`OodRuleCheck`): its status,
  code, place, what it expected and, for a valid draft, the plugin's graph.
  The chart, the guard in the editor and the list all read that one check.
  The rule's detail names the draft revision it was checked at.
- **Completion is the session's** `completion(cursor)`: its candidates,
  already as LABEL, INSERT and KIND. Placeholders (no INSERT) are not
  offered. The editor puts the chosen one in, and the next edit tells the
  session.
- **A new vocabulary makes the session again.** The contract asks the host
  to keep plugin and bindings stable for a session or recreate it; Bind does
  that, and the draft is kept.
- **Limits are the engine's.** A draft longer than 8192 characters is a
  `SOURCE_LIMIT` check. Test draft runs only that rule in its temporary
  engine, so a rule that reads another rule's result (`RULE:` bindings) gets
  no value there; Run tests, on the whole library, is the run for that.
- With an engine before dev12 the kit checks and completes through the
  language plugin as before, in the same shapes, and Test draft says which
  engine it needs.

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

## The rule library (v0.65)

Architecture: Tom Dyer. Resolution, rule classes and groups: ChatGPT's
engine, dev6 or later. This tab: Claude (Opus 5.5).

Tom Dyer's design gives a rule three independent dimensions. The **Rule
library** tab shows each dimension as the engine resolves it. The designer
resolves no inheritance itself. **Show** moves between four modes:

| Mode | Rows | Chart |
| --- | --- | --- |
| Classes | the application's classes; status and how many rules apply | the class hierarchy. The chosen class is current and its ancestors are visited; a class in conflict is failed |
| Kinds | each rule's native rule class (`EligibilityRule < DecisionRule < Rule`) | the rule classes and their rules |
| Groups | organisational groups (`Finance/Credit`); one rule can be in several | the engine's `groupGraph` |
| Languages | rules by language and version, with the plugin's own description | (none) |

**Choosing a class** shows every slot the engine found for it:

- the rule it selected;
- each candidate, with:
  - the class that declared it;
  - its state: LOCAL, INHERITED, OVERRIDDEN or CONFLICT;
  - whether it is mandatory or overridable, and whether it declares an
    override.

A conflict gives the engine's reason. PROTECTED_RULE means a rule above may
not be overridden. While any slot is in conflict, the engine runs no rules
for that class.

The buttons. Each one that changes the rule set saves it, and every view of
the set hears the change:

| Button | Input line |
| --- | --- |
| Classes file | `FILE`: a package of the application's classes. It is loaded and not changed. |
| Associate | `CLASS SLOT RULE [overridable] [overrides]`. `-CLASS SLOT` removes one. |
| Group | `PATH RULE`. `-PATH RULE` removes it from the group. |
| Kind | `RULE KIND`, or just `KIND` for the rule chosen under Kinds |
| Run object | Runs every rule that applies to a new object of the chosen class, or to the object a program put in `.local` under the name typed (`evaluateApplicable`, with the object as THIS) |

New rule on the Business rules tab takes the rule class as a third word.
The tab shows each rule's rule class in a Kind column.

The rule set file gained these lines:

```
classes customers.cls
rule age FEEL 1.5-profile2 age.feel 1 EligibilityRule
associate Customer Price stdprice overridable
associate PremiumCustomer Price premprice overrides
group Finance/Credit age
```

The plugin loads the newest engine it finds: dev6, else dev3. With dev3 the
Business rules tab works as before. The Rule library says it needs dev6 and
shows nothing.

## Rule dependencies (v0.68)

Architecture: Tom Dyer. Planning and plan execution: ChatGPT's engine, dev7
or later. This mode: Claude (Fable 5.2).

The Rule library has a fifth mode, **Dependencies**, between Groups and
Languages. It shows which rule needs which other rule's result first,
whatever languages the rules are written in. The designer orders nothing
itself: the order, the cycle check and the run are the engine's
(`dependencyPlan`, `dependencyGraph`, `evaluatePlan`).

- **Rows:** each rule, what it needs, what needs it, and its plan's status.
- **Choosing a rule** shows the engine's plan for it: the order in which it
  and its prerequisites run, or what stops the plan (a circle, or a rule
  that is not in the library) and which rules cannot be ordered.
- **The chart** is the engine's dependency graph, drawn from prerequisite to
  consumer. The chosen rule is current and what runs before it is visited.
  A rule that cannot be ordered, or that did not end OK in the last run, is
  failed.

| Button | Input line |
| --- | --- |
| Depend | `CONSUMER PREREQUISITE`. `-CONSUMER PREREQUISITE` removes it. A circle is kept as a draft and said; nothing in it runs until it is broken. |
| Run plan | Objects, as for Run. Runs the chosen rule and all it needs, each once. A prerequisite that does not end OK blocks its consumers; independent rules still run. |

A consumer reads a prerequisite's result through a binding whose root is
`RULE:` and the prerequisite's id. Bind, on the Business rules tab, takes
these, and a chain of getters separated by commas:

```
bind age RULE:age value
bind answer.count RULE:infer value,items
depend infer age
depend final infer
```

With these, `age` (FEEL) feeds `infer` (Datalog), whose answer count feeds
`final` (FEEL).

The library's buttons are now the mode's own (Show, then up to three), so
the row of six is never full.

## Limits, which are the engine's (for its own next stage)

- One diagnostic per check, so only one mark at a time.
- Bindings of kind NUMBER only.
- Evaluating a rule the engine does not have answers .nil instead of a
  status. The plugin reports this.
- The monitor records no timestamps.
- Graph labels contain rule source. The plugin shows them only on the
  chart, never in prompts or shared logs.

- Bindings into a rule's result are numeric only, as all bindings are.
- Rule protection is trusted application metadata, not a security
  boundary.

## Tests

- **`t36_rules`**: 62 checks, against dev3 and dev6, native and
  ooRexx/WASM.
- **`t37_rule_library`**: 58 checks against dev6. With an older engine
  the checks skip and say why.
- **`t38_rule_dependencies`**: 34 checks against dev10. With an engine
  older than dev7 the checks skip and say why.
- **`st22_rules`**, **`st23_rule_library`** and
  **`st24_rule_dependencies`**: the studio, on Linux Qt6.
