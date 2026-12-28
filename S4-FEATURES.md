# Torso S-4 features vs pappus: gap checklist

What the S-4 does that pappus doesn't (yet), whether each gap is worth
closing on a norns, and what it would cost. pappus was never meant to be an
S-4 clone. This is a menu of ideas, not a spec, and the author's own design
choices come first. Done items are kept so the list doubles as a record.

S-4 facts are from Torso's own manual, v2.2.0 (checked 2026-12-23).

**Legend.** Status: ✅ have · 🟡 partial · ⬜ missing.
**Pi 3 cost** is extra DSP when the feature is in use (pappus pauses
everything idle): none (Lua only) · low · medium · high.
**Effort:** S (an afternoon) · M (a few sessions) · L (a project).

---

## The chain, device by device

### Material (the S-4's source device: Tape / Poly / Disc / live input)

|     | feature                                                                 | status | Pi 3 cost | effort       | notes                                                                                                                                                                                                                                      |
| --- | ----------------------------------------------------------------------- | ------ | --------- | ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| [x] | Live input as source                                                    | ✅     |           |              | SOURCE: STEREO / MONO L / MONO R                                                                                                                                                                                                           |
| [x] | Record with overdub retention (SOS)                                     | ✅     |           |              | SOS, LOCK/freeze                                                                                                                                                                                                                           |
| [x] | Load samples from storage                                               | ✅     |           |              | `1 sample` / `2 sample` (this branch), WAV/AIFF/FLAC, resampled to 48 kHz                                                                                                                                                                  |
| [x] | Reverse                                                                 | ✅     |           |              | REVERSE, per grain (this branch). Applies to grains, not to a tape playback, which pappus doesn't have                                                                                                                                     |
| [x] | Start/end trim                                                          | ✅     |           |              | WIN.ST / WIN.EN: the grain region, and on TAPE the loop's start and end                                                                                                                                                                    |
| [x] | Achene integration for hands-on control (achene lua script)             | ✅     | very low  | S            | `achene/lib/pappus.lua` on achene, `lib/achene.lua` in pappus: 10 pages of 8, globals, acceleration, switches with popups, punch-ins, dice, auto-detect. Tested on hardware (Pi 3 norns + achene).                                         |
| [x] | **Tape playback**: the buffer played straight, as a loop, not as grains | ✅     | low       | M            | PLAY = TAPE per swarm (`tapedef`): two crossfaded read heads over the window, ducked at the record head while recording. Grain voices pause. `test/tape_test.py`.                                                                          |
| [x] | **Varispeed** playback, ±3× (pitch follows speed)                       | ✅     | low       | S, with tape | SPEED −3..3 (negative: backwards), an LFO destination; PITCH in semitones on top; SYNC sets it so the loop lasts 1/4 to 16 bars.                                                                                                           |
| [x] | **Loop recording**: REC starts, REC again sets the length, then OVERDUB | ✅     | none      | M            | 2026-12-23. `lib/loops.lua`: REC, close, OVERDUB, CLEAR, per swarm; at once, on the beat or on the bar; from the norns, achene (K1) or a mapped footswitch. Desktop-tested only so far. No undo for an overdub.                            |
| [ ] | ROTATE: slide the loop round the tape                                   | ⬜     | low       | S            | Moves where the pass begins; WIN.ST/WIN.EN don't do that.                                                                                                                                                                                  |
| [ ] | Varispeed **recording**                                                 | ⬜     | low       | M            | The record head runs at a rate ≠ 1. Touches the record loop, the seam guard and loop-length maths, so it needs care.                                                                                                                       |
| [ ] | Stretch (pitch and time independent)                                    | 🟡     |           |              | That's granular: SLIDE speed versus PITCH already does it. Could be exposed as a tape-mode "STRETCH" alias.                                                                                                                                |
| [ ] | Bar-based chop / slices                                                 | ⬜     | none      | M            | Split the loop into N slices; grid or MIDI notes pick a slice (move WIN.ST/WIN.EN). Lua only.                                                                                                                                              |
| [ ] | **Poly**: sample played polyphonically from MIDI, 8 voices, ADSR        | ⬜     | medium    | L            | A new voice node pool with stealing. CPU per voice is about one BufRd plus an envelope, but it's a big feature; it competes with the grain clouds for the Pi 3.                                                                            |
| [ ] | **Disc**: stream long files from storage (OS 2.0)                       | ⬜     | low       | M            | VDiskIn into the chain as a source. Mostly a CPU-cheap way past the 60 s buffer.                                                                                                                                                           |
| [x] | Buffer length                                                           | ✅     |           |              | 60 s per buffer; the S-4's TAPE has 30 s. Longer files are DISC's job.                                                                                                                                                                     |

### Granular (S-4: Mosaic)

|     | feature                                          | status | Pi 3 cost | effort | notes                                                                                                                                                        |
| --- | ------------------------------------------------ | ------ | --------- | ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| [x] | Pitch, scale quantisation                        | ✅     |           |        | PITCH with a scale, per voice                                                                                                                                |
| [x] | Free or tempo-locked grain rate                  | ✅     |           |        | RATE / free Hz                                                                                                                                               |
| [x] | Grain pan / spray, size, density                 | ✅     |           |        | SPRAY, SIZE, RATE, euclid gating                                                                                                                             |
| [x] | Random pitch, size, rate and level **per grain** | ✅     | low       |        | 2026-12-28. The RANDOM page, per swarm: PITCH in the scale, SIZE, TIMING (keeps the tempo) and LEVEL. 0.7 points of CPU on a Pi 3 while up. |
| [x] | Freeze and scan through it (OS 2.2)              | ✅     |           |        | LOCK + SLIDE                                                                                                                                                 |
| [ ] | PATTERN: a fixed pseudo-random pitch sequence    | 🟡     | none      | S      | Euclid patterns and per-voice pitches; nothing like PATTERN's one knob.                                                                                      |
| [x] | 64 grains at once                                | ✅     |           |        | 8 voices × 16 grains on paper; the governor caps that on a busy Pi 3.                                                                                        |
| [ ] | Grains fed back into the buffer (FEEDBACK)       | ⬜     | low       | M      | With SLIDE on D.SYNC, a grain delay. The record loop would read the voices' bus a block late, as SHINE does.                                                 |

### Filter (S-4: Ring, a 48-band tuned filter bank)

|     | feature                                                 | status | Pi 3 cost | effort | notes                                                                                                                                                      |
| --- | ------------------------------------------------------- | ------ | --------- | ------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [x] | 48 tuned bands, pitch, scale                            | 🟡     |           |        | RESONATOR has 48 partials, plus STRING, but it is a struck body, not a filter: RING at rest passes the input through, and shapes it with cutoff and slope. |
| [x] | Cutoff, resonance, LP ⇄ BP ⇄ HP **morph**               | ✅     | low       |        | 2026-12-23. The FILTER page, after the resonator: also SPREAD and 12/24 dB. About 4 points of CPU on a Pi 3 while up.                                       |
| [ ] | WAVES and NOISE: the bands' levels moving by themselves | ⬜     | low       | M      | On MODAL's partials, in the bank's layout (`spettru_layout`).                                                                                              |

### Color (S-4: Deform)

|     | feature                        | status | Pi 3 cost | effort | notes                                                                                                     |
| --- | ------------------------------ | ------ | --------- | ------ | --------------------------------------------------------------------------------------------------------- |
| [x] | Distortion, bitcrush, noise    | ✅     |           |        | DRIVE, CRUSH (3 modes), NOISE, LOSS                                                                       |
| [x] | Compression                    | ✅     |           |        | master COMP                                                                                               |
| [ ] | Colour TILT (low/high balance) | 🟡     | low       | S      | Tilt exists on the grain input and the delay feedback, not on COLOUR. Could reuse the pausable tilt node. |

### Space (S-4: Vast, delay + reverb)

|     | feature          | status | Pi 3 cost | effort | notes                                                                 |
| --- | ---------------- | ------ | --------- | ------ | --------------------------------------------------------------------- |
| [x] | Delay + reverb   | ✅     |           |        | 8-tap DELAY (taps fixed on this branch) and REVERB with SHINE         |
| [x] | CLEAR and FREEZE | ✅     |           |        | DELAY HOLD; CLEAR on achene; the top of the reverb's TIME freezes it. |
| [ ] | Ping-pong        | 🟡     |           | S      | The taps spread, but the feedback doesn't alternate sides.            |
| [x] | As a shared send | ✅     |           |        | SIGNAL page sends                                                     |

---

## Around the chain

|     | feature                                                       | status | Pi 3 cost | effort | notes                                                                                                                                                                                                                                                                 |
| --- | ------------------------------------------------------------- | ------ | --------- | ------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [x] | LFOs, synced or free, shapes                                  | ✅     |           |        | 8 LFOs; STEP/GLIDE "machine" shapes                                                                                                                                                                                                                                   |
| [x] | Envelope follower (FOLLOW)                                    | ✅     |           |        | env page: source, attack, release, 2 destinations. A negative amount ducks (fixed 2026-12-23: the sign was lost).                                                                                                                                                     |
| [x] | Random modulator (RANDOM)                                     | ✅     |           |        | STEP and GLIDE with MACHINE, which is RANDOM's VARIATION. LENGTH is fixed at 16 steps.                                                                                                                                                                                |
| [x] | **Mapping by hand**: hold MOD, turn a knob                    | ✅     | none      |        | On achene (2026-12-23), with the depth in the cells and the live value on every bar.                                                                                                                                                                                  |
| [ ] | A source on **any number** of destinations                    | 🟡     | none      | M      | pappus: two each. The slots are params, so more of them has to keep old psets and snapshots loading.                                                                                                                                                                  |
| [ ] | SPREAD: the modulation out of phase left to right             | ⬜     | medium    | L      | Every destination would need a value per side. Not worth it.                                                                                                                                                                                                          |
| [ ] | **ADSR** modulator, triggered by MIDI notes or the grid       | ⬜     | none      | S      | Lua, on the existing mod metro, like the follower. Pairs well with MIDI notes.                                                                                                                                                                                        |
| [ ] | WAVE's SKEW, FOLD, CURVE and OFFSET                           | 🟡     | none      | S      | In Lua, in the LFO shaper.                                                                                                                                                                                                                                            |
| [x] | **Macros**: PERFORM's 8 knobs, each moving several parameters | ✅     | none      |        | 2026-12-23. `lib/macros.lua`, a PERFORM page on the norns and on achene (hold K10 and turn). They add to the settings, belong to the set-up rather than a snapshot, can be modulated and renamed.                                                                     |
| [x] | **Punch-ins**, 4 momentary buttons                            | ✅     | none      |        | 2026-12-23. Macros 9-12, on achene's K1-K4 on PERFORM; they start as REV, FREEZE, HOLD, CLEAN.                                                                                                                                                                        |
| [x] | **TEMP**: hold, change anything, release to go back           | ✅     | none      |        | achene's K14 (2026-12-23); two taps latch it.                                                                                                                                                                                                                         |
| [x] | Scenes / snapshots                                            | ✅     |           |        | 120 snapshots with audio, grid and page; on achene too (K11).                                                                                                                                                                                                         |
| [x] | **Quick, quantised scene launch**                             | ✅     | none      | M      | 2026-12-23. LAUNCH: FADE, QUICK (about 0.25 s of gap) or NEXT BAR, on the norns, the grid and achene. Slots have names. Desktop-tested only so far.                                                                                                                   |
| [x] | MIDI Program Change picks a scene                             | ✅     | none      | S      | 2026-12-23. PARAMS > MIDI > program change, off by default; empty slots ignored.                                                                                                                                                                                      |
| [ ] | CHAIN, RULE, CHANCE: scenes that play themselves              | ⬜     | none      | M      | After quick launch.                                                                                                                                                                                                                                                   |
| [ ] | **Scene morph / blend**                                       | ⬜     | low       | M      | Also a forum request (Jakub). Upstream removed its parameter morph because sliding routing params walks through settings neither scene has. Options: morph only continuous non-routing params, or crossfade audio by loading the incoming scene into the other swarm. |
| [ ] | Copy and paste devices, tracks, scenes                        | 🟡     | none      | S      | Copy a snapshot slot; copy swarm 1's settings to swarm 2. Lua.                                                                                                                                                                                                        |
| [x] | Clock in/out, MIDI CC control                                 | ✅     |           |        | norns clock; PMAP for CC                                                                                                                                                                                                                                              |
| [x] | MIDI notes to voices                                          | ✅     |           |        |                                                                                                                                                                                                                                                                       |
| [ ] | MIDI notes toggle record / overdub                            | ⬜     | none      | S      | Map a note (or channel) to LOCK and SOS, so a sequencer can drive the looping.                                                                                                                                                                                        |
| [x] | **DJ filter** (one-knob HP⇄LP)                                | ✅     | low       |        | 2026-12-23. One knob on SPACE, over the whole mix; about 3 points while off centre. The S-4 has one per track.                                                                                                                                                                                    |
| [x] | Master recording                                              | ✅     |           |        | norns TAPE                                                                                                                                                                                                                                                            |
| [ ] | **Four independent tracks**, each a full chain                | ⬜     | high      | L      | **Ruled out** (owner, 2026-12-23): too much for a Pi 3. pappus is one chain with two swarms, and its SIGNAL routing already covers "skip any stage".                                                                                                                  |

---

## Not S-4, but asked for or obvious

|     | feature                                                 | status | effort | notes                                                                                                                         |
| --- | ------------------------------------------------------- | ------ | ------ | ----------------------------------------------------------------------------------------------------------------------------- |
| [ ] | Getting-started guide                                   | ⬜     | S      | Forum (WaxNWire, SPIKE). On-screen hints are done (this branch); a short README walkthrough or video script is still missing. |
| [ ] | Motion recording (record knob moves, loop them per bar) | ⬜     | M      | Lua. Overlaps with macros; S-4 doesn't advertise it.                                                                          |
| [ ] | Sample folder browse as a NOISE / GRAIN source          | 🟡     | S      | `audio/` loops are scanned at load; a param pointing at any folder would generalise it. Forum (Tardus).                       |

---

## Screens, layout and feedback

Ideas from going through every screen as rendered on the desktop
(2026-12-23). The owner agreed to start with achene's. All Lua, no DSP; on the norns, drawing costs CPU, so measure on the Pi 3.

|     | where  | what is weak now                                                                                               | idea                                                                                                                                                                                                                                      | effort |
| --- | ------ | -------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ |
| [x] | both   | Names and order differ: RATE / TIME, FEEDBK / FDBK, POSN / POS, LEVEL / OUT, and the cells sit in other places | One name and one order for each parameter on both: **done**, the norns' names in achene's order (owner's choice).                                                                                                                         | M      |
| [x] | both   | Nothing constant says whether a swarm is recording, locked, holding a file or has no input                     | A small state mark per swarm, always in the same place; on achene also K9's or K5's light. **Done on achene** (top line); the norns is left **Done on the norns too**: after the page's name, and on a GRAINSWARM page above its numeral. | S      |
| [x] | norns  | The names of cells that aren't selected are very dim                                                           | Raise their level; check on the real screen **Done:** 4 to 7 of 15.                                                                                                                                                                       | S      |
| [x] | norns  | Only the selected cell shows its value                                                                         | The value in place of the name for a moment on any control that moves, from achene, MIDI or a macro too **Done**, for one second; several moving at once (a snapshot) don't. A macro moves no setting, so it doesn't count.               | S      |
| [x] | norns  | The waveform's hints (RAISE SOS FOR GRAINS) are drawn over the waveform and the grains                         | Their own line, or only while the band is empty **Done:** on a black plate at the bottom.                                                                                                                                                 | S      |
| [x] | norns  | SNAPSHOTS: 120 slots, near invisible when empty, and only a number for each                                    | Brighter slots, the last one loaded marked (**done**). Names are **done** too                                                                                                                                                     | M      |
| [x] | norns  | MODNI pages don't say what DEST A and B are until selected                                                     | The destinations' names beside the waves **Done:** a slot in use has its destination's name in place of DEST A.                                                                                                                           | S      |
| [x] | norns  | The reverb shares SIGNAL with the routing and the master, and is the only effect with no page | A SPACE page after COLOUR; SIGNAL gets every feed on one row. **Done**, with a FREEZE. | M |
| [x] | norns  | PERFORM doesn't show the four buttons, or let them be mapped                                                   | A row for them, and a way to select them **Done:** E1 goes on to them, E2 holds one in, K3 maps it.                                                                                                                                       | S      |
| [x] | achene | A popup covers most of the page, the neighbours of the knob included                                           | One line at the top or bottom, with the value large only where it is needed **Done:** it takes the top line's place for a second.                                                                                                         | S      |
| [ ] | achene | Every page is eight numbers; the pictures are only on the norns                                                | A picture for the pages that need one: the buffer with its window and playhead, the euclid steps, the LFO's wave, the delay's taps                                                                                                        | L      |
| [x] | achene | SOS 1, SOS 2 and OUT can't be seen without turning them                                                        | Three small bars in the top line, in place of the page count **Done:** upright bars.                                                                                                                                                      | S      |
| [x] | achene | The keys' lights only say on or off                                                                            | The beat on one key, the input level on K5, the source's movement on K15 **Done:** K9, K5 (red: clipping) and K15.                                                                                                                        | S      |

---

## Suggested order

1. ~~**Tape playback + varispeed.**~~ Done.
2. ~~**achene's module layout**: modules, actions, push for a second value, hold MOD to map, TEMP, the norns following.~~ Done and tried on the hardware 2026-12-23.
3. ~~**Macros + assignable punch-ins.**~~ Done 2026-12-23, not yet tried on the hardware.
4. **Screens, layout and feedback** (above): the small ones, on both and one name and order for each parameter (done 2026-12-23, not yet tried on the hardware), before steps 5 and 6 add more to every screen. achene's pictures can come later.
5. ~~**Quick, quantised snapshot launch**, and Program Change~~: done 2026-12-23.
6. ~~**Loop recording** (REC / OVERDUB)~~: done 2026-12-23, checked on the norns by script 2026-12-28.
7. ~~**Morph filter** and **DJ filter**~~: done 2026-12-23, checked on the norns by script; not yet judged by ear.
8. More destinations per source, ADSR. ~~Per-grain random~~: done 2026-12-28, checked on the norns by script.
9. Later: grain feedback, slices, varispeed recording, scene chains, DISC. **POLY** only if there's CPU to spare.

Everything that adds DSP must follow the rules in `AGENTS.md`: its own
pausable node, paused while its knob is at its neutral value, with a
`graph_test` scenario proving the default sound is unchanged.
