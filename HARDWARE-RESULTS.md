# Hardware results: the fork on a factory norns

Measured on the owner's norns, a Raspberry Pi 3 (auto-detect chose LITE),
2026-12-14. `cpu` is `Crone.server.avgCPU` from the monitor in
`TESTING-ON-NORNS.md`, read after about 10 s at each step. An FX mod was
installed and active during these runs. Section numbers refer to
`TESTING-ON-NORNS.md`.

## Section 0-1: setup and smoke test

- The engine class compiles on the device (SuperCollider 3.13.0-dev). It took
  about 4 s to load.
- `Crone.server.avgCPU` reads live on norns, so the governor can see the load.
- The norns at rest with no engine loaded: **11.3%**.
- Switching to FULL: set **engine (next load)**, not `running` (that line is
  read-only), or run `echo full > ~/dust/data/pappus/mode.txt`.

## Section 2: CPU

| step | LITE | FULL | upstream (forum) |
| --- | --- | --- | --- |
| a: just loaded, source OFF | 18.5 | 21.5 | FULL 90-100, LITE 50-60 |
| b: source STEREO, SOS 0 | 20.8 | 21.5 | |
| c: SOS 0.8, resonator, delay, reverb | 46.3 | 46.4 | |
| d: everything up, budget 80 | 57 | 72-77, governor at level 6 | LITE 100 |
| e: as d, budget OFF | 57 | 99-100, mild crackles | |

- In the step c runs, the resonator had 1 voice and the number of gated grain
  voices wasn't recorded. In LITE step d, the resonator had 8 voices.
- In FULL step d, the governor stopped at level 6 of 8. It had cut delay
  diffusion (`ddiff`), resonator tier B (`modal_b`, `string_b`), LOSS's FFT
  (swapped for the lowpass), SWARM's duplicate grains, and grain overlap
  (capped at 6, then 3). Voice stealing (levels 7-8) wasn't needed.

## Section 3: governor

- FULL step d with the governor: no crackles or dropouts, either while it
  climbed or once it settled. Smooth.
- No governor step was audible to the owner.
- Heavier than step d: it reached level 8 (voice stealing) and held 72-76%
  for a while without jumping between levels.
- Turning things back down, it comes all the way back to level 0, but late.
  It held level 6 at 57-61% CPU, though restoring would have fit under 75.
  It only gave steps back below about 42%: levels 5, 4, 3, 1 and 0 within a
  few seconds. With everything restored, CPU went from about 38% to 40-45%.
- Likely cause: each step's saving is measured once, under the heavy patch,
  and never updated (`gsave` in `prGovTick`). A lighter patch would save less
  by keeping the step cut, but the governor still uses the old number. Knob
  moves made while a step is being measured count as part of its saving.
  Possible fix: scale the stored saving by the current load relative to the
  load when it was measured, never above the measured value. Not urgent: the
  cuts weren't audible.
- Budget 60% with a heavy patch: it went to level 8, the last ladder step,
  and held steady at 72-74%, so 60 isn't reachable. With everything up,
  about 72% is the lowest the ladder can bring this patch to on a Pi 3, and
  any budget below that acts like about 72. Two one-second readings of 92%
  appeared before steps 7 and 8, probably while settings were being raised.

## Section 4: pausing

- Every module was taken from 0 to full and back, repeatedly: no clicks, pops
  or crackles. The governor ran meanwhile (levels 4 to 8 as the load rose),
  with one-second readings of 90-92% just before each new step and nothing
  audible.

## Section 5: clicks with long grains

- SOS 0.8, long grains, voices at +12 and -12, source recording: CPU
  46.7-47.4%, governor at level 0. With SWARM in OCT mode: 48.1-49.0%. With
  SLIDE in delay-follow mode: 48.3-49.2%.
- The extreme case (BUFFR 2-4 s, 1.5 s grains at +12): "not bad at all, no
  issues". The owner reported no clicks in any of the four cases.

## Free play: screen fps 25 + REVERSE

- With the screen raised to 25 fps (the slow-machine default is 15) and
  REVERSE on, the owner heard about 2 crackles. CPU and governor level at
  those moments weren't captured.
- To tell the two apart: the same patch with REVERSE on and fps 15, then
  REVERSE off and fps 25. Suspect first: the screen. matron shares the Pi 3's
  cores with scsynth, and the governor only watches scsynth's load, so it
  can't react to screen work.

## Not yet tested

Sections 6 (the two deliberate sound changes), 8 (REVERSE, by ear), 9 (DICE:
K1 hold time), 10 (UI) and 11 (regression). Section 7's freeze time is
measured and fixed (above); the rest of section 7 isn't.

## Remote run on the device (Claude over SSH, 2026-12-14)

Same Pi 3, driven from a desktop through the matron and sclang REPLs
(params set by script, avgCPU sampled once a second, xruns from
`_norns.audio_get_xrun_count()`). FULL by auto-detect (no `mode.txt`), SLOW
true, screen fps 15. No input plugged in; the swarms were recording silence,
which costs the same CPU.

**Governor flapping, found and fixed.** With a patch that needed only ladder
steps 1-2, the governor alternated between levels 1 and 2 every second or
two: avgCPU 73-98%, 51 xruns in 11 s. Cause: `prStepUseful` asked whether a
cut step's nodes were running, and a node the governor has cut is paused
because of the cut, so the step looked useless and was given straight back.
The owner's heavier patches never showed it, because they settled on a
voice step (4-8), which doesn't pause nodes. Fixed: it now asks whether the
patch needs the node (`prNeed`).

| step | before the fix | after |
| --- | --- | --- |
| a idle, source OFF | 20.1 | 20.1 |
| b source STEREO, SOS 0 | 19.9 | 20.1 |
| c SOS .8, 4 voices, resonator/delay/reverb | 52.1 | 52.7 |
| d everything, budget 80 | 80.8 (73-98), levels 1-2 flapping, 51 xruns / 11 s | **71.6 (70.6-74.4), level 4 steady, 0 xruns** |
| e everything, budget OFF | 87.1, 158 xruns / 11 s | 86.8, 192 xruns / 11 s |

From overload back to budget 80 it reached level 4 in about 6 s and held
(31 xruns during those seconds, coming from the overloaded state).

**Restore (the scaled-saving fix).** From level 4 at about 77%, the patch was
lightened to about 55%. The governor gave steps back in about 12 s
(4, 3, 2, 1, 0) and settled at 62% with nothing cut. 1 xrun in 40 s.

**Crackles: neither screen fps nor REVERSE.** Patch d, budget 80, 32 s each:

| fps | reverse | avgCPU | xruns |
| --- | --- | --- | --- |
| 15 | 0 | 73.4 | 2 |
| 15 | 0.5 | 73.1 | 1 |
| 25 | 0.5 | 73.5 | 2 |
| 25 | 0 | 72.6 | 1 |
| 15 | 0 | 72.1 | 0 |

So a governed Pi 3 at about 73% has an occasional xrun (0-2 per 30 s)
whatever the screen or REVERSE do. That is the likely source of the two
crackles heard in free play. Worth trying: a default budget of 70.

Also seen: in this run the level crept from 4 to 8, a step at a time,
each time a parameter change spiked avgCPU over 80 for one reading, and it
didn't come back down at about 72% (restoring needs room under 75). A
sustained-over-budget rule, or a lower budget, would stop the ratchet.

**Sample loading stalls sclang, not matron.** Longest gap between replies
while loading into GRAINSWARM 1:

| file | sclang | matron |
| --- | --- | --- |
| 10.4 s, 44.1 kHz stereo | 2.5 s | 0.1 s |
| 79 s, 44.1 kHz stereo (60 s used) | 12.5 s | 0.1 s |

The script's UI stays responsive, but the engine queues commands, and the
governor and polls stop, for those seconds. The cost is the resampling loop
in sclang (`prSampleLoad`); a 48 kHz file skips it. Moving the resampling
off sclang is now worth doing.

**Remote-testing gotcha.** On this norns logind's `RemoveIPC` is on (the
default) and user `we` has no linger, so the last SSH session logging out
deletes JACK's shared memory. Restarting the norns services after that
leaves crone and matron unable to connect to JACK. While working over SSH,
keep one session open for the duration (or `loginctl enable-linger we`,
with the owner's agreement).

## Second remote run (2026-12-15)

**Governor ratchet, fixed.** A steady patch, nudged every 5 s, crept from
level 4 to 8 in a minute: single avgCPU readings over budget after a
parameter change each added a step, and at about 72% there's no room to
give one back. Requiring the load to stay over budget for 1.5 s stopped the
creep but slowed the climb out of a real overload, because avgCPU swings
(74, 92, 98, 74) and every dip restarted the wait. The governor now acts on
the mean of the last three readings, or at once on any reading of 95+:

| over-budget rule | ratchet (60 s of nudges) | climb from budget OFF |
| --- | --- | --- |
| one reading (before) | level 4 to 8 | level 4 in ~6 s, 31 xruns |
| over for 1.5 s | stays at 4 | level 3 in ~15 s, 68 xruns |
| mean of 3 (kept) | stays at 4 | level 4 in ~5 s, 15 xruns |

(The ratchet test nudges REVERSE and reverb time. Toggling screen fps is not
cost-neutral: fps 25 really does raise scsynth's avgCPU on a Pi 3, because
matron competes for the cores.)

**Budget 70 isn't a better default.** Patch d, about 64 s each, alternated:

| budget | avgCPU | level | xruns |
| --- | --- | --- | --- |
| 80 | 72.9 | 4 | 5 |
| 70 | 71.4 | 8 | 1 |
| 80 | 72.7 | 5 | 3 |
| 70 | 71.7 | 8 | 1 |

At 70 the governor goes to voice stealing, so the top grid rows go quiet,
for about 1 point of CPU: steps 5-8 save almost nothing on this patch,
whose remaining load is in modules the ladder doesn't touch. The default
stays at 80. A governed Pi 3 at full load has a few xruns a minute.

**Sample loading off sclang.** Resampling now runs in sox (its own
process); the engine ducks the swap. Same files as before, slowest reply
while loading:

| file | sclang before | sclang with sox | matron with sox |
| --- | --- | --- | --- |
| 10.4 s, 44.1 kHz stereo | 2.5 s | 0.1 s | 0.2 s |
| 79 s, 44.1 kHz stereo (60 s used) | 12.5 s | 0.3 s | 0.5 s |

The loaded buffer has audio at 1, 30 and 59.5 s, stays tagged 48 kHz,
BUFFR is 60, and sox's temp files are removed.

`test/norns_bench.py` is the harness for all of these (phases: table,
restore, ratchet, crackle, budget70, sample).

## achene, on the device (2026-12-15)

No achene connected: the protocol was driven through `achene.handle` from
the REPL, with achene's port set to an empty one (16) and its sender
replaced by a counter. The script loads with `lib/achene.lua` on the
device; a turn moves the parameter, K5 toggles LOCK and back. Cost in
matron, per 25 Hz tick:

| tick | time | sent |
| --- | --- | --- |
| a new page | 0.84 ms | 3 messages, 161 bytes |
| idle, first version (every slot formatted) | 0.49 ms | nothing |
| idle, raw values compared first | 0.12 ms | nothing |
| while a knob turns (CC in, turn, tick) | 0.66 ms | one VALUE |

So achene left idle costs about 0.3 % of a Pi 3 core.

With the controller itself (owner, same day): the USB link, the pages, the
popups and the knobs all work as designed. Auto-detect (8d50e09): the norns
lists achene as "achene" in SYSTEM > DEVICES > MIDI (port 2 here). On auto,
pappus took it at load, and found it again at once after an unplug and
replug while running.

## MOD MATRIX, on the device (2026-12-15)

The owner tried the matrix on the norns and on achene (script 1.3.0). In the
first try, browsing a new row's destination landed on an existing row and
took it over, new rows jumped to the top, and a second empty row replaced
the first. Fixed in 0a23a4d. On the retest, both the norns page and achene's
grid (E5-E8, K15 LEARN) worked as intended.

## Governor room (2026-12-16)

**Where the load was.** `norns_bench.py HOST nodes` pauses each node alone
under patch D (fewer voices, governor off). Noisy (about +-3 points near
90 %), but clear at the top: the two swarms' voice nodes (21 and 16
points), then the reverb (10), STRING (9.5 + 7.6), the delay write and taps
(7.5 each). Then swarm 1 alone, by voices gated:

| swarm 1 | 1 voice | 3 voices | 8 voices | 8 + SWARM .5 |
| --- | --- | --- | --- | --- |
| voice node's cost (old single node) | 11.5 | 12.0 | 12.1 | 14.1 |

Nearly all of a swarm was fixed per-row work that ran whether a row played
or not, so the overlap cap and voice stealing (ladder steps 5-8) saved
almost nothing. Building blocks, 32 of each as a throwaway synth: a mono
GrainBuf playing one grain at a time 9.0 points (0.28 each), idle 1.8;
Balance2 6.3; an audio-rate multiply-add 5.3 (with its noise source).

**What changed.** Each row is its own node, paused while ungated or stolen
(a clock node computes what the rows share); SHINE's PitchShift is its own
node, paused at SHINE 0. Total avgCPU, swarm 1 recording, everything else
idle:

| swarm 1 | 1 voice | 3 voices | 8 voices |
| --- | --- | --- | --- |
| before | 31.6 | 32.1 | 32.4 |
| after | **24.0** | **26.6** | 33.6 |

Patch D with the governor pinned at each level (budget off):

| level | 3 | 4 | 7 (6 rows a swarm) | 8 (4 rows) |
| --- | --- | --- | --- | --- |
| after | 86.2 | 80.8 | 71.1 | 63.7 |

Before, levels 5-8 saved next to nothing, so level 4 (about 73-76) was in
effect the floor. The standard table, before (same day) and after:

| step | before | after |
| --- | --- | --- |
| a idle | 20.5 | 20.7 |
| c SOS .8, 4 voices, res/delay/verb | 53.6 | **48.5** |
| d everything, budget 80 | 76.5, level 3-4 | **71.2, level 7** |
| e everything, budget OFF | 93.8 | 98.4 |

So: a patch with up to about 5 voices a swarm costs less (c: 5 points
less), and the governor can now actually bring a full patch down. The cost:
eight voices a swarm cost about 1.2 points more than before (separate
nodes, and each row reads its shared values from a bus), so "everything"
is heavier ungoverned, and under budget 80 patch D settles at level 7 -
two rows a swarm stolen - where before it kept all eight rows at about 76.
Moving the shared values into the clock and folding the rows' gains took
a row from 112 control-rate UGens to 78 and saved only about 0.3 points a
swarm: the rows' cost is their GrainBufs, Balance2 and audio-rate work,
not control-rate arithmetic.

## Sections 6-11, by script (2026-12-23)

`test/norns_check.py norns.local` drives the real keys, encoders, params,
engine and buffers over the REPLs, with the DAC muted, and judges sound from
recordings of the engine's output. All 93 checks pass in one run (about six
minutes). No audio input, grid or MIDI device was used: input is a synth on
the engine's input bus, grid and MIDI are their handlers called directly.

| section | measured |
| --- | --- |
| 6 delay | taps on steps 2, 4, 7, 12 of 16 echo at 0.125, 0.25, 0.4375, 0.75 s, and nowhere else |
| 6 MODAL | both sides play, nearly all of it side signal; left 3.3 dB louder with an eight-note chord on noise |
| 7 samples | 44.1k, 48k, 24-bit, mono, AIFF, FLAC, 66 s (cut at 60), 0.3 s: right pitch on each side, BUFFR and waveform; in within 1 s |
| 7 record over | a 300 Hz input over a file: 300.00 Hz, no skipped or repeated periods |
| 8 REVERSE | 0 all forwards, 1 all backwards, 0.5 a mix; an LFO moves it |
| 9 DICE | K1 counts after 0.20-0.25 s |
| 10 encoders | 60 turns a second on six pages with sound: 15 fps held, frames 7-13 ms (25 at worst), at most 40 ms between turns, at 68 % CPU |
| 11 snapshots | keys, grid and Program Change; NEXT BAR opens 5-9 ms after the bar |
| 11 reloads | idle 21.3, 22.7, 23.0 %, then 22.6 % after another script; 72 synths each time |

Found on the way:

- After recording over a file, choosing the same file again (or a PSET that
  has it) did nothing: a file param ignores the path it already has. PARAMS
  now drops the name once a live source records over the file. Fixed.
- Pauses still waiting when the engine was freed logged `/n_run Node not
  found`. Harmless; fixed.
- Loading a script within about a second of the previous load can fail
  (`refusing to allocate poll name 0`, then an init error). That is norns
  reporting the engine's polls twice, not pappus. Loading again works.

**FILTER and DJ** (same day, `norns_check.py HOST filter`), with 100 Hz and
5 kHz going through: each side of each filter takes its tone down by 63-68 dB
and leaves the other within 1 dB; both nodes rest paused. FILTER costs 3.9
points of avgCPU while WET is up, DJ 3.2 while off centre. The FILTER page
draws in 3.4 ms, the cheapest there is.

Found by it: a key pressed while pappus was still loading raised an error
("invalid paramset index: m_src"). Keys and encoders now wait for `init`.

**Loop recording, FREEZE and RANDOM** (2026-12-28, `norns_check.py HOST loop
freeze random`). All pass.

- Loops: pressed by hand, or 80 ms early and late with REC on the beat, a loop
  is exactly as long as it should be and its output is the same one loop later
  to -105 dB. With the overdub and through a snapshot too. With the input open
  that is -49 dB: the sound card's own noise plays along.
- FREEZE: the tail keeps its level within 2 dB over 12 s, SHINE up or not, and
  a tone played meanwhile doesn't get in.
- RANDOM: each knob moves its own thing and nothing else, PITCH on notes of the
  scale only. It costs 0.7 points of avgCPU a swarm while up, and what it saves
  with SIZE up (shorter grains) is more. At rest, sixteen voices went from 50.8
  to 51.1 and 49.8 %: no difference that can be measured.

After a boot the norns' clock can jump by hours when it finds the network. A
script loading at that moment never starts: load it again (`_norns.reset()`).

Left for ears and hands: the delay's and MODAL's sound (6), REVERSE at 50 %
(8), K1's hold and the knobs' feel (9, 10), a real grid, MIDI clock and
keyboard (11).

**Four destinations a source** (2026-12-28, `norns_check.py HOST routes lag`):
one LFO moves DRIVE, both WETs and SPACE at once. A modulation tick takes 2.1 ms
with 4 routes and 6.8 ms with all 36, out of the 33 ms it has at the Pi 3's
default of 30 a second. At 60 a second the same 6.8 ms would be out of 16.7. An
LFO page holds 15 fps under a steady turn, at 4.6 ms a frame.

**ADSR** (2026-12-28, `norns_check.py HOST adsr routes`): a note put in at the
norns' MIDI port takes DRIVE to SUST and back to 0. Its page draws in 2.5 ms. A
tick with all 40 routes takes 7.3 ms. Not tried with a real keyboard or grid:
that, and the rest for ears and hands, is in `LISTENING.md`.

## What follows from this

On a Pi 3, FULL with the governor on is usable and clean. Done after this
session (desktop-tested, to be confirmed on the device):

- AUTO is now FULL on every machine, a Pi 3 included. LITE is an override
  only. The device tree still sets the cheaper UI defaults (SLOW).
- The governor scales a step's stored saving by current load / load when
  measured (never up), so steps come back sooner after a big moment.
  Confirmed on the device (above).
- The governor no longer flaps on cut steps (above).
- The governor no longer ratchets up on one-reading spikes (above).
- Sample loading no longer stalls sclang (above).
