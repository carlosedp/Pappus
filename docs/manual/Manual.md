# pappus

_scatter to the wind_

pappus is a granular instrument for the monome norns. Two swarms of grains play sound that you record or load. The sound then goes through a resonator, a filter, a delay, a colour stage and a reverb. Eight LFOs, two envelopes and eight macros can move almost every control.

![The first GRAINSWARM page: a buffer, the grains that play it and eight controls](images/screens/norns-grain.png)

## At a glance

|            |                                                                                          |
| ---------- | ---------------------------------------------------------------------------------------- |
| Sources    | two swarms, each with its own stereo buffer of up to 60 s and up to 8 voices             |
| Playback   | grains, or TAPE: the buffer as a loop, at −3× to +3× speed                               |
| Recording  | live input, sound files, or a loop with overdubs                                         |
| Effects    | RESONATOR, FILTER, DELAY, COLOUR, reverb (SPACE) and a DJ filter                         |
| Modulation | 8 LFOs, an envelope follower and an ADSR, with 4 destinations each                       |
| Performing | 8 macro knobs, 4 macro buttons, 120 snapshots, dice with undo                            |
| Control    | the norns alone, a grid, MIDI, or an [achene](../../achene/MANUAL.md) controller          |
| Machine    | the full instrument runs on a factory norns (Raspberry Pi 3)                             |

Michael Manning created pappus. This manual is for the version by Carlos de Paula, at `github.com/glassgarden/pappus`. See [Credits](#credits).

## Installation

You need a norns with a network connection. A grid is optional.

1. Open maiden in a web browser: `http://norns.local`.
2. Type this command in the maiden console:

   ```
   ;install https://github.com/glassgarden/pappus
   ```

3. On the norns, select **SYSTEM > RESTART**. The norns compiles the sound engine when it starts.
4. Start **pappus** from the SELECT menu.

To update pappus, run `git pull` in `~/dust/code/pappus`. Then select **SYSTEM > RESTART** again.

You can also install pappus over SSH (`ssh we@norns.local`). Run `git clone https://github.com/glassgarden/pappus.git` in `~/dust/code`.

> **Note:** If the norns already has the original pappus, move its `pappus` folder out of `~/dust/code` first. Both versions use that name.

## First sounds

This session takes about ten minutes. It starts with a sound file, so you need no cables at the input.

1. **Select the waveform.** pappus opens on GRAINSWARM 1 with the waveform selected. Two white lines show the selection. If a control is selected instead, turn **E1** to the left until the lines appear.
2. **Load a sound.** Turn **E2** to the right until the header says FILE. Press **K3**. The file browser opens. Select a WAV, AIFF or FLAC file.
3. **Listen.** The swarm plays the file as grains. The dots on the waveform are the grains.
4. **Shape the grains.** Turn **E1** to select SIZE, then turn **E2**. Do the same with PITCH and SPRAY.
5. **Add voices.** Press **K3** to go to the next page. Select VOICES and set it to 4. Then raise V.SPRD, so that the voices play different notes.
6. **Go to the reverb.** Hold **K1** and turn **E1** until SPACE is white. Release K1. Raise VERB, then TIME.
7. **Make it move.** Press **K2** and **K3** together to go to the LFO pages. Select DEST A. Turn **E3** until the header says G1.SPRAY, then turn **E2** to set the amount.
8. **Roll the dice.** Press K2 and K3 together to go back. Hold **K1** and press **K3**. The controls on the page move to new values. Hold K1 and press **K2** to undo the roll.
9. **Save it.** Go to SNAPSHOTS with the page picker (step 6). Select an empty slot with **E2**. Hold **K3** until the slot is full.

![The start: no input, and the hint that E2 selects the source](images/screens/norns-start.png)

To record from the input instead, see [Sources](#sources).

## The controls

### Keys and encoders

| control          | function                                                         |
| ---------------- | ---------------------------------------------------------------- |
| E1               | select a control                                                 |
| E2               | change its value                                                 |
| E3               | change its second value, or make fine changes if there is none   |
| K2               | previous page                                                    |
| K3               | next page                                                        |
| K2 + K3          | go to the LFO pages, and back                                    |
| hold K1, turn E1 | the [page picker](#the-page-picker)                              |
| hold K1, press K3 | roll the [dice](#dice) on this page                              |
| hold K1, press K2 | undo the last roll                                               |
| hold K2          | reset the control and remove its modulation                      |
| hold K3          | the page's switch (see below)                                    |

To hold K2 or K3, keep it down for about half a second.

> **Note:** A short press on K1 opens the norns menu. The norns gives K1 to pappus only after a quarter of a second. Hold K1 first, then use the other control.

Hold K3 for the switch of the page you are on:

| page                | switch                                         |
| ------------------- | ---------------------------------------------- |
| GRAINSWARM, RANDOM  | LOCK: hold the buffer                          |
| RESONATOR           | FREEZE: hold what rings                        |
| DELAY               | HOLD: repeat what is in the delay              |
| COLOUR              | BYPASS                                         |
| SPACE               | FREEZE: hold the reverb's tail                 |
| LFO, ENV, ADSR      | LFO HOLD: stop all modulation where it is      |
| SIGNAL              | DIM: lower the output by 15 dB                 |

While a switch is on, its name replaces the page's name in the header.

If your norns has encoders that you can push, a push on E1 resets the selected control. A push on E2 or E3 rounds the value.

### The page picker

![The page picker, with FILTER selected](images/screens/norns-picker.png)

Hold **K1** and turn **E1** to see every page on one screen. The page you came from stays bright.

- **E1** moves one page at a time, and **E2** moves one row at a time.
- Release **K1** to open the selected page.
- Press **K2** or **K3** to close the picker and stay where you were.

Each swarm is one item in the picker. It opens the page of that swarm that you used last.

### The screen

- **The header** has the page's name on the left and the selected control's value on the right. A second value, such as a mode, is between them.
- **The dots** after GRAINSWARM show which of the six swarm pages is open. The first three are for swarm 1.
- **The marks** after the other names show the state of the two buffers, swarm 1 first:

| mark          | the buffer                                    |
| ------------- | --------------------------------------------- |
| hollow square | has no input                                  |
| dot           | records                                       |
| two bars      | is held, by LOCK or by SOS at the top         |
| triangle      | plays a file                                  |

- **The picture** shows what the module does now, with modulation included.
- **The controls** each have a name and a bar. The selected control is white. A dim control does nothing with the present settings.

![SPRAY and PITCH under modulation](images/screens/norns-modulated.png)

A small mark over a name shows that an LFO, ENV, ADSR or a macro moves that control. A bright tick on the bar shows the value that you hear. Your own setting does not change.

If something else moves a control, such as MIDI or a grid, its new value replaces its name for a second.

## The sound path

```
swarm 1 \
         >  RESONATOR  >  FILTER  >  DELAY  >  COLOUR  >  SPACE  >  DJ  >  out
swarm 2 /
```

The pages are in the same order as the sound. Each effect has a **WET** control or an amount, and does nothing while it is at 0. A new patch therefore starts dry.

Both swarms go into the resonator when pappus starts. The [SIGNAL](#signal) page changes where each swarm goes into the path. The DRY IN control on an effect's page does the same for that effect.

## GRAINSWARM

pappus has two swarms, with three pages each. They are independent, except that they share the scale. All of this chapter applies to both swarms.

### Sources

![SOURCE on FILE: K3 opens the file browser](images/screens/norns-file.png)

Select the waveform: turn **E1** to the left past the first control. Then turn **E2** to select the source:

| source         | function                                                           |
| -------------- | ------------------------------------------------------------------ |
| NO INPUT (off) | records nothing and keeps the buffer                               |
| STEREO IN      | records both inputs                                                |
| MONO L, MONO R | records one input to both sides                                    |
| FILE           | plays a sound file. K3 opens the file browser                      |

**To record from the input:**

1. Select STEREO IN, MONO L or MONO R. You hear the input without change.
2. Go to **SOS** and raise it. The grains replace the input as SOS goes up.
3. Hold **K3** to lock the buffer. The grains continue to play what is in it.

**SOS** (sound on sound) sets two things: how much of the grains you hear, and how much of the old sound each new pass keeps. At 0, the buffer records over itself and you hear only the input. At the top, the buffer is held.

**To play a file**, select FILE and press **K3**. The swarm never records over a file while the source is FILE. BUFFR changes to the length of the file, up to 60 s. pappus converts files that are not at 48 kHz, so a long file can take a moment to load. The old sound plays until then.

> **Note:** The norns also has its own path from input to output. PARAMS > **norns in>out monitor** is off, because pappus already passes the input through.

### The grain page

![The grain page: five voices in a held buffer](images/screens/norns-grain.png)

| control | E2                                                       | E3                                    |
| ------- | -------------------------------------------------------- | ------------------------------------- |
| PITCH   | the pitch of the grains, ±24 semitones                   | the scale, for both swarms            |
| SIZE    | the length of a grain, in beats                          | fine                                  |
| RATE    | how often grains start: 4/1 to 1/64, or FREE             | the rate in Hz, when RATE is FREE     |
| SPRAY   | how far grains scatter from the play position            | the type of scatter                   |
| SLIDE   | how the play position moves through the buffer           | the type of movement                  |
| SHAPE   | the envelope of a grain                                  | REVERSE                               |
| SOS     | sound on sound (see [Sources](#sources))                 | TILT, a tone control before the buffer |
| SWARM   | adds two detuned copies of each grain, wide in stereo    | the interval of the copies            |

**RATE on swarm 2** has one more value, **LINK**. With LINK, swarm 2 follows the rate of swarm 1, and E3 sets the ratio.

**SPRAY types.** RANDOM moves each grain to a random position. WARP moves the position smoothly. The MONO versions of both keep the grains in the centre.

**SLIDE types:**

| type    | function                                                                               |
| ------- | -------------------------------------------------------------------------------------- |
| STRETCH | the play position moves at −1× to 2× speed. UNITY is normal speed. Pitch does not change |
| POS     | the play position stays at one point of the window                                     |
| D.SYNC  | the play position stays behind the record position by a length in beats                |
| D.FREE  | the same, by a length in seconds                                                       |

**REVERSE** is the chance that a grain plays backwards. A reversed grain covers the same part of the buffer.

**SWARM intervals** are DETUNE, 5TH, OCT and 5TH+OCT.

### The buffer page

![The buffer page, with VOICES selected](images/screens/norns-buffer.png)

| control        | function                                                             |
| -------------- | -------------------------------------------------------------------- |
| BUFFR          | the length of the buffer, 0.5 to 60 s                                |
| WIN.ST, WIN.EN | the start and end of the window that the swarm plays                 |
| VOICES         | how many voices play, 1 to 8                                         |
| EUCLID         | the density of the rhythm. At 0, every grain plays                   |
| LEN            | the length of the rhythm, 2 to 16 steps                              |
| PHASE          | how far apart the voices are in time                                 |
| V.SPRD         | how far apart the voices are on the scale. E3 selects the scale      |

![Four hits in eight steps](images/screens/norns-euclid.png)

Select EUCLID, LEN or PHASE to see the rhythm. Each column is a step, and a bright column is a step on which grains play.

PHASE has two functions. With EUCLID at 0, the voices start one after the other, like a strum. With EUCLID up, each voice plays the same rhythm from a different step.

### The RANDOM page

![RANDOM: each grain up to seven semitones away, on the scale](images/screens/norns-random.png)

The top row makes each grain different from the others. At 0, these controls do nothing.

| control | how each grain can differ                                                          |
| ------- | ---------------------------------------------------------------------------------- |
| PITCH   | up or down, by up to 24 semitones, always to a note of the scale                   |
| SIZE    | shorter, down to one eighth of SIZE                                                |
| TIMING  | later, by up to almost one step. The tempo does not change                         |
| LEVEL   | quieter, by up to 18 dB                                                            |

The bottom row has four controls that work well with these: SPRAY, REV (REVERSE), SWARM and RATE. RANDOM does nothing on TAPE.

### TAPE

![A swarm on TAPE](images/screens/norns-tape.png)

On **TAPE**, a swarm plays its buffer as one loop, without grains. To change to TAPE, select the waveform and turn **E3**. The first page then has these controls:

| control        | function                                                                       |
| -------------- | ------------------------------------------------------------------------------ |
| SPEED          | −3× to +3×. The pitch follows the speed, and negative values play backwards    |
| PITCH          | the same in semitones, ±24. Use it to tune a loop                              |
| SYNC           | FREE, or the length of one pass: 1/4 to 16 bars at the present tempo           |
| XFADE          | the crossfade where the loop starts again, 1 ms to 0.5 s                       |
| SOS            | as on the grain page                                                           |
| WIN.ST, WIN.EN | the start and end of the loop                                                  |
| MODE           | GRAINS or TAPE                                                                 |

With SYNC on, pappus calculates the speed. SPEED then sets only the direction, and PITCH still transposes.

Use a short XFADE for drums, and a long one for sounds whose ends do not match.

### Recording a loop

![K1 held on TAPE: the next press on K3 records](images/screens/norns-loop.png)

Each swarm can record a loop of an exact length, then add layers to it.

1. Set the swarm to **TAPE** and select the waveform.
2. Hold **K1**. The hint on the waveform says what K3 does next.
3. Press **K3** to start to record (**REC**).
4. Press **K3** again to close the loop. It plays immediately.
5. Press **K3** again to add a layer (**OVERDUB**), and once more to stop.

To clear the loop, hold K1 and press **K2**.

A loop is from half a second to one minute long. If the source is off or FILE, pappus selects the last input that you used.

These settings are in **PARAMS > LOOP RECORDING**:

| setting              | function                                                                        |
| -------------------- | ------------------------------------------------------------------------------- |
| rec starts and ends  | AT ONCE, ON THE BEAT or ON THE BAR. pappus corrects a press that is a little early or late |
| overdub keeps        | how much of the old layers each pass keeps. Lower it to make old layers fade    |
| rec / overdub, clear loop | the same functions as the keys, for a MIDI footswitch                      |

Some points to know:

- OVERDUB works only at normal speed: SPEED at 1 or −1, and PITCH at 0.
- You cannot undo an overdub. Save a snapshot first.
- A loop is locked, on TAPE, and BUFFR is its length. You can then change SPEED, SYNC and the window, or set MODE to GRAINS.
- If you unlock the buffer or change BUFFR, the loop becomes an ordinary buffer.

## RESONATOR

![The resonator in STRING mode](images/screens/norns-resonator.png)

The resonator rings at the notes that the grains play. Each vertical line is one string or partial.

| control | E2                                                                    | E3                          |
| ------- | --------------------------------------------------------------------- | --------------------------- |
| FREQ    | the pitch, ±48 semitones                                              | where the notes come from   |
| STRUCT  | the partials: harmonic in the centre, gong to the left, bell to the right | the model: MODAL or STRING |
| BRIGHT  | the level of the high partials                                        | fine                        |
| DAMP    | how long it rings                                                     | fine                        |
| POSN    | the point where the sound hits it: hollow in the middle, full at the edge | fine                    |
| DRY IN  | how much of swarm 1 goes in                                           | how much of swarm 2 goes in |
| GRAIN   | adds noise that follows the level of the grains                       | the type of noise           |
| WET     | how much of the resonator you hear                                    | fine                        |

FREQ gets its notes from one of four places:

| mode   | the notes                                                                      |
| ------ | ------------------------------------------------------------------------------ |
| GRAINS | the notes of the swarm that feeds the resonator most. FREQ transposes them     |
| FREE   | one harmonic series, with FREQ as its root                                     |
| SCALE  | the same, with the root on a note of the scale                                 |
| GRID   | a chord of its own, which you play on a grid. FREQ transposes it               |

## FILTER

![The filter, with SPREAD between left and right](images/screens/norns-filter.png)

| control | function                                                                       |
| ------- | ------------------------------------------------------------------------------ |
| CUTOFF  | 20 Hz to 18 kHz                                                                |
| RES     | the resonance                                                                  |
| MORPH   | from lowpass (LP) through bandpass (BP) to highpass (HP), with every point between |
| SPREAD  | moves the left and right cutoffs apart, by up to one octave each               |
| SLOPE   | 12 or 24 dB per octave                                                         |
| WET     | how much of the filter you hear                                                |

The bright curve is what you hear, and its fill follows the output level. The dot is the cutoff. While WET is not at the top, a faint line shows the full shape of the filter. You can thus set the filter before you raise WET.

## DELAY

![The delay: four taps on a line of time](images/screens/norns-delay.png)

The delay has eight taps on a grid of steps. Time goes from left to right.

| control | E2                                                              | E3                                       |
| ------- | --------------------------------------------------------------- | ---------------------------------------- |
| RATE    | the length of one delay cycle. x1 is one beat                   | taps follow the grid rows of swarm 1: on or off |
| FEEDBK  | how much of the output repeats                                  | fine                                     |
| SPREAD  | how far apart the taps are in stereo                            | the pitch of the taps: OFF, OCT, OCT+5TH or SCALE |
| EUCLID  | how many taps play                                              | the number of steps: 16, 12, 9 or 7      |
| TILT    | a tone control                                                  | its band: LOW, MID or HIGH               |
| DIFFUS  | blurs the taps                                                  | fine                                     |
| WET     | how much of the delay you hear                                  | fine                                     |
| DRY IN  | how much of swarm 1 goes in here                                | how much of swarm 2 goes in here         |

With a grid, you can put each tap on a step yourself. See [The grid](#the-grid).

## COLOUR

![COLOUR: the picture follows the settings](images/screens/norns-colour.png)

| control | E2                                                                        | E3                                    |
| ------- | ------------------------------------------------------------------------- | ------------------------------------- |
| DRIVE   | saturation                                                                | fine                                  |
| CRUSH   | lowers the bit depth and the sample rate                                  | BIT CRUSH, REDUX or BIT+REDUX         |
| LOSS    | the damage of a low-quality audio file: holes in the sound, then a narrow band | fine                             |
| WOW     | the slow drift of a tape machine                                          | fine                                  |
| NOISE   | adds noise that follows the level of the sound                            | the type of noise                     |
| N.DEC   | how long the noise takes to stop                                          | how strongly it follows the level     |
| N.TONE  | the tone of the noise. For a recorded noise, its speed                    | fine                                  |
| DRY IN  | how much of swarm 1 goes in here                                          | how much of swarm 2 goes in here      |

The types of noise are WHITE, PINK, DUST and every WAV file in the `audio` folder of pappus. Five recordings come with it: couscous, pine, rain, rice and sea. You can add your own files there. pappus reads the folder when it starts and keeps every file in memory, so do not add many long ones.

## SPACE

![SPACE: the tail of the reverb, from left to right](images/screens/norns-space.png)

| control | E2                                                                 | E3                         |
| ------- | ------------------------------------------------------------------ | -------------------------- |
| VERB    | how much reverb you hear                                           | fine                       |
| TIME    | the size and the length of the reverb. At the top it does not stop | fine                       |
| SHINE   | adds a copy of the tail at a higher pitch                          | OCT, 5TH or SCALE          |
| DJ      | one filter for the full mix                                        | fine                       |

Hold **K3** to freeze the tail. The tail then stays as it is, and no new sound goes into it.

![The DJ filter to the left: a lowpass at 2 kHz](images/screens/norns-dj.png)

**DJ** filters the full output, with the reverb's tail. To the left it removes high frequencies, down to 90 Hz. To the right it removes low frequencies, up to 7 kHz. In the centre it is off. A fast turn moves it further. Dice does not change it.

## Modulation

### The LFOs

Press **K2** and **K3** together to go to the LFO pages. There is one page for each of the eight LFOs, one for the envelope follower and one for the ADSR.

![LFO 1 moves SPRAY and CUTOFF](images/screens/norns-lfo.png)

| control        | E2                                                                       | E3                  |
| -------------- | ------------------------------------------------------------------------ | ------------------- |
| RATE           | the speed, as a ratio of the beat. The header also shows it in Hz        | fine                |
| SHAPE          | STEP, GLIDE, SINE, TRI, SAW or SQUARE                                    |                     |
| PHASE          | where the wave starts. It does nothing on STEP and GLIDE                 | fine                |
| MACH           | how much a STEP or GLIDE pattern repeats                                 | fine                |
| DEST A to D    | the amount for each of the four destinations                             | the destination     |

STEP and GLIDE play a pattern of 16 random values. STEP jumps between the values, and GLIDE moves smoothly. **MACH** is the chance that each value stays the same on the next pass. At 0, every value is new. At the top, the pattern repeats without change.

![LFO 2 plays a stepped pattern](images/screens/norns-lfo-step.png)

A destination in use has the name of the control that it moves. For example, G1.SPRAY is SPRAY on swarm 1, and FL.CUTOFF is CUTOFF on FILTER. Amounts are gentle near the centre: 0.5 moves a control through one eighth of its range. A negative amount moves it the other way.

### The envelope follower

![ENV lowers the reverb while the sound is loud](images/screens/norns-env.png)

**ENV** follows the level of a sound. It has four destinations, as an LFO does.

| control | function                                                                              |
| ------- | ------------------------------------------------------------------------------------- |
| ATTACK  | how quickly it goes up                                                                |
| RELEAS  | how quickly it goes down                                                              |
| SRC     | what it follows: the output (OUT), a swarm (GS1, GS2) or the input (IN L+R, LEFT, RIGHT) |
| SENS    | the sensitivity                                                                       |

A negative amount makes a control go down when the sound is loud. For example, ENV to VERB with a negative amount keeps the reverb out of the way of the notes.

### The ADSR

![A held note: the ADSR stays at SUST](images/screens/norns-adsr.png)

**ADSR** is an envelope that you play. It starts when you press a key, and it has four destinations. The dot shows where it is now.

| control | E2                                                         | E3                                 |
| ------- | ---------------------------------------------------------- | ---------------------------------- |
| ATTACK  | the time to go to the top, 2 ms to 8 s                     | what plays it: MIDI+GRID, MIDI or GRID |
| DECAY   | the time to go from the top to SUST                        | fine                               |
| SUST    | the level while you hold the key                           | fine                               |
| RELEAS  | the time to go to 0 after you release the last key         | fine                               |

**From MIDI**, every note on the channel in **PARAMS > MIDI** starts it. This works when **notes** is off too. A keyboard can then play the envelope without a change to the voices.

**From a grid**, the note keys on GRAINSWARM and RESONATOR start it. They also change the note on that row.

A new note starts the envelope again from its present level. LFO HOLD stops the ADSR where it is.

For example, send ADSR to CUTOFF on FILTER. Each note then opens the filter.

### MOD MATRIX

![MOD MATRIX: routes from three LFOs and the ADSR, and ENV to VERB with a negative amount](images/screens/norns-matrix.png)

**MOD MATRIX** shows every route on one page. The columns are the eight LFOs, ENV (E) and ADSR (A). The rows are the destinations in use. A bright square is a large amount. An outline with a bar is a negative amount.

| control                | function                                                                    |
| ---------------------- | --------------------------------------------------------------------------- |
| E1                     | select a row                                                                |
| E2                     | select a column. The first column is the names                              |
| E3 on a square         | change the amount. If there is no route, this makes one                     |
| E3 on a name           | change the destination of the full row                                      |
| E3 on **+ ADD**        | select a destination for a new row                                          |
| hold K2                | remove the route. On a name, remove the row                                 |
| hold K3 on a square    | LEARN: the next control that you turn becomes a destination of this source  |
| K2 + K3                | go to the page of the selected source, and back                         |

If all four destinations of a source are in use, the header says FULL, for example `L3 FULL`. To cancel LEARN, hold K3 again.

This page and the LFO pages show the same settings. A change on one is a change on the other.

## SIGNAL

![SIGNAL: the path, with a level in each box](images/screens/norns-signal.png)

The top row sets how much of each swarm goes into each part of the path. **E2** is swarm 1, and **E3** is swarm 2.

| control | the swarms go                                            |
| ------- | -------------------------------------------------------- |
| RES     | into the resonator, and then through everything after it |
| DLY     | into the delay, past the resonator and the filter        |
| COL     | into COLOUR, past everything before it                   |
| DIRECT  | to the output, past every effect                         |

To make a swarm miss an effect, set its level there to 0 and raise it at a later point. The picture shows a line for each connection in use, and the level in each box.

The bottom row is for the output:

| control | function                                                              |
| ------- | --------------------------------------------------------------------- |
| COMP    | the compressor on the mix                                             |
| LIMIT   | the highest level that the limiter lets through                       |
| LEVEL   | the output level                                                      |
| BPM     | the tempo. It says EXT while something else controls the norns clock  |

## PERFORM

![PERFORM: eight macros and four buttons](images/screens/norns-perform.png)

A **macro** is one knob that moves many controls, each by its own amount. A macro adds to the controls, so their own settings do not change. At 0, a macro does nothing.

The eight macros have a first set of controls:

| macro  | turned up                                       |
| ------ | ----------------------------------------------- |
| SIZE   | longer grains on both swarms                    |
| SCATTR | more SPRAY on both swarms                       |
| SWARM  | more SWARM on both swarms                       |
| RING   | more resonator, and a longer ring               |
| DIRT   | DRIVE and some CRUSH                            |
| ECHO   | more delay, and more feedback                   |
| SPACE  | more reverb, and some SHINE                     |
| WOW    | tape drift                                      |

The four **buttons** are macros too. They are fully on while you hold them. They start as REV, FREEZE, HOLD and CLEAN. Turn **E1** past the eight knobs to select a button. Then turn **E2** to the right to hold it on, and to the left to release it.

**To map a macro:**

1. Select the macro and hold **K3**. The header says MAP and the macro's name.
2. Go to any page and turn the controls that the macro will move. The distance that you turn is how far the macro moves the control at 100 %.
3. To remove a control from the macro, select it and hold **K2**.
4. Hold **K3** again to finish.

While you map, hold **K2** on PERFORM to clear the full macro.

An LFO, ENV or ADSR can move a macro: select MACRO 1 to MACRO 8 as the destination. **PARAMS > MACROS** has the names of the macros. You can put all twelve on a MIDI controller there.

## SNAPSHOTS

![SNAPSHOTS: 120 slots](images/screens/norns-snapshots.png)

A snapshot holds every setting, the chords of the grid and the sound in both buffers. There are 120 slots.

| control       | function                                       |
| ------------- | ---------------------------------------------- |
| E2            | select a slot                                  |
| E3            | select a row                                   |
| hold K2       | load the slot                                  |
| hold K3       | save to the slot                               |
| hold K2 + K3  | clear the slot                                 |

A slot fills while you hold the key. If you release the key too soon, nothing happens.

> **Warning:** If you load an empty slot, pappus starts a new project. It resets every setting and clears both buffers.

A save locks both buffers, so that the snapshot is what you hear. A load sets the source of both swarms to off, so that the input does not record over the snapshot. Macros are not part of a snapshot.

### Launch and names

![K1 held: K2 changes LAUNCH, K3 opens the name](images/screens/norns-snapshots-k1.png)

Hold **K1** and press **K2** to select how a snapshot loads:

| LAUNCH   | function                                                                             |
| -------- | ------------------------------------------------------------------------------------ |
| FADE     | the sound fades out in one second, everything changes, and the sound fades in         |
| QUICK    | the same, with a gap of about a quarter of a second                                  |
| NEXT BAR | the snapshot waits, then starts on the next bar. The grains start on the bar too     |

With NEXT BAR, the slot blinks while it waits. Load a different slot to replace it, or the same slot to cancel.

Hold **K1** and press **K3** to give the slot a name of up to 12 letters.

## Dice

Hold **K1** and press **K3** to roll the dice. Every control on the page moves part of the way to a random value. Modes change only sometimes. The header says DICE. Hold **K1** and press **K2** to undo the last roll.

**PARAMS > PERFORMANCE > dice amount** sets how far the controls move. The default is 30 %, so a roll gives a variation of your patch. Each new roll moves further from the start.

Dice never changes:

- the output level, the limiter, DIM and DJ
- BUFFR, the source and the file
- LOCK, HOLD, FREEZE and BYPASS
- the destinations of the modulation sources, and what plays the ADSR

> **Note:** On a TAPE page with the waveform selected, K1 + K3 records a loop instead. On SNAPSHOTS, it opens the name.

## PAPPUS

![PAPPUS: a seed for every grain](images/screens/norns-pappus.png)

The last page has no controls. Every grain that plays releases a seed. The output level, the LFOs and COLOUR change how the seeds move and look. With a grid, this page also has the snapshot slots.

## The grid

pappus works with a grid of 128 keys. The grid shows the page that is open on the norns.

**On the GRAINSWARM pages**, each row is a voice:

| keys             | function                                                                  |
| ---------------- | ------------------------------------------------------------------------- |
| columns 1 to 12  | the note, from C to B. Press the lit key to turn the voice off            |
| columns 13 to 16 | the octave                                                                |
| a held key       | E2 sets the level of that voice, and E3 sets the chance that it plays      |

**On RESONATOR**, the same keys set the chord of the resonator. You hear it when the mode of FREQ is GRID.

**On DELAY**, each row is a tap, and each column is a step. Press a key to put the tap on that step. Press it again to turn the tap off. The first press takes the present pattern and sets EUCLID to 0. Raise EUCLID to use the automatic pattern again.

**On SNAPSHOTS and PAPPUS**, columns 1 to 15 are the 120 slots:

| keys                                       | function        |
| ------------------------------------------ | --------------- |
| a slot                                     | load it         |
| hold the top half of column 16 and a slot    | save to the slot |
| hold the bottom half of column 16 and a slot | clear the slot   |

**On the other pages**, each row is a control. The left key is its lowest value, and the right key is its highest.

## MIDI

The MIDI settings are in **PARAMS > MIDI**.

| setting           | function                                                             |
| ----------------- | -------------------------------------------------------------------- |
| notes             | off, voices or transpose                                             |
| device, channel   | where pappus receives notes                                          |
| velocity to level | on: a hard key press gives a louder voice                            |
| program change    | snapshots: programs 1 to 120 load slots 1 to 120. The default is off |

- **voices**: each key that you hold plays one of the eight voices of swarm 1. Middle C is the original pitch. When you release every key, the swarm is silent.
- **transpose**: a key changes PITCH on swarm 1, and the chord stays. Middle C is 0.

Program changes load snapshots as LAUNCH says, and ignore empty slots. Some devices count programs from 0, and send 0 for slot 1.

You can put any parameter on a MIDI controller with the norns' own **PARAMS > MAP**.

MIDI notes also start the [ADSR](#the-adsr), with every setting of **notes**.

**Clock.** pappus follows the norns clock (**PARAMS > CLOCK**). With an external clock, the swarms run until the first start or stop message. After that, they follow the transport. Delays and reverbs continue when the transport stops.

### achene

[achene](https://vfmod.com/achene) is a controller with twelve encoders, sixteen lit keys and a screen. It gives you eight controls at a time and follows the page on the norns. It has its own manual, [pappus on achene](../../achene/MANUAL.md).

## Saving

| what                       | where pappus keeps it                                                                |
| -------------------------- | ------------------------------------------------------------------------------------ |
| settings and sound         | in a snapshot                                                                        |
| settings only              | in a PSET (**PARAMS > PSET**). It remembers which files you loaded. It does not keep recordings or grid chords |
| macros                     | automatically, and in each PSET                                                      |
| achene settings            | automatically                                                                        |

To keep a recording, save a snapshot.

## CPU load

pappus runs in full on every norns. A module that you cannot hear does not use the CPU. On a factory norns, pappus uses about 21 % with no effects.

If a patch needs too much, the **CPU governor** removes small details until the load is below a limit. It starts with the details that are hardest to hear, and restores them when there is room. It never turns off a module that you turned up. The header shows its work:

| header       | meaning                                                   |
| ------------ | --------------------------------------------------------- |
| `GOV 2`      | the governor holds back two steps of detail               |
| `CPU 74 G2`  | the same, and the load is 74 %                            |

These are the steps, in order:

| step   | what the governor removes                                                        |
| ------ | -------------------------------------------------------------------------------- |
| 1      | the diffusion of the delay                                                       |
| 2      | the upper partials of MODAL, or the second string of STRING                      |
| 3      | the holes in LOSS. A lowpass replaces them                                       |
| 4      | the copies from SWARM                                                            |
| 5 to 6 | the overlap of long grains                                                       |
| 7 to 8 | voices: each swarm plays at most 6, then 4. The top rows of the grid stop first  |

**PARAMS > PERFORMANCE > cpu budget** sets the limit. The default is 80 %.

### Settings for a slow machine

These settings are in **PARAMS > PERFORMANCE**. On a factory norns, they start at the lighter values.

| setting       | values              | function                                                                                  |
| ------------- | ------------------- | ----------------------------------------------------------------------------------------- |
| screen fps    | 25, 20, 15, 10      | how often the screen changes. The sound stays the same                                    |
| grid fps      | 25, 15, 10          | how often the grid changes                                                                |
| screen detail | FULL, LITE          | how much detail the pictures have                                                         |
| mod fps       | 60, 30              | how often the LFOs move the controls. At 30, the fastest LFO is 6 Hz instead of 12 Hz     |

If the encoders feel slow, lower these values first. The norns uses the same processor time for the screen and the encoders.

### LITE

**LITE** is a smaller version of pappus that uses less CPU. Select it in **PARAMS > PERFORMANCE > engine (next load)**, then start pappus again. The line below shows which version runs.

|                  | FULL                         | LITE                       |
| ---------------- | ---------------------------- | -------------------------- |
| swarms           | 2                            | 1                          |
| MODAL            | 6 partials per voice         | 3 partials per voice       |
| STRING           | 2 strings per voice          | 1 string per voice         |
| LOSS             | holes and a narrow band      | a narrow band only         |
| reverb           | full diffusion               | half of the diffusion      |

PSETs and snapshots work on both. LITE keeps the settings of swarm 2 but does not play it.

## Troubleshooting

**There is no sound.**
Check the source: select the waveform on GRAINSWARM and turn E2. With an input selected, check that the norns receives it. The mark after the page's name shows the state of each buffer.

**I hear the input, but no grains.**
SOS is at 0. Raise it, or hold K3 to lock the buffer.

**An effect does nothing.**
Raise its WET control. Then check on SIGNAL that a swarm goes into that part of the path.

**A control does not stay at my value.**
A mark over its name means that an LFO, ENV, ADSR or a macro moves it. Hold K2 on the control to reset it and remove its modulation routes. For a macro, turn the macro to 0.

**I hear clicks, or the header shows a high CPU load.**
Check that **cpu budget** is not OFF. Then try 70 %, or LITE.

**The encoders jump or feel slow.**
Lower **screen fps** and set **screen detail** to LITE.

**I loaded a snapshot, and now the input does not record.**
This is correct. A snapshot turns the source off to protect its sound. Unlock the buffer and select the source again.

**The file browser shows no files.**
Copy your sound files to `dust/audio` on the norns, over the network or with a USB drive.

**pappus does not start after an update.**
Select **SYSTEM > RESTART**. The norns must compile the sound engine again.

## Quick reference

| page       | controls, left to right and top to bottom                             | hold K3   |
| ---------- | --------------------------------------------------------------------- | --------- |
| GRAINSWARM | PITCH, SIZE, RATE, SPRAY / SLIDE, SHAPE, SOS, SWARM                   | LOCK      |
| on TAPE    | SPEED, PITCH, SYNC, XFADE / SOS, WIN.ST, WIN.EN, MODE                 | LOCK      |
| page 2     | BUFFR, WIN.ST, WIN.EN, VOICES / EUCLID, LEN, PHASE, V.SPRD            | LOCK      |
| RANDOM     | PITCH, SIZE, TIMING, LEVEL / SPRAY, REV, SWARM, RATE                  | LOCK      |
| RESONATOR  | FREQ, STRUCT, BRIGHT, DAMP / POSN, DRY IN, GRAIN, WET                 | FREEZE    |
| FILTER     | CUTOFF, RES, MORPH / SPREAD, SLOPE, WET                               |           |
| DELAY      | RATE, FEEDBK, SPREAD, EUCLID / TILT, DIFFUS, WET, DRY IN              | HOLD      |
| COLOUR     | DRIVE, CRUSH, LOSS, WOW / NOISE, N.DEC, N.TONE, DRY IN                | BYPASS    |
| SPACE      | VERB, TIME, SHINE, DJ                                                 | FREEZE    |
| MOD MATRIX | the routes                                                            | LEARN     |
| SIGNAL     | RES, DLY, COL, DIRECT / COMP, LIMIT, LEVEL, BPM                       | DIM       |
| PERFORM    | eight macros, four buttons                                            | map       |
| SNAPSHOTS  | 120 slots                                                             | save      |
| LFO 1 to 8 | RATE, SHAPE, PHASE, MACH / DEST A, B, C, D                            | LFO HOLD  |
| ENV        | ATTACK, RELEAS, SRC, SENS / DEST A, B, C, D                           | LFO HOLD  |
| ADSR       | ATTACK, DECAY, SUST, RELEAS / DEST A, B, C, D                         | LFO HOLD  |

| K1 held, and | on most pages | on TAPE, waveform selected | on SNAPSHOTS |
| ------------ | ------------- | -------------------------- | ------------ |
| K3           | roll the dice | REC, close, OVERDUB        | name         |
| K2           | undo the roll | clear the loop             | LAUNCH       |
| E1           | page picker   | page picker                | page picker  |

## Credits

**Michael Manning** created pappus: the instrument, its sound and its pages. The original is at `github.com/FoundSoundsMM/pappus`.

**Carlos de Paula** develops this version, at `github.com/glassgarden/pappus`. It adds:

- an engine that runs the full instrument on a factory norns, with the CPU governor
- TAPE, loop recording, sound files, RANDOM and REVERSE
- FILTER, the DJ filter and the reverb's FREEZE
- MOD MATRIX, the ADSR, four destinations for each source, macros and dice
- LAUNCH and names for snapshots, and the page picker
- the achene controller script, and these manuals

Both versions were written with Claude Code.

This version is a [glassgarden](https://glassgarden.cc) project. glassgarden is the music project of Carlos de Paula: generative ambient, grown in small sealed worlds.

![glassgarden](images/glassgarden-lockup-day.svg)
