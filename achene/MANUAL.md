# pappus on achene

_pappus, hands on._

This script turns achene into a control surface for **pappus**, the granular
norns script. Eight parameters sit under your right hand, a page at a time,
the way they do on a Torso S-4. Under your left hand are the page, both
swarms' SOS and the output level. The keys switch the modules' freezes and
bypasses, punch in effects while held, and roll dice. achene's screen shows
each value as the norns shows it, and follows changes made on the norns.

## At a glance

|            |                                                                                            |
| ---------- | ------------------------------------------------------------------------------------------ |
| Pages      | 10 pages of 8 parameters: the two swarms, RESONATOR, DELAY, COLOUR, SPACE, SIGNAL, MOD     |
| Matrix     | every modulation route on one grid; hold K15 and turn a knob to modulate it               |
| Always     | SOS 1, SOS 2 and OUT on E2–E4, whatever page is up                                         |
| Switches   | LOCK 1 and 2, RES FREEZE, DELAY HOLD, COLOUR BYPASS, LFO BYPASS, lit when on               |
| Punch-ins  | REVERSE every grain, or FREEZE everything, for as long as a key is held                    |
| Dice       | roll the page achene shows, and undo it                                                    |
| Feel       | fast turns go further, a pushed knob or SHIFT turns fine, SHIFT + push resets              |
| Feedback   | values, key lights, CPU and the governor come back from the norns as they change          |
| Connection | USB from achene to the norns; the pages live in pappus, so there's nothing to map          |

## Contents

- [Getting started](#getting-started)
- [A first session](#a-first-session)
- [The controls](#the-controls)
- [The screen](#the-screen)
- [The pages](#the-pages)
- [The keys](#the-keys)
- [Dice](#dice)
- [LITE](#lite)
- [Sharing the MIDI port with a keyboard](#sharing-the-midi-port-with-a-keyboard)
- [Settings](#settings)
- [Troubleshooting](#troubleshooting)
- [How it works](#how-it-works)

## Getting started

You need pappus from the `pi3-engine-split` branch (or later) on the norns,
and this script on achene.

1. **Put the script on achene.** The script is `achene/pappus.lua` in the
   pappus folder. Upload it with greenhouse (drag it onto the console, or use
   **upload**) and run it from the launcher. To start it every time achene
   powers up, highlight it in the launcher and turn **E2** clockwise, or type
   `first("pappus.lua")` in the greenhouse console.
2. **Connect achene to the norns** with a USB cable. The norns powers
   achene. achene's screen says **waiting for pappus** until pappus
   answers.
3. **On the norns,** start pappus. That's all: **achene control** starts on
   **auto**, so pappus finds achene on whichever MIDI slot the norns gave it,
   and lets go of it when you unplug it. Plug it in before or after starting
   pappus, either works.

achene asks for the page every two seconds until pappus answers, so the order
you start things in doesn't matter. Once pappus answers, achene shows the
first page.

The settings are in **PARAMS > EDIT > ACHENE**:

| setting        | what                                                                                  |
| -------------- | ------------------------------------------------------------------------------------- |
| achene control | **auto** (the default): on while an achene is plugged in. **on**: always, on **achene device**. **off** |
| achene device  | the MIDI slot (**SYSTEM > DEVICES > MIDI**). On auto it follows achene by itself        |
| achene channel | **16**, unless you changed `cfg.ch` in the script                                     |

auto recognises achene by the name the norns shows for it in SYSTEM > DEVICES
> MIDI, which has "achene" in it. Use **on** and set **achene device** by
hand if it doesn't find it: for example when all 16 slots were taken before
achene was plugged in. pappus remembers these three settings (they aren't
part of a pset, since they're about your setup, not a sound).

The norns also lists the script as **pappus/achene/pappus** in its script
menu. That copy is for achene: picked on the norns, it only gives a script
error.

## A first session

1. **Get sound in.** On the norns, choose an input for SOURCE on the first
   GRAINSWARM page (or load a sample). On achene, press **K1** for the swarm
   pages, then turn **E1** once to **SWARM 1 BUFFER**. **SRC** (E6) also
   picks the input.
2. **Bring the grains in.** Turn **E2**: it's SOS for swarm 1, on any page.
   A popup shows the value. At 0 you hear the input straight through.
3. **Shape the grains.** Turn **E1** back to **SWARM 1 GRAIN**. Turn **E5**
   for PITCH, **E6** for SIZE and **E8** for SPRAY. The label of the knob
   you're turning lights up.
4. **Freeze it.** Press **K5**. A popup says LOCK 1 ON and K5 lights amber.
   The buffer stops recording; the grains keep playing what's in it.
5. **Add space.** Press **K4** for SPACE. Turn **E5** (VERB) up, then **E7**
   (SHINE).
6. **Punch in.** Hold **K13**: every grain plays backwards until you let go.
7. **Roll the dice.** Press **K1** to go back to the swarm, then **K11**.
   The grain parameters move part of the way towards random values. Don't
   like it? **K12** puts them back.

## The controls

The four encoders over the screen choose the page and hold the
performance controls. The eight below play the page.

| control              | does                                                                              |
| -------------------- | --------------------------------------------------------------------------------- |
| E1                   | the page: clockwise forward, anticlockwise back                                   |
| E2                   | swarm 1's SOS, on every page                                                      |
| E3                   | swarm 2's SOS (on LITE: swarm 1's SWARM)                                          |
| E4                   | OUT, the output level                                                             |
| E5–E12               | the page's eight parameters: E5–E8 the top row, E9–E12 the bottom, as on screen   |
| E5–E12, pushed       | while held, turns are fine (a tenth of a step)                                    |
| E5–E12 + SHIFT, push | the parameter goes back to its default                                            |
| K1–K4                | go to a group of pages: see [The pages](#the-pages)                               |
| K5–K16               | switches, punch-ins, dice and SHIFT: see [The keys](#the-keys)                    |
| E1 + E8, held 1 s    | leave the script, back to achene's launcher                                       |

**Acceleration.** Turn quickly and a value moves further, up to eight steps
a detent. Turn slowly and each detent is one step. A pause or a turn back
starts slow again. Choices (MODEL, SRC, ...), switches and counts (VOICES)
always move one step a detent, so a fast turn can't skip past what you
wanted. Fine turns (a pushed knob, or SHIFT) are never accelerated. To turn
acceleration off, see [Settings](#settings).

**Steps** are pappus's own: a turn on achene moves a parameter exactly as
the same turn of a norns encoder does. A value changed on the norns stays
where it is until you turn it from achene; nothing jumps.

## The screen

![the SWARM 1 GRAIN page](images/page.png)

- **The top line** has the page's name, its number (2/10), the norns' CPU
  load and, when pappus's CPU governor is holding back, its step (G2). See
  "performance" in pappus's README for the governor.
- **The grid** matches the encoders: four columns, two rows, E5 at the top
  left and E12 at the bottom right. Each cell shows the parameter's name, its
  value as the norns writes it, and a bar. A bar for a bipolar parameter
  (PITCH, SHAPE, TILT) starts from a mark in the middle. A switch is a small
  box, filled when it's on, and a choice has no bar.
- **The name lights up** for a moment on the cell you're turning.
- **A popup** shows what E2–E4 or a key just did, for a second.

![E2 turned: the popup](images/popup.png) ![K5 pressed: LOCK 1 ON](images/lock.png)

A value too wide for its cell loses its unit first: "0.25 beats" shows as
0.25.

## The pages

E1 steps through every page. K1–K4 jump to a group of pages: the first press
goes to the group's first page, and each press after that goes to the next
page in the group. The key of the group you're in is lit in its colour.

| key | group                  | colour  |
| --- | ---------------------- | ------- |
| K1  | the swarms (2 or 4 pages) | green   |
| K2  | RESONATOR              | cyan    |
| K3  | DELAY, COLOUR          | blue    |
| K4  | SPACE, MOD MATRIX, SIGNAL, MOD | magenta |

The pages group pappus's parameters a little differently from the norns'
own pages, so each fits on eight knobs. Where a name differs from the norns,
the norns' is in brackets. On the norns, some cells have a second parameter
on E3 or a mode; achene has the main ones, and the rest stay on the norns.

### SWARM 1 GRAIN

| knob | name  | what it does                                                                     |
| ---- | ----- | -------------------------------------------------------------------------------- |
| E5   | PITCH | the grains' pitch, ±24 semitones                                                 |
| E6   | SIZE  | grain length, in beats                                                           |
| E7   | RATE  | how often grains start: a division of the beat, or FREE                          |
| E8   | SPRAY | how far each grain's start is scattered                                          |
| E9   | SLIDE | how the grains travel through the buffer (its mode stays on the norns)           |
| E10  | SHAPE | the grain's envelope, from one extreme to the other                              |
| E11  | REV   | REVERSE: the chance that a grain plays backwards                                 |
| E12  | SWARM | two detuned, spread duplicates of every grain, faded in                          |

### SWARM 1 BUFFER

| knob | name   | what it does                                                                          |
| ---- | ------ | ------------------------------------------------------------------------------------- |
| E5   | SOS    | sound on sound: 0 records over, the middle layers new on old, the top freezes          |
| E6   | SRC    | what the swarm records: OFF, STEREO, MONO L, MONO R, or FILE (plays a loaded file; pick it on the norns) |
| E7   | BUFFR  | the buffer's length, 2–60 s                                                           |
| E8   | WIN.ST | where the grains' window starts in the buffer                                          |
| E9   | WIN.EN | where it ends                                                                          |
| E10  | VOICES | how many voices play at once (1–8)                                                    |
| E11  | MODE   | GRAINS, or TAPE: the buffer played straight, as a loop (see below)                    |
| E12  | TILT   | a tilt EQ before the buffer: it shapes what's recorded                                 |

V.SPRD, how far apart the voices sit on the scale, is on the norns'
GRAINSWARM page.

### SWARM 1 TAPE

While swarm 1's MODE is TAPE, its GRAIN page is this one instead, under
this name:

| knob | name   | what it does                                                                          |
| ---- | ------ | ------------------------------------------------------------------------------------- |
| E5   | SPEED  | varispeed, −3× to +3×: pitch follows speed, negative plays backwards                   |
| E6   | PITCH  | SPEED in semitones, ±24 (+12 doubles it)                                              |
| E7   | SYNC   | FREE, or 1/4 to 16 bars: the speed that makes one pass of the loop last that long      |
| E8   | XFADE  | the crossfade at the loop point, 1 ms to 0.5 s                                        |
| E9   | SOS    | as on SWARM 1 BUFFER                                                                  |
| E10  | WIN.ST | where the loop starts in the buffer                                                   |
| E11  | WIN.EN | where it ends                                                                         |
| E12  | MODE   | back to GRAINS                                                                        |

### SWARM 2 GRAIN, SWARM 2 TAPE and SWARM 2 BUFFER

The same for swarm 2. RATE has one more choice, LINK, which follows swarm
1's rate. These two pages aren't there on [LITE](#lite).

### RESONATOR

| knob | name   | what it does                                                                    |
| ---- | ------ | ------------------------------------------------------------------------------- |
| E5   | FREQ   | the resonator's pitch, ±48 semitones                                            |
| E6   | STRUCT | the partials: harmonic at 0, stretched towards bell above, gong below           |
| E7   | BRIGHT | brightness                                                                      |
| E8   | DAMP   | ring time: short colours what goes through, long keeps ringing                  |
| E9   | POS    | (POSN) where the resonator is struck: the middle is hollow, the edge full       |
| E10  | MODEL  | MODAL or STRING                                                                 |
| E11  | GRAIN  | grit that rides on how loud the grains are                                      |
| E12  | WET    | how much of the resonator you hear                                              |

How much of each swarm goes into the resonator is on [SIGNAL](#signal).

### DELAY

| knob | name   | what it does                                                                    |
| ---- | ------ | ------------------------------------------------------------------------------- |
| E5   | TIME   | (RATE) the delay's rate: 50 is the grains' own, below divides, above multiplies |
| E6   | FDBK   | (FEEDBK) feedback                                                               |
| E7   | SPREAD | how the taps spread                                                             |
| E8   | EUCLID | how many of the taps play, in a euclidean pattern                               |
| E9   | STEPS  | the pattern's length: 16, 12, 9 or 7                                            |
| E10  | TILT   | a tilt EQ on the delay                                                          |
| E11  | DIFF   | (DIFFUS) diffusion: the taps smear into a wash                                  |
| E12  | WET    | how much of the delay you hear                                                  |

The taps' pitch spread (SPREAD's mode on the norns) is on [MOD](#mod).

### COLOUR

| knob | name   | what it does                                                                   |
| ---- | ------ | ------------------------------------------------------------------------------ |
| E5   | DRIVE  | saturation                                                                     |
| E6   | CRUSH  | bit and sample-rate reduction                                                  |
| E7   | C.MODE | what CRUSH does: BIT CRUSH, REDUX or both                                      |
| E8   | LOSS   | a lossy codec breaking down: swirling holes, then the bandwidth collapses     |
| E9   | NOISE  | added noise                                                                    |
| E10  | N.TYPE | WHITE, PINK or DUST                                                            |
| E11  | N.TONE | the noise's tone                                                               |
| E12  | WOW    | tape drift: subtle for most of the knob, seasick at the top                    |

**K9** bypasses the whole COLOUR stage.

### SPACE

| knob | name  | what it does                                                                  |
| ---- | ----- | ----------------------------------------------------------------------------- |
| E5   | VERB  | reverb amount                                                                 |
| E6   | TIME  | reverb size and decay together; the top of its travel freezes the tail        |
| E7   | SHINE | shimmer: part of the tail is pitched up and fed back in                       |
| E8   | S.INT | the interval SHINE climbs by: OCT, 5TH or SCALE                               |
| E9   | COMP  | the master compressor                                                         |
| E10  | LIMIT | the limiter's ceiling                                                         |
| E11  | OUT   | (LEVEL) the output level, also on E4                                          |
| E12  | DICE  | how far a dice roll moves each parameter: see [Dice](#dice)                   |

### MOD MATRIX

![MOD MATRIX: LFO 1 on G1.PITCH, ENV negative on G1.SLIDE.M](images/matrix.png)

The same grid as the norns' MOD MATRIX page, and the same cursor: the eight
LFOs and the envelope follower (E) across the top, the destinations in use
down the side, five rows at a time. Each crossing with a route has a square
as big as its amount: filled when positive, an outline when negative. A dot
is a crossing with no route.

| knob | what it does                                                                        |
| ---- | ----------------------------------------------------------------------------------- |
| E5   | the row                                                                             |
| E6   | the column: the names, then LFO 1–8 and E                                           |
| E7   | on a crossing, the amount (a crossing with no route gets one); on a name, the destination |
| E8   | the row's destination, wherever the cursor is; every route on the row moves with it. On **+ ADD**, a destination for a new row |

**SHIFT + push E7** removes the route under the cursor, and **SHIFT + push
E8** the whole row. Each source has two routes: a third says L3 FULL.

**K15 is LEARN.** Hold it and turn any knob, on any page (E2–E4 too): that
parameter becomes a destination of the source last picked on MOD MATRIX, at
an amount of 0.25, and the knob's value doesn't move. A popup says what was
learnt (L1 > F.WET). K15 is magenta while LEARN is armed; let it go without
turning and nothing changes.

### SIGNAL

How much of each swarm goes into each module (the DRY IN cells on the
norns' module pages, and SIGNAL's own). Setting one to 0 makes that swarm
skip the module.

| knob | name  | what it does                                                 |
| ---- | ----- | ------------------------------------------------------------ |
| E5   | RES 1 | swarm 1 into the RESONATOR (it goes past 100 %, to drive it) |
| E6   | RES 2 | swarm 2 into the RESONATOR                                   |
| E7   | DLY 1 | swarm 1 into the DELAY                                       |
| E8   | DLY 2 | swarm 2 into the DELAY                                       |
| E9   | COL 1 | swarm 1 into COLOUR                                          |
| E10  | COL 2 | swarm 2 into COLOUR                                          |
| E11  | DIR 1 | swarm 1 straight to the output                               |
| E12  | DIR 2 | swarm 2 straight to the output                               |

### MOD

| knob | name   | what it does                                                                       |
| ---- | ------ | ---------------------------------------------------------------------------------- |
| E5   | ATK    | the envelope follower's attack                                                     |
| E6   | REL    | its release                                                                        |
| E7   | SRC    | what it follows: OUT, GS1, GS2, IN L+R, LEFT or RIGHT                              |
| E8   | SENS   | its sensitivity                                                                    |
| E9   | HOLD   | LFO HOLD: the LFOs stop where they are                                             |
| E10  | BYPASS | LFO BYPASS: modulation off (also on K10)                                           |
| E11  | BUDGET | pappus's CPU budget: OFF, 90, 80, 70 or 60 %                                       |
| E12  | P.SPRD | the delay taps' pitch spread: OFF, OCT, OCT+5TH or SCALE                           |

Where the envelope and the LFOs go (their destinations and amounts) is set
on [MOD MATRIX](#mod-matrix), or on the norns' MODNI pages.

## The keys

The keys under the screen go to a group of pages (see
[The pages](#the-pages)). The others:

| key | name          | press                                                         | lit                |
| --- | ------------- | ------------------------------------------------------------- | ------------------ |
| K5  | LOCK 1        | swarm 1's buffer stops recording, on or off                   | amber when on      |
| K6  | LOCK 2        | the same for swarm 2 (nothing on LITE)                        | amber when on      |
| K7  | RES FREEZE    | the resonator holds what it's ringing                         | cyan when on       |
| K8  | DELAY HOLD    | the delay holds what's in it                                  | blue when on       |
| K9  | COLOUR BYPASS | COLOUR is taken out of the chain                              | red when on        |
| K10 | LFO BYPASS    | modulation off                                                | magenta when on    |
| K11 | DICE          | roll the page achene shows                                    | dim                |
| K12 | UNDO          | put the last roll back                                        | white when it can  |
| K13 | REVERSE ALL   | **while held**: every grain of both swarms plays backwards     | red while held     |
| K14 | FREEZE ALL    | **while held**: both buffers locked and the delay held        | cyan while held    |
| K15 | LEARN         | **while held**: the next knob turned is modulated (see [MOD MATRIX](#mod-matrix)) | magenta while armed |
| K16 | SHIFT         | **while held**: turns are fine, and a push resets             | white while held   |

The switches (K5–K10) are the same ones as on the norns, so a switch you
flip on the norns lights on achene too. Each press says what it did in a
popup: LOCK 1 ON, DELAY HOLD OFF.

**Punch-ins** (K13, K14) put everything back as it was when you let go:
REVERSE goes back to where it was on each swarm, and a swarm you'd locked
yourself stays locked. If pappus stops while you're holding one, it puts
things back too.

## Dice

**K11** rolls the parameters of the page achene shows. Each one moves part
of the way from where it is towards a random value. How far is **DICE** on
the SPACE page (the norns' **dice amount**, 30 % at first). Choices switch
only now and then. A small amount gives a variation on the patch; rolling
again walks further from it.

**K12** undoes the last roll, and lights white while there's one to undo.

A roll never touches BUFFR, SRC, OUT, the limiter, the switches, LFO HOLD,
LFO BYPASS, the CPU budget or DICE itself, even on a page that shows them.

This is the same dice as the norns' (hold K1, press K3), but it rolls
achene's page rather than the norns', and each has its own undo.

## LITE

On the LITE engine, pappus has one swarm. achene has 8 pages (no SWARM 2
pages), **E3** is swarm 1's SWARM instead of swarm 2's SOS, and **K6**
does nothing. Everything else is the same.

## Sharing the MIDI port with a keyboard

achene can use the same norns MIDI slot as a keyboard that plays pappus's
voices (PARAMS > MIDI > device). pappus reads achene's CCs on achene's
channel as achene's; notes, on any channel, still play the voices. A
keyboard that sends CCs on achene's channel (16) would turn achene's knobs,
so keep its knobs on another channel.

## Settings

At the top of the script, in the `cfg` table, or from the greenhouse console
while it runs (for example `cfg.accel = false`):

| setting | default | what                                                                    |
| ------- | ------- | ----------------------------------------------------------------------- |
| `ch`    | 16      | the MIDI channel; set the norns' **achene channel** to match            |
| `accel` | true    | fast turns move values further; false: always a step a detent           |

## Troubleshooting

**achene says "pappus stopped" or "pappus not answering".**
"Stopped": the pappus script was closed on the norns (or another script
loaded). "Not answering": achene hasn't heard from pappus for a few
seconds, because the norns is off, unplugged or busy (loading a big
sample, say). Its keys go dark. It keeps asking, and the page comes back
on its own as soon as pappus answers again.

**achene stays on "waiting for pappus".**
Check that pappus is running and that **achene control** is auto or on.
On auto, check that SYSTEM > DEVICES > MIDI lists achene in one of its slots.
On on, check that **achene device** is that slot.
Check that **achene channel** matches `cfg.ch`.

**The screen shows a page, but turning does nothing.**
The channel doesn't match: achene hears pappus, but pappus doesn't read
achene's channel. Set **achene channel** to `cfg.ch`.

**A keyboard's knobs change pages or parameters.**
It shares achene's slot and sends CCs on achene's channel. See
[Sharing the MIDI port](#sharing-the-midi-port-with-a-keyboard).

**A key doesn't light or does nothing.**
K6 does nothing on LITE. K15 does nothing until a knob is turned while it's
held.

**The values on screen look stale after reloading pappus.**
pappus sends the page again as it starts. If it doesn't, turn E1 or press
K1 to ask for a page again.

## How it works

pappus holds the pages, not achene. achene sends its knobs and keys to the
norns as MIDI CCs. A turn is sent as how far it went, not as a value, so
pappus moves the parameter by its own steps. pappus sends back, as SysEx,
what to draw: each slot's name, its value as the norns writes it, and where
its bar is. It sends only what changes, up to 25 times a second. So when
pappus changes, achene's script doesn't need to.

Left alone, this costs pappus about 0.1 ms every 25th of a second on a
Raspberry Pi 3 norns: about 0.3 % of one core. The details of the protocol
are at the top of `lib/achene.lua` in pappus.
