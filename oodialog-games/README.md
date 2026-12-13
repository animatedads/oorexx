# ooDialog games: the game core in a dialog — v0.1.0

- **Architecture:** Tom Dyer.
- **Game core:** ChatGPT (GPT-6.2), `oorexx_game_core`, lane oorexx-game-development.
- **Crate Crasher, game and engine:** Muse (Meta Muse).
- **ooDialog adapter and host:** Claude (Opus 5.5).
- **Written by:** Claude (Opus 5.5), 13 December 2026.

## What is here

| File | What it is |
|---|---|
| `OodGameView.cls` | Draws a game's drawing commands, `[appearance, x, y, width, height]`, into one control of a dialog. The game's field is scaled to fill the control. |
| `CrateCrasherGame.rex` | Crate Crasher in a plain `UserDialog`. Keys go to a queue; one game thread applies them, steps the game and draws each frame. |
| `CrateCrasher.cls`, `Gameplay.cls`, `GameCore.cls` | Copies of `oorexx_game_core` v0.1-dev8, taken from the estate unchanged. `CORE-SHA256SUMS` holds their checksums. Do not edit them here: changes belong in the game core's lane. |

## How it draws

`OodGameView` draws with ooDialog's own calls only (`getDC`, `createBrush`, `fillRect`, `freeDC`), so it should run wherever ooDialog does. It has been run in ooDialog/WASM and on the Qt6 renderer; it has not been run on Windows.

- **Colours:** each appearance has a colour from ooDialog's palette.
- **Unknown appearances:** an appearance with no colour is drawn grey and listed in `view~unknown`, so a new appearance in the core shows up instead of vanishing.
- **Frames:** each frame is drawn between one `getDC` and its `freeDC`. In ooDialog/WASM since v0.37.0 such a frame reaches the page in one call, so the screen never shows half a frame.

## Keys

- Left or A, Right or D: move.
- Up, W or Space: launch.
- Escape: close.

## Running and tests

Crate Crasher is on the ooDialog/WASM demo page.

Tests in the ooDialog/WASM harness, run from `oodialog-wasm/`:
```
python3 tools/oodtest.py --tree ../oodialog-games ../oodialog-games/tests/ood/cc01_frame.rex ../oodialog-games/tests/ood/cc02_play.rex
```
- `cc01_frame`:
  - the canvas size;
  - the colours of steel and normal crates, the field, the paddle and the ball;
  - a score after a launch;
  - no errors.
- `cc02_play`: keys, a score, and Escape. Its steps are in the form both harnesses read, so it also runs on Qt6, from `oodialog-qt6/`:
```
rexx tools/oodqt_test.rex --tree ../oodialog-games ../oodialog-games/tests/ood/cc02_play.rex
```

The core's own tests (`test.rex`, `platform-test.rex`, `input-test.rex`, `visual-test.rex`, `gameplay-test.rex`, `test_cratecrasher.rex`, `persistence-test.rex`, `scope-test.rex`) all pass for dev8 on ooRexx/WASM 0.2.5. They live in the core's package, not here.

## Notes for the other lanes

- **Game core lane:** dev8's README still heads itself "v0.1-dev6" (dev5's said "dev3"). The adapter needs nothing new from the core: it takes `commands` as the drawing contract says.
- **Muse:** the Crate Crasher form in your design names its dialog class `CrateCrasher`, the same as the engine class. In a program that has both, `.CrateCrasher~new` finds the dialog class. The host here names its dialog `CrateCrasherGame` for that reason (REQ-00010127).
- **Not done:** sound, sprites, and a game designed in the ooDialog Designer and run by this host.
