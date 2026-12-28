# pappus on achene

_pappus, hands on._

This script turns achene into a control surface for **pappus**, the granular norns script. Eight
parameters are under your right hand, a page at a time, with a row of five keys below them for the
modules. The four keys under the screen do what the screen says. Hold MOD and turn a knob to
modulate it. achene's screen shows each value as the norns shows it, and the norns shows the
picture that goes with it.

## At a glance

|            |                                                                                   |
| ---------- | --------------------------------------------------------------------------------- |
| Modules    | MATERIAL, GRAIN, RESONATOR, COLOUR and SPACE, a key each                          |
| Actions    | K1–K4 change with the page, and are named along the bottom of the screen          |
| Always     | SOS 1, SOS 2 and LEVEL on E2–E4, whatever page is up                                |
| Modulation | hold MOD and turn a knob: how far you turn is how deep it goes                    |
| TEMP       | hold it, change anything, let go: everything is back as it was                    |
| Performing | eight macros and four punch-in buttons, snapshots, dice with undo                 |
| Feel       | fast turns go further, a pushed knob turns its second value, SHIFT turns fine     |
| Feedback   | values, live modulation, key lights, CPU and the governor come back from the norns |
| Connection | USB from achene to the norns. The pages are in pappus, so there's nothing to map |

## Contents

- [Getting started](#getting-started)
- [A first session](#a-first-session)
- [The controls](#the-controls)
- [The screen](#the-screen)
- [The pages](#the-pages)
- [K1–K4: the page's actions](#k1k4-the-pages-actions)
- [Modulation](#modulation)
- [Macros](#macros)
- [TEMP](#temp)
- [Loops](#loops)
- [Snapshots](#snapshots)
- [Dice](#dice)
- [LITE](#lite)
- [Sharing the MIDI port with a keyboard](#sharing-the-midi-port-with-a-keyboard)
- [Settings](#settings)
- [Troubleshooting](#troubleshooting)
- [How it works](#how-it-works)

## Getting started

You need pappus from `github.com/carlosedp/Pappus` (`main`) on the norns,
and this script on achene.

1. **Put the script on achene.** The script is `achene/lib/pappus.lua` in the
   pappus folder. Upload it with greenhouse (drag it onto the console, or use
   **upload**) and run it from the launcher. To start it every time achene
   powers up, highlight it in the launcher and turn **E2** clockwise, or type
   `first("pappus.lua")` in the greenhouse console.
2. **Connect achene to the norns** with a USB cable. The norns powers
   achene. achene's screen says **waiting for pappus** until pappus
   answers.
3. **On the norns,** start pappus. **achene control** starts on **auto**, so pappus finds achene
   on whichever MIDI slot the norns gave it. pappus releases it when you unplug it. You can plug
   achene in before or after you start pappus.

achene asks for the page every two seconds until pappus answers, so the order
you start things in doesn't matter. Once pappus answers, achene shows the
first page.

The settings are in **PARAMS > EDIT > ACHENE**:

| setting        | what                                                                                  |
| -------------- | ------------------------------------------------------------------------------------- |
| achene control | **auto** (the default): on while an achene is plugged in. **on**: always, on **achene device**. **off** |
| achene device  | the MIDI slot (**SYSTEM > DEVICES > MIDI**). On auto it follows achene by itself        |
| achene channel | **16**, unless you changed `cfg.ch` in the script                                     |
| pages follow | **both** (the default): turn the page on either and the other follows, and the norns' cursor goes to the knob you turn. **norns follows** or **achene follows**: one way only. **off**: each keeps its own page |

While you hold a key or an encoder on achene, its page doesn't change. When you release it, achene
goes to the norns' page. The norns' PAPPUS page has no match on achene, which stays where it is.

auto recognises achene by the name the norns shows for it in SYSTEM > DEVICES > MIDI, which has
"achene" in it. If auto doesn't find achene, use **on** and set **achene device** by hand. This
can happen when all 16 slots were taken before achene was plugged in. pappus remembers these
settings (they aren't part of a pset, since they're about your setup, not a sound).

## A first session

1. **Get sound in.** achene starts on **SWARM 1 BUFFER** (**K5**). Turn
   **E6** (SRC) to choose an input, or turn it to FILE, press **K1** (LOAD)
   and pick a file on the norns.
2. **Bring the grains in.** Turn **E2**: it's SOS for swarm 1, on any page.
   The top line shows the value. At 0 you hear the input straight through.
3. **Shape the grains.** Press **K6** for GRAIN. Turn **E5** for PITCH,
   **E6** for SIZE and **E8** for SPRAY. PITCH and SPRAY have a dot by their
   name: push the knob and turn it to change the scale, or the kind of spray.
4. **Freeze it.** Press **K4**, which says LOCK. The buffer stops recording. The grains keep
   playing what's in it.
5. **Add space.** Press **K13** for DELAY, and again for SPACE. Turn **E5**
   (VERB) up, then **E7** (SHINE).
6. **Make it move.** Hold **K15** (MOD). The top line says MOD LFO 1. Still
   holding, press **K6** and turn **E9** (SLIDE) to +20%. Let go: a tick on
   SLIDE's bar moves with the LFO.
7. **Try something you'll take back.** Hold **K14** (TEMP), turn anything,
   and let go.
8. **Roll the dice.** Hold **K16** (SHIFT) and press **K1**. Don't like it?
   SHIFT and **K2** put it back.

## The controls

```
 E1    E2    E3    E4        E5    E6    E7    E8     K15 MOD
 page  SOS1  SOS2  LEVEL     E9    E10   E11   E12    K16 SHIFT

 [      screen      ]        K5    K6    K7    K8     K13
                             MATER GRAIN RESON COLOUR SPACE

 K1    K2    K3    K4        K9    K10   K11   K12    K14
 what the screen says        SW1/2 PERF  SNAPS SIGNAL TEMP
```

| control              | does                                                                            |
| -------------------- | ------------------------------------------------------------------------------- |
| E1                   | the page: clockwise forward, anticlockwise back                                 |
| E2                   | swarm 1's SOS, on every page                                                    |
| E3                   | swarm 2's SOS (on LITE: swarm 1's SWARM)                                        |
| E4                   | LEVEL, the output level                                                         |
| E5–E12               | the page's eight parameters: E5–E8 the top row, E9–E12 the bottom, as on screen |
| E5–E12, push + turn  | the parameter's second value, where its name has a dot. Otherwise a fine turn   |
| E5–E12 + SHIFT       | a fine turn                                                                     |
| E5–E12 + SHIFT, push | the parameter goes back to its default                                          |
| K1–K4                | the page's actions: see [K1–K4](#k1k4-the-pages-actions)                        |
| K5–K8, K13           | the modules. Again: the module's next page                                      |
| K9                   | swarm 1 (green) or swarm 2 (cyan): which one K5 and K6 show                     |
| K10                  | PERFORM. Held, it maps a macro: see [Macros](#macros)                           |
| K11, K12             | SNAPSHOTS, SIGNAL                                                               |
| K14                  | [TEMP](#temp)                                                                   |
| K15                  | MOD: see [Modulation](#modulation)                                              |
| K16                  | SHIFT                                                                           |
| E1 + E8, held 1 s    | leave the script, back to achene's launcher                                     |

**Acceleration.** Turn quickly and a value moves further, up to eight steps a detent. Turn slowly
and each detent is one step. A pause or a turn back starts slow again. Choices (MODEL, SRC, ...),
switches and counts (VOICES) always move one step a detent, so a fast turn can't skip past what
you wanted. Fine turns (a pushed knob, or SHIFT) are never accelerated. **DJ** goes a little
further still. pappus does that part itself, so the setting below doesn't turn it off. To turn
acceleration off, see [Settings](#settings).

**Steps** are pappus's own: a turn on achene moves a parameter exactly as the same turn of a norns
encoder does. A value changed on the norns stays where it is until you turn it from achene.
Nothing jumps.

## The screen

![the SWARM 1 GRAIN page](images/page.png)

- **The top line** has the page's name, then, from left to right:
  - what each swarm's buffer is doing, swarm 1 first. A **hollow square** means no input, and a
    **dot** means recording. **Two bars** mean held (LOCK, or SOS full), and a **triangle** means
    playing a file
  - three upright bars: where **E2**, **E3** and **E4** are (SOS 1, SOS 2, LEVEL)
  - the norns' CPU load and, when pappus's CPU governor is holding back, its
    step (G2). See "performance" in pappus's README for the governor.
- **The grid** matches the encoders: four columns, two rows, E5 at the top
  left and E12 at the bottom right. Each cell shows the parameter's name, its
  value as the norns writes it, and a bar. A bar for a bipolar parameter
  (PITCH, SHAPE, TILT) starts from a mark in the middle. A switch is a small
  box, filled when it's on, and a choice has no bar.
- **A dot after the name** means push + turn has a second value for you: a
  mode, a scale, a type.
- **A tick through the bar** is where modulation has the parameter right
  now. The bar itself stays where the knob is. A choice has no bar, so it
  gets a small square instead.
- **The bottom line** names K1–K4. A name is lit while that switch is on.
- **The name lights up** for a moment on the cell you're turning.
- **The top line turns white** for a second to show what E2–E4 or a key just
  did, so the page under it stays in view. Second values, and choices too long
  for their cell, show there as you turn them.

![E2 turned: SOS 1 in the top line](images/popup.png) ![K4 pressed: LOCK 1 ON](images/lock.png)

A value too wide for its cell loses its unit first: "0.25 beats" shows as
0.25.

## The pages

E1 steps through every page, the modules in the order the sound goes through them: swarms,
RESONATOR, FILTER, DELAY, COLOUR, SPACE. Each module has a key. Press it again to go to the
module's next page. A key is lit in its colour while its module is up.

| key | pages                                       | colour  |
| --- | ------------------------------------------- | ------- |
| K5  | SWARM BUFFER                                | amber   |
| K6  | SWARM GRAIN (or TAPE), EUCLID, RANDOM       | green   |
| K7  | RESONATOR, FILTER                           | cyan    |
| K8  | COLOUR                                      | red     |
| K13 | DELAY, SPACE                                | blue    |
| K10 | PERFORM                                     | white   |
| K11 | SNAPSHOTS                                   | white   |
| K12 | SIGNAL                                      | white   |
| K15 | MOD MATRIX, the source's page (a short tap) | magenta |

Three keys also move by themselves:

- **K9** brightens on every beat (on LITE, where there's no second swarm to
  pick, it only blinks).
- **K5** glows with the input while a swarm is recording, and turns red when
  the input clips.
- **K15** swings with the modulation source last picked, once it's routed to
  something.

K5 and K6 show the swarm **K9** has picked. On a swarm's page, K9 goes to the same page of the
other swarm. Swarm 2 has the same pages as swarm 1, but not on [LITE](#lite).

Names are the norns' own, and a control sits in the same place on both screens. Some cells are on
the norns' pages but not on achene's (DRY IN, SOS). In their place, achene has something the norns
reaches another way. SPACE's COMP, LIMIT, LEVEL and BPM are on the norns' SIGNAL page. When you
move one, the norns goes to that page.

### SWARM 1 BUFFER

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | SOS | sound on sound: 0 records over, the middle layers new on old, the top freezes |  |
| E6 | SRC | what the swarm records: OFF, STEREO, MONO L, MONO R, or FILE (plays a loaded file) |  |
| E7 | BUFFR | the buffer's length, 0.5–60 s |  |
| E8 | WIN.ST | where the grains' window starts in the buffer |  |
| E9 | WIN.EN | where it ends |  |
| E10 | VOICES | how many voices play at once (1–8) |  |
| E11 | MODE | GRAINS, or TAPE: the buffer played straight, as a loop |  |
| E12 | TILT | a tilt EQ before the buffer: it shapes what's recorded |  |

### SWARM 1 GRAIN

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | PITCH | the grains' pitch, ±24 semitones | the scale |
| E6 | SIZE | grain length, in beats |  |
| E7 | RATE | how often grains start: a division of the beat, or FREE. Swarm 2 also has LINK, which follows swarm 1 | FREE's rate. On swarm 2, LINK's ratio |
| E8 | SPRAY | how far each grain's start is scattered | RANDOM or WARP, stereo or mono |
| E9 | SLIDE | how the grains travel through the buffer | STRETCH, POS, D.SYNC or D.FREE |
| E10 | SHAPE | the grain's envelope, from one extreme to the other |  |
| E11 | REV | REVERSE: the chance that a grain plays backwards |  |
| E12 | SWARM | two detuned, spread duplicates of every grain, faded in | their interval |

### SWARM 1 TAPE

While swarm 1's MODE is TAPE, its GRAIN page is this one instead:

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | SPEED | varispeed, −3× to +3×: pitch follows speed, negative plays backwards |  |
| E6 | PITCH | SPEED in semitones, ±24 (+12 doubles it) |  |
| E7 | SYNC | FREE, or 1/4 to 16 bars: the speed that makes one pass of the loop last that long |  |
| E8 | XFADE | the crossfade at the loop point, 1 ms to 0.5 s |  |
| E9 | SOS | as on SWARM 1 BUFFER |  |
| E10 | WIN.ST | where the loop starts in the buffer |  |
| E11 | WIN.EN | where it ends |  |
| E12 | MODE | back to GRAINS |  |

### SWARM 1 EUCLID

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | EUCLID | how dense the rhythm is. 0 is off |  |
| E6 | LEN | how many steps it has |  |
| E7 | PHASE | how far apart the voices are: each one's pattern turned a little further, or with EUCLID off, strummed |  |
| E8 | RATE | as on GRAIN | as on GRAIN |
| E9 | VOICES | how many voices play at once |  |
| E10 | V.SPRD | how far apart the voices sit on the scale |  |
| E11 | SCALE | the scale, shared by both swarms |  |
| E12 | PITCH | as on GRAIN |  |

### SWARM 1 RANDOM

E5–E8 make every grain a little different from the others. At 0 they do nothing.

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | PITCH | each grain up or down, by up to 24 semitones, to a note of the scale | the scale |
| E6 | SIZE | each grain shorter, down to an eighth |  |
| E7 | TIMING | each grain later, but never past the next one's turn: the tempo holds |  |
| E8 | LEVEL | each grain quieter, by up to 18 dB |  |
| E9 | SPRAY | as on GRAIN | as on GRAIN |
| E10 | REV | as on GRAIN |  |
| E11 | SWARM | as on GRAIN | as on GRAIN |
| E12 | RATE | as on GRAIN | as on GRAIN |

### RESONATOR

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | FREQ | the resonator's pitch, ±48 semitones | its mode, as on the norns |
| E6 | STRUCT | the partials: harmonic at 0, stretched towards bell above, gong below |  |
| E7 | BRIGHT | brightness |  |
| E8 | DAMP | ring time: short colours what goes through, long keeps ringing |  |
| E9 | POSN | where the resonator is struck: the middle is hollow, the edge full |  |
| E10 | MODEL | MODAL or STRING |  |
| E11 | GRAIN | grit that rides on how loud the grains are | its type |
| E12 | WET | how much of the resonator you hear |  |

### FILTER

Between the resonator and the delay. It does nothing until WET is up. K1–K3 go
straight to LP, BP and HP.

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | CUTOFF | 20 Hz to 18 kHz |  |
| E6 | RES | resonance: how tall the peak at the cutoff is |  |
| E7 | MORPH | from lowpass (LP) through bandpass (BP) to highpass (HP) |  |
| E8 | SPREAD | the left and right cutoffs apart, up to an octave each way |  |
| E9 | SLOPE | 12 or 24 dB an octave |  |
| E10 | WET | how much of the filter you hear |  |
| E11 | DJ | as on SPACE |  |

### DELAY

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | RATE | the delay's rate: 50 is the grains' own, below divides, above multiplies | taps follow the grains, on or off |
| E6 | FEEDBK | feedback |  |
| E7 | SPREAD | how the taps spread | their pitch spread |
| E8 | EUCLID | how many of the taps play, in a euclidean pattern | its length |
| E9 | TILT | a tilt EQ on the delay | LOW, MID or HIGH |
| E10 | DIFFUS | diffusion: the taps smear into a wash |  |
| E11 | WET | how much of the delay you hear |  |
| E12 | VERB | reverb amount, as on SPACE |  |

### COLOUR

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | DRIVE | saturation |  |
| E6 | CRUSH | bit and sample-rate reduction | BIT CRUSH, REDUX or both |
| E7 | LOSS | a lossy codec breaking down: swirling holes, then the bandwidth collapses |  |
| E8 | WOW | tape drift: subtle for most of the knob, seasick at the top |  |
| E9 | NOISE | added noise | its type |
| E10 | N.DEC | how long the noise takes to die away | NOISE DYN, as on the norns |
| E11 | N.TONE | the noise's tone |  |
| E12 | COMP | the master compressor |  |

### SPACE

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | VERB | reverb amount |  |
| E6 | TIME | reverb size and decay together. The top of its travel freezes the tail (K4 FREEZE holds it wherever TIME is) |  |
| E7 | SHINE | shimmer: part of the tail is pitched up and fed back in | the interval |
| E8 | DJ | one filter over the whole mix: left takes the highs away, right the lows, the middle is off |  |
| E9 | COMP | the master compressor |  |
| E10 | LIMIT | the limiter's ceiling |  |
| E11 | LEVEL | the output level, also on E4 |  |
| E12 | BPM | the tempo, unless something else is the clock |  |

### PERFORM

Eight **macros** on E5–E12 and four **buttons** on K1–K4, each moving as many
parameters as you like. See [Macros](#macros).

![PERFORM: the macros](images/perform.png)

### SIGNAL

How much of each swarm goes into each module: the top row of the norns'
SIGNAL page, and DRY IN on its module pages. Setting one to 0 makes that swarm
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

## K1–K4: the page's actions

Each key does what is written over it. A switch says what it did in the top line:
LOCK 1 ON, DELAY HOLD OFF.

| page | K1 | K2 | K3 | K4 |
| --- | --- | --- | --- | --- |
| a swarm's | **REC** a loop, see [Loops](#loops). With SRC on FILE, **LOAD** a file: pick it on the norns | **TAPE** or grains | **REV**: the tape, or every grain, backwards | **LOCK** the buffer |
| RESONATOR | **STRING** or MODAL | | | **FREEZE** what's ringing |
| FILTER | **LP**: lowpass | **BP**: bandpass | **HP**: highpass | **24 DB**, or 12 |
| COLOUR | | | | **BYP**: bypass |
| DELAY | **CLEAR** the delay | | | **HOLD** what's in the delay |
| SPACE | | | | **FREEZE** the reverb's tail. Nothing new gets in |
| PERFORM, while held | **REV**: every grain backwards | **FREEZE** both buffers and the delay | **HOLD** the delay | **CLEAN**: COLOUR off |
| PERFORM (K10) held, any page | pick button 1 to map | button 2 | button 3 | button 4 |
| PERFORM and SHIFT held | map the page's switches: whichever of K1–K4 has one | | | |
| SNAPSHOTS | **LOAD** | | **CLEAR**, hold | **SAVE**, hold |
| SIGNAL | | | | **DIM** the output |
| MOD MATRIX | **REMOVE** the route. On a name, the row | **LEARN**: the next knob turned gets a route | **HOLD** the LFOs | **BYP**: modulation off |
| an LFO, ENV | **SRC -** | **SRC +** | **HOLD** the LFOs | **BYP**: modulation off |
| MOD held | **SRC -** | **SRC +** | | |
| **SHIFT held**, any page | **DICE** | **UNDO** | **REV** every grain, while held | **FREEZE** everything, while held |

The switches are the same ones as on the norns: flip one there and its name
and key light here too.

**Punch-ins** (the "while held" ones) put everything back as it was when you release the key.
REVERSE goes back to where it was on each swarm, and a swarm you locked yourself stays locked. If
pappus stops or achene is unplugged while you're holding one, pappus puts things back too.
PERFORM's four are only what the buttons start as: you can [map them](#macros) to anything.

## Modulation

![MOD held: LFO 1 moves WET through 20 % of its range](images/map.png)

**Hold K15 (MOD) and turn a knob.** The source named at the top now modulates that parameter. How
far you turn is how deep it goes, in percent of the parameter's range. One detent is 1 %, more
when you turn fast, and 0.2 % with SHIFT. Turn left for a negative depth. The knob's own value
doesn't move. While you hold MOD:

- every cell shows the source's depth on it, or `--`
- **K1** and **K2** step through the sources: LFO 1–8 and ENV, the envelope
  follower
- the page keys and E1 still turn the pages, so you can map a knob anywhere.
  The keys of the modules the source already reaches are magenta
- **pushing** a knob takes the modulation off it
- E2–E4 can be modulated too

Each source has two routes: a third says L3 FULL.

If you mapped something, letting go leaves you where you are. If you only
picked a source, you land on its page.

**A tap on K15** goes to MOD MATRIX, and a second one to the page of the
source last picked:

| knob | LFO 1–8                                               | ENV                  |
| ---- | ----------------------------------------------------- | -------------------- |
| E5   | RATE                                                  | ATTACK               |
| E6   | SHAPE: STEP, GLIDE, SINE, TRI, SAW or SQUARE          | RELEAS, release      |
| E7   | PHASE                                                 | SRC, what it follows |
| E8   | MACH: how much a STEP or GLIDE pattern repeats itself | SENS, sensitivity    |
| E9   | DEST A, the first destination                         | the same             |
| E10  | AMT A, its amount                                     | the same             |
| E11  | DEST B, the second                                    | the same             |
| E12  | AMT B                                                 | the same             |

AMT is the norns' own number for the depth. It's gentler near the middle: an
amount of 0.50 is a depth of 13 %.

### MOD MATRIX

![MOD MATRIX: LFO 1 on G1.PITCH, ENV negative on G1.SPRAY](images/matrix.png)

This is the same grid as the norns' MOD MATRIX page, with the same cursor. The eight LFOs and the
envelope follower (E) are across the top. The destinations in use are down the side, four rows at
a time. Each crossing with a route has a square as big as its amount: filled when positive, an
outline when negative. A dot is a crossing with no route.

| knob | what it does                                                                        |
| ---- | ----------------------------------------------------------------------------------- |
| E5   | the row                                                                             |
| E6   | the column: the names, then LFO 1–8 and E                                           |
| E7   | on a crossing, the amount (a crossing with no route gets one). On a name, the destination |
| E8   | the row's destination, wherever the cursor is. Every route on the row moves with it. On **+ ADD**, a destination for a new row |

**SHIFT + push E7** removes the route under the cursor, and **SHIFT + push
E8** the whole row.

## Macros

A macro moves many parameters with one knob, each by its own amount. It **adds** to them: their
own values and knobs stay where they are, and with the macro at 0 they sound as they're set.
E5–E12 on PERFORM run from −100 % to +100 %, with 0 in the middle. SHIFT + push puts one back
to 0. K1–K4 are macros too, all the way in while you hold them.

They come mapped, to have something to play:

| knob | macro | turned up |
| --- | --- | --- |
| E5 | SIZE | longer grains on both swarms |
| E6 | SCATTR | more SPRAY on both swarms |
| E7 | SWARM | more SWARM on both swarms |
| E8 | RING | the RESONATOR up, ringing longer |
| E9 | DIRT | DRIVE and some CRUSH |
| E10 | ECHO | the DELAY up, with more feedback |
| E11 | SPACE | more reverb, with some SHINE |
| E12 | WOW | tape drift |

**To map one**, hold **K10** (PERFORM):

1. On the PERFORM page, push the knob of the macro you want (or press one of K1–K4 for a button,
   which works on any page). The top line says MAP and its name.
2. Still holding, go to any page and turn the knobs it should move. How far
   you turn is how far the macro takes each one at 100 %: 1 % a detent, more
   when you turn fast, 0.2 % with SHIFT. Turn left for the other way. The top line says MAP and the macro, the cells show the
   amounts, and the keys of the modules it reaches are lit white.
3. Let go.

![K10 held: SIZE moves LOSS by 30 %](images/mapmacro.png)

Still holding K10, a pushed knob is taken off the macro. Holding **SHIFT** too, K1–K4 map the
page's switches (LOCK, HOLD, BYP), which have no knob. Press again to unmap. On the PERFORM page,
SHIFT and a push clears that macro altogether.

A macro can be modulated: hold K15 (MOD) and turn its knob, and one LFO moves
everything it moves.

**On the norns**, PERFORM is the page after SIGNAL. It lists what the selected macro moves. E1
continues from the knobs to the four buttons. There, turn E2 to the right to hold one in, and to
the left to release it. Hold K3 to map it, turn controls on any page, and hold K3 again when done.
While mapping, a held K2 takes the selected control off, or on PERFORM clears the macro. PARAMS >
MACROS has their names (up to 8 characters), and all twelve can be put on any MIDI controller with
norns' own MIDI mapping.

Snapshots don't touch the macros: loading one changes the sound under them.
pappus remembers the mappings, and a pset saves and loads its own.

## TEMP

**Hold K14 and change anything**, on achene or on the norns. Let go, and
every parameter goes back to where it was: a sweep or a drop you can leave
in one move.

**Tap K14 twice** and TEMP stays on without holding. The next tap ends it.
K14 is amber while TEMP is on.

TEMP can't un-record: what went into a buffer meanwhile stays. Don't load a
snapshot while it's on: TEMP would put the old parameters back over it.
achene's LOAD refuses to, but the norns' doesn't.

## Loops

**K1** on any page of a swarm records a loop into its buffer. The key says what
it will do next, and it acts as you press it:

1. **REC**: starts recording, over what was in the buffer. The key turns red.
2. **PLAY**: closes the loop, which plays at once on TAPE.
3. **DUB**: overdubs, red again, until you press it once more.

**Hold K1** for a bit under a second to clear the loop. The swarm then records
as it did before it. A first pass can be half a second to a minute long.

If SRC was OFF, the last input you used comes back. To load a file instead, turn
SRC to FILE: K1 is then LOAD.

On the norns, **PARAMS > LOOP RECORDING** has *rec starts and ends*: at once,
on the beat, or on the bar. On the beat or bar K1 says CANCEL while it waits.
The loop is then a whole number of them, even if you press a little early or
late. *overdub keeps* there fades the old layers as you add new ones.

Overdubbing needs the tape at 1× (SPEED 1 or −1, PITCH 0): K1 says SPEED NOT 1X
otherwise. Turn MODE to GRAINS to granulate the loop. LOCK off, or a turn of
BUFFR, and it is an ordinary buffer again. Don't start a loop while TEMP is
on: letting go puts LOCK back, and the loop with it.

## Snapshots

**K11** has pappus's 120 snapshots. **E5** goes through them one at a time,
**E6** a row at a time. A star after the number means the slot is in use.

**E7** shows the slot's name, if it has one. Names are typed on the norns:
hold K1 and press K3 on its SNAPSHOTS page.

**E9 DICE** is how far a dice roll goes: see [Dice](#dice).

- **K1 LOAD** brings the slot in the way **E8 LAUNCH** says:
  - **FADE**: a second out, everything changes, a second back in.
  - **QUICK**: the same with a gap of about a quarter of a second.
  - **NEXT BAR**: waits, and comes in on the next bar (four beats), with the grain clocks lined up
    to it. Until then, LOAD on another slot takes its place, and LOAD on the same one cancels it.
- **K4 SAVE** and **K3 CLEAR** replace what's in the slot, so hold them for more than half a
  second. If you release the key sooner, nothing happens.

Saving locks the buffers, as it does on the norns.

## Dice

**SHIFT + K1** rolls the parameters of the page achene shows. Each one moves part of the way from
where it is towards a random value. How far is **DICE**, E9 on the SNAPSHOTS page (the norns'
**dice amount**, 30 % at first). Choices, second values included, switch only now and then. A
small amount gives a variation on the patch. Another roll moves further from it.

**SHIFT + K2** undoes the last roll. While you hold SHIFT, K2 is white if
there's one to undo.

A roll never changes these, even on a page that shows them:

- BUFFR, SRC, LEVEL, DJ and the limiter
- the switches, LFO HOLD and LFO BYPASS
- a modulation's destination
- DICE itself

This is the same dice as the norns' (hold K1, press K3), but it rolls achene's page, not the
norns' page. Each has its own undo.

## LITE

On the LITE engine, pappus has one swarm. achene has 14 pages (no SWARM 2
pages), **E3** is swarm 1's SWARM instead of swarm 2's SOS, and **K9**
does nothing. Everything else is the same.

## Sharing the MIDI port with a keyboard

achene can use the same norns MIDI slot as a keyboard that plays pappus's voices (PARAMS > MIDI >
device). pappus reads the CCs on achene's channel as achene's. Notes, on any channel, still play
the voices. A keyboard that sends CCs on achene's channel (16) would turn achene's knobs, so keep
its knobs on another channel.

## Settings

At the top of the script, in the `cfg` table, or from the greenhouse console
while it runs (for example `cfg.accel = false`):

| setting | default | what                                                                    |
| ------- | ------- | ----------------------------------------------------------------------- |
| `ch`    | 16      | the MIDI channel. Set the norns' **achene channel** to match            |
| `accel` | true    | fast turns move values further. false: always a step a detent           |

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
K9 does nothing on LITE. K1–K4 only do something where the bottom line of
the screen names them.

**There's no bottom line, and the keys don't match this manual.**
achene has an older script than pappus. Upload `achene/lib/pappus.lua`
again: the waiting screen says v2.0.0 or later.

**The values on screen look stale after reloading pappus.**
pappus sends the page again as it starts. If it doesn't, turn E1 or press
K5 to ask for a page again.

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
