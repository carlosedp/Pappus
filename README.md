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

Designed by Michael Manning. Inspired by Torso S-4.

Heavy LLM usage disclaimer. 100% Claude code.

---

## what's new in this fork

This is [carlosedp/Pappus](https://github.com/carlosedp/Pappus), a fork of
[FoundSoundsMM/pappus](https://github.com/FoundSoundsMM/pappus). Its first aim
was to run the full instrument on a factory norns (Raspberry Pi 3). There,
upstream's FULL mode used 90–100% CPU and needed the smaller LITE. Later work
added more ways to play it. Everything below was tested on a Pi 3 norns,
except the newest features. Those are snapshot launch, the macros, achene's status line and moving lights, and the norns' marks and
values. The numbers are in `HARDWARE-RESULTS.md`.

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

- **[TAPE](#tape)**: either swarm can play its buffer straight, as a loop,
  instead of as grains. It has varispeed from −3× to 3×, PITCH, SYNC to the
  tempo and a crossfaded loop point.
- **Sound files**: SOURCE **FILE** with K3 opens norns' file browser, and the
  swarm plays the file without ever recording over it. Files at other sample
  rates are resampled on load (see
  [getting sound in](#getting-sound-in)).
- **[FILTER](#filter)**: a page after RESONATOR, with one filter that morphs
  from lowpass through bandpass to highpass. **DJ**, on SPACE, is one knob over
  the whole mix: left takes the highs away, right the lows.
- **[RANDOM](#random)**: a page for each swarm that gives every grain a pitch,
  size, timing and level of its own. Pitches stay in the scale and grains stay
  in time.
- **[REVERSE](#grain-direction)**: the chance that each grain plays
  backwards.
- **[MOD MATRIX](#mod-matrix)**: every LFO and envelope route on one grid
  page, with LEARN (arm a source, turn any control).
- **Page picker**: hold K1 and turn E1 to see every page on one screen, the LFOs
  too. E2 goes a row at a time. Let go of K1 to open the page, or press K2 or K3
  to stay where you were. Each swarm opens on the page you last used.
- **[DICE](#dice)**: hold K1 and press K3 to roll the page, or K2 to undo.
- **[Macros](#macros)**: eight knobs and four buttons on a PERFORM page, each
  moving as many parameters as you like, on top of their settings.
- **[Loop recording](#recording-a-loop)**: REC starts a loop, REC again closes
  it at exactly that length, then the same key overdubs. It starts at once, or
  on the beat or bar, from the norns, achene or a footswitch.
- **[Snapshots](#snapshots)** can come in quickly or on the next bar, have
  names, and answer to MIDI Program Change.
- **[achene](#achene)** controller support: a key for each module, pages of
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

To install this fork, connect to the norns over SSH (`ssh we@norns.local`) and
clone it into the usual `pappus` folder. Don't use maiden's `;install`: it
would name the folder `Pappus`, after the repo, with its own data folder.

```
cd ~/dust/code
git clone https://github.com/carlosedp/Pappus.git pappus
```

Then SYSTEM > RESTART: the engine is compiled at startup. To update later,
run `git pull` in that folder and restart.

Upstream:

```
;install https://github.com/FoundSoundsMM/pappus
```

## getting sound in

Each GRAINSWARM records from the input, or plays a sound file.

- **Recording:** SOURCE starts at OFF. Turn E1 back past the first cell until
  the waveform is highlighted. Then turn E2 to pick STEREO, MONO L or MONO R.
  At SOS 0 you hear the input unchanged, and the waveform band says so. Raise
  **SOS** to bring the grains in. Long-press K3 to lock the buffer.
- **A sound file:** with the waveform highlighted, turn E2 to **FILE** (the
  last SOURCE) and press **K3**. norns' file browser opens on `dust/audio`
  (PARAMS > GRAINSWARM > **1 sample** does the same). Pick a WAV, AIFF or
  FLAC. SOURCE stays on FILE, which records nothing, so the file is never
  recorded over. The swarm plays it whatever SOS and LOCK are. BUFFR becomes
  the file's length (0.5–60 s).

  A file at another sample rate is resampled to the engine's rate when it
  loads. `sox`, which a norns has, does this, so the knobs stay live. A 60 s
  file takes a moment to load, and the old sound plays until then. Switch
  SOURCE to an input to record over the file. A pset remembers which file it
  was. A snapshot carries its own audio instead. To hear the file as it is
  rather than as grains, switch the swarm to TAPE (below).

## tape

Each GRAINSWARM plays its buffer as grains or as **TAPE**: straight, as a
loop, the way a tape machine or a sampler would. To switch, select the
waveform (turn E1 back past the first cell) and turn **E3**. The param **1
mode** in PARAMS > GRAINSWARM does the same. On TAPE the first GRAINSWARM page
holds the tape's controls (the second page, BUFFR and the rest, stays as it
is):

| cell           | does                                                                                                                                                                                                                   |
| -------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| SPEED          | varispeed, −3× to +3×: pitch follows speed, negative plays backwards                                                                                                                                                   |
| PITCH          | SPEED in semitones, ±24: on tape they're the same thing, so +12 doubles the speed. The knob to tune a loop with                                                                                                        |
| SYNC           | FREE, or a length (1/4 to 16 bars). With a length, the speed is set so one pass of the loop lasts that long at the current tempo. SPEED then only gives the direction. PITCH still transposes, so octaves stay in sync |
| XFADE          | the crossfade at the loop point, 1 ms to 0.5 s: short keeps a beat tight, long smooths a loop whose ends don't meet                                                                                                    |
| SOS            | as on the grains' page                                                                                                                                                                                                 |
| WIN.ST, WIN.EN | the loop's start and end in the buffer                                                                                                                                                                                 |
| MODE           | back to GRAINS                                                                                                                                                                                                         |

The loop point is crossfaded, so any start and end loop without a click. The
waveform shows the tape's playhead (the bright line) and a TAPE tag. Like the
grains, the tape fades in with SOS (or LOCK, or SOURCE FILE), so a loaded
sample plays as soon as MODE is TAPE. When the buffer is unlocked and SOURCE
is on an input, it keeps recording under the tape. At 1× the tape plays the
input back a loop later. At other speeds the tape is ducked for a moment where
it crosses the record head, so it doesn't click there. SPEED can be an LFO
destination (G1.SPEED, G2.SPEED). A swarm on TAPE pauses its grain voices, so
it costs less than its grains do.

### recording a loop

Each GRAINSWARM can record a loop into its buffer the way a looper pedal does.
Put the swarm on TAPE and select the waveform. Then, with **K1 held**:

| press    | does                                                             |
| -------- | ---------------------------------------------------------------- |
| K3       | **REC**: starts now, over what was in the buffer                 |
| K3 again | closes the loop, which plays at once                             |
| K3 again | **OVERDUB** on, and off with the next press                      |
| K2       | **CLEAR**: the loop goes, and the swarm records as it did before |

The hint in the waveform says what K3 does next. The first pass can be up to a
minute long (it closes by itself there) and at least half a second. If SOURCE
was OFF or FILE, the last input you used comes back (STEREO if there was none).

- **PARAMS > LOOP RECORDING > rec starts and ends**: AT ONCE, ON THE BEAT or
  ON THE BAR (four beats). With the last two, REC waits for the next beat or
  bar, and the loop is a whole number of them. If you press a little early or
  a little late, the result is the same.
- **1 / 2 overdub keeps**: how much of the old layers each pass leaves, all of
  them at first. Lower, and they fade as you add.
- **1 / 2 rec / overdub** and **clear loop** do what the keys do and can be MIDI
  mapped (PARAMS > MAP), for a footswitch.

You keep hearing the input while the loop plays. What you overdub lands where
you heard it, forwards or backwards (SPEED −1). It only works at 1×: at other
speeds the key says so.

A finished loop has LOCK on, MODE at TAPE and BUFFR at its length. So
everything else works on it: SPEED, SYNC and the window. Turn MODE back to
GRAINS to granulate it. Snapshots keep it. Its two ends are joined in the
recording, so XFADE does nothing while the whole loop plays.

If you turn LOCK off or turn BUFFR, the loop becomes an ordinary buffer again.
With LOCK off, SOURCE records over it. SYNC is FREE after REC. Set it to the
loop's length to make it follow the tempo. There is no undo for an overdub, so
save a snapshot before it.

## grain direction

**REVERSE** is E3 on GRAINSWARM's SHAPE cell: the chance, 0–100 %, that each
grain plays backwards. A reversed grain covers the same stretch of buffer a
forward one would, read from the end. So a higher REVERSE turns the cloud
around without moving it. It is modulatable like any other E3 control.

## random

**RANDOM** is the third page of each GRAINSWARM. Its top row says how much each
grain may differ from the others:

- **PITCH**: up or down by as many as 24 semitones, always to a note of the
  scale. OFF at 0.
- **SIZE**: shorter than SIZE, down to an eighth of it at 100 %. Never longer.
- **TIMING**: later than its step, by almost a whole step at 100 %. The next
  step is still on time, so the cloud loosens but keeps the tempo.
- **LEVEL**: quieter, by up to 18 dB at 100 %.

Every voice draws its own values for every grain. The bottom row has the
controls these work with: SPRAY, REV, SWARM and RATE. All of them can be
modulated or mapped to a macro (G1.R.PITCH and so on), and dice rolls the page.
They act on grains, so they do nothing in TAPE mode.

## filter

**FILTER** sits between the resonator and the delay, and does nothing until
WET is up.

- **CUTOFF** (20 Hz to 18 kHz) and **RES**.
- **MORPH** goes from lowpass (LP) through bandpass (BP) to highpass (HP).
  Everywhere in between is a filter too.
- **SPREAD** moves the two sides' cutoffs apart, an octave each way at the top.
- **SLOPE**: 12 or 24 dB an octave.

The curve on the page is the filter as it is now, modulation included, and it
fills with what comes out. The dot is the cutoff, and RES lifts it. With WET
below full, the filter's whole shape is there as a faint line, so you can set it
before you bring it in.

**DJ**, the last cell on SPACE, filters everything that comes out, the reverb's
tail too. To the left of the middle a lowpass closes (down to 90 Hz), to the
right a highpass opens (up to 7 kHz). In the middle it is off. Turn it
quickly and it goes further, on both devices. Dice leaves it alone.

Both can be modulated or mapped to a macro (FL.CUTOFF and so on, S.DJ).

## mod matrix

Each of the eight LFOs has its own page, and so has the envelope follower
(ENV). K2 + K3 goes down to them and back up. The top row is what the source
does: RATE, SHAPE, PHASE and MACH for an LFO. PHASE does nothing on STEP and
GLIDE, and MACH does nothing on the other shapes, so the one that does nothing
is dim. The bottom row is its **four destinations**: E2 sets the amount and E3
picks what it moves. A cell is named after what it moves.

**MOD MATRIX**, the page just before SIGNAL, shows every modulation route on
one grid. The eight LFOs and the envelope follower are across the top, and the
destinations in use are down the side. There is a square at each crossing. A
brighter square is a bigger amount. A negative amount is an outline with a bar
through it. Squares pulse with their source.

- **E1** moves between rows, **E2** between columns (the first column is the
  destination's name).
- **E3 on a crossing** sets the amount. A crossing with no route takes the
  source's free slot. Each source has four, and the header says `L3 FULL`
  when all of them are used.
- **E3 on a name** changes the destination, and every route on that row
  moves with it. On **+ ADD** it picks a destination for a new row, which
  goes to the bottom. Destinations that already have a row are skipped.
  Moving E1 onto + ADD puts the cursor on its name, ready for E3.
- **K2 + K3** opens the page of the LFO or ENV the cursor is on, and goes back.
- **Long K2** removes the route under the cursor, or on a name the whole row.
- **Long K3 on a source** arms LEARN (`L3 LEARN` in the header). The next
  control you turn, on any page, becomes that source's destination, at an
  amount of 0.5. Long K3 again cancels it.

The page edits the same routing params as the LFO and ENV pages, so psets, snapshots
and those pages all agree with it. Amounts are gentle near the middle: 0.5
moves a parameter through an eighth of its range. A negative amount pulls the
other way, so ENV can duck. achene has the same grid (E5 row, E6 column, E7
amount, E8 destination). There you can also hold MOD and turn any knob to
modulate it.

## dice

**Hold K1, press K3** to roll the page you are on. Every control moves part of
the way from where it is towards a random value, and modes switch now and
then. **dice amount** sets how far (PARAMS > PERFORMANCE, default 30 %). So a
roll is a variation on the patch, and rolling again walks further. **Hold K1,
press K2** to undo the last roll. The header says DICE or UNDO.

A tap on K1 still opens the menu: norns only passes K1 to a script once it
has been held. Dice never touches output level, limiter, DIM, BUFFR, SOURCE,
LOCK, HOLD, FREEZE, BYPASS, the sample files, or any modulation routing.
PARAMS > PERFORMANCE also has **dice page** and **undo dice**.

## macros

**PERFORM**, the page after SIGNAL, has eight macros. Each moves any number of
parameters, each by its own amount, on top of where they're set. At 0 a macro
does nothing, and the parameters' own knobs never move. They come mapped to a
first set (SIZE, SCATTR, SWARM, RING, DIRT, ECHO, SPACE, WOW). The page lists
what the selected one moves.

- **Hold K3** to map the selected macro. Then turn any control on any page: how
  far you turn is how far the macro takes it at 100 %. **Hold K3** again when
  done.
- While mapping, **hold K2** to take the selected control off the macro, or on
  PERFORM to clear it.
- An LFO or the envelope can modulate a macro (MACRO 1–8 are destinations).
- Four **buttons** work the same way, all the way in while held. They start as
  REV, FREEZE, HOLD and CLEAN. E1 reaches them after the eight knobs: E2
  right holds one in, left lets it go, and K3 maps it like the others. On
  achene they are K1–K4.

PARAMS > MACROS has all twelve, to put on a MIDI controller with PMAP, and
their names. Snapshots leave macros alone. The mappings are remembered, and
saved with psets.

## snapshots

The SNAPSHOTS page (after PERFORM) and a grid hold 120 slots, each with every
setting, both chords and the sound in both buffers. K2 held loads the slot
under the cursor, K3 held saves, both held clear it. On a grid a press loads.
Hold column 16's top half to save, its bottom half to clear.

**LAUNCH** is how a slot comes in. Hold K1 and press K2 to change it, or use
PARAMS > SNAPSHOTS > launch:

| LAUNCH   |                                                                                                                                                                                          |
| -------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| FADE     | a second out, everything changes, a second back in                                                                                                                                       |
| QUICK    | the same with a gap of about a quarter of a second                                                                                                                                       |
| NEXT BAR | waits, and comes in on the next bar (four beats), with the grain clocks lined up to it. The slot blinks meanwhile. Load another slot to replace it, or load the same one again to cancel |

Hold K1 and press K3 to give the slot a **name** (12 letters), shown at the top
of the page. It stays when you save over the slot, and goes when you clear it.

**Program Change**: set PARAMS > MIDI > program change to _snapshots_. Then
programs 1–120 load slots 1–120 the way LAUNCH says, on the MIDI port and
channel set there. (Gear that counts programs from 0 sends 0 for slot 1.)
Empty slots are ignored. It's off by default, and works with notes off too.

## achene

[achene](https://vfmod.com/achene) is a MIDI controller with twelve push
encoders, sixteen lit keys and a screen, run by Lua scripts. With its pappus
script, it controls pappus directly. Its eight lower encoders have eight
parameters a page. Its screen shows their names and values as the norns does.

1. Copy `achene/lib/pappus.lua` to achene (greenhouse: drag it onto the
   console) and run it. It says "waiting for pappus", and "pappus stopped"
   or "not answering" later if pappus closes or the norns goes away.
2. Connect achene to the norns by USB. pappus finds it on its own: PARAMS >
   ACHENE > **achene control** starts on **auto**, which takes whichever MIDI
   port achene is in while it's plugged in. **on** with **achene device** sets
   the port by hand. **achene channel** is 16. pappus remembers these.

The full manual is [achene/MANUAL.md](achene/MANUAL.md).

| control             | does                                                                                                                                                                                                                                   |
| ------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| E1                  | page                                                                                                                                                                                                                                   |
| E2, E3, E4          | SOS 1, SOS 2 (LITE: SWARM), LEVEL, on any page (three small bars in the top line)                                                                                                                                                      |
| E5–E12              | the page's eight parameters. Push and turn for the second value (a mode, a scale), or for fine steps where there is none. A fast turn goes further (up to 8 steps a detent). Choices and counts always go one at a time                |
| K1–K4               | the page's actions, named along the bottom of achene's screen. On a swarm: REC, TAPE, REV and LOCK. Elsewhere: FREEZE, HOLD, BYP and so on. REC starts the loop, again closes it, then overdubs. Hold it to clear                      |
| K5, K6, K7, K8, K13 | the modules: MATERIAL, GRAIN, RESONATOR (and FILTER), COLOUR, SPACE (DELAY first). Again: the module's next page                                                                                                                       |
| K9                  | swarm 1 or 2                                                                                                                                                                                                                           |
| K10                 | PERFORM: the eight macros, and four buttons on K1–K4. Hold it and turn a knob on any page to map it to the macro picked                                                                                                                |
| K11, K12            | SNAPSHOTS, SIGNAL                                                                                                                                                                                                                      |
| K14                 | TEMP: hold it, change anything, release it and it all goes back. Two taps latch it                                                                                                                                                     |
| K15                 | MOD: hold it and turn a knob to modulate that knob. How far you turn is the depth (1 % a detent, more when turned fast). Push the knob to remove the modulation. K1/K2 pick the source. A tap opens MOD MATRIX, then the source's page |
| K16                 | SHIFT: turns are fine, a push resets, and K1–K4 are DICE, UNDO, REVERSE ALL and FREEZE ALL on every page                                                                                                                               |

achene's top line also shows whether each swarm is recording, held, playing a
file or has no input. K9 blinks on the beat, K5 glows with the input level
(red: clipping), and K15 swings with the modulation source.

The two show the same page. Turn the page on one and the other follows. The
norns' cursor goes to the knob you turn on achene. PARAMS > ACHENE > **pages
follow** makes it one way only, or turns it off.

The pages live in pappus (`lib/achene.lua`), not on achene: achene sends its
knobs and keys as CCs, pappus sends back what to draw as SysEx. The protocol
is described at the top of `lib/achene.lua`. achene can share the MIDI notes
port: its channel is never read as notes.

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
  screen's rate has visible steps. Each update advances eight LFOs, adds up to 36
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
from git, `main` by default (`PAPPUS_OLD_REF` changes it). Two differences are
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
