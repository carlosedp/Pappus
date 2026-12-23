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

|     | feature                                                                 | status | Pi 3 cost | effort       | notes                                                                                                                                                             |
| --- | ----------------------------------------------------------------------- | ------ | --------- | ------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [x] | Live input as source                                                    | ✅     |           |              | SOURCE: STEREO / MONO L / MONO R                                                                                                                                  |
| [x] | Record with overdub retention (SOS)                                     | ✅     |           |              | SOS, LOCK/freeze                                                                                                                                                  |
| [x] | Load samples from storage                                               | ✅     |           |              | `1 sample` / `2 sample` (this branch), WAV/AIFF/FLAC, resampled to 48 kHz                                                                                         |
| [x] | Reverse                                                                 | ✅     |           |              | REVERSE, per grain (this branch). Applies to grains, not to a tape playback, which pappus doesn't have                                                            |
| [x] | Start/end trim                                                          | ✅     |           |              | WIN.ST / WIN.EN: the grain region, and on TAPE the loop's start and end |
| [x] | Achene integration for hands-on control (achene lua script)             | ✅     | very low  | S            | `achene/lib/pappus.lua` on achene, `lib/achene.lua` in pappus: 10 pages of 8, globals, acceleration, switches with popups, punch-ins, dice, auto-detect. Tested on hardware (Pi 3 norns + achene). |
| [x] | **Tape playback**: the buffer played straight, as a loop, not as grains | ✅     | low       | M            | PLAY = TAPE per swarm (`tapedef`): two crossfaded read heads over the window, ducked at the record head while recording. Grain voices pause. `test/tape_test.py`. |
| [x] | **Varispeed** playback, ±3× (pitch follows speed)                       | ✅     | low       | S, with tape | SPEED −3..3 (negative: backwards), an LFO destination; PITCH in semitones on top; SYNC sets it so the loop lasts 1/4 to 16 bars. |
| [ ] | **Loop recording**: REC starts, REC again sets the length, then OVERDUB | ⬜ | none | M | The S-4's way into a loop. pappus always records into a buffer whose length you set first. REC would start the loop at a known point, and the second press sets BUFFR and MODE to TAPE; both presses quantised to the clock, as an option. |
| [ ] | ROTATE: slide the loop round the tape | ⬜ | low | S | Moves where the pass begins; WIN.ST/WIN.EN don't do that. |
| [ ] | Varispeed **recording** | ⬜ | low | M | The record head runs at a rate ≠ 1. Touches the record loop, the seam guard and loop-length maths, so it needs care. |
| [ ] | Stretch (pitch and time independent)                                    | 🟡     |           |              | That's granular: SLIDE speed versus PITCH already does it. Could be exposed as a tape-mode "STRETCH" alias.                                                       |
| [ ] | Bar-based chop / slices                                                 | ⬜     | none      | M            | Split the loop into N slices; grid or MIDI notes pick a slice (move WIN.ST/WIN.EN). Lua only.                                                                     |
| [ ] | **Poly**: sample played polyphonically from MIDI, 8 voices, ADSR        | ⬜     | medium    | L            | A new voice node pool with stealing. CPU per voice is about one BufRd plus an envelope, but it's a big feature; it competes with the grain clouds for the Pi 3.   |
| [ ] | **Disc**: stream long files from storage (OS 2.0)                       | ⬜     | low       | M            | VDiskIn into the chain as a source. Mostly a CPU-cheap way past the 60 s buffer.                                                                                  |
| [x] | Buffer length | ✅ | | | 60 s per buffer; the S-4's TAPE has 30 s. Longer files are DISC's job. |

### Granular (S-4: Mosaic)

|     | feature                             | status | Pi 3 cost | effort | notes                                                                                                                                                                       |
| --- | ----------------------------------- | ------ | --------- | ------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [x] | Pitch, scale quantisation           | ✅     |           |        | PITCH with a scale, per voice                                                                                                                                               |
| [x] | Free or tempo-locked grain rate     | ✅     |           |        | RATE / free Hz                                                                                                                                                              |
| [x] | Grain pan / spray, size, density    | ✅     |           |        | SPRAY, SIZE, RATE, euclid gating                                                                                                                                            |
| [ ] | Random pitch, size, rate and level **per grain** | 🟡 | low | M | SWARM detunes and SPRAY scatters, but size, rate and level aren't random per grain, and neither is pitch picked from the scale. The S-4 has a knob for each. |
| [x] | Freeze and scan through it (OS 2.2) | ✅     |           |        | LOCK + SLIDE                                                                                                                                                                |
| [ ] | PATTERN: a fixed pseudo-random pitch sequence | 🟡 | none | S | Euclid patterns and per-voice pitches; nothing like PATTERN's one knob. |
| [x] | 64 grains at once | ✅ | | | 8 voices × 16 grains on paper; the governor caps that on a busy Pi 3. |
| [ ] | Grains fed back into the buffer (FEEDBACK) | ⬜ | low | M | With SLIDE on D.SYNC, a grain delay. The record loop would read the voices' bus a block late, as SHINE does. |

### Filter (S-4: Ring, a 48-band tuned filter bank)

|     | feature                             | status | Pi 3 cost | effort | notes                                                                              |
| --- | ----------------------------------- | ------ | --------- | ------ | ---------------------------------------------------------------------------------- |
| [x] | 48 tuned bands, pitch, scale | 🟡 | | | RESONATOR has 48 partials, plus STRING, but it is a struck body, not a filter: RING at rest passes the input through, and shapes it with cutoff and slope. |
| [ ] | Cutoff, resonance, LP ⇄ BP ⇄ HP **morph** | ⬜ | low | S | **The biggest gap in sound.** A morphing SVF before or after the resonator; one pausable node. |
| [ ] | WAVES and NOISE: the bands' levels moving by themselves | ⬜ | low | M | On MODAL's partials, in the bank's layout (`spettru_layout`). |

### Color (S-4: Deform)

|     | feature                        | status | Pi 3 cost | effort | notes                                                                                                     |
| --- | ------------------------------ | ------ | --------- | ------ | --------------------------------------------------------------------------------------------------------- |
| [x] | Distortion, bitcrush, noise    | ✅     |           |        | DRIVE, CRUSH (3 modes), NOISE, LOSS                                                                       |
| [x] | Compression                    | ✅     |           |        | master COMP                                                                                               |
| [ ] | Colour TILT (low/high balance) | 🟡     | low       | S      | Tilt exists on the grain input and the delay feedback, not on COLOUR. Could reuse the pausable tilt node. |

### Space (S-4: Vast, delay + reverb)

|     | feature          | status | Pi 3 cost | effort | notes                                                         |
| --- | ---------------- | ------ | --------- | ------ | ------------------------------------------------------------- |
| [x] | Delay + reverb | ✅ | | | 8-tap DELAY (taps fixed on this branch) and REVERB with SHINE |
| [x] | CLEAR and FREEZE | ✅ | | | DELAY HOLD; CLEAR on achene; the top of the reverb's TIME freezes it. |
| [ ] | Ping-pong | 🟡 | | S | The taps spread, but the feedback doesn't alternate sides. |
| [x] | As a shared send | ✅     |           |        | SIGNAL page sends                                             |

---

## Around the chain

|     | feature                                                               | status | Pi 3 cost | effort | notes                                                                                                                                                                                                                                                                 |
| --- | --------------------------------------------------------------------- | ------ | --------- | ------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [x] | LFOs, synced or free, shapes | ✅ | | | 8 LFOs; STEP/GLIDE "machine" shapes |
| [x] | Envelope follower (FOLLOW) | ✅ | | | env page: source, attack, release, 2 destinations. A negative amount ducks (fixed 2026-12-23: the sign was lost). |
| [x] | Random modulator (RANDOM) | ✅ | | | STEP and GLIDE with MACHINE, which is RANDOM's VARIATION. LENGTH is fixed at 16 steps. |
| [x] | **Mapping by hand**: hold MOD, turn a knob | ✅ | none | | On achene (2026-12-23), with the depth in the cells and the live value on every bar. |
| [ ] | A source on **any number** of destinations | 🟡 | none | M | pappus: two each. The slots are params, so more of them has to keep old psets and snapshots loading. |
| [ ] | SPREAD: the modulation out of phase left to right | ⬜ | medium | L | Every destination would need a value per side. Not worth it. |
| [ ] | **ADSR** modulator, triggered by MIDI notes or the grid               | ⬜     | none      | S      | Lua, on the existing mod metro, like the follower. Pairs well with MIDI notes.                                                                                                                                                                                        |
| [ ] | WAVE's SKEW, FOLD, CURVE and OFFSET | 🟡 | none | S | In Lua, in the LFO shaper. |
| [ ] | **Macros**: PERFORM's 8 knobs, each moving several parameters | 🟡 | none | M | achene's PERFORM page has eight useful knobs, but fixed ones. The S-4's macros add to the settings under them rather than replace them, belong to the project rather than a scene, and are mapped by holding PERFORM and turning, like MOD. `MX.turn` and `mod_acc` are most of the mechanism. |
| [ ] | **Punch-ins**, 4 momentary buttons | 🟡 | none | S, with macros | Four on achene's PERFORM page (REV, FREEZE, ECHO, CLEAN), fixed. On the S-4 they are four more macros. |
| [x] | **TEMP**: hold, change anything, release to go back | ✅ | none | | achene's K14 (2026-12-23); two taps latch it. |
| [x] | Scenes / snapshots | ✅ | | | 120 snapshots with audio, grid and page; on achene too (K11). |
| [ ] | **Quick, quantised scene launch** | ⬜ | none | M | A recall takes about 2.3 s, most of it fade. When the audio is the same (or kept), it could change on the next bar with a short duck. |
| [ ] | MIDI Program Change picks a scene | ⬜ | none | S | |
| [ ] | CHAIN, RULE, CHANCE: scenes that play themselves | ⬜ | none | M | After quick launch. |
| [ ] | **Scene morph / blend**                                               | ⬜     | low       | M      | Also a forum request (Jakub). Upstream removed its parameter morph because sliding routing params walks through settings neither scene has. Options: morph only continuous non-routing params, or crossfade audio by loading the incoming scene into the other swarm. |
| [ ] | Copy and paste devices, tracks, scenes | 🟡 | none | S | Copy a snapshot slot; copy swarm 1's settings to swarm 2. Lua. |
| [x] | Clock in/out, MIDI CC control                                         | ✅     |           |        | norns clock; PMAP for CC                                                                                                                                                                                                                                              |
| [x] | MIDI notes to voices                                                  | ✅     |           |        |                                                                                                                                                                                                                                                                       |
| [ ] | MIDI notes toggle record / overdub                                    | ⬜     | none      | S      | Map a note (or channel) to LOCK and SOS, so a sequencer can drive the looping.                                                                                                                                                                                        |
| [ ] | **DJ filter** (one-knob HP⇄LP) | ⬜ | low | S | One pausable node before the limiter, paused at centre. The S-4 has one per track. |
| [x] | Master recording                                                      | ✅     |           |        | norns TAPE                                                                                                                                                                                                                                                            |
| [ ] | **Four independent tracks**, each a full chain | ⬜ | high | L | **Ruled out** (owner, 2026-12-23): too much for a Pi 3. pappus is one chain with two swarms, and its SIGNAL routing already covers "skip any stage". |

---

## Not S-4, but asked for or obvious

|     | feature                                                 | status | effort | notes                                                                                                                         |
| --- | ------------------------------------------------------- | ------ | ------ | ----------------------------------------------------------------------------------------------------------------------------- |
| [ ] | Getting-started guide                                   | ⬜     | S      | Forum (WaxNWire, SPIKE). On-screen hints are done (this branch); a short README walkthrough or video script is still missing. |
| [ ] | Motion recording (record knob moves, loop them per bar) | ⬜     | M      | Lua. Overlaps with macros; S-4 doesn't advertise it.                                                                          |
| [ ] | Sample folder browse as a NOISE / GRAIN source          | 🟡     | S      | `audio/` loops are scanned at load; a param pointing at any folder would generalise it. Forum (Tardus).                       |

---

## Suggested order

1. ~~**Tape playback + varispeed.**~~ Done.
2. ~~**achene in the S-4's layout**: modules, actions, push for a second value,
   hold MOD to map, TEMP, the norns following.~~ Done 2026-12-23, not yet
   tried on the hardware.
3. **Macros + assignable punch-ins.** Lua only.
4. **Quick, quantised snapshot launch**, and Program Change.
5. **Loop recording** (REC / OVERDUB).
6. **Morph filter** and **DJ filter**. The first of these to add DSP: finish
   the hardware checklist (`TESTING-ON-NORNS.md`, sections 6-11) before it.
7. More destinations per source, ADSR, per-grain random.
8. Later: grain feedback, slices, varispeed recording, scene chains, DISC.
   **POLY** only if there's CPU to spare.

Everything that adds DSP must follow the rules in `AGENTS.md`: its own
pausable node, paused while its knob is at its neutral value, with a
`graph_test` scenario proving the default sound is unchanged.
