# Torso S-4 features vs pappus: gap checklist

What the S-4 does that pappus doesn't (yet), whether each gap is worth
closing on a norns, and what it would cost. pappus was never meant to be an
S-4 clone. This is a menu of ideas, not a spec, and the author's own design
choices come first. Done items are kept so the list doubles as a record.

S-4 facts are from the Sound On Sound review (launch firmware) and the OS 2.0
coverage. Check Torso's current manual before treating a detail as exact.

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
| [x] | Start/end trim                                                          | 🟡     |           |              | WIN.ST / WIN.EN window the grain region, but there's no straight playback to trim                                                                                 |
| [x] | Achene integration for hands-on control (achene lua script)             | ✅     | very low  | S            | `achene/pappus.lua` on achene, `lib/achene.lua` in pappus: 10 pages of 8, globals, acceleration, switches with popups, punch-ins, dice, auto-detect. Tested on hardware (Pi 3 norns + achene). |
| [ ] | **Tape playback**: the buffer played straight, as a loop, not as grains | ⬜     | low       | M            | One BufRd per swarm at a rate, crossfaded at the window edges, as a third mode beside the grain cloud. Pausable like everything else. The most S-4 thing missing. |
| [ ] | **Varispeed** playback, ±3× (pitch follows speed)                       | ⬜     | low       | S, with tape | The rate of the tape player above. Tempo-synced speed: lock the loop length to bars.                                                                              |
| [ ] | Varispeed **recording** (OS 2.0)                                        | ⬜     | low       | M            | The record head runs at a rate ≠ 1. Touches the record loop, the seam guard and loop-length maths, so it needs care.                                              |
| [ ] | Stretch (pitch and time independent)                                    | 🟡     |           |              | That's granular: SLIDE speed versus PITCH already does it. Could be exposed as a tape-mode "STRETCH" alias.                                                       |
| [ ] | Bar-based chop / slices                                                 | ⬜     | none      | M            | Split the loop into N slices; grid or MIDI notes pick a slice (move WIN.ST/WIN.EN). Lua only.                                                                     |
| [ ] | **Poly**: sample played polyphonically from MIDI, 8 voices, ADSR        | ⬜     | medium    | L            | A new voice node pool with stealing. CPU per voice is about one BufRd plus an envelope, but it's a big feature; it competes with the grain clouds for the Pi 3.   |
| [ ] | **Disc**: stream long files from storage (OS 2.0)                       | ⬜     | low       | M            | VDiskIn into the chain as a source. Mostly a CPU-cheap way past the 60 s buffer.                                                                                  |
| [ ] | Up to 6 minutes per track                                               | 🟡     |           |              | 60 s per buffer, 4 buffers. More is RAM (about 11.5 MB per stereo minute); fine on a Pi 4, think twice on a Pi 3.                                                 |

### Granular (S-4: Mosaic)

|     | feature                             | status | Pi 3 cost | effort | notes                                                                                                                                                                       |
| --- | ----------------------------------- | ------ | --------- | ------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [x] | Pitch, scale quantisation           | ✅     |           |        | PITCH with a scale, per voice                                                                                                                                               |
| [x] | Free or tempo-locked grain rate     | ✅     |           |        | RATE / free Hz                                                                                                                                                              |
| [x] | Grain pan / spray, size, density    | ✅     |           |        | SPRAY, SIZE, RATE, euclid gating                                                                                                                                            |
| [x] | Randomise size / rate / detune      | ✅     |           |        | SPRAY, SWARM (detune), DICE (this branch)                                                                                                                                   |
| [x] | Freeze and scan through it (OS 2.2) | ✅     |           |        | LOCK + SLIDE                                                                                                                                                                |
| [x] | Pitch patterns                      | 🟡     |           |        | Euclid patterns and per-voice pitches. Not a preset pitch-pattern list like Mosaic's.                                                                                       |
| [ ] | Up to 128 grains                    | ⬜     | high      |        | pappus: 8 voices × 16 grains, two swarms. 128 isn't a Pi 3 budget; the governor already trades density for headroom. Don't.                                                 |
| [ ] | ±36 semitones                       | 🟡     | none      | S      | pappus PITCH is ±24 st. Widening it is a param range change; the seam guard copes with any rate, though grains at +36 need eight times their length behind the record head. |

### Filter (S-4: Ring, a 48-band tuned filter bank)

|     | feature                             | status | Pi 3 cost | effort | notes                                                                              |
| --- | ----------------------------------- | ------ | --------- | ------ | ---------------------------------------------------------------------------------- |
| [x] | 48-band tuned bank, pitch, scale    | ✅     |           |        | RESONATOR MODAL (48 partials), plus STRING                                         |
| [ ] | LP ⇄ BP ⇄ HP **morph**, slope, tone | ⬜     | low       | S      | A morphing SVF before or after the bank (S-4 does both). One pausable node; cheap. |
| [ ] | Plain filter before/after the bank  | ⬜     | low       | S      | Same node, with a pre/post switch.                                                 |

### Color (S-4: Deform)

|     | feature                        | status | Pi 3 cost | effort | notes                                                                                                     |
| --- | ------------------------------ | ------ | --------- | ------ | --------------------------------------------------------------------------------------------------------- |
| [x] | Distortion, bitcrush, noise    | ✅     |           |        | DRIVE, CRUSH (3 modes), NOISE, LOSS                                                                       |
| [x] | Compression                    | ✅     |           |        | master COMP                                                                                               |
| [ ] | Colour TILT (low/high balance) | 🟡     | low       | S      | Tilt exists on the grain input and the delay feedback, not on COLOUR. Could reuse the pausable tilt node. |

### Space (S-4: Vast, delay + reverb)

|     | feature          | status | Pi 3 cost | effort | notes                                                         |
| --- | ---------------- | ------ | --------- | ------ | ------------------------------------------------------------- |
| [x] | Delay + reverb   | ✅     |           |        | 8-tap DELAY (taps fixed on this branch) and REVERB with SHINE |
| [x] | As a shared send | ✅     |           |        | SIGNAL page sends                                             |

---

## Around the chain

|     | feature                                                               | status | Pi 3 cost | effort | notes                                                                                                                                                                                                                                                                 |
| --- | --------------------------------------------------------------------- | ------ | --------- | ------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [x] | LFOs, synced or free, shapes                                          | ✅     |           |        | 8 LFOs; STEP/GLIDE "machine" shapes                                                                                                                                                                                                                                   |
| [x] | Envelope follower (S-4 "Follow", OS 2.0)                              | ✅     |           |        | env page: source, attack, release, 2 destinations                                                                                                                                                                                                                     |
| [x] | Random modulator                                                      | 🟡     |           |        | LFO STEP machine is random-ish. A plain S&H random source is S effort in Lua.                                                                                                                                                                                         |
| [ ] | **ADSR** modulator, triggered by MIDI notes or the grid               | ⬜     | none      | S      | Lua, on the existing mod metro, like the follower. Pairs well with MIDI notes.                                                                                                                                                                                        |
| [ ] | Modulator shape: skew / smooth / distort                              | 🟡     | none      | S      | Add skew and smooth to the LFO shaper in Lua.                                                                                                                                                                                                                         |
| [ ] | **Macros**: 8 perform knobs, each driving several parameters (OS 2.0) | ⬜     | none      | M      | Lua: a macro = a list of (param, from, to). Assign by holding a key and turning a knob. PMAP can map a MIDI controller to the macros. Big performance win.                                                                                                            |
| [ ] | **Punch-in effects**, 4 momentary buttons (OS 2.0)                    | ⬜     | none      | M      | Grid or keys: while held, jump a set of params (freeze, delay HOLD, filter sweep, stutter = tiny grain window), release snaps back. Lua, reusing the macro mechanism.                                                                                                 |
| [x] | Scenes / snapshots                                                    | ✅     |           |        | 120 snapshots with audio, grid and page                                                                                                                                                                                                                               |
| [ ] | **Scene morph / blend**                                               | ⬜     | low       | M      | Also a forum request (Jakub). Upstream removed its parameter morph because sliding routing params walks through settings neither scene has. Options: morph only continuous non-routing params, or crossfade audio by loading the incoming scene into the other swarm. |
| [ ] | Copy devices / tracks / scenes (OS 2.0)                               | 🟡     | none      | S      | Copy a snapshot slot; copy swarm 1's settings to swarm 2. Lua.                                                                                                                                                                                                        |
| [x] | Clock in/out, MIDI CC control                                         | ✅     |           |        | norns clock; PMAP for CC                                                                                                                                                                                                                                              |
| [x] | MIDI notes to voices                                                  | ✅     |           |        |                                                                                                                                                                                                                                                                       |
| [ ] | MIDI notes toggle record / overdub                                    | ⬜     | none      | S      | Map a note (or channel) to LOCK and SOS, so a sequencer can drive the looping.                                                                                                                                                                                        |
| [ ] | Master **DJ filter** (one-knob HP⇄LP)                                 | ⬜     | low       | S      | One pausable node before the limiter, paused at centre.                                                                                                                                                                                                               |
| [x] | Master recording                                                      | ✅     |           |        | norns TAPE                                                                                                                                                                                                                                                            |
| [ ] | **Four independent tracks**, each a full chain                        | ⬜     | high      | L      | Not on a Pi 3: pappus is one chain with two swarms. Its SIGNAL routing already covers "skip any stage". Don't.                                                                                                                                                        |

---

## Not S-4, but asked for or obvious

|     | feature                                                 | status | effort | notes                                                                                                                         |
| --- | ------------------------------------------------------- | ------ | ------ | ----------------------------------------------------------------------------------------------------------------------------- |
| [ ] | Getting-started guide                                   | ⬜     | S      | Forum (WaxNWire, SPIKE). On-screen hints are done (this branch); a short README walkthrough or video script is still missing. |
| [ ] | Motion recording (record knob moves, loop them per bar) | ⬜     | M      | Lua. Overlaps with macros; S-4 doesn't advertise it.                                                                          |
| [ ] | Sample folder browse as a NOISE / GRAIN source          | 🟡     | S      | `audio/` loops are scanned at load; a param pointing at any folder would generalise it. Forum (Tardus).                       |

---

## Suggested order

1. **Tape playback + varispeed.** Biggest S-4 gap, cheap on CPU, and it
   builds on the sample loading that's done.
2. **Macros + punch-in effects.** Lua only, no Pi 3 cost, a large
   performance win.
3. **ADSR modulator** and MIDI notes → record/overdub. Small Lua pieces that
   make it sequencer-friendly.
4. **Ring-style morph filter** and the **DJ filter**. Small pausable nodes.
5. **Scene blending.** Needs a design decision first (see notes).
6. Varispeed recording, slices, Disc. Later. **Poly**: only if there's CPU to
   spare once the Pi 3 numbers are in.

Everything that adds DSP must follow the rules in `AGENTS.md`: its own
pausable node, paused while its knob is at its neutral value, with a
`graph_test` scenario proving the default sound is unchanged.
