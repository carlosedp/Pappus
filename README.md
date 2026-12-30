# pappus

_scatter to the wind_

Two euclidean granular swarmers + resonant filterbank + multitap delay +
colour + scene morphing, with modular routing and modulation.

A very deep sound design tool and soundscape instrument.

```
K2 back                  K3 forward
K2 & K3                  change lane
hold K1 + E1             pick a page from all of them
hold K1 + K3 / K2        dice the page / undo
long K2                  reset parameter & clear modulation
long K3                  lock / freeze / hold module
E1                       select parameter
E2 value                 E3 sub-value / fine tune
```

Grid compatible.

Designed by Michael Manning. This version, with its new engine and features, is
by Carlos de Paula, for [glassgarden](https://glassgarden.cc). Inspired by
Torso S-4.

<a href="https://glassgarden.cc"><picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/manual/images/glassgarden-lockup.svg">
  <img src="docs/manual/images/glassgarden-lockup-day.svg" alt="glassgarden" width="261">
</picture></a>

Heavy LLM usage disclaimer. 100% Claude code.

---

## what's new in this fork

This is [glassgarden/pappus](https://github.com/glassgarden/pappus), a fork of
[FoundSoundsMM/pappus](https://github.com/FoundSoundsMM/pappus). Its first aim
was to run the full instrument on a factory norns (Raspberry Pi 3). There,
upstream's FULL mode used 90–100% CPU and needed the smaller LITE. Later work
added more ways to play it. The features were checked on a Pi 3 norns, many of
them by script and not yet by ear. The numbers are in `HARDWARE-RESULTS.md`.

**Runs FULL on a Pi 3**

- The engine is about 50 small nodes instead of one big SynthDef, and a
  module you can't hear is paused and costs nothing. Idle, FULL runs at about
  21% on a Pi 3, against upstream's 90–100%.
- Each grain voice (grid row) is its own node, so a swarm with few voices
  costs less. SHINE's pitch shifter only runs while SHINE is up.
- A **CPU governor** (PARAMS > PERFORMANCE > cpu budget, default 80) keeps the
  load under budget. It removes the least audible detail first. Delay
  diffusion goes first, and the top grid rows go last. The header shows `GOV
n` while it's working. With every stage lit, a Pi 3 holds at about 70-75%.
- FULL is the default on every machine. LITE is still there, as an option
  (see [FULL and LITE](#full-and-lite)).

**New features**

- **[TAPE](docs/manual/Manual.md#tape)**: either swarm can play its buffer straight, as a loop,
  instead of as grains. It has varispeed from −3× to 3×, PITCH, SYNC to the
  tempo and a crossfaded loop point.
- **Sound files**: SOURCE **FILE** with K3 opens norns' file browser, and the
  swarm plays the file without ever recording over it. Files at other sample
  rates are resampled on load (see
  [getting sound in](docs/manual/Manual.md#sources)).
- **[FILTER](docs/manual/Manual.md#filter)**: a page after RESONATOR, with one filter that morphs
  from lowpass through bandpass to highpass. **DJ**, on SPACE, is one knob over
  the whole mix: left takes the highs away, right the lows.
- **[RANDOM](docs/manual/Manual.md#the-random-page)**: a page for each swarm that gives every grain a pitch,
  size, timing and level of its own. Pitches stay in the scale and grains stay
  in time.
- **[REVERSE](docs/manual/Manual.md#the-grain-page)**: the chance that each grain plays
  backwards.
- **[MOD MATRIX](docs/manual/Manual.md#mod-matrix)**: every modulation route on one grid
  page, with LEARN (arm a source, turn any control).
- **Page picker**: hold K1 and turn E1 to see every page on one screen, the LFOs
  too. E2 goes a row at a time. Let go of K1 to open the page, or press K2 or K3
  to stay where you were. Each swarm opens on the page you last used.
- **[ADSR](docs/manual/Manual.md#the-adsr)**: an envelope that MIDI notes or grid keys play, as a
  modulation source with four destinations.
- **[DICE](docs/manual/Manual.md#dice)**: hold K1 and press K3 to roll the page, or K2 to undo.
- **[Macros](docs/manual/Manual.md#perform)**: eight knobs and four buttons on a PERFORM page, each
  moving as many parameters as you like, on top of their settings.
- **[Loop recording](docs/manual/Manual.md#recording-a-loop)**: REC starts a loop, REC again closes
  it at exactly that length, then the same key overdubs. It starts at once, or
  on the beat or bar, from the norns, achene or a footswitch.
- **[Snapshots](docs/manual/Manual.md#snapshots)** can come in quickly or on the next bar, have
  names, and answer to MIDI Program Change.
- **[achene](achene/MANUAL.md)** controller support: a key for each module, pages of
  8 parameters, modulation by holding MOD and turning a knob, TEMP, punch-ins
  and snapshots. It is found automatically when it's plugged in.
- The waveform tells you how to get sound in when nothing is recording. Small
  marks after each page's name say what the two swarms' buffers are doing. A
  hollow square means no input. A dot means recording. Two bars mean held
  (LOCK, or SOS full). A triangle means playing a file.
- **SPACE**, a page for the reverb after COLOUR: VERB, TIME, SHINE and the DJ
  filter. Hold K3 to freeze the tail. **SIGNAL** has every feed on its top
  row: RES, DLY, COL and DIRECT. E2 is swarm 1 and E3 is swarm 2. COMP, LIMIT,
  LEVEL and BPM are below. The pages are in the order the sound goes through
  them.
- A control moved from elsewhere (MIDI, a grid, achene) shows its new value in
  place of its name for a second.

**Fixes that change the sound**

- **The delay is a real multitap now.** In upstream every tap read at zero
  delay, because a `Phasor` reset never fired, so TIME and the tap pattern
  did nothing audible. Expect the delay to sound different.
- **No clicks from grains** crossing the record head or the loop end.
  Grains that used to land there are moved just clear of it.
- **Negative modulation amounts work.** Upstream lost the sign, so ENV could
  open things but never duck them. A patch with a negative amount now moves
  the other way.
- MODAL's odd voices are mirrored left for right: the same sound in mono.
- `PAPPUS_LITE` now works (upstream compared strings by identity).

## requirements

You need a norns. A grid is optional. You can reach everything without one.

## install

In maiden, run:

```
;install https://github.com/glassgarden/pappus
```

Or connect to the norns over SSH (`ssh we@norns.local`) and clone it:

```
cd ~/dust/code
git clone https://github.com/glassgarden/pappus.git
```

If the norns already has the original pappus, move its `pappus` folder out of
`~/dust/code` first. Both use that name.

Then SYSTEM > RESTART: the engine is compiled at startup. To update later,
run `git pull` in that folder and restart.

Upstream:

```
;install https://github.com/FoundSoundsMM/pappus
```

## manuals

- **[The pappus manual](docs/manual/Manual.md)**: how to get sound in, every
  page and control, loops, modulation, macros, snapshots, the grid and MIDI.
- **[pappus on achene](achene/MANUAL.md)**: the same from an
  [achene](https://vfmod.com/achene) controller.

`make manual` makes a PDF of each. It needs the PDF builder that the
`Makefile` names.

## the chain

```
GRAINSWARM 1 \
              >  RESONATOR  >  FILTER  >  DELAY  >  COLOUR  >  REVERB  >  DJ  >  out
GRAINSWARM 2 /
```

## FULL and LITE

**Every machine gets the whole instrument, a factory norns included.** Idle
modules cost nothing (below), and the CPU governor takes detail away before
the load gets too high. On a factory norns (a Raspberry Pi 3), FULL idles at
about 21% DSP load. With every stage lit, the governor holds it near 75% with
no dropouts (`HARDWARE-RESULTS.md`).

Only the **UI** still depends on the machine. On a Pi 3 the screen, grid and
modulator rates start at their cheaper settings (see
[performance](#performance) below). `lite_mode` in `pappus.lua` reads
`/proc/device-tree` to decide:

- bcm2711 (Pi 4, 400, CM4) and bcm2712 (Pi 5, CM5) are fast.
- Any other Raspberry Pi is slow.
- A machine with no device tree (a desktop running the tests) is fast.

**LITE** is a smaller instrument for an owner who would rather have more free
CPU. It has one granulator, half the resonator bank, and LOSS as a filter.
Choose it in **PARAMS > PERFORMANCE > engine (next load)**. The line under it
shows what is running. It takes effect on the **next load**, because the graph
is built when the engine is allocated. The choice is written to `mode.txt` in
the script's data folder, which both the script and the engine (`prLiteMode`
in `lib/Engine_Pappus.sc`) read at load.

`PAPPUS_LITE=1` forces LITE for the test harness, on either side.

### idle modules cost nothing

The engine is a chain of small nodes, one per module, not one big SynthDef
(`lib/pappus_graph.scd`). A node whose output cannot be heard is **paused**,
and a paused node costs no CPU:

| node                                | paused while                                     |
| ----------------------------------- | ------------------------------------------------ |
| GRAINSWARM voices                   | SOS and LOCK are both at 0, or no voice is gated |
| GRAINSWARM RANDOM                   | its PITCH, SIZE, TIMING and LEVEL are all 0      |
| one GRAINSWARM voice (grid row)     | that row is not gated, or the governor stole it  |
| RESONATOR MODAL / STRING            | WET is 0, or the other model is selected         |
| RESONATOR grain layer               | GRAIN or WET is 0                                |
| FILTER / DJ                         | WET is 0 / the knob is in the middle             |
| DELAY taps / diffusion              | WET is 0 / DIFFUSE is 0                          |
| LOSS, NOISE, REVERB                 | their amount is 0                                |
| REVERB's SHINE                      | SHINE or the reverb is 0                         |
| COLOUR's DRIVE / CRUSH              | that knob is 0                                   |
| GRAINSWARM TILT                     | TILT is 0                                        |
| RESONATOR input filters and limiter | WET is 0                                         |

The capture buffers and the delay line keep recording while paused, so what
comes back is current. Pausing happens only when the module is already silent,
so it cannot be heard. `test/graph_test.py` checks that the paused and
fully-running graphs null against each other. The loop files in `audio/` are
played by one player per bank, pointed at the chosen file, on both FULL and
LITE.

### what LITE gives up

|                                        | FULL                                | LITE                                                                |
| -------------------------------------- | ----------------------------------- | ------------------------------------------------------------------- |
| granulators                            | 2                                   | **1**. GRAINSWARM 2's pages and its box on SIGNAL are gone      |
| RESONATOR MODAL                        | 48 resonators, six partials a voice | **24**, the first three of each voice                               |
| RESONATOR STRING                       | two combs a voice                   | **one**. STRUCTURE's dispersion is MODAL-only                       |
| LOSS                                   | a real short-time Fourier transform | **two cascaded lowpasses**: the bandwidth half of it, not the holes |
| REVERB diffusion                       | four allpasses a side               | **two**                                                             |
| capture buffers                        | 4 × 60 s                            | **2 × 60 s**, which frees 23 MB                                     |
| screen / grid / mod fps, screen detail | 25 / 25 / 60 / FULL                 | **15 / 15 / 30 / LITE** by default                                  |

LITE has 1706 UGens and FULL has 2780. The ones that LITE omits are the
expensive ones: 32 GrainBufs, 24 modulated resonators, the transform and eight
always-running stereo buffer reads.

The `n_*` parameters, commands and psets all still exist on LITE. A pset or a
snapshot written on a Pi 4 loads on a factory norns without errors. LITE keeps
the second granulator's settings but does not use them. So the same file is
still complete on a Pi 4.

## performance

These settings are in PARAMS > PERFORMANCE.

The first four are manual controls. On a Pi 3 they already start at their
cheaper end. This is true for both engines, because the screen and encoders
are still a Pi 3's when the engine runs FULL.

On a norns, the **same thread** serves the screen and the encoders. So a frame
that takes too long also blocks the encoder queue. You then feel a knob that
does nothing and then jumps several steps at once. A shield with a Pi 4 is
fast enough to draw these pages 25 times a second. A factory norns, on a Pi 3,
is not always fast enough.

- **screen fps** — 25 (default), 20, 15 or 10. Nothing about the instrument
  changes. Every animation advances by elapsed time, so at 15 the same motion
  is drawn less often, not more slowly. 15 is still smooth for these pages,
  and it cuts the whole cost of the screen by 40 %.
- **grid fps** — 25 (default), 15 or 10. This is a separate setting because
  the grid is a different bottleneck: not cairo, but up to 128 LED writes and
  a serial frame. When nothing on the grid moved, the script already skips the
  refresh. This setting limits how often it may send one when things move.
- **screen detail** — FULL (default) or LITE. screen fps sets how _often_ a
  page is drawn. This setting is how much of the page there is to draw. At 15
  fps with full detail, every frame is as expensive as before. LITE makes
  these changes:
  - It removes the antialiasing from COLOUR's sheet and PAPPUS's filaments.
  - It samples the sheet at 20 points across instead of 30.
  - It draws the GRAINSWARM waveform in two-pixel columns instead of one. Each
    column takes the louder slot of its pair, so a transient still shows and
    is not averaged away.

  Cells, headers, values, numbers and the grid do not change. On the two
  heaviest pages, LITE saves about a quarter of the geometry. The cost of the
  antialiasing is saved on top of that.

- **mod fps** — 60 (default) or 30. This setting has a cost. The modulators
  run on their own metro, faster than the screen, because an LFO at the
  screen's rate has visible steps. Each update advances eight LFOs, adds up to 40
  routings and sends every changed destination again. This runs on the same
  thread as the screen and the encoders. At 30, that work is halved.

  In exchange, you lose the top of the RATE knob. The fastest LFO rate is a
  fifth of the update rate, because above that a sine becomes a staircase. So
  at 30 the limit drops from 12 Hz to 6. Everything below the limit is
  unchanged, and the RATE cell shows the resulting Hz in both cases. An LFO
  already set above the new limit is lowered to it, so it does not alias.

- **cpu budget** — OFF, 90, **80 (default)**, 70 or 60 %. The engine's
  governor keeps SuperCollider's DSP load under this value when everything is
  turned up at once. It removes the detail you are least likely to hear in a
  busy patch, one step at a time:

  | step | what goes                                                                                     |
  | ---- | --------------------------------------------------------------------------------------------- |
  | 1    | DELAY's diffusion                                                                             |
  | 2    | RESONATOR's upper three partials per voice (MODAL) / second comb (STRING)                     |
  | 3    | LOSS's transform, swapped for two lowpasses                                                   |
  | 4    | SWARM's duplicate grains                                                                      |
  | 5–6  | grain overlap, capped at 6 then 3 per voice (shorter grains, same loudness)                   |
  | 7–8  | voice stealing: each swarm plays at most 6, then 4, of its gated voices. The top rows are cut |

  It never removes a module you turned up. It measures what each step actually
  saves on your machine with your patch. It restores a step only when there is
  room for it plus a margin, so it does not switch back and forth. If the
  patch is lighter since then, it scales that saving down with the load, so
  steps come back as soon as they fit. While it holds something back, the
  header shows **GOV n**, and **CPU nn Gn** when over 70 %. Not saved in
  psets: it describes the machine, not the patch.

If you see high CPU or hear clicks:

1. Check that the cpu budget is not OFF.
2. Try LITE in PARAMS > PERFORMANCE > engine (next load).

Two other facts are useful here:

- **audio/** is scanned at load, and every `.wav` in it becomes a NOISE type
  and a RESONATOR GRAIN type. All of them stay in memory for the whole
  session, so a folder full of long loops uses a lot of RAM.
- **LOSS** is the most expensive control in the engine, because it is a real
  short-time Fourier transform. It only runs while the knob is above 0.

### changing the engine

The DSP is in `lib/pappus_graph.scd`. That file has one small SynthDef per
module and the order they run in. It also has the private buses between them,
and the rule for when each one may be paused. `lib/Engine_Pappus.sc` loads it
and makes the nodes. It sends every engine command to all of them (a node
ignores controls it does not have). It pauses and resumes nodes as settings
change.

Each def still has to fit scsynth's fixed pool of **64 audio interconnect
buffers**. A def that needs more is _rejected at load_. On norns this failure
is silent: there is no error in Lua, and no audio. Small defs leave plenty of
room, but check against a real scsynth before you ship an engine change:

```
python3 test/defload.py        # every node, FULL and LITE; --loops N for N files in audio/
python3 test/graph_test.py     # sounds the same as the old single def, and pausing is inaudible
python3 test/engine_live_test.py   # the real engine class on a live scsynth: commands, pausing, CPU
```

`graph_test.py` renders the old single SynthDef and the new graph from the
same input, and requires the deterministic paths to null. It takes the old def
from git, upstream's last version by default (`PAPPUS_OLD_REF` changes it). Two differences are
on purpose:

- **DELAY taps now sit where TIME puts them.** The old per-tap read head was
  meant to jump to its position on an `Impulse.ar(0)`. But a Phasor takes its
  first trigger value as the previous one, so that edge never fired. Every tap
  read at zero delay, and echoes only came from FEEDBACK. The test also checks
  the new delay with the old zero-delay read restored, and that nulls.
- **MODAL's odd voices are mirrored left/right.** The first three partials of
  each voice are now exactly the LITE layout, so without the other three you
  get the LITE sound. The other three fill the space around them. It nulls in
  mono.

The older NRT harnesses in `test/` were written against the single def. They
stop with a note unless `PAPPUS_SINGLE_DEF_REF=<git ref>` points them at one.
The Lua tests take `PAPPUS_LITE=1`.

The engine and the script must identify the same machine. The engine decides
whether GRAINSWARM 2 makes a sound, and the script decides whether it has
pages. This test runs both on the same eleven real device-tree strings:

```
python3 test/litemode_test.py
```

It needs SuperCollider installed, runs offline in NRT, and takes about a
minute.
