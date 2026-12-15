"""TAPE: a swarm's buffer played straight, at a speed, as a loop.

Two inputs, recorded into GRAINSWARM 1 for 5 s with SOS up, then (at 5 s)
locked and switched to TAPE, measured from 6 s:

- Sines, 220 Hz left and 331 Hz right. Tape at speed s must play 220*|s| Hz,
  at the input's level, and without clicks: the loop point is a crossfade,
  the switch from grains a fade. Clicks are counted the way click_test does
  (a second difference over 0.01), which a 0.25 sine stays far below even
  at 3x.
- A chirp rising 200 -> 1600 Hz every 2 s, into a 2 s buffer. Forward tape
  must play it rising, a negative speed falling.

Three cases stay unlocked (the buffer still recording): at 1x the tape
never meets the record head; at other speeds it crosses it, and the duck
there must keep those crossings from clicking.

Usage:  python3 test/tape_test.py [-v]
"""
import math
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import graph_test as G  # noqa: E402
import click_test as C  # noqa: E402

SECS = 12.0
SKIP = 6.0

SINE_SRC = r'''~srcdef = SynthDef(\pappus_testsrc, {
	Out.ar(%(l)d, SinOsc.ar(220) * 0.25);
	Out.ar(%(r)d, SinOsc.ar(331) * 0.25);
});'''

CHIRP_SRC = r'''~srcdef = SynthDef(\pappus_testsrc, {
	var ph = LFSaw.ar(0.5).range(0, 1);
	var s = SinOsc.ar(200 * (8 ** ph)) * 0.3;
	Out.ar(%(l)d, s); Out.ar(%(r)d, s);
});'''

# nsrc 1: GRAINSWARM 2 off, or its dry passthrough would add the input.
# SOS 0 while recording: the buffer then holds the input as it was (SOS
# overdubs, and a sine overdubbed onto itself builds up), so a locked tape
# at any speed must come out at the level of the dry input.
BASE = {"msos": 0, "mbuflen": 4, "nsrc": 1, "mrate": 8, "msize": 0.1}
# the unlocked cases need SOS up to hear the tape at all
REC = {"msos": 0.6}


def lock_at(speed, **more):
    d = {"mlock": 1, "mplay": 2, "mspeed": speed}
    d.update(more)
    return d


# name, settings, late settings (at 5 s), expected Hz (left), click allowance/s.
# The first is the reference: no tape, the dry input through the chain.
SINES = [
    ("dry input (reference)", {}, {}, 220, 0),
    ("1x", {}, lock_at(1), 220, 0),
    ("2x", {}, lock_at(2), 440, 0),
    ("0.5x", {}, lock_at(0.5), 110, 0),
    ("-1x", {}, lock_at(-1), 220, 0),
    ("-2.5x", {}, lock_at(-2.5), 550, 0),
    ("3x, window 0.1-0.37", {"mwinstart": 0.1, "mwinend": 0.37},
     lock_at(3), 660, 0),
    # a long crossfade (XFADE 0.3 s of a 1.08 s loop)
    ("2x, xfade 0.3 s", {"mwinstart": 0.1, "mwinend": 0.37, "mxfade": 0.3},
     lock_at(2), 440, 0),
    # an 80 ms loop: the crossfade is an eighth of it, and where the two
    # heads are out of phase it eats zero crossings, so the pitch reads low
    ("0.7x, window 0.5-0.52", {"mwinstart": 0.5, "mwinend": 0.52},
     lock_at(0.7), 154, 0),
    ("recording, 1x", REC, {"mplay": 2, "mspeed": 1}, 220, 0),
    ("recording, 1.5x", REC, {"mplay": 2, "mspeed": 1.5}, 330, 0.3),
    ("recording, -1x", REC, {"mplay": 2, "mspeed": -1}, 220, 0.6),
    # 3.003 s is not a whole number of either sine's cycles, so the record
    # head leaves a step in the buffer (new audio against the previous lap)
    # that a head crossing it would play. These are the cases the duck is
    # for: without it, they click at every crossing.
    ("seam, recording, 1.5x", dict(REC, mbuflen=3.003),
     {"mplay": 2, "mspeed": 1.5}, 330, 0),
    ("seam, recording, -1x", dict(REC, mbuflen=3.003),
     {"mplay": 2, "mspeed": -1}, 220, 0),
    # SOURCE OFF holds the buffer, at SOS 0 too (it used to write zeros
    # over it): OFF at 5 s, then at 8 s locked and played - the recording
    # must still be there. Measured from 9 s.
    ("OFF holds, SOS 0", {}, {"msrc": 1, "_8": lock_at(1)}, 220, 0),
    # SOURCE FILE plays the buffer at SOS 0, unlocked, and holds it
    ("FILE plays, SOS 0", {}, {"msrc": 5, "mplay": 2, "mspeed": 1}, 220, 0),
]

CHIRPS = [
    ("chirp forward", {"mbuflen": 2}, lock_at(1)),
    ("chirp reversed", {"mbuflen": 2}, lock_at(-1)),
]


def zc(seg):
    return sum(1 for a, b in zip(seg, seg[1:]) if (a < 0) != (b < 0))


def render(src, cases, tag):
    work = tempfile.mkdtemp(prefix="pappus-tape-")
    scen = [(c[0], dict(BASE, **c[1]), "level") for c in cases]
    text = G.script(work, False, scen, True)
    i = text.index("~srcdef = SynthDef(")
    j = text.index("~srcdef.writeDefFile")
    text = text[:i] + src % dict(l=G.SRC_L, r=G.SRC_R) + "\n" + text[j:]
    k = text.index("fork {")
    late = []
    for c in cases:
        ev = [(5.0, kk, v) for kk, v in c[2].items() if not kk.startswith("_")]
        ev += [(8.0, kk, v) for kk, v in c[2].get("_8", {}).items()]
        late.append("[" + ", ".join("[%s, ['/n_set', 2000, \\%s, %s]]" % (t, kk, v)
                                    for t, kk, v in ev) + "]")
    # paused as the engine would pause them at the start; from 5 s on the
    # settings change, so nothing is paused (the engine would unpause the
    # tape node then): pause = false
    body = ('fork {\n~late = [%s];\n~scen.do({ arg row, i;\n'
            '\tvar sc = ~newscore.(row[1], %s, false);\n'
            '\t~late[i].do({ arg ev; sc.add(ev) }); sc.sort;\n'
            '\t~render.(sc, "%s" ++ i);\n});\n"ALL DONE".postln; 0.exit;\n};\n'
            % (", ".join(late), SECS, tag))
    text = text[:k] + body
    path = os.path.join(work, "tape.scd")
    open(path, "w").write(text)
    out = subprocess.run([G.D.find_sclang(), "-i", "none", path],
                         stdin=subprocess.DEVNULL, capture_output=True, text=True,
                         timeout=1200)
    log = out.stdout + out.stderr
    if "ALL DONE" not in log:
        print(log[-3000:])
        raise SystemExit("FAIL: harness did not finish")
    return [os.path.join(work, "%s%d.wav" % (tag, n)) for n in range(len(cases))]


def main():
    if not G.D.find_sclang():
        print("SKIP: no sclang")
        return 0
    fails = []
    sk = int(G.SR * SKIP)
    paths = render(SINE_SRC, SINES, "s")
    print("sines, from %.0f s:" % SKIP)
    ref = 20 * math.log10(max(G.rms(G.read_wav(paths[0])[0][sk:]), 1e-9))
    for (name, _s, late, hz, allow), path in zip(SINES, paths):
        l, _r = G.read_wav(path)
        sk = int(G.SR * (9.0 if "_8" in late else SKIP))
        secs = (len(l) - sk) / G.SR
        got = zc(l[sk:]) / 2 / secs
        lvl = 20 * math.log10(max(G.rms(l[sk:]), 1e-9))
        tl = []
        cps, peak, _ = C.clicks(path, sk, tl)
        tol = 0.05 if "0.52" in name else 0.02
        # locked tape at the dry input's level; the recording cases overdub
        # (SOS 0.6), so their level is only reported
        lvl_ok = (abs(lvl - ref) < 1.0
                  if (late.get("mlock") or late.get("_8") or late.get("msrc") == 5)
                  else True)
        ok = abs(got - hz) < hz * tol and lvl_ok and cps <= allow + 1e-9
        if not ok:
            fails.append(name)
        print("  %-24s %6.1f Hz (want %5.0f)  %5.1f dB  clicks %5.2f/s  peak %.4f  %s"
              % (name, got, hz, lvl, cps, peak, "ok" if ok else "FAIL"))
        if tl and "-v" in sys.argv:
            print("      at s: %s" % ", ".join(str(t) for t in tl[:20]))

    paths = render(CHIRP_SRC, CHIRPS, "c")
    print("chirp, rising in the input; 0.1 s windows, rising vs falling:")
    res = {}
    for (name, _s, _l), path in zip(CHIRPS, paths):
        l, _r = G.read_wav(path)
        up = down = 0
        w = G.SR // 10
        for a in range(sk, len(l) - w, w):
            h = w // 2
            first, second = zc(l[a:a + h]), zc(l[a + h:a + w])
            if second > first * 1.02:
                up += 1
            elif first > second * 1.02:
                down += 1
        res[name] = (up, down)
        print("  %-24s rising %2d, falling %2d" % (name, up, down))
    uf, df = res["chirp forward"]
    ur, dr = res["chirp reversed"]
    if not (uf > 3 * max(df, 1)):
        fails.append("chirp forward")
    if not (dr > 3 * max(ur, 1)):
        fails.append("chirp reversed")

    print("\n%s" % ("PASS" if not fails else "FAIL: " + ", ".join(fails)))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
