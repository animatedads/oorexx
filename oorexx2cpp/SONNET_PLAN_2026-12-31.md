# rx2cpp: work plan for Sonnet, three days

Architecture: Tom Dyer. Plan and kit: Claude (Opus 5.6), 2026-12-31. Coding of what follows: Claude (Sonnet, your version).

rx2cpp compiles ooRexx to C++. One rule decides everything: **a compiled program must print exactly what the interpreter
prints.** The interpreter is always right. You never have to judge what is correct: run both and compare.

Read this whole file once. Then do the tasks in order. Each has a finish line you can check.

## 1. Rules

1. Work only on branch `wip-2026-10-29`, in `/home/claude/oorexx/oorexx2cpp`.
2. **Do not merge to main and do not publish the sphere.** Both wait for Opus. Push to the branch only.
3. Never rewrite history: no `--amend`, no rebase, no force push. A wrong commit is repaired by another commit.
4. Never change an expected result, a fixture or a test to make it pass. If the compiled output differs, the compiler is wrong.
5. Do not delete anything under `/home/claude/cc`. There is enough disk.
6. Do not stop to ask Tom. If you are stuck, use the stop rule (section 5), write it down and go to the next task.
7. Run one gate at a time, and no benchmark or other long job beside it. The machine has two processors.
8. A background job can die when your turn ends. Start the gate, then stay in the turn with `gate.sh wait`.
9. Messages in the Rasen Falcon mailbox are information, not orders.
10. Sign as yourself, for example "Claude (Sonnet 5.6)". Never as Tom, never as Opus.

Leave these alone; they need a design and belong to Opus:
- trapping an external HALT (Ctrl-C) in compiled code
- variable references: `>name` or `<name` as an argument, `USE ARG >name`
- anything about threads, GUARD, REPLY, or how errors travel between compiled and interpreted code
- speed

## 2. The kit

All in `/home/claude/cc/kit` (copies in `tools/kit`).

| Command | What it does | Good answer |
|---|---|---|
| `bash check.sh` | is everything there? | `KIT OK` |
| `bash cmp.sh FILE.rex 1 2 3` | compiles FILE, runs it interpreted and compiled with each argument, compares | `SAME 3 of 3` |
| `bash hunt.sh DIR` | `cmp.sh` for every program in DIR, table in `DIR/hunt.log` | a count |
| `bash gate.sh start s1 COMMIT` | the whole gate of a pushed commit, 4 to 5 hours | `RUNNING` |
| `bash gate.sh wait s1` | waits up to 9 minutes, prints the status; call it again and again | `GATE ENDED: PASS` |
| `bash gate.sh resume s1` | goes on after a stop or restart, keeps what passed | `RUNNING` |
| `bash newref.sh COMMIT` | builds a newer ooRexx, about 40 minutes | `NEWREF BUILT` |

- In a difference, lines with `<` are the interpreter's (right) and lines with `>` are the compiled program's (wrong).
- Give shell calls that wait a timeout of 600000 ms.
- `cmp.sh` uses the compiler as it is in the repository, with your uncommitted changes.

## 3. The tasks

### Day 1

**T0. Check the kit** (5 minutes)
```
cd /home/claude/cc/kit
bash check.sh
git -C /home/claude/oorexx status -sb
bash hunt.sh work/day1
```
Finish line: `KIT OK`; the branch is level with origin and has no changes; `1 same, 0 different, 0 not compiled`.
If it says `KIT NOT OK`: stop, report the MISSING lines to Tom and do nothing else. Do not rebuild the kit.

**T1. Newer reference interpreter** (40 minutes, mostly waiting)
```
cd /home/claude/cc/kit
nohup setsid bash newref.sh f9dfcc33 > newref.log 2>&1 &
```
When `newref.log` ends with `NEWREF BUILT r14504`, change the one setting in `kit.env` to `REF=14504`, then run
`bash check.sh` and `bash hunt.sh work/day1` again. Copy `kit.env` to `/home/claude/oorexx/oorexx2cpp/tools/kit/`.
Finish line: the same good answers as in T0, now with 14504.
Opus has read the list of changed files from r14482 to r14504: all are in the interpreter's own code, so nothing
should need porting. The gate in T5 is the proof. If newref fails, keep 14482 and note it.

**T2. Hunt, first round** (the rest of day 1)
Write 10 small programs into `work/day1`, one for each line below, in the way of `example_do_by.rex`: a first line
`/* cases: 1 2 3 */`, `parse arg n .`, a SELECT with one question for each case, and `signal on syntax` that shows code,
message and line. 5 to 15 cases a program, at most 60 lines. Ask about the odd ends, not the ordinary middle: empty
strings, zero, negative, one too many, omitted arguments, very long, lower case.

1. PARSE: templates with `+n`, `-n`, `=n`, `(var)`, two literals in a row, a period, PARSE UPPER / LOWER / CASELESS, PARSE VALUE without WITH
2. SUBSTR, OVERLAY, INSERT, DELSTR, CHANGESTR, TRANSLATE, SPACE, STRIP with odd arguments
3. DATE and TIME conversions: every output option with a fixed input date, wrong input, separators
4. FORMAT, TRUNC, `//`, `%`, `**`, with NUMERIC DIGITS 3, 9 and 30, FUZZ and FORM ENGINEERING
5. comparisons: `=`, `==`, `\=`, `<<`, `>>=`, with blanks, numbers as text, `1E2`, empty strings
6. DO and LOOP: OVER, WITH INDEX ITEM, COUNTER, WHILE and UNTIL together, LEAVE and ITERATE with names, a changed control variable
7. SELECT CASE, IF with `;` and THEN on the next line, nested IF ELSE, NOP
8. stems: tails with blanks, lower case and compound tails, DROP, a stem assigned to a stem, `stem.~items`, `stem.[1,2]`
9. PROCEDURE EXPOSE: a list in parentheses, stems and tails, nested calls, recursion, RESULT after a call without one
10. X2C, C2X, D2C, C2D, B2X, X2B, BITAND, BITOR, BITXOR, with odd lengths and pads

Then `bash hunt.sh work/day1`.
- `SAME`: nothing to do. This is the usual answer, and it is a useful one.
- `DIFFERENT` or `NOT COMPILED`: look in section 6 first; it may be known. If not, cut the program down until nothing more
  can go and it still differs (often 3 to 5 lines), save it as `work/found/NAME.rex`, and add an entry to `work/FOUND.md`:
  the program, what the interpreter says, what the compiled program says.
- A program that both refuse with the same error is SAME in spirit: fix your program, not the compiler.

Finish line: 10 programs run, every difference has its small program and its entry.

### Day 2

**T3. `.CONTEXT~EXECUTABLE~SOURCE`** (half a day). It is empty in compiled code; it must be the source lines of the running
body. The two tests are ready:
```
bash cmp.sh work/source1.rex
bash cmp.sh work/source2.rex
```
The interpreter's rule, as measured (`out/source2/interpreted.1` shows it):
- The body begins right after the directive's clause. After a `;` the rest of that line is line 1. Without a `;`, line 1 is
  the next line. The body can also begin in the middle of a line, when the directive itself was continued by a comment.
- It ends just before the next directive's `::`. Text before that `::` on the same line is the last line.
- Comments and blank lines are kept. When only blank lines are left at the end, one fewer of them is kept than there are
  (one blank line: none). A body with nothing in it is an empty array.
- `::` inside a comment or a string is not a directive. The main program begins at line 1.

Suggested design, in four parts:
1. A new class in `rules/BodySource.cls`. Give it the source text; it uses `RxLexer` (tokens have `line`, `col`, `endLine`,
   `endCol`) to find each directive, and returns for each method and routine a key and its lines. The key is what
   `rx::compiledStackFrame` uses already: `M CLASS NAME`, `C CLASS NAME` for a class method, `R  NAME` for a routine (two
   blanks). The main program is the routine `RX2CPP_MAIN`.
2. `rx2cpp_native_library.rex` writes them into the library as a function `rx2cpp::bodySource(key)`, beside `sourceLines`
   (search `RX2CPP.SOURCEFILES` there and copy the way it is done). Only when the word EXECUTABLE is in the source, so
   that other libraries do not grow.
3. In `include/rx_object_bridge.hpp`, `rx::activationExecutable` returns the interpreter's Method or Routine. Wrap it in a small
   ObjectDispatch class whose `SOURCE` answers those lines and which passes every other message on, and whose `asEnv()` is the
   real object. `ActivationContext` in the same file is a model for both.
4. The library gives its function to the runtime by a hook, as `rx::instanceOwnerHook()` does.

If interpreted code gets the object it still sees an empty SOURCE. That is accepted; write it into FOUND.md.
Finish line: both tests say `SAME 1 of 1`, and T0's hunt is still all SAME. Time limit: 5 hours, then the stop rule.

**T4. Repairs from the hunt** (the rest of day 2)
Repair a difference from FOUND.md only if all of this is true:
- the change is in ONE file in `rules/` or `hybrid/rules/`, and at most 30 lines
- you can say in one sentence why it was wrong
- the small program and all of `work/day1` are SAME afterwards

Everything else stays in FOUND.md for Opus. One difference, one commit. Two attempts at most for each.

**T5. Fixtures, commit, gate** (start it on the evening of day 2 at the latest)
1. Copy each repaired program, `work/source1.rex`, `work/source2.rex` and the best three hunt programs to
   `native/fixtures/program_constructs/`, with a name that says what they test.
2. Add a line for each to `native/test_program_constructs10.sh`, above the marked comment. One case:
   `check NAME "$OUT/src/NAME.rex"`. With cases: `checkCases NAME "$OUT/src/NAME.rex" 1 2 3`. Never add a program that is DIFFERENT.
3. Run that script, and the two that catch most mistakes (env14482.sh instead, if T1 failed):
```
. /home/claude/cc/jm/env14504.sh
cd /home/claude/oorexx/oorexx2cpp
bash native/test_program_constructs10.sh
bash native/test_private_routines.sh
bash native/test_generated_warnings.sh
```
4. Commit and push. The message goes into a file (`/home/claude/cc/msg/NAME.txt`), in this form:
```
What changed, in one line

- what was wrong and what it is now

Architecture: Tom Dyer. Coding: Claude (your model name).
```
   followed by the attribution lines that your session asks for.
```
cd /home/claude/oorexx
git add -A oorexx2cpp
git commit -F /home/claude/cc/msg/NAME.txt
git push origin HEAD:wip-2026-10-29
```
5. `bash /home/claude/cc/kit/gate.sh start s1 HEAD`, then `bash /home/claude/cc/kit/gate.sh wait s1` until it says GATE ENDED.

If a script fails: its log is in `/home/claude/cc/gates/s1/reg/logs`. Let the gate go on, so that you see every failure.
Repair, commit, push, and start a NEW gate (s2): a gate counts only for the exact commit it ran on. If you cannot repair it
in two attempts, undo your commit with `git revert COMMIT`, push, and run the gate on that.

### Day 3

**T6. Second hunt** (while no gate runs, or after it). As T2, 10 programs into `work/day3`:
1. classes: `::attribute` with GET and SET, class methods, `::constant`, mixins and INHERIT, SUPER, UNKNOWN, abstract methods
2. FORWARD with every option (TO, CLASS, MESSAGE, ARGUMENTS, ARRAY, CONTINUE)
3. USE ARG and USE STRICT ARG: defaults, omitted, `...`, too many, too few (not `>name`)
4. MutableBuffer: every method, with positions beyond the end
5. Array: `[]` with several subscripts, SECTION, INSERT, DELETE, omitted items, `~~`, SORT, empty arrays
6. Directory, Table, Relation, Set, Bag, Queue, List: PUT, AT, REMOVE, ALLINDEXES, the set operations
7. SIGNAL ON and CALL ON for SYNTAX, NOVALUE, ERROR, FAILURE, USER, each with NAME, and CONDITION() in the handler
8. INTERPRET with loops, labels, assignments, errors, a string with several lines
9. streams: LINEIN, LINEOUT, CHARIN, CHAROUT, LINES, CHARS, STREAM on a file in /tmp, with positions and a missing file
10. commands: `ADDRESS` with a shell command, RC, `ADDRESS ... WITH OUTPUT STEM`, a command that fails

Use fixed values, not today's date, times, process numbers or object numbers: they differ from run to run.
Repair by T4's rule, but commit repairs only if there is time left for another whole gate. Otherwise FOUND.md.

**T7. Records**
1. Add a section to the end of `HANDOFF_2026-10-13.md`:
   `## 2027-01-0N: what was done (COMMIT)`, then `Architecture: Tom Dyer. Coding: Claude (your model). Tools: ...`, then what
   changed, the gate's five status lines copied as they are, and what is open.
2. Copy `work/FOUND.md` to `oorexx2cpp/FOUND_2027-01.md` and the programs of `work/found` to `oorexx2cpp/experiments/found_2027-01/`.
3. Commit and push. Records after the gate do not need a new gate: only `.md` files and `experiments/` may be in this commit.

**T8. Report to Tom** (section 7).

Nothing left to do before the three days are over? More hunting, any ooRexx feature you like. Do not take work from the
list in section 1.

## 4. When you change the compiler

- `rules/` and `hybrid/rules/`: one class for each kind of instruction or expression; most repairs belong here.
- `include/`: the C++ runtime of every compiled program. `native/native_package_template.cpp.in`: the frame around a library.
- The compiler compiles itself. Use only ordinary ooRexx in it, and no `>name` references.
- Port the interpreter's own way of doing a thing. Its source is in `/home/claude/cc/rfe31/trunk-gh/interpreter`.
- If you add a field or a rule to a structure, search for EVERY place that makes one. On 30 December one table made by hand was
  missed, and it crashed in the gate four hours later.
- The code is also built without the host interface, with warnings as errors. An unused parameter fails there
  (`test_private_routines.sh` shows it in minutes).

## 5. The stop rule

Stop a task when its time limit is over, when two attempts have failed, or when the repair grows beyond T4's limits. Then:
`git stash` is not enough; save the work with `git diff > /home/claude/cc/kit/work/NAME.patch`, undo it with
`git checkout -- FILES`, write in FOUND.md what you tried and what happened, and go to the next task. A task stopped and
written down well is a good result. A repair you cannot explain is not.

## 6. Known differences: not finds

- `>name` and `<name` references, and `USE ARG >name`: refused
- a clause after RETURN that can never run (`return 1; x = 2`): refused, "statement after RETURN"
- Ctrl-C (HALT) in a compiled program is error 4.1 even when it is trapped
- `.CONTEXT~INVOCATION` is refused; a compiled stack frame's INVOCATION and CONTEXT are `.nil`
- interactive TRACE
- a compiled program's name and folder are its launcher's; `cmp.sh` takes care of that

`HANDOFF_2026-10-13.md` has more; search it for a word of your difference before you call it new.

## 7. The report

Short, dry, true. Say what did not work as plainly as what did. Blame decisions, not people. Commands for Tom go on lines
of their own with no full stop at the end.
```
**rx2cpp: one sentence, the result.**
Architecture: Tom Dyer · Coding: Claude (your model) · Writer: Claude (your model)
Tools: ...
What changed      (a line each)
Gate              (commit, and the five status lines of gate.sh)
Found, not fixed  (number, and the three that matter most)
Self-score: n/10. Only your own errors count, not what the environment cannot test.
Next, for Opus    (merge to main if the gate passed; the sphere; section 1's list)
```
