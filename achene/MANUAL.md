# pappus on achene

_pappus, hands on._

This script makes achene a control surface for **pappus**, the granular instrument for norns. You have eight controls at a time under your right hand, and a key for each module. achene shows each value as the norns shows it, and the norns shows the picture for the same page.

![pappus on achene: the GRAIN page, with the modules' keys lit](images/achene.svg)

## At a glance

|            |                                                                                     |
| ---------- | ----------------------------------------------------------------------------------- |
| Modules    | MATERIAL, GRAIN, RESONATOR, COLOUR and SPACE have a key each                        |
| Actions    | K1 to K4 change with the page. The bottom of the screen names them                  |
| Always     | SOS 1, SOS 2 and LEVEL are on E2 to E4 on every page                                |
| Modulation | hold MOD and turn a knob. The distance that you turn is the depth                   |
| TEMP       | hold it and change anything. Release it, and every setting returns                  |
| Performing | eight macros, four buttons, snapshots, and dice with undo                           |
| Feedback   | values, modulation, key lights and the CPU load come back from the norns            |
| Connection | USB from achene to the norns. You do not map anything                               |

This manual describes achene's side. For the sound of each module, see [the pappus manual](../docs/manual/Manual.md).

## Getting started

You need pappus from `github.com/glassgarden/pappus` on the norns, and this script on achene.

1. **Copy the script to achene.** The script is `achene/lib/pappus.lua` in the pappus folder. Drag it onto the greenhouse console, or use **upload**.
2. **Run it** from achene's launcher. The screen says **waiting for pappus**.
3. **Connect achene to the norns** with a USB cable. The norns powers achene.
4. **Start pappus** on the norns. pappus finds achene, and achene shows the first page.

You can do steps 2 to 4 in any order. You can also disconnect achene and connect it again at any time.

To start the script when achene powers on, highlight it in the launcher and turn **E2** clockwise. As an alternative, type `first("pappus.lua")` in the greenhouse console.

### Settings on the norns

The settings are in **PARAMS > EDIT > ACHENE**. pappus remembers them. They are not part of a PSET.

| setting        | function                                                                                                  |
| -------------- | --------------------------------------------------------------------------------------------------------- |
| achene control | **auto** (the default): on while an achene is connected. **on**: always, on **achene device**. **off**    |
| achene device  | the MIDI slot, as in **SYSTEM > DEVICES > MIDI**. With auto, pappus sets it                                |
| achene channel | **16**, unless you changed `cfg.ch` in the script                                                         |
| pages follow   | **both** (the default): turn the page on one, and the other follows. **norns follows** or **achene follows**: one way only. **off**: each has its own page |

With **both**, the cursor on the norns also goes to the knob that you turn. While you hold a key or an encoder, achene's page does not change. The PAPPUS page of the norns has no match on achene, so achene stays where it is.

With auto, pappus looks for "achene" in the names of the MIDI slots. If all 16 slots were in use before you connected achene, auto cannot find it. Then select **on** and set **achene device**.

## A first session

1. **Get a sound.** achene starts on **SWARM 1 BUFFER** (**K5**). Turn **E6** (SRC) to select an input. For a file, turn it to FILE, press **K1** (LOAD) and select the file on the norns.
2. **Bring in the grains.** Turn **E2**. It is SOS for swarm 1 on every page. At 0, you hear only the input.
3. **Shape the grains.** Press **K6** for GRAIN. Turn **E5** for PITCH, **E6** for SIZE and **E8** for SPRAY. A dot after a name shows a second value: push the knob and turn it.
4. **Hold the buffer.** Press **K4** (LOCK). The swarm stops its recording, and the grains continue.
5. **Add space.** Press **K13** for DELAY, and again for SPACE. Raise **E5** (VERB), then **E7** (SHINE).
6. **Make it move.** Hold **K15** (MOD). The top line says MOD LFO 1. Continue to hold it, press **K6** and turn **E9** (SLIDE) to +20%. Release K15. A tick on the bar of SLIDE moves with the LFO.
7. **Try a change that you do not keep.** Hold **K14** (TEMP), turn anything, then release K14.
8. **Roll the dice.** Hold **K16** (SHIFT) and press **K1**. To undo the roll, hold SHIFT and press **K2**.

## The controls

```
 E1    E2    E3    E4        E5    E6    E7    E8     K15 MOD
 page  SOS1  SOS2  LEVEL     E9    E10   E11   E12    K16 SHIFT

 [      screen      ]        K5    K6    K7    K8     K13
                             MATER GRAIN RESON COLOUR SPACE

 K1    K2    K3    K4        K9    K10   K11   K12    K14
 what the screen says        SW1/2 PERF  SNAPS SIGNAL TEMP
```

| control                | function                                                                                      |
| ---------------------- | --------------------------------------------------------------------------------------------- |
| E1                     | the page: clockwise for the next one                                                          |
| E2                     | SOS of swarm 1, on every page                                                                 |
| E3                     | SOS of swarm 2. On LITE, SWARM of swarm 1                                                     |
| E4                     | LEVEL, the output level                                                                       |
| E5 to E12              | the eight controls of the page, in the same places as on the screen                           |
| E5 to E12, push + turn | the second value, if the name has a dot. If not, a fine change                                |
| SHIFT + E5 to E12      | a fine change                                                                                 |
| SHIFT + push E5 to E12 | reset the control                                                                             |
| K1 to K4               | the [actions](#k1-to-k4-the-actions) of the page                                              |
| K5 to K8, K13          | the modules. Press again for the module's next page                                           |
| K9                     | swarm 1 (green) or swarm 2 (cyan)                                                             |
| K10                    | PERFORM. Hold it to map a [macro](#macros)                                                    |
| K11, K12               | SNAPSHOTS, SIGNAL                                                                             |
| K14                    | [TEMP](#temp)                                                                                 |
| K15                    | [MOD](#modulation)                                                                            |
| K16                    | SHIFT                                                                                         |
| E1 + E8, hold for 1 s  | leave the script and go to achene's launcher                                                  |

**Speed.** When you turn a knob quickly, the value moves further, by up to eight steps per click. When you turn it slowly, each click is one step. Lists, switches and counts always move one step per click. Fine changes do too. DJ moves a little further than the others.

**Values.** A turn moves a control by the same steps as an encoder on the norns. If a value changes on the norns, it stays there until you turn the knob. Values never jump.

## The screen

![The SWARM 1 GRAIN page](images/screens/grain.png)

- **The top line** has the name of the page. After it are:
  - the state of the two buffers, swarm 1 first. A **hollow square** is no input, and a **dot** is recording. **Two bars** are a held buffer, and a **triangle** is a file
  - three upright bars, for **E2**, **E3** and **E4**
  - the CPU load of the norns. A `G` and a number show that the CPU governor of pappus is at work
- **The grid** matches the encoders. E5 is at the top left, and E12 is at the bottom right. Each cell has a name, a value and a bar.
- **A dot after a name** shows that push + turn changes a second value.
- **A tick on a bar** shows the value with modulation. The bar shows your own setting. A cell without a bar has a small square instead.
- **The bottom line** names K1 to K4. The name of a switch is lit while the switch is on.

When you turn E2 to E4 or press a key, the top line turns white for a second and shows the result. It also shows second values, and values that are too long for a cell.

![E2 turned: SOS 1 in the top line](images/screens/popup.png)

![K4 pressed: LOCK 1 is on](images/screens/lock.png)

## The pages

E1 goes through every page, in the order of the sound. Each module also has a key. Press the key again to go to the module's next page. A key is lit in its colour while its module is open.

| key | pages                                                | colour  |
| --- | ---------------------------------------------------- | ------- |
| K5  | SWARM BUFFER                                         | amber   |
| K6  | SWARM GRAIN (or TAPE), EUCLID, RANDOM                | green   |
| K7  | RESONATOR, FILTER                                    | cyan    |
| K8  | COLOUR                                               | red     |
| K13 | DELAY, SPACE                                         | blue    |
| K10 | PERFORM                                              | white   |
| K11 | SNAPSHOTS                                            | white   |
| K12 | SIGNAL                                               | white   |
| K15 | MOD MATRIX, then the page of the source (short press) | magenta |

Three keys also show something:

- **K9** is brighter on every beat.
- **K5** follows the input level while a swarm records. It turns red when the input is too loud.
- **K15** follows the modulation source that you selected last, if that source has a destination.

K5 and K6 show the swarm that **K9** selects. On a page of a swarm, K9 goes to the same page of the other swarm. The two swarms have the same pages.

The names are the same as on the norns, and a control is in the same place on both screens. Some controls are in different places. For example, COMP, LIMIT, LEVEL and BPM are on SIGNAL on the norns. When you turn one of these, the norns goes to its page.

### SWARM 1 BUFFER

![SWARM 1 BUFFER](images/screens/buffer.png)

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | SOS | sound on sound: 0 records over the buffer, the middle keeps some of the old sound, the top holds it |  |
| E6 | SRC | what the swarm records: OFF, STEREO, MONO L, MONO R, or FILE (plays a loaded file) |  |
| E7 | BUFFR | the buffer's length, 0.5–60 s |  |
| E8 | WIN.ST | where the grains' window starts in the buffer |  |
| E9 | WIN.EN | where it ends |  |
| E10 | VOICES | how many voices play at once (1–8) |  |
| E11 | MODE | GRAINS, or TAPE: the buffer played straight, as a loop |  |
| E12 | TILT | a tilt EQ before the buffer: it shapes what's recorded |  |

### SWARM 1 GRAIN

![SWARM 1 GRAIN](images/screens/grain.png)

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

While MODE of swarm 1 is TAPE, this page replaces the GRAIN page.

![SWARM 1 TAPE](images/screens/tape.png)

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

![SWARM 1 EUCLID](images/screens/euclid.png)

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | EUCLID | how dense the rhythm is. 0 is off |  |
| E6 | LEN | how many steps it has |  |
| E7 | PHASE | how far apart the voices are in time: each plays the pattern from a different step. With EUCLID at 0, they start one after the other |  |
| E8 | RATE | as on GRAIN | as on GRAIN |
| E9 | VOICES | how many voices play at once |  |
| E10 | V.SPRD | how far apart the voices sit on the scale |  |
| E11 | SCALE | the scale, shared by both swarms |  |
| E12 | PITCH | as on GRAIN |  |

### SWARM 1 RANDOM

E5 to E8 make each grain a little different from the others. At 0, they do nothing.

![SWARM 1 RANDOM](images/screens/random.png)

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

![RESONATOR](images/screens/resonator.png)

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

The filter is between the resonator and the delay. It does nothing while WET is 0. K1 to K3 go directly to LP, BP and HP.

![FILTER](images/screens/filter.png)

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

![DELAY](images/screens/delay.png)

| knob | name | what it does | push + turn |
| --- | --- | --- | --- |
| E5 | RATE | the length of a delay cycle: 50 is one beat, lower is longer, higher is shorter | taps follow the grains, on or off |
| E6 | FEEDBK | feedback |  |
| E7 | SPREAD | how the taps spread | their pitch spread |
| E8 | EUCLID | how many of the taps play, in a euclidean pattern | its length |
| E9 | TILT | a tilt EQ on the delay | LOW, MID or HIGH |
| E10 | DIFFUS | diffusion: the taps smear into a wash |  |
| E11 | WET | how much of the delay you hear |  |
| E12 | VERB | reverb amount, as on SPACE |  |

### COLOUR

![COLOUR](images/screens/colour.png)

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

![SPACE](images/screens/space.png)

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

![PERFORM: the macros](images/screens/perform.png)

Eight macros are on E5 to E12, and four buttons are on K1 to K4. Each one moves as many controls as you like. See [Macros](#macros).

### SIGNAL

This page sets how much of each swarm goes into each module. On the norns, these are the top row of SIGNAL and the DRY IN controls. At 0, the swarm does not enter the path at that module.

![SIGNAL](images/screens/signal.png)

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

## K1 to K4: the actions

Each key does what the screen says above it. When you press a switch, the top line shows its state, for example LOCK 1 ON.

| page | K1 | K2 | K3 | K4 |
| --- | --- | --- | --- | --- |
| a swarm's | **REC** a [loop](#loops). With SRC on FILE, **LOAD** a file | **TAPE** or grains | **REV**: play backwards | **LOCK** the buffer |
| RESONATOR | **STRING** or MODAL | | | **FREEZE** what rings |
| FILTER | **LP**: lowpass | **BP**: bandpass | **HP**: highpass | **24 DB** or 12 |
| COLOUR | | | | **BYP**: bypass |
| DELAY | **CLEAR** the delay | | | **HOLD** what is in the delay |
| SPACE | | | | **FREEZE** the reverb's tail |
| PERFORM, while held | **REV**: every grain backwards | **FREEZE** both buffers and the delay | **HOLD** the delay | **CLEAN**: COLOUR off |
| SNAPSHOTS | **LOAD** | | **CLEAR**, hold | **SAVE**, hold |
| SIGNAL | | | | **DIM** the output |
| MOD MATRIX | **REMOVE** the route. On a name, the row | **LEARN**: the next knob gets a route | **HOLD** the LFOs | **BYP**: modulation off |
| an LFO, ENV, ADSR | **SRC -** | **SRC +** | **HOLD** the LFOs | **BYP**: modulation off |

Some actions work on every page:

| hold | K1 | K2 | K3 | K4 |
| --- | --- | --- | --- | --- |
| **SHIFT** | **DICE** | **UNDO** | **REV** every grain, while held | **FREEZE** everything, while held |
| **MOD** | **SRC -** | **SRC +** | | |
| **PERFORM** | map button 1 | map button 2 | map button 3 | map button 4 |
| **PERFORM** and **SHIFT** | map the switches of the page | | | |

The switches are the same as on the norns. If you change one there, its name and its light change here too.

**Actions that work while you hold a key** return everything to its state when you release the key. A swarm that you locked stays locked. If pappus stops or achene disconnects while you hold a key, pappus also returns everything.

The four PERFORM buttons are only a first set. You can [map them](#macros) to anything.

## Modulation

**Hold K15 (MOD) and turn a knob.** The source in the top line now moves that control.

![MOD held: LFO 1 moves WET through 20 % of its range](images/screens/map.png)

The distance that you turn is the depth, in percent of the control's range. One click is 1 %, or 0.2 % with SHIFT. A fast turn moves it further. Turn to the left for a negative depth. Your own setting does not change.

While you hold MOD:

- Each cell shows the depth of the source on that control, or `--`.
- **K1** and **K2** select the source: LFO 1 to 8, ENV (the envelope follower) or ADSR.
- The page keys and E1 still change the page, so you can reach any control. The keys of the modules that the source already moves are magenta.
- **Push** a knob to remove its modulation.
- E2 to E4 can have modulation too.

Each source has four destinations. If all four are in use, the top line says FULL, for example L3 FULL.

If you mapped something, you stay on the same page when you release K15. If you only selected a source, achene goes to the page of that source.

### The page of a source

**Press K15 shortly** for MOD MATRIX. Press it again for the page of the source that you selected last.

![LFO 1 moves SWARM 1's PITCH and the resonator's WET. Two destinations are free](images/screens/source.png)

| knob | LFO 1 to 8 | ENV | ADSR | push + turn |
| --- | --- | --- | --- | --- |
| E5 | RATE | ATTACK | ATTACK | on ADSR, what plays it |
| E6 | SHAPE: STEP, GLIDE, SINE, TRI, SAW or SQUARE | RELEAS, release | DECAY |  |
| E7 | PHASE: does nothing on STEP and GLIDE | SRC, what it follows | SUST, the level of a held note |  |
| E8 | MACH: how much a STEP or GLIDE pattern repeats | SENS, sensitivity | RELEAS, release |  |
| E9 to E12 | DEST A to D: the amount for each destination | the same | the same | the destination |

![ADSR: notes and grid keys play it](images/screens/adsr.png)

**ADSR** starts when you play a MIDI note or a note key on a grid. achene's own knobs and keys do not play it.

A destination in use has the name of the control that it moves. The amount is the same number as on the norns. It is gentler near the centre, so an amount of 0.50 is a depth of 13 %.

### MOD MATRIX

![MOD MATRIX: LFO 1 to SWARM 1's PITCH, ENV to its SPRAY with a negative amount](images/screens/matrix.png)

This is the same grid as on the norns, with the same cursor. The eight LFOs, the envelope follower (E) and the ADSR (A) are the columns. The destinations in use are the rows, and four of them show at a time. A larger square is a larger amount. An outline is a negative amount, and a dot is a crossing with no route.

| knob | function |
| ---- | -------- |
| E5   | select the row |
| E6   | select the column: the names, then LFO 1 to 8, E and A |
| E7   | on a crossing, the amount. If there is no route, this makes one. On a name, the destination |
| E8   | the destination of the row, from any column. On **+ ADD**, a destination for a new row |

**SHIFT + push E7** removes the route under the cursor. **SHIFT + push E8** removes the full row.

## Macros

A macro moves many controls with one knob, each by its own amount. It adds to them, so their own settings do not change. On PERFORM, E5 to E12 go from −100 % to +100 %, with 0 in the centre. SHIFT + push sets a macro to 0. K1 to K4 are macros too, and are fully on while you hold them.

The macros have a first set of controls:

| knob | macro | turned up |
| --- | --- | --- |
| E5 | SIZE | longer grains on both swarms |
| E6 | SCATTR | more SPRAY on both swarms |
| E7 | SWARM | more SWARM on both swarms |
| E8 | RING | more resonator, and a longer ring |
| E9 | DIRT | DRIVE and some CRUSH |
| E10 | ECHO | more delay, and more feedback |
| E11 | SPACE | more reverb, and some SHINE |
| E12 | WOW | tape drift |

**To map a macro:**

1. Hold **K10** (PERFORM).
2. On the PERFORM page, push the knob of the macro. For a button, press one of K1 to K4 on any page. The top line says MAP and the macro's name.
3. Continue to hold K10. Go to any page and turn the knobs that the macro will move. The distance that you turn is how far the macro moves the control at 100 %.
4. Release K10.

![K10 held: SIZE moves LOSS by 30 %](images/screens/mapmacro.png)

One click is 1 %, or 0.2 % with SHIFT. Turn to the left for the opposite direction. The cells show the amounts, and the keys of the modules that the macro moves are white.

While you hold K10:

- Push a knob to remove that control from the macro.
- Hold **SHIFT** too, and K1 to K4 map the switches of the page, such as LOCK and HOLD. Press again to remove one.
- On the PERFORM page, SHIFT + push clears the full macro.

A source can move a macro: hold K15 (MOD) and turn the macro's knob. One LFO then moves everything that the macro moves.

A snapshot does not change the macros. pappus remembers them, and each PSET keeps its own.

You can also map macros and change their names on the norns. See [the pappus manual](../docs/manual/Manual.md#perform).

## TEMP

**Hold K14 and change anything**, on achene or on the norns. When you release K14, every setting returns to its value.

**Press K14 twice** to keep TEMP on without a hold. Press it once more to end it. K14 is amber while TEMP is on.

> **Warning:** TEMP does not undo a recording. What went into a buffer stays there.

Do not load a snapshot while TEMP is on, because TEMP then puts the old settings over it. LOAD on achene does not work during TEMP, but the norns still permits it.

## Loops

**K1** on any page of a swarm records a loop into its buffer. The key shows what it will do next:

1. **REC** starts to record over the buffer. The key turns red.
2. **PLAY** closes the loop. The loop plays immediately, on TAPE.
3. **DUB** adds a layer. The key is red again. Press it once more to stop.

**Hold K1** for a little under a second to clear the loop. A loop is from half a second to one minute long.

If SRC was OFF, pappus selects the last input that you used. If SRC is FILE, K1 is LOAD instead.

**PARAMS > LOOP RECORDING** on the norns has two settings for this. *rec starts and ends* can wait for the beat or the bar. K1 says CANCEL while it waits. *overdub keeps* makes old layers fade as you add new ones.

An overdub works only at normal speed: SPEED at 1 or −1, and PITCH at 0. At other speeds, K1 says SPEED NOT 1X. If you unlock the buffer or turn BUFFR, the loop becomes an ordinary buffer.

> **Note:** Do not start a loop while TEMP is on. When TEMP ends, it also sets LOCK to its old state, and you lose the loop.

## Snapshots

**K11** opens the 120 snapshots of pappus.

![SNAPSHOTS](images/screens/snapshots.png)

| control | function |
| --- | --- |
| E5 | select a slot. A star after the number shows that the slot is in use |
| E6 | select a row |
| E7 | shows the name of the slot. To type a name, use the norns |
| E8 | LAUNCH: how a snapshot loads |
| E9 | DICE: how far a [dice](#dice) roll goes |
| K1 | LOAD |
| K3, hold | CLEAR |
| K4, hold | SAVE |

| LAUNCH | function |
| --- | --- |
| FADE | the sound fades out in one second, everything changes, and the sound fades in |
| QUICK | the same, with a gap of about a quarter of a second |
| NEXT BAR | the snapshot starts on the next bar. LOAD on a different slot replaces it, and LOAD on the same slot cancels it |

Hold SAVE and CLEAR for more than half a second. If you release the key sooner, nothing happens. A save also locks the buffers.

## Dice

**SHIFT + K1** rolls the controls of the page. Each one moves part of the way to a random value. **DICE**, on E9 of the SNAPSHOTS page, sets how far. It starts at 30 %. Lists change only sometimes. Each new roll moves further from the start.

**SHIFT + K2** undoes the last roll. While you hold SHIFT, K2 is white if there is a roll to undo.

A roll never changes:

- BUFFR, SRC, LEVEL, DJ and the limiter
- the switches, and LFO HOLD and BYPASS
- the destinations of the sources
- DICE itself

The dice on the norns roll the page of the norns, and have their own undo.

## LITE

With the LITE engine, pappus has one swarm. achene then has no pages for swarm 2, **E3** is SWARM of swarm 1, and **K9** only shows the beat. Everything else is the same.

## A keyboard on the same MIDI slot

achene can use the same MIDI slot as a keyboard that plays pappus. pappus reads the CCs on achene's channel (16) as achene's. It still reads notes on every channel as notes. If the keyboard sends CCs, use a different channel for them.

## Settings on achene

The settings are in the `cfg` table at the top of the script. You can also change them in the greenhouse console while the script runs, for example `cfg.accel = false`.

| setting | default | function |
| ------- | ------- | -------- |
| `ch`    | 16      | the MIDI channel. Set **achene channel** on the norns to the same number |
| `accel` | true    | a fast turn moves a value further. With false, each click is one step |

## Troubleshooting

**achene says "waiting for pappus".**
Check that pappus runs on the norns, and that **achene control** is auto or on. With auto, check that SYSTEM > DEVICES > MIDI has achene in one of its slots. With on, check that **achene device** is that slot. Check that **achene channel** is the same as `cfg.ch`.

**achene says "pappus stopped" or "pappus not answering".**
"Stopped" means that pappus closed, or that another script started. "Not answering" means that achene received nothing for a few seconds. The norns can be off, disconnected or busy. The page comes back when pappus answers.

**The screen shows a page, but the knobs do nothing.**
The channels do not match. Set **achene channel** to the value of `cfg.ch`.

**The knobs of a keyboard change pages or controls.**
The keyboard sends CCs on achene's channel. See [A keyboard on the same MIDI slot](#a-keyboard-on-the-same-midi-slot).

**A key is dark or does nothing.**
K1 to K4 work only where the bottom line names them. K9 does nothing on LITE.

**The screen has no bottom line, or the keys do not match this manual.**
The script on achene is older than pappus. Upload `achene/lib/pappus.lua` again. The waiting screen must say v2.3.0 or later.

**MOD MATRIX on achene shows wrong names or squares.**
The cause is the same: the script on achene is older than pappus. Upload it again.

**The values look old after pappus starts again.**
Turn E1 or press K5. pappus then sends the page again.

## How it works

The pages are in pappus, not on achene. achene sends its knobs and keys to the norns as MIDI CCs. A turn is a distance and not a value, so pappus moves each control by its own steps. pappus sends back, as SysEx, what achene must draw. It sends only what changes, up to 25 times a second.

For this reason, new pages in pappus usually need no new script on achene. The top of `lib/achene.lua` in pappus describes the protocol.

## Credits

Carlos de Paula made this script, achene, and the version of pappus that it controls. Michael Manning created the original pappus.

This version of pappus is a [glassgarden](https://glassgarden.cc) project.

![glassgarden](../docs/manual/images/glassgarden-lockup-day.svg)
