#!/usr/bin/env bash
# Whole programs, one file each (fifth part of test_program_constructs.sh: each run stays well under the regression's
# 60-minute limit): ::OPTIONS condition SYNTAX (NOVALUE / ERROR / FAILURE / LOSTDIGITS / NOSTRING / NOTREADY / ALL);
# the interpreter changes of trunk r13554 to r13762 (needs an interpreter of r13762 or later).
# Output identical to the interpreter (trunk r13550; r13762 from 2026-12-03). Claude (Opus 5.5), 2026-11-21.
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
OO_ROOT=${OO_ROOT:-${OO_REXX_ROOT:-/usr/local}}
REXX_BIN=${REXX_BIN:-$OO_ROOT/bin/rexx}
OUT=$(mktemp -d)
trap 'rm -rf -- "$OUT"' EXIT
cp -r "$ROOT/native/fixtures/program_constructs" "$OUT/src"
check() {   # name program-path
  local name=$1 prog=$2
  (cd "$OUT" && LD_LIBRARY_PATH="$OO_ROOT/lib" "$REXX_BIN" "$prog") > "$OUT/$name.expected" 2>&1
  "$ROOT/native/compile_program.sh" "$prog" "$OUT/$name" > "$OUT/$name.build" 2>&1 || { echo "FAIL build $name"; tail -20 "$OUT/$name.build"; exit 1; }
  (cd "$OUT" && LD_LIBRARY_PATH="$OUT/$name:$OO_ROOT/lib" "$REXX_BIN" "$OUT/$name/$(basename "$prog")") > "$OUT/$name.actual" 2>&1
  diff -u "$OUT/$name.expected" "$OUT/$name.actual" || { echo "FAIL $name differs from the interpreter"; exit 1; }
}
checkCases() {   # name program-path argument... : one build, a run per argument, each identical to the interpreter's
  local name=$1 prog=$2; shift 2
  "$ROOT/native/compile_program.sh" "$prog" "$OUT/$name" > "$OUT/$name.build" 2>&1 || { echo "FAIL build $name"; tail -20 "$OUT/$name.build"; exit 1; }
  for c in "$@"; do
    (cd "$OUT" && LD_LIBRARY_PATH="$OO_ROOT/lib" "$REXX_BIN" "$prog" "$c") > "$OUT/$name.$c.expected" 2>&1
    (cd "$OUT" && LD_LIBRARY_PATH="$OUT/$name:$OO_ROOT/lib" "$REXX_BIN" "$OUT/$name/$(basename "$prog")" "$c") > "$OUT/$name.$c.actual" 2>&1
    diff -u "$OUT/$name.$c.expected" "$OUT/$name.$c.actual" || { echo "FAIL $name $c differs from the interpreter"; exit 1; }
  done
}
check options_syntax "$OUT/src/options_syntax.rex"   # ::OPTIONS ALL SYNTAX: 98.970-98.974 / 98.986 unless a running CATCH takes the condition (internal routines too); SIGNAL ON NOVALUE turns it off; methods
check options_partial "$OUT/src/options_partial.rex"   # ::OPTIONS policies accumulate (ALL SYNTAX, then NOVALUE / NOSTRING / FAILURE CONDITION)
check options_more "$OUT/src/options_more.rex"   # untrapped FAILURE as ERROR (98.970), SIGNAL OFF / CALL ON turn the option off for the activation only, NOVALUE ERROR, methods and routines without traps
check options_interpret "$OUT/src/options_interpret.rex"   # INTERPRET has the ::OPTIONS policies in force; a CATCH around it wins, SIGNAL ON turns them off
check raise_signed "$OUT/src/raise_signed.rex"   # RAISE / THROW ERROR | FAILURE with a signed number (FR #892, r13681): the code as written, CATCH ERROR -3 takes THROW ERROR -3
check trunk_r13762 "$OUT/src/trunk_r13762.rex"   # r13554-r13762: DESCRIPTION as a string (#2199), THROW SYNTAX bad codes (#2180), STRING answers with no string value (#1743), message RESULT (#2200), FINALLY settles a failed send (#2198), 98.941 (#2179)
check interpret_traps "$OUT/src/interpret_traps.rex"   # SIGNAL ON / OFF in an INTERPRET string change the activation's traps (internal routine, USER, default and quoted labels, after THEN)
check finally_interpret_return "$OUT/src/finally_interpret_return.rex"   # a RETURN in an INTERPRET run by a FINALLY clause: 98.953, taken by a CATCH, the internal routine's own value (not 44.1)
checkCases interpret_calls "$OUT/src/interpret_calls.rex" A B C D E F G H I J   # CALL / function call / SIGNAL to the labels of the method from an INTERPRET string: RESULT, SIGL, PROCEDURE EXPOSE, EXIT, 44.1, NUMERIC, nested, a method
checkCases internal_offend "$OUT/src/internal_offend.rex" A B C D   # an internal routine that runs off the end of the code ends the program / method, as EXIT (was: returned to the caller)
checkCases raise_propagate_none "$OUT/src/raise_propagate_none.rex" A B C E   # RAISE PROPAGATE with no active condition: 98.918 (was 93.900 "&1."): SIGNAL ON, CATCH, a method's own trap, the main program
checkCases interpret_finally_rule "$OUT/src/interpret_finally_rule.rex" A B C D E F G H I J K L M N O P   # an INTERPRET in a FINALLY clause: 98.953 names the instruction of the string that leaves it (was RETURN for all); an internal routine's EXIT / RAISE ... EXIT / end of code called from a clause: 98.953 in the routine, where its inherited trap takes it
checkCases interpret_doors "$OUT/src/interpret_doors.rex" A B C D E F G H I J K L M N O P Q R   # the doors of an INTERPRET string (it ends, RETURN, EXIT, RAISE with and without RETURN), told apart by the interpreter itself in the trampoline helper; RESULT and SIGL as the string left them
checkCases interpret_call_on "$OUT/src/interpret_call_on.rex" A B C D E   # CALL ON in force: a condition the trap takes in an INTERPRET string calls the handler at the string's own clause boundary (was: after the whole string)
checkCases interpret_call_on_set "$OUT/src/interpret_call_on_set.rex" A B C D E F G H I J K L M   # a CALL ON that an INTERPRET string sets stays the activation's trap after the string (was dropped); its handler gets the string's condition
checkCases trace_results "$OUT/src/trace_results.rex" A B C D E F G H I J K L M   # TRACE A, R, L, C in compiled code (was 98.900): clauses, results, keyword results, labels, commands, CATCH / FINALLY / END, >I> <I<, the interpreter's indentation steps
checkCases interpreter_mixins "$OUT/src/interpreter_mixins.rex" A B C D   # a class INHERITs a MIXINCLASS of the interpreter (MessageNotification, Comparator, ...): .ENVIRONMENT says which (was a fixed list of seven)
checkCases interpret_raise_halt "$OUT/src/interpret_raise_halt.rex" A B C D E F   # RAISE HALT / NOMETHOD in an INTERPRET string that nobody traps: its error in the activation, blocks active (was: sent to the caller)
checkCases trunk_r14244 "$OUT/src/trunk_r14244.rex" A B C D E G H   # trunk r14151-r14244: PARSE <n (#2271), TRANSLATE's null input table (#2266), D2X / D2C (#2263), caseless sorts (#2267), RAISE deep (#2264), SIGNAL ON (#2273); 11.1 not SIGSEGV for a deep recursion (needs r14244 or later)
check append_in_place "$OUT/src/append_in_place.rex"   # X = X || a || b and X ||= a: appended where the string is, with the results, order and errors of ||
checkCases nomethod "$OUT/src/nomethod.rex" 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45   # an unknown message is NOMETHOD for the activation that sent it (SIGNAL ON, CATCH, ANY); FORWARD, super, private, operators, INTERPRET
checkCases operator_messages "$OUT/src/operator_messages.rex" 1 2 3 4 5 6 7 8 9 10 11 12   # operators sent as messages; String methods under a PROCEDURE routine's NUMERIC settings
checkCases native_frames "$OUT/src/native_frames.rex" 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17   # tracebacks with native methods on top, through helpers, INTERPRET calling a label, FORWARD
checkCases nostring "$OUT/src/nostring.rex" 1 2 3 4 5 6 7 10 11 12 13 14   # NOSTRING in CATCH clauses, SAY, PARSE, a compiled instance's operators
check say_objects "$OUT/src/say_objects.rex"   # SAY and PARSE of objects: MAKESTRING, then STRING
check trunk_r14327 "$OUT/src/trunk_r14327.rex"   # trunk r14267-r14327: ** with an exponent that rounds to -1 (#2314; needs r14327)
checkCases clause_line "$OUT/src/clause_line.rex" A B C D E F G H I J K L M N   # SIGL and POSITION of an error in END, WHEN, CATCH, FINALLY and ITERATE clauses
checkCases traceback "$OUT/src/traceback.rex" A B C D E F G H I J K L M N O P Q R S T U   # TRACEBACK and POSITION: the source lines of the compiled code that ran, indentation included (P2 ends uncaught: its "running ... line" is the launcher's)
check command_trace "$OUT/src/command_trace.rex"   # TRACE of a command that fails: the clause's own line, text and indentation (was the command helper's clause), in INTERPRET strings too
checkCases raise_exit_syntax "$OUT/src/raise_exit_syntax.rex" A B C D E F G H I J   # RAISE SYNTAX without RETURN in an internal routine: past its CATCH clauses to the level that called it (raiseExit), directly, through INTERPRET and from a label the string calls
checkCases interpret_settings "$OUT/src/interpret_settings.rex" A B C D E F G H   # ADDRESS and TRACE into an INTERPRET string and back (normal end, CATCH, SIGNAL ON, RAISE: trunk r13909, bug #2215)
checkCases call_on_order "$OUT/src/call_on_order.rex" A B C   # pending CALL ON handlers in ANSI order (trunk r13917, bug #2212)
checkCases call_on_finally "$OUT/src/call_on_finally.rex" A B C D E F G H I   # with DO ... FINALLY (trunk r13934, bug #2217)
checkCases interpret_trap_rc "$OUT/src/interpret_trap_rc.rex" A B C D   # RC and SIGL in a FINALLY clause between an INTERPRET error and the level's trap or CATCH
checkCases interpret_used "$OUT/src/interpret_used.rex" A B C D E F G H I J K   # only the variables an INTERPRET string names go to it and come back (all of them when it can reach others)
checkCases raise_halt_error "$OUT/src/raise_halt_error.rex" A B C D F G H I J   # #2202 (r13762): an untrapped RAISE HALT / NOMETHOD is its error with the blocks active (RETURN / EXIT forms, internal routines, ::routine, method, a caller that traps HALT, FINALLY)
echo "PASS program constructs (5): $(ls "$OUT"/*.expected | wc -l) programs, $(cat "$OUT"/*.expected | wc -l) lines identical to the interpreter"
