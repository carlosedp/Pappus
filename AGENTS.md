# AGENTS.md: pappus, glassgarden fork

Context for anyone (agent or human) picking this work up in a new session.
Read this first. Then read `README.md` for the instrument itself, and
`TESTING-ON-NORNS.md` for what still needs a real device.

## What this is

**pappus** is a monome norns script by Michael Manning (upstream:
`github.com/FoundSoundsMM/pappus`), loosely inspired by the Torso S-4: two
euclidean granular swarms → resonator → multitap delay → colour → reverb,
with modular routing, LFOs/envelopes, snapshots and grid support. The
upstream code is described as 100% LLM-written, and its comments are long
and explanatory. Keep that style when editing near them.

**This branch's goal:** run near-full functionality on a factory norns
(Raspberry Pi 3), where upstream FULL sat at 90–100% CPU and upstream needed
a cut-down LITE mode. Forum thread with the user reports:
`llllllll.co/t/pappus-scatter-to-the-wind-norns-script/75202`. Second goal:
more ways to play it, hands on (`S4-FEATURES.md` is the working list).

- Fork: `github.com/glassgarden/pappus` (moved from `carlosedp/Pappus` on
  2026-12-28, which redirects), git remote `fork`. Work goes on
  `main` (the `pi3-engine-split` branch was merged into it and deleted on
  2026-12-16). `origin` = upstream.
- Owner: Carlos de Paula. **Hardware testing started 2026-12-14** on their
  Pi 3 norns. Sections 0-5 of `TESTING-ON-NORNS.md` pass; results and open
  items are in `HARDWARE-RESULTS.md`. Read it before touching the governor.
- The `noseda` skill (`.claude/skills/noseda/`) has norns idioms and
  references; load it for norns work. Target is stable norns 2.9.4. A core
  checkout is at `../norns` (tag `v2.9.4` exists there; the working tree is on
  a 3.x beta).

## Layout

| file | what |
|---|---|
| `pappus.lua` | the script, ~7.7k lines. **The main chunk is at Lua's 200-local limit**: new file-level state must be a *global*, as the code already does (`LITE`, `SLOW`, `VS`, `dice_*`, `sample_load`, ...). |
| `lib/Engine_Pappus.sc` | the engine class: buffers, buses, node creation, command routing, pausing, governor, sample loading, polls. |
| `lib/pappus_graph.scd` | **all the DSP**: one SynthDef per module, node order, bus wiring, pause conditions, governor ladder, LITE skip list. Loaded by the engine at alloc *and* by the tests, so tests run the graph that ships. It's `.scd`, not `.sc`, on purpose: norns compiles every `.sc` under dust into the class library. |
| `lib/achene.lua` | the achene controller's pages, protocol and MIDI (global `achene`, loaded with `include`). |
| `lib/macros.lua` | PERFORM's macros: mappings, params, files (global `macros`). |
| `lib/loops.lua` | loop recording: REC, OVERDUB, lengths (global `LOOP`). |
| `achene/lib/pappus.lua` | the script that runs **on achene** (iii Lua, not norns). It sits in a `lib/` folder because norns' script menu skips paths with `/lib/` (also `/data/`, `/crow/`, `/test/`, `/docs/`); anywhere else norns lists it as a script. |
| `docs/manual/Manual.md` | the player's manual. `tools/` makes its pictures: `norns_shots.py` saves the norns' real screens (it reloads pappus), `achene_shots.lua` and `figures.mjs` achene's, `cover.mjs` the covers. |
| `achene/MANUAL.md` | the user manual for achene's script. Screens in `achene/images/screens/`. |
| `Makefile` | `make shots`, `make norns-shots`, `make manual` (both PDFs, git-ignored). Needs checkouts of achene and VFM-Website (`ACHENE=`, `DOCS=`). The builder has one temporary file: never run two builds at once. |
| `test/` | Python NRT harnesses (sclang), Lua tests with `mock_norns.lua`, a frame renderer. |
| `LISTENING.md` | what is left for the owner's ears and hands before 1.0.0. |
| `TESTING-ON-NORNS.md` | hardware checklist for the owner. Keep it as is. |

## Architecture (as of this branch)

Upstream was **one giant SynthDef**: everything computed every block, audible
or not. Now it's about 30 small nodes in one group, in order, over private
buses (`buses:` in the graph file).

**The pausing rule:** `In.ar` returns silence for a bus nobody wrote this
block. So a paused node is indistinguishable from one outputting zero, and a
node is only paused when its contribution already *is* zero (its wet, send
or amount is 0). In-place modules (TILT, DRIVE, CRUSH, LOSS, DIFFUSE,
REVERB, `rlim`) use `ReplaceOut`, so paused = dry passthrough. Each pausable
node has a lagged `act` gain. The engine fades `act` out, then pauses after
a hold (`holds:`; the voices wait out the longest grain). A generation
counter cancels stale pauses (`prActivity`/`prWant`).

- **Parameter names are unchanged** from the single def, and every command
  is sent to the whole group with `n_set` (nodes ignore controls they don't
  have). **Lua needed no changes** for the split. The engine command table is
  in the `// COMMANDS BEGIN/END` block: `test/mock_norns.lua` parses `\name`
  symbols there, so keep new plain commands in that table or in a literal
  `addCommand("name", ...)`.
- Per-swarm defs use `NamedControl` with a prefix (`m`/`n`; arrays get a `2`
  suffix for swarm 2).
- Things that must keep running: the capture record loops (the buffer keeps
  recording while grains are paused) and the delay write side, so resumed
  modules hear the present.
- Feedback loops each live inside one node (CRUSH has its own
  `LocalIn`/`LocalOut`), except SHINE: its PitchShift is its own node
  (`shine`, paused at SHINE 0) feeding the reverb over the `rfb` bus with
  `InFeedback`, the same one-block delay. PitchShift is random (two
  identical ones differ), so SHINE is a level test, not a null.
- **Control buses** (`kbuses:` in the graph) carry each grain clock's
  shared values to its voice nodes; the engine and `graph_test` allocate
  them from that table.
- **AUTO is FULL on every machine**, a Pi 3 included (since the hardware
  results). LITE is opt-in only, via `mode.txt` (the "engine (next load)"
  param) or `PAPPUS_LITE`. The device tree now decides only `SLOW`, the UI
  economies' defaults (`lite_mode(true)`); the engine doesn't read it, and
  `litemode_test` fails if it does. LITE builds the same graph minus `liteskip:` (swarm 2, tier B of
  MODAL/STRING) with `liteswap:` (cheap LOSS). Engine and tests both read
  these.

**Governor** (`prGovTick` in the engine, `ladder:` in the graph). It keeps
scsynth `avgCPU` under `budget` (Lua param "cpu budget", default 80) by
applying ladder steps, least audible first: delay diffusion → MODAL/STRING
tier B → LOSS FFT→lowpass (`subs:`) → SWARM duplicates off → grain overlap
cap 6 → 3 → voice stealing 6 → 4. A voice step has a usefulness test (its
4th element, e.g. "more than 6 rows gated"), so the governor passes over
steps that wouldn't change anything. Voice stealing sets `gvmax` in the
engine's params, and the voice conds pause the stolen rows. It learns each step's real saving when it
applies it, and restores a step only if `cpu + saving*1.2 < budget - 5`. A
`governor` poll drives `GOV n` in the header. Voice controls it uses:
`dupcut`, `gcap`, `vmax` (no-ops at their defaults).

**Grain voices** (`clockdef` + `slotdef`): per swarm, a clock node (key
`voice1`/`voice2`, the old name, so the governor and commands are unchanged)
computes everything the rows share and writes it to an audio bus (`vc1`:
trigger, euclid step, scan position) and a control bus (`vk1`, channels in
`vki`). Each row is its own node (`v1s0`..`v1s7`), paused while its row is
ungated: on a Pi 3 a swarm cost 11.5 points with 1 voice and 12 with 8, all
fixed per-row machinery, so the old single node gained nothing from fewer
voices. In the voices, onsets, gates, euclid steps and the scan
position are audio rate (sample-exact). Per-grain random values are control
rate. The **seam guard** moves each grain's start so it can't cross the
record head or run past the loop end, at its pitch, including swarm detune
and REVERSE. Its maths is in comments in `slotdef`. Don't move the scan
position to control rate: that smears dense 1× clouds (measured).

## What's been done (on the fork's `main`)

1. **Engine split + pausing.** Upstream's single def became pausable nodes.
   Idle about ¼ of the old cost.
2. **Governor + cheaper voices** (`budget` command, ladder, voice stealing).
   Governed "everything on" ≈ upstream LITE's cost.
3. **Click fix.** The seam guard; scan measured from the record head.
   Default-scan clicks 35/s → 0, SWARM 55/s → 0.
4. **UI.** Waveform-band hints for the forum's "how do I record?" (source
   OFF; SOS 0). The UI fps/detail defaults follow the *machine* (`SLOW`), not
   the engine mode.
5. **Sample loading.** `sampleload` command plus `m_sample`/`n_sample` file
   params. The engine resamples non-48 kHz files (bundled loops are 44.1
   kHz). Lua locks the swarm, sets BUFFR, ducks the output, and draws the
   waveform from the WAV.
6. **Idle floor.** DRIVE, CRUSH, TILT and the resonator's input filters and
   limiter are pausable. Idle engine share −44% more.
7. **REVERSE.** Per-grain reverse probability (`m_reverse`/`n_reverse`, E3
   on SHAPE).
8. **DICE.** Hold K1 + K3 rolls the page, K1 + K2 undoes. `dice_amount`.
   Skip list `DICE_SKIP`; modulation destinations are never rolled.
9. **achene.** Hands-on control from an achene controller (pages
   of 8 on its encoders). achene sends CCs (relative turns, applied with
   `params:delta`); pappus sends SysEx with each slot's label, value text
   and position, so the controller script never changes with the pages.
   Protocol at the top of `lib/achene.lua`. It can share the notes port
   (`midi_connect` offers each message to `achene.handle` first). Its
   metros are created last in `init`: tests index `mock.metros[1..2]`.
   "achene control" defaults to auto: the connected vport whose name has
   "achene" in it, rechecked from `midi.add`/`midi.remove` (wrapped in
   `achene.setup`, restored in cleanup).
10. **TAPE.** MODE (`m_play`/`n_play`, labelled MODE): GRAINS or TAPE per swarm. `tapedef`
   in the graph plays the buffer over the window at SPEED (`mspeed`), with
   a crossfaded loop point (two heads, XFADE `mxfade`, 10 ms default; PITCH
   `m_tpitch` multiplies SPEED in Lua) and a duck where a head meets
   the record head (centred on the record node's block, since that node
   writes a whole block first). The voice node fades itself out on TAPE
   and its cond pauses it; the tape node is the reverse. Lua works out SYNC
   in `tape_speed` (run from `update_timing`). On TAPE the first GRAINSWARM
   page's cells come from the page's `tape` list (`cell_at`), and achene's
   GRAIN page becomes its TAPE page (`A.tick`).
11. **SOURCE FILE.** The last SOURCE (5): records nothing, holds the
   buffer, and plays it at full (the grains' and tape's SOS crossfade
   counts it like LOCK). K3 on the selected waveform opens norns'
   `fileselect` (`pick_sample`); `sample_load` sets FILE instead of
   locking. Fixed with it: OFF kept only SOS's share of the buffer, so at
   SOS 0 it wrote zeros (a loaded sample vanished on unlock); OFF and FILE
   now retain everything, in the engine and in the waveform model.

12. **MOD MATRIX.** A page before SIGNAL (`kind = "matrix"`) drawing every
   route as a grid: sources (8 LFOs + ENV) across, destinations in use
   down. It is a view of the existing slot params (`lfoN_dK/aK`,
   `env_dK/aK`), not new state; the global `MX` holds the cursor and the
   logic, `draw_matrix` the picture. LEARN (`MX.learn`) is fed by
   `MX.touch(id)` from the cell encoder path, and from achene's knobs.
   achene gets the grid as SysEx 07 MATRIX (four rows, its own window); `A.matrix` is MX, passed in `achene.setup`. Header
   words (`MX.say`) reach achene as popups via `MX.said`. Tests:
   `test/matrix_test.lua`, the matrix parts of `achene_test`/`achene_sim`.

13. **Governor room.** SHINE split out (above); the grain voices split into
   a clock and eight row nodes (above), so unused rows cost nothing and
   voice stealing pauses nodes. Measured with `norns_bench.py HOST nodes`
   (each node paused alone on the device) - see `HARDWARE-RESULTS.md`.

14. **achene's module layout** (2026-12-23, its script 2.0.0;
   the owner tried it on hardware: the norns following and TEMP's double tap
   are liked, mapping went from 2 % to 1 % a detent). K5-K8 and K13 are the modules, K1-K4 the
   page's actions, named on the screen (`ACTS` in `lib/achene.lua`, SysEx
   08), K9 the swarm, K14 TEMP, K15 MOD, K16 SHIFT. A slot's third field is
   its second value (push + turn). SysEx 09 MARKS carries the live modulation
   (`mod_pos`), 0A MAP the depths while MOD is held (`MX.turn`, in percent of
   the range, cube-rooted into the amount param). `page_show` makes the norns
   follow. `release_all` puts back whatever is held on unplug, restart and
   cleanup. Turns go through pappus's own `bump`, as the norns encoders do.

15. **MACROS** (2026-12-23; desktop-tested only so far). `lib/macros.lua`:
   `macro1`-`8` are knobs (−1..1), `macro9`-`12` momentary buttons. `mod_apply`
   calls `macros.apply`, which adds value × depth to `mod_acc`, so params never
   move and `pval` shows the result; it runs under LFO BYPASS too. Read a
   switch a macro can hold (LOCK, BYPASS, HOLD) with `pval`, not `params:get`,
   when drawing. `MX.base` resends an offset param when its own knob moves.
   Mappings are in `macros.txt` and, per pset, `macros-NN.txt` (the paramset's
   `action_write`/`read`/`delete`), never in snapshots. Macros 1-8 are at the
   END of `MOD_DESTS`: psets store destinations by number. achene script
   2.1.0: K10 held maps (`S.map.macro`), MAP's first byte is then 2.

16. **achene's status line and lights** (2026-12-23, its script 2.2.0;
   desktop-tested only so far). SysEx 0B LEVELS: E2-E4's positions and each
   swarm's state (`swarm_state` in pappus.lua). POPUP is drawn over the top line, never over
   the page. KEYS carries colour + 16 x brightness; `read_lights` makes K9
   beat, K5 follow the input (`in_peak`) and K15 the source, in few steps so
   messages stay rare. Depths (`MX.turn`, `macros.turn`) are 1 % a detent,
   0.2 % fine; achene accelerates them, on choices too.

17. **norns screens** (2026-12-23; desktop-tested only so far). `cell_value` is
   what the header shows for a cell; `cells_moved`/`cell_short` put it on a
   cell that something else moved, for a second. `swarm_state`/`draw_state`
   are the buffer marks. PERFORM's buttons are cells 9-12, drawn by
   `draw_perform`. Names are the norns', the order is achene's (owner's
   choice), and `screen_test` compares them. It also reads the draw calls back.

18. **SPACE page, SIGNAL's feeds, FREEZE** (2026-12-23; desktop-tested only so
   far). The pages follow the sound's order on both devices (owner's choice).
   `r_freeze` (engine `rfreeze`) mutes the tank's input and stops its decay,
   with its size left alone; `freeze_test.py` checks it.

19. **Snapshot launch** (2026-12-23; desktop-tested only so far). `snap_recall`
   decides (`snap_launch`: FADE, QUICK, NEXT BAR), `snap_load` does it. NEXT BAR
   waits in `snap.next`, one wait at a time, starts the duck `SNAP_LEAD` before
   the bar and sends `sync` on it. Names are `scenes[n].name`, typed in norns'
   `textentry` (K1 + K3 on SNAPSHOTS; K1 + K2 is LAUNCH). `mi_prog` is Program
   Change. `key()` drops a release whose press it never saw: the file picker
   and the name editor leave one behind. `test/launch_test.lua` has a clock
   that really waits; the mock's `sleep` runs straight through.

20. **Pages follow both ways** (2026-12-23; desktop-tested only so far).
   `achene_follow`: off, both, norns, achene (1 and 2 keep old files' meaning).
   `follow_norns` in `lib/achene.lua` compares the norns' page each tick with
   `S.npage`, so only a page turned on the norns moves achene.

21. **Loop recording** (2026-12-23; checked on the norns by script 2026-12-28). `lib/loops.lua`
   and `recdef` (nodes `rec1`/`rec2`, paused unless recording). `mloop`: 0 none,
   1 first pass, 2 loop, 3 overdub. LOCK is on in 1-3, so the capture node
   leaves the buffer alone. The TAPE node is the loop's clock and puts its
   position on `lp1`/`lp2`; the record node runs after it and writes there. The
   length may be sent early or late (the tape wraps at it), so the script rounds
   to the bar without waiting. A loop is one while `m_looplen` equals BUFFR
   and LOCK is on. `sync` is now the clocks and the tapes, `gsync` the clocks
   alone, `tapesync` one tape. BUFFR's minimum is 0.5 s (was 2). On the
   norns REC needs TAPE and the waveform selected: pages start on the
   waveform, and K1 + K3 there is dice.

22. **FILTER and DJ** (2026-12-23; checked on the norns by script, not by ear).
   Nodes `filt` (in place on `pre`, between the resonator and the delay) and
   `dj` (in place on `out`, before `final`); params `f_*` and `mx_dj`. Both use
   `svf` in the graph, which is sc3-plugins' `SVF`. `FLT` in pappus.lua has how
   the knobs read and the curves drawn: keep its numbers those of the graph.
   On achene FILTER is K7's second page, and DICE's amount moved from SPACE to
   SNAPSHOTS to make room for DJ.

23. **RANDOM** (2026-12-28; checked on the norns by script, not by ear).
   `rnddef` (nodes `rnd1`/`rnd2`) draws four values a row for every grain into
   `vr1`/`vr2`; the rows add them on. All are 0 at rest and a control bus keeps
   its value, so its cond is its own four knobs and nothing else: paused with
   one up, it would leave values behind. SIZE only shortens, which the seam
   guard allows; TIMING only delays, less than a step. LEVEL picks a quieter
   copy of the grain's envelope: the engine makes 17 shapes at 8 levels, with
   consecutive buffer numbers. `rscale` has the scale for PITCH. The page's kind
   is `grain3`; ask `GRAIN_KIND[kind]` for "a GRAINSWARM page".

24. **Four destinations a source** (2026-12-28). `lfoN_d1`-`d4`/`a1`-`a4`, `env_`
   the same; `MX.SLOTS` is the one list of them, for the matrix, `mod_apply`
   and `param_reset`. One LFO a page (kind `magna`, field `lfo`), laid out as
   achene's: no cell slides or swaps any more, `cell_idle` dims PHASE or MACH.

25. **Page picker** (2026-12-28). Global `PICK`: K1 held + E1 opens it, K1's
   release goes there, K2/K3 close it (and must not dice). Its stops are built
   from the lanes, so a new page is on it by itself: check it still fits (four
   rows of three, then the sources). `leave_page` notes each swarm's last page.
   FILTER and DJ share `FLT.curve` (fill), `FLT.mark` (the cutoff's dot).

   **Destination numbers:** psets and snapshots store a modulation destination
   as its number in `MOD_LIST`. It was built from PAGES until a cell reorder
   renumbered 63 of them (7a5e8ee, repaired in 8d61489). Only ever add at its
   END; `matrix_test` checks.

26. **Manuals** (2026-12-28). How to play lives in the two manuals, not in
   `README.md`, which is the front page: what it is, install, FULL/LITE,
   performance, the engine. Both are written in Simplified Technical English,
   relaxed for prose: short sentences, active voice, one name per thing, no
   semicolons.

   Credits: Michael Manning created it, this version is by Carlos de Paula for
   glassgarden (always lowercase). Its logo is the brand kit's pixel edition
   (`glassgarden-site/brand`), day and night files, never altered.

   Update `docs/manual/Manual.md` with every change a player can see.
27. **ADSR** (2026-12-28; checked on the norns by script). The tenth source,
   global `ADSR`, stepped by `mod_advance`. `ADSR.press`/`lift` take a key's
   name ("m1:60" from MIDI, "g3:2" from the grid); a set of held keys, so
   whatever goes away must drop its own. A page's `src` is its number in
   `MX.NAME`: use that, `MX.PRE`, `MX.TAG` and `MX.value`, never "the last one
   is ENV". MATRIX carries ten amounts a row now, so achene's script must be
   2.3.0.

   Update `achene/MANUAL.md` and its images with every change to achene or to
   what its pages show (owner's request).

Measured numbers live in the commit messages (desktop ratios). Real Pi 3
numbers are in `HARDWARE-RESULTS.md`: FULL idles at 21.5% (upstream 90-100%),
and with everything up the governor holds it at about 75%.

### Upstream bugs found (worth reporting to the author)

- **Delay taps never moved:** the per-tap `Phasor` reset on `Impulse.ar(0)`
  never fires (a Phasor takes its first trigger value as its previous one),
  so every tap read at zero delay. Fixed here, and audible (now a real
  multitap).
- **`PAPPUS_LITE` never worked** in sclang: `Array.includes` compares
  strings by identity. Now `includesEqual`.
- **Negative modulation amounts acted as positive ones**: `mod_route` cubed
  with `amt * amt * abs(amt)`. Now `amt^3`; `matrix_test` checks it.
- Clicks from grains crossing the record seam or the loop end (fixed, above).

### Intentional sound changes vs upstream

The delay taps (above). MODAL's odd voices are mirrored L/R, because tier A
is exactly the LITE layout; it nulls in mono. Grains that used to read
silence or the previous lap near the record head are moved (seam guard).
Loop players: one shared player per bank on FULL too.

## SuperCollider gotchas hit on this branch

- **Yielding inside a nested function in a Routine** (e.g. `0.wait` inside
  `m.do({...})`) clobbered the routine's variables after the first yield,
  even with vars at the top. `prSampleLoad` is synchronous for that reason.
- `/b_readChannel` into an existing buffer **retags its sample rate** with
  the file's. Capture buffers must stay at the server rate, hence the
  resample.
- `Buffer.loadToFloatArray` hung in the live test; use `getn`.
- `Phasor`'s first-sample trigger isn't an edge (see the delay bug), and a
  trigger takes it to `resetPos` plus one step: to start AT a sample, reset
  to one step before it.
- `SOS`, `LPF`, `HPF`, `RLPF` and `RHPF` keep a state scaled by the cutoff, so
  they thump when it moves fast, and `RLPF` with a low Q is unstable near
  19 kHz. For a cutoff that is played, use `svf` (its levels step once a block:
  blend outside it). `filter_test` measures both.
- (norns, not SC) Keys and encoders reach a script as soon as its file is read,
  seconds before the engine is up and `init` runs: `key`, `enc` and `g.key` do
  nothing until `LOOP.ready`.
- Every UGen costs per-block overhead even at kr: about 20 extra kr UGens per
  voice measurably cost ~8% of a voice node.

## Testing

Off-device stack, all in podman. Nothing needs sudo. The sandbox blocks UDP
binds, so sclang only works inside a container.

```
# one-time: build the image
cat > Containerfile <<'EOF'
FROM docker.io/library/ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    supercollider-language supercollider-server sc3-plugins-server sc3-plugins-language python3 jackd2 sox \
 && rm -rf /var/lib/apt/lists/*
ENV QT_QPA_PLATFORM=offscreen
EOF
podman build -t pappus-sc-jack .
```

Then put an `sclang` wrapper first on `PATH` (the tests call `sclang` from
PATH). It must mount the repo and `/tmp` at the same paths, and start a dummy
JACK for real-time tests:

```
#!/bin/sh
exec podman run --rm -i -e QTWEBENGINE_CHROMIUM_FLAGS=--no-sandbox \
  -e QTWEBENGINE_DISABLE_SANDBOX=1 -e PAPPUS_LITE="$PAPPUS_LITE" -e PAPPUS_NO_SOX \
  -e SC_JACK_DEFAULT_INPUTS= -e SC_JACK_DEFAULT_OUTPUTS= \
  -v "$REPO:$REPO" -v /tmp:/tmp -w "$PWD" pappus-sc-jack \
  sh -c 'jackd -r -d dummy -r 48000 -p 128 >/dev/null 2>&1 & sleep 1; exec sclang "$@"' sclang "$@"
```

The suite (from the repo root):

| test | checks |
|---|---|
| `python3 test/graph_test.py [--quick] [--lite]` | new graph vs the old single def from git (`PAPPUS_OLD_REF`, default upstream's `f95080f`: `main` is the split graph now). Deterministic paths must null (≈ −218 dB); paused = fully running. Also checks the delay against a copy with the old zero-delay tap read. |
| `python3 test/engine_live_test.py [--lite]` | the real engine class on a live scsynth beside the old one: command table identical (plus `budget`, `sampleload`, `mreverse`, `nreverse`), pause states, governor up and down, sample load (resampled length), meters, CPU. |
| `python3 test/defload.py` | every node loads in scsynth with 64 wire buffers, FULL and LITE. |
| `python3 test/click_test.py` | clicks/s with a sine input. Two extreme cases are allowed some. |
| `python3 test/reverse_test.py` | reversed grains really play backwards (chirp input). |
| `python3 test/filter_test.py` | FILTER and DJ: their curves against the analogue filter's, exact passthrough at rest, and no clicks when the knobs are thrown. |
| `python3 test/random_test.py` | RANDOM: each grain's pitch, length, moment and level, read off the output: each knob moves its own, as far as it says. |
| `python3 test/freeze_test.py` | the reverb's FREEZE holds the tail's level, SHINE up too, and lets nothing new in. |
| `python3 test/loop_test.py` | loop recording in the engine: the output nulls against itself one loop ago (length sent on time, early, late; overdubs, at -1x too), and the join doesn't click. `LOOP_DEBUG=1` says where a difference is. |
| `python3 test/tape_test.py` | TAPE: pitch at each speed, level against the dry input, no clicks at the loop point or the record head (a 3.003 s buffer leaves a seam there), and a chirp plays backwards at negative speed. |
| `python3 test/node_cost.py` | per-node CPU, relative (desktop NRT wall time). |
| `python3 test/litemode_test.py` | engine and script agree on FULL/LITE for real device-tree strings. |
| `test/achene_sim.sh` | the achene script in achene's simulator, round trip through pappus in the mock (`test/achene_bridge.lua`). Needs an achene checkout (`ACHENE=`, default `../achene`). |
| `for t in test/*_test.lua test/run_script.lua; do lua $t; done` | Lua tests; also run with `PAPPUS_LITE=1`. One at a time, or each run with its own `PAPPUS_MOCK_DATA` folder: they share the mock's. Uses `test/mock_norns.lua`. |

- The ~24 older NRT harnesses (`sos_test.py` etc.) target the pre-split single
  def. They stop with a note unless `PAPPUS_SINGLE_DEF_REF=f95080f` is set, and
  most need numpy (not installed).
- Frames: `test/render_frames.lua` writes JSON; `test/render_png.py` needs
  Pillow (use a venv).
- Gotcha: a SuperCollider syntax error makes a harness hang until its timeout.

Desktop CPU numbers are **ratios only**, never Pi 3 claims. Say so when
reporting.

## Open / next

- **Hardware validation:** sections 6-11 of `TESTING-ON-NORNS.md` pass by
  script (`python3 test/norns_check.py HOST [phase ...]`, 2026-12-23; it
  reloads pappus and mutes the DAC meanwhile). Left for the owner's ears and
  hands: the list at the end of that section in `HARDWARE-RESULTS.md`. Settled: `avgCPU` is live on
  norns, and the governor works.
- **Crackles:** not fps or REVERSE. A governed Pi 3 at full load has a few
  xruns a minute (3-5 at budget 80). Budget 70 halves them but goes to voice
  stealing for about 1 point of CPU, so the default stays 80.
- **Ladder gap (2026-12-16):** voice stealing now pauses row nodes and saves
  about 8 points a step on a full patch; patch D governs at level 7 (two
  rows a swarm stolen) at 71 %. Eight voices a swarm cost ~1.2 points more
  than the old single node. A row's cost is its two GrainBufs (stereo source,
  one per channel), Balance2 and audio-rate work. Ideas: a cheaper step before
  stealing (reverb diffusion stages, SHINE grain size), one GrainBuf per row
  when the source is mono.
- **Governor over-budget rule:** mean of the last 3 readings, or one reading
  of 95+ (`prGovOver`). It replaced acting on a single reading, which
  ratcheted levels up on knob-change spikes. Measured in `HARDWARE-RESULTS.md`.
- **Sample loading resamples with sox** in its own process (was 12.5 s of
  blocked sclang for a 60 s 44.1 kHz file on a Pi 3; now 0.3 s). The engine
  ducks the output around the buffer swap; the script no longer fades.
  `PAPPUS_NO_SOX=1` forces the sclang fallback: run `engine_live_test` both
  ways after touching `prSampleLoad`.
- **Testing over SSH:** `test/norns_bench.py HOST [phases]` drives pappus on
  the device and measures it. Keep one SSH session open while you work; the last
  logout deletes JACK's shared memory on this norns (details in
  `HARDWARE-RESULTS.md`). The matron REPL is ws 5555 (newline), sclang is
  5556 (code ends with ESC, `\x1b`); output comes back on the socket.
  **Deploy by git, not by piping files over SSH:** from this desktop, large
  SSH transfers hang (a 320 KB `cat >` stalled and left `pappus.lua` empty
  on the device), while short commands work. Push to `fork`, then on the
  device `git pull`, run through matron (`io.popen` in the REPL), and
  restart with `_norns.reset()` from the REPL (SYSTEM > RESTART). That needs
  no SSH session at all, so it can't trip the JACK problem either. A
  Lua-only change needs just `norns.script.load("code/pappus/pappus.lua")`,
  sent as a **separate** REPL call from the pull: in one chunk, the blocking
  `io.popen` backs up the old script's metro events, which then fire after
  norns has cleared the params (a flood of "invalid paramset index"). The
  REPL also runs each line as its own chunk: wrap multi-line code in one
  `do ... end` line, or `local`s are gone on the next line.
- **Feature roadmap:** `S4-FEATURES.md`, a checklist of S-4 features (from
  Torso's manual, v2.2.0) against pappus with status, Pi 3 cost, effort and a suggested order. Tick items off
  there as they land.
- Ideas not done: snapshot *blending* (forum request; upstream removed its
  parameter morph); motion recording; plain non-granular playback for
  loaded samples; pausing SHINE's PitchShift separately; screen-cost
  profiling (op counts per page).
- Offer the branch upstream once it has been hardware-tested.

## Conventions

- Commit messages: what and why, with measured numbers. End with
  `Co-Authored-By:` per the session's attribution rule. Push to `fork`, never
  to `origin`.
- Describe features on their own terms. No "like the S-4" comparisons in
  docs, commit messages, comments or code (owner, 2026-12-23). Upstream's own
  credits stay, and `S4-FEATURES.md` is the one place that compares.
- Prove sound changes with the null tests; when a change is intentional, add
  a scenario that documents it, as `graph_test` does for the delay.
- Never put a `.sc` file in the repo that isn't the engine (norns compiles
  them all). Test stubs are generated into temp dirs.
