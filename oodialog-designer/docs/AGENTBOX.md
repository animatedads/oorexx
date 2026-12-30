# The agent box: a coding agent in a box in the designer

- **Architecture:** Tom Dyer. The brief (12 Dec 2026): plugins so the
  designer works with Claude Code, Codex, Google's coding tool and
  Cornerman; the coding agent "sits in a box and helps and is not
  annoying".
- **Design and code:** Claude (Opus 5.5)
- **Written by:** Claude (Opus 5.5), 12 Dec 2026
- **Package:** designer v0.49 (`plugins/agentbox`, the studio's box)

## What it is

One plugin, `agentbox`, with one adapter per agent. Each adapter is a file
of its own, listed in `plugins/agentbox/agents.txt`:

| agent | adapter | started as (read-only) | its stream |
|---|---|---|---|
| Claude Code (Anthropic) | `ClaudeCodeAgent.cls` | `claude -p --output-format stream-json --verbose --permission-mode dontAsk --tools Read,Grep,Glob --no-session-persistence --max-budget-usd B` | `system/init` (model), `assistant` (tool_use shown), `result` (answer, `total_cost_usd`, `is_error`, subtype) |
| Codex (OpenAI) | `CodexAgent.cls` | `codex exec --json --sandbox read-only --skip-git-repo-check --ephemeral --color never -C DIR -o DIR/last.txt -` | `thread.started`, `item.*` (command_execution, reasoning, agent_message), `turn.completed` (usage), `turn.failed`, `error` |
| Gemini CLI (Google) | `GeminiAgent.cls` | `gemini -p "Answer the task above." --output-format stream-json --approval-mode plan --skip-trust` | `init` (model), `message` (assistant deltas), `tool_use`, `error`, `result` (stats) |
| Cornerman Code-Assist (the estate) | `CornermanAgent.cls` | `bin/code-assist scan`, `query lookup`, `query impact` | `KEY=VALUE` blocks |

The flags were checked against the programs' own `--help` (Claude Code
2.1.346, codex-cli 0.177.3, Gemini CLI 0.73.0) and the stream formats
against the programs themselves (Codex's binary, Gemini CLI's
`JsonStreamEventType` and its emitter, Claude Code's own `init` and
signed-out `result` lines, captured here).

"Google's coding tool" is taken to be **Gemini CLI**, the one with a
headless mode and a stream to read. Another (Jules, Gemini Code Assist in
an IDE) is a new adapter file and its lines in `agents.txt`.

A new agent is one file and four lines. An adapter answers: `commands(job,
folder, prompt)` (the steps), `readLine(run, line)` (each line of its
output as it comes), `finish(run)` (the answer), `settingLines`,
`unavailable` (why it cannot run here, with the setting that fixes it),
and `proposes` (`.false` for evidence only, as Cornerman).

## Its manners

`AgentManners` (`AgentCore.cls`) holds them as code, and `t27_agentbox`
checks each one.

1. **It speaks when spoken to.** Nothing starts until the person presses
   Code, Comment or Question. One ask runs at a time; a second is refused
   until the first ends or is stopped.
2. **It never changes the code.** It proposes. Apply puts a proposal in the
   editor only when all of these hold:
   - it compiles as a method body;
   - it has no `::` line;
   - it passes Boston Crab;
   - the code is still what it was when the person asked.

   Put back undoes Apply until the person types.
3. **It takes no window and no focus.** Everything is said in the box, one
   line as the agent does something ("Reads program.rex", "Runs cat
   program.rex", "Cost $0.0123."). Show opens the proposal in a window
   only when it is pressed.
4. **It is bounded.** It runs in the agent's own read-only mode, in a
   scratch folder that holds only the task, the code and the program. It
   has a time limit (300 s by default) and Claude Code's budget ($0.50 by
   default), and it keeps no session. Stop ends the agent's processes,
   found by a marker in their environment (`OODAGENT_RUN`, Linux `/proc`),
   TERM then KILL.
5. **It is short.** The agent is told: at most three lines of notes, then
   the code. The box shows three lines. The rest is in the run's log and its
   folder.
6. **It says what failed, once, with the remedy.** Each case below gets
   one line:
   - signed out: "run claude once in a terminal and sign in";
   - not found: "give its path in the settings (codex.program)";
   - over budget: "raise it in the settings";
   - out of time: it says so.

## Cornerman first

The estate's rule for coding agents is to ask the estate whether a thing
already exists, and what a change would break, before writing code. The
box follows that rule for every agent. When Cornerman Code-Assist is
there and a method is open, it runs first:
- `cornerman.home`, or the newest `oorexx_cornerman_code_assist_v*` in
  `ESTATE_PACKAGES`;
- `cornerman.first`, 1 by default.

It indexes the program the design writes and says where the method is
defined and what uses it. For example: "Cornerman: 1 place(s) use
Till.ring (0 proven, 0 unresolved): Till.on_btn1_clicked line 31." Those
lines go into the agent's prompt as evidence, with an instruction to keep
what they rely on. Code-Assist never certifies a change as safe, and the box
says so. Chosen on its own, Cornerman's evidence is the answer.

## The progress log

Each line goes through the estate's logging framework (oorexx_logging v0.7):
- `AgentboxPlugin~progress` is a `LogService` with a rule for `AgentRun`;
- its target is a memory target named `agentbox`;
- the box shows that target's events.

A host can add a Queue Fabric target beside it. `t27` checks that the box's
lines are the target's events.

## In the studio

The box sits under the class explorer, in the right column. From top to
bottom:
1. the agent: a list of the agents in `agents.txt`;
2. the task;
3. the buttons **Code** (a new body), **Comment** (an ooRexxDoc comment),
   **Question** (an answer only) and **Stop**;
4. the lines;
5. the buttons **Apply** / **Put back** and **Show**.

The status line says one thing at a time. Choosing an agent puts the caret
in the task box.

On a documentation page (v0.61, `docs/TABS.md`), the three asks become
**Write** (the page as the task says), **Draft** (the page drafted from the
form) and **Question**. The agent answers the whole page in a `````markdown`
block, and Apply puts it in the document on every tab that shows it.

The plugin is found in this order:
1. `.local["OOD.PLUGINS"]`;
2. `OOD_PLUGINS`;
3. `site/plugins` (built);
4. `plugins/`.

Its folders (`agentbox`, `common`, `estate/oorexx_logging_v0.7/src`, as
`tools/plugins.rex` lays them out) must be on `REXX_PATH`, as for the page.
If it cannot load, the box says why in one line, and the rest of the studio
works as before.

## In the page

The plugin is in `plugins/index.txt`, and the page lists it. The agents are
programs on this computer, started by ADDRESS SYSTEM, which a browser does
not have. So in the page every agent answers "it works in the native
designer, not in a browser". `json.cls` is loaded only when a stream is read,
so the plugin loads in the page without it.

## Tests

| test | what | result here |
|---|---|---|
| `tests/t27_agentbox.rex` | The plugin, the command line, the checks on a proposal, the manners. Whole asks against stand-ins for the three agents (`tests/fakeagent.rex`, speaking each one's format): answer, notes, model, cost, log, read-only flags, files, Stop, time limit, budget, signed out. Then the **real** `claude`, `codex` and `gemini`, signed out (an empty home), and the **real** Cornerman Code-Assist: defined at, used by, the evidence handed to the next agent, and the setting that turns it off. | 83 of 83 (ooRexx 5.3.0 r13938) |
| `tests/t18_studio.rex` | `agentContext` and `agentMember` (OodStudioBridge) | 20 of 20 |
| `tests/ood/st06_agentbox` | In the studio: Codex (a stand-in) chosen, asked for code, the proposal applied, put back, applied again; a slow ask stopped; the design saved with the applied code. Native only. | PASS on the Linux Qt6 renderer v0.23.0 (offscreen), with the other 15 `tests/ood` programs |

## Not done, and why

- **No live answer from a signed-in agent was recorded here.** This machine
  has no account signed in to any of the three. What was run for real: each
  real program, signed out, through the plugin (and the box's sign-in
  remedy). The success path was run against stand-ins that write the formats
  as checked above. The first signed-in ask on Tom's machine is the live
  check.
- **Stop on Windows and macOS:** the marker is found through `/proc`, so
  Stop ends the processes on Linux only. Elsewhere the run is marked
  stopped and its output is dropped, and the agent runs until its own end or
  the time limit. Cornerman's CLI is a POSIX shell script.
- **The page:** `tools/dztest.py` was not run here (no Chromium in this
  workspace). The page change is the index entry and a plugin that says it
  is for the native designer.
- **The other direction** (an agent in a terminal reading the open design
  through an MCP server of the designer's own) is not built. It is the
  natural next part: the same `agentContext`/`agentMember`, and a proposal
  delivered into the same box, under the same Apply rules.
