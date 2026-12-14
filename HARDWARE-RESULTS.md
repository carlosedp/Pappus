# Hardware results: `pi3-engine-split` on a factory norns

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

Sections 6 (the two deliberate sound changes), 7 (sample loading freeze
time), 8 (REVERSE), 9 (DICE: K1 hold time), 10 (UI) and 11 (regression).

## What follows from this

On a Pi 3, FULL with the governor on is usable and clean. Done after this
session (desktop-tested, to be confirmed on the device):

- AUTO is now FULL on every machine, a Pi 3 included. LITE is an override
  only. The device tree still sets the cheaper UI defaults (SLOW).
- The governor scales a step's stored saving by current load / load when
  measured (never up), so steps come back sooner after a big moment.
