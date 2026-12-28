"""RANDOM: every grain with a pitch, length, moment and level of its own.

One voice, 4 grains a second of 80 ms from a steady 300 Hz sine (recorded, then
held with LOCK, so it is at one level), so each
grain is an island in the output and all four can be read off it. With the
knobs at 0 the grains are all alike; each knob then moves its own thing, as
far as it says and no further, and leaves the other three alone.

PITCH is given a scale with two notes (a fifth apart) as the script gives it,
so every grain must be on one of them.

Usage:  python3 test/random_test.py
"""
import math
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import graph_test as G  # noqa: E402
import reverse_test as R  # noqa: E402

SECS, SKIP = 22.0, 6.0
SRC = r'''~srcdef = SynthDef(\pappus_testsrc, {
	var s = SinOsc.ar(300) * 0.3;
	Out.ar(%(l)d, s); Out.ar(%(r)d, s);
});'''
# how far each of the twelve is from the nearest of 0 and 7, as snap_to_scale
FIFTHS = [0, -1, -2, -3, 3, 2, 1, 0, -1, -2, -3, -4]
ONE = {"msos": 0, "mrate": 4, "msize": 0.08, "mbuflen": 4, "nsrc": 1,
       "gates": [1, 0, 0, 0, 0, 0, 0, 0], "pitches": [0] * 8, "rscale": FIFTHS}
CASES = [("rest", {}), ("PITCH 12", {"mrpitch": 12}), ("SIZE 1", {"mrsize": 1}),
         ("TIMING 1", {"mrtime": 1}), ("TIMING 0.3", {"mrtime": 0.3}),
         ("LEVEL 1", {"mrlevel": 1})]


def read(ch):
    """Each grain: when it starts, how long it is, its pitch, its peak."""
    out = []
    for a, b in R.grains(ch, G.SR, 0.0008):
        seg = ch[a:b]
        z = [i - 1 + seg[i - 1] / (seg[i - 1] - seg[i])
             for i in range(1, len(seg)) if seg[i - 1] < 0 <= seg[i]]
        f = (len(z) - 1) / (z[-1] - z[0]) * G.SR if len(z) > 2 else 0
        out.append((a / G.SR, (b - a) / G.SR, 12 * math.log2(f / 300) if f else None,
                    max(map(abs, seg))))
    return out[1:-1]


def main():
    work = tempfile.mkdtemp(prefix="pappus-rnd-")
    text = G.script(work, False, [(n, dict(ONE, **s), "level") for n, s in CASES], True)
    i, j = text.index("~srcdef = SynthDef("), text.index("~srcdef.writeDefFile")
    text = text[:i] + SRC % dict(l=G.SRC_L, r=G.SRC_R) + "\n" + text[j:]
    text = text[:text.index("fork {")] + (
        'fork {\n~scen.do({ arg row, i;\n\tvar sc = ~newscore.(row[1], %s, false);\n'
        '\tsc.add([5.0, [\'/n_set\', 2000, \\mlock, 1]]); sc.sort;\n\t~render.(sc, "n" ++ i);\n});\n'
        '"ALL DONE".postln; 0.exit;\n};\n' % SECS)
    path = os.path.join(work, "rnd.scd")
    open(path, "w").write(text)
    out = subprocess.run([G.D.find_sclang(), "-i", "none", path], stdin=subprocess.DEVNULL,
                         capture_output=True, text=True, timeout=100)
    if "ALL DONE" not in out.stdout + out.stderr:
        print((out.stdout + out.stderr)[-3000:])
        return 1
    good = True
    base = None
    for n, (name, _s) in enumerate(CASES):
        l, _r = G.read_wav(os.path.join(work, "n%d.wav" % n))
        gr = read(l[int(SKIP * G.SR):])
        size, pitch = [g[1] for g in gr], [g[2] for g in gr if g[2] is not None]
        peak = [g[3] for g in gr]
        if base is None:
            base = (sum(size) / len(size), sum(peak) / len(peak), gr[0][0] % 0.25)
        late = [((g[0] - base[2] + 0.005) % 0.25) - 0.005 for g in gr]
        if name == "TIMING 1":          # one right after another reads as one
            gr, late = zip(*[(g, t) for g, t in zip(gr, late) if g[1] < 1.2 * base[0]])
            size, pitch, peak = [g[1] for g in gr], [g[2] for g in gr], [g[3] for g in gr]
        size, peak = [s / base[0] for s in size], [p / base[1] for p in peak]
        # what may move, and between which two it has to get
        spread = {"pitch": (min(pitch), max(pitch)), "size": (min(size), max(size)),
                  "late": (min(late), max(late)), "level": (min(peak), max(peak))}
        still = {"pitch": (-0.1, 0.1), "size": (0.9, 1.1), "late": (-0.005, 0.005),
                 "level": (0.93, 1.07)}
        word = name.split()[0]
        if word == "PITCH":
            del still["pitch"]
            degrees = {round(p) for p in pitch}
            ok = (all(abs(p - round(p)) < 0.15 and round(p) % 12 in (0, 7) for p in pitch)
                  and len(degrees) >= 4 and min(degrees) >= -12 and max(degrees) <= 12)
        elif word == "SIZE":
            del still["size"]
            still["pitch"] = (-0.4, 0.4)        # three cycles are hard to read
            still["late"] = (-0.005, 0.012)     # an envelope's foot is under the threshold
            ok = 0.1 < min(size) < 0.3 and 0.75 < max(size) < 1.05
        elif word == "TIMING":
            del still["late"]
            top = 0.2375 * _s["mrtime"]
            ok = min(late) < top * 0.25 and top * 0.75 < max(late) < top + 0.004
        elif word == "LEVEL":
            del still["level"]
            still["size"] = (0.8, 1.1)
            ok = 0.1 < min(peak) < 0.4 and 0.85 < max(peak) < 1.05
        else:
            ok = True
        ok = (ok and len(gr) >= (45 if name == "TIMING 1" else 58)
              and all(a <= spread[k][0] and spread[k][1] <= b for k, (a, b) in still.items()))
        good = good and ok
        print("  %-11s %3d grains  %s  %s" % (name, len(gr), "  ".join(
            "%s %.3f..%.3f" % (k, *v) for k, v in spread.items()), "ok" if ok else "FAIL"))
    print("PASS" if good else "FAIL")
    return 0 if good else 1


if __name__ == "__main__":
    sys.exit(main())
