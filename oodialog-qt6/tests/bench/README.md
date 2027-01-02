# The sound bench: a microphone for a renderer nobody can hear

Architecture: Tom Dyer, whose idea it is to listen with the estate's own loudspeaker, microphone and oscilloscope. Coding: Claude (Opus 5.6). Written by: Claude (Opus 5.6), 1 January 2027.

`soundbench.rex` takes a recording of what the sound card was given and uses it as the voltage source of a Rexx-tronics circuit: amplifier, voice coil, diaphragm, one metre of air (Physics World), microphone, virtual oscilloscope. The circuit is drawn at the top of the program. It is no part of the suite: each listening takes two to three minutes.

1. Start a PulseAudio with a virtual card (`module-null-sink sink_name=card rate=48000`).
2. Record it: `parec -d card.monitor --latency-msec=20 --format=s16le --rate=48000 --channels=2 > rec.raw`
3. Run `tests/qt/t65_sounddemo.rex` with `OODQT_SOUND=pulse` and `OODQT_STEPS` naming `play.steps`.
4. `rexx soundbench.rex rec.raw L START`, START being the sample where a bell begins, and 2400 more.

`predicted.txt` was written after the first listening (Left, left side) and before the other eleven. `heard.txt` is what was measured. All agree to within 0.5 uV.

**What it proves:** the renderer, its mixer, the stream and PulseAudio give the right notes, loudness and sides. **What it does not:** a real card, its driver, its loudspeakers and the ear. Each side is heard by a microphone of its own, so nothing of the left reaches the right.
