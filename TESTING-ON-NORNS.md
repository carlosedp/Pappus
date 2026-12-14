# Testing `pi3-engine-split` on a real norns

Everything on this branch was tested on a desktop: real SuperCollider (offline
and real-time), the Lua script against a mock of norns, and rendered screen
frames. What none of that can tell you: Pi 3 CPU, how it sounds through real
hardware, how the controls feel, and whether it behaves inside real norns.
That's this list.

Tick things off as you go. Anything marked **report** is a number or an
observation worth writing down.

---

## 0. Setup

- [ ] Note the norns: Pi 3 or Pi 4 (or CM3/CM4), and the system version
      (SYSTEM > UPDATE shows it). **Report.**
- [ ] Install the branch. Over SSH (`ssh we@norns.local`, password `sleep`):
      ```
      cd ~/dust/code
      mv pappus pappus-upstream        # only if the original is installed
      git clone -b pi3-engine-split https://github.com/carlosedp/Pappus.git pappus
      ```
- [ ] **SYSTEM > RESTART.** Required: the engine class changed, and
      SuperCollider only compiles classes at startup.
- [ ] Keep maiden open (http://norns.local) to watch for errors. The matron
      tab shows Lua errors and the SuperCollider tab shows engine errors.

### Watching CPU and the governor

The script header only shows `CPU nn` above 70%. To see the numbers all the
time, paste this into maiden's **SuperCollider** tab:

```
~mon = Routine { loop {
    var e = Crone.engine;
    if(e.respondsTo(\level)) {
        [\cpu, Crone.server.avgCPU.round(0.1), \gov, e.level, \cut, e.cut.asArray].postln
    } { [\cpu, Crone.server.avgCPU.round(0.1), \engine, e].postln };
    1.wait } }.play;
```

Start pappus first, or the line shows `engine nil` until it loads (it keeps
running across reloads).

Stop it with `~mon.stop;`. If `cpu` stays at `0.0` while sound is playing,
the governor can't see the load: **report that, it matters** (see section 3).

---

## 1. Smoke test

- [ ] Script loads with no red errors in maiden (matron or SuperCollider tab).
- [ ] SuperCollider tab shows `Engine_Pappus: FULL graph` or `LITE graph`,
      then `Engine_Pappus: loaded`. **Report which.**
- [ ] PARAMS > PERFORMANCE > ENGINE "running" agrees with that line.
- [ ] Source to STEREO IN with something plugged in: you hear the input
      passing through.
- [ ] Raise SOS: grains come in. Long-press K3 locks the buffer.
- [ ] Run every page once (K2/K3, and K2+K3 to change lanes). No errors.

---

## 2. CPU (the point of the branch)

Use the same input and settings for each run. Write down **avg cpu** from the
monitor after ~10 s on each step.

| step | settings | FULL | LITE |
|---|---|---|---|
| a | just loaded, source OFF | | |
| b | source STEREO, SOS 0 (dry) | | |
| c | SOS 0.8, 4 grain voices gated, resonator WET 0.5, delay WET 0.4, reverb 0.3 | | |
| d | everything up: both swarms SOS 0.8, all 8 grain voices gated, SWARM 0.5, resonator + GRAIN, delay + DIFFUSE, DRIVE, CRUSH, LOSS, NOISE, WOW, reverb + SHINE | | |
| e | as d, with cpu budget OFF | | |

"Grain voices" are the swarm's 8 gated voices (grid rows), not the
resonator's voices.

- [ ] Fill the table on the Pi 3. For FULL, set PARAMS > PERFORMANCE >
      **engine (next load)** to FULL (the `running` line under it is
      read-only) and **reload the script**. Or over SSH:
      `echo full > ~/dust/data/pappus/mode.txt`. Do the same for LITE. **Report.**
- [ ] For reference, the forum had original FULL at 90–100% from load, and
      original LITE at 50–60% idle and 100% cranked.
- [ ] Any dropouts or crackles, and at which step? **Report.**
- [ ] Do the same on a Pi 4 if you have one (FULL only is fine).

---

## 3. Governor

With FULL on a Pi 3 and cpu budget at 80%:

- [ ] Go from step b straight to step d (turn things up quickly). The header
      should show `GOV n`, and `cpu` should settle at or below about 80.
      **Report** how long it takes, and whether there are dropouts on the way up.
- [ ] The monitor's `gov` climbs one step at a time, and `cut` lists what was
      taken away (`ddiff`, `modal_b`, `string_b`, `loss`, ...).
- [ ] Listen at each step: is any step obviously audible? Which one?
      **Report.** The ladder order is in `lib/pappus_graph.scd` (`ladder:`) and
      is easy to reorder.
- [ ] Turn things back down: steps come back one at a time over several
      seconds, and `GOV` disappears at 0.
- [ ] Leave it at step d for a few minutes: the level should not keep jumping
      up and down. **Report** if it flaps.
- [ ] Budget 60%: it holds lower and reaches the voice-stealing steps (7–8:
      the top grid rows of each swarm go quiet).
- [ ] Budget OFF: everything comes back.
- [ ] If `cpu` in the monitor read 0.0 in section 0, the governor never acts.
      Check `Crone.server.serverRunning` and `Crone.server.avgCPU` in the
      SuperCollider tab. **Report both.**

---

## 4. Pausing: modules switching on and off without clicks

Modules now pause when their output can't be heard. Turning each one up from
0 and back down should be silent apart from the effect itself. For each:
start at 0 with grains or input playing, raise it, lower it to 0, wait a
second, raise it again.

- [ ] Resonator WET (MODAL), and switching MODAL ⇄ STRING while WET is up
- [ ] Resonator GRAIN
- [ ] Delay WET, and DIFFUSE
- [ ] LOSS
- [ ] NOISE
- [ ] Reverb, with and without SHINE
- [ ] DRIVE, and CRUSH (each crush mode)
- [ ] GRAINSWARM TILT (both swarms)
- [ ] SOS from 0 up (grains fade in) and back to 0
- [ ] Gates: all voices off, then one back on
- [ ] Transport stop and start (`run`), and long grains (SIZE up) across a stop

**Report** anything that clicks, pops or comes back sounding stale (e.g. a
reverb tail from before you turned it off).

---

## 5. Clicks with long grains (forum report)

- [ ] SOS 0.8, SIZE long (around 0.5–1.5 s), voices at +12 and −12, source
      recording. It used to click and pop; it should now be clean.
- [ ] Same with SWARM up (OCT mode).
- [ ] Same with SLIDE in delay-follow mode.
- [ ] Extreme: BUFFR short (2–4 s) with 1.5 s grains at +12. Some clicks
      remain here by design (there's nowhere safe to put the grain), but far
      fewer. **Report** if it's still bad.

---

## 6. Two deliberate sound changes: listen and decide

- [ ] **DELAY taps now sit at their TIME.** In the original, every tap read at
      zero delay, so echoes only came from FEEDBACK. Now it's a real multitap.
      Try the tap map and CYCLE. Does it sound right? Is anything you liked
      gone? **Report.** (It's a one-line revert if you prefer the old sound.)
- [ ] **MODAL stereo.** Odd-numbered voices' partials are mirrored left/right
      compared with the original. Mono is identical. Anything odd in the
      stereo image? **Report.**

---

## 7. Sample loading

PARAMS > GRAINSWARM > **1 sample** / **2 sample** (files under `dust/audio`).

- [ ] A **44.1 kHz** WAV (most downloaded samples): plays at the right pitch
      and speed, BUFFR becomes its length, the waveform shows it, and the
      swarm is locked.
- [ ] **Report: how long the knobs freeze while it loads** (try a 20 s and a
      60 s stereo file). Sound should keep playing through it. If the freeze
      is annoying, I can move the conversion off sclang.
- [ ] A **48 kHz** file: loads instantly.
- [ ] Mono file; 24-bit file; a file longer than 60 s (cut at 60 s); a file
      shorter than 2 s (followed by silence).
- [ ] AIFF and FLAC: they load and play (the waveform picture stays empty;
      that's expected).
- [ ] Unlock (long K3) or turn SOS down with a source on: recording over the
      sample works normally, with no skipping or warbling.
- [ ] Save a PSET with a sample loaded, load another sound, recall the PSET:
      the sample comes back.
- [ ] Recall a snapshot after loading a sample: the snapshot's audio plays,
      and PARAMS no longer names the file.
- [ ] GRAINSWARM 2 sample on FULL. On LITE it should do nothing.

---

## 8. REVERSE

- [ ] GRAINSWARM page, select SHAPE, turn E3: the header shows `REV nn%`.
- [ ] 0% unchanged, 100% all backwards, 50% a mix. With long grains on a
      melodic source it's obvious.
- [ ] With SWARM up and voices at different pitches: still clean.
- [ ] As a modulation destination: an LFO on `G1.SHAPE.A`.

---

## 9. DICE

- [ ] **Tap K1: the norns menu still opens.**
- [ ] Hold K1, press K3: the page's controls jump and the header shows
      `DICE 30`. **Report** how long you have to hold K1 before it counts
      (norns waits out its menu tap first). Is it OK in practice?
- [ ] Hold K1, press K2: back exactly where it was (`UNDO`).
- [ ] K3 doesn't also turn the page; K2 doesn't go back a page.
- [ ] Dice on GRAINSWARM page 2: BUFFR doesn't change.
- [ ] Dice on a modulation page: amounts change, destinations don't.
- [ ] dice amount at 10% and 80%: small variations versus big jumps.
- [ ] PARAMS > PERFORMANCE > dice page / undo dice work.

---

## 10. UI on a factory norns

- [ ] Source OFF: the waveform band shows `E1 TO WAVE, E2 = SRC` (or
      `E2 = SOURCE` with the waveform selected). Source on and SOS 0:
      `RAISE SOS FOR GRAINS`. Both disappear once you act on them.
- [ ] **On a Pi 3 with ENGINE = FULL:** PERFORMANCE still shows screen fps 15,
      grid fps 15, detail LITE, mod fps 30 (the cheaper UI defaults follow the
      machine now, not the engine).
- [ ] **Encoder lag** (forum, SPIKE): scroll fast through the busiest pages
      (COLOUR, PAPPUS, GRAINSWARM) with sound playing. Do knobs stall then
      jump? **Report** which pages, and at which screen fps.

---

## 11. Regression: things that should be exactly as before

- [ ] Snapshots: save, load and clear from the page and from the grid; audio
      and waveform come back.
- [ ] PSET save and load.
- [ ] Grid: pitches, mutes, filter bands, tap map, snapshots.
- [ ] MIDI clock and transport (external start/stop); MIDI notes to voices.
- [ ] SIGNAL page routing: each swarm into resonator, delay, colour and out.
- [ ] Meters on SIGNAL move.
- [ ] Reload the script several times, then switch to another script and
      back: no errors, and CPU returns to the same idle number each time
      (nothing left running). **Report** the idle number after 3 reloads.
- [ ] Switch ENGINE FULL ⇄ LITE (it applies on the next load): both work.

---

## What to send back

1. The CPU table from section 2 (Pi 3, FULL and LITE).
2. Governor: reaction time, audible steps, any flapping (section 3).
3. Sample load freeze time for 20 s and 60 s files (section 7).
4. How long K1 has to be held for dice (section 9).
5. Anything that clicked, broke, or sounded wrong, with the page and settings.
6. Your verdict on the two deliberate sound changes (section 6).
7. Any errors from maiden (copy the text).
