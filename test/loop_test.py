"""LOOP RECORDING: REC, its second press, OVERDUB, on the graph that ships.

The input is a sweep that never repeats, passed through at full level while
it is recorded, so the output holds the original too. A loop of L is right
when the output repeats what it was L ago: the two are subtracted, and what
is left is measured against the signal. That finds a loop that is a sample
too long, starts late, or was written in the wrong place.

- the length sent on time, half a second early, and 0.3 s late: all the same
  loop (the script rounds to the bar, so it sends it early and late)
- a sync in the middle of the first pass changes nothing
- OVERDUB: what was heard while playing over the loop is what comes back a
  pass later, forwards and backwards, and isn't heard twice meanwhile;
  overdub keep takes the old layers down; at 1.5x nothing is written
- the join: a steady sine whose cycles don't fit the loop, without a click
- let go (loop 0) in the middle of the first pass: nothing is left stuck

Usage:  python3 test/loop_test.py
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

SECS = 13.0
L = 96000                 # 2 s

SRC = r'''~srcdef = SynthDef(\pappus_testsrc, {
	var f = Line.kr(150, 900, 13), on = Lag.kr(\on.kr(1), 0.005);
	var s = Select.ar(\sine.kr(0), [SinOsc.ar(f), SinOsc.ar(220.37)]) * 0.2 * on;
	Out.ar(%(l)d, s); Out.ar(%(r)d, s * 0.5);
});'''

BASE = {"nsrc": 1, "msrc": 2, "mbuflen": 8, "mrate": 8, "msize": 0.1}


def ev(t, **kv):
    node = 999 if set(kv) <= {"on", "sine"} else 2000
    return "[%s, ['/n_set', %d, %s]]" % (
        t, node, ", ".join("\\%s, %s" % x for x in kv.items()))


def rec(close, off=3.4):
    return [ev(1.0, mlock=1, mplay=2, mloop=1, mloopt=1),
            ev(close, mbuflen=L / G.SR), ev(close, mloop=2), ev(off, on=0)]


def dub(**more):
    return [ev(5.0, on=1), ev(4.9, mloop=3, **more), ev(5.9, on=0), ev(6.0, mloop=2)]


# name, events, check, its arguments
NULL, KEEP, SINE, QUIET = "null", "keep", "sine", "quiet"
CASES = [
    # from, to (s): each sample there against the one L before it
    ("closed on time", rec(3.0), NULL, (3.7, 4.95)),
    ("closed 0.5 s early", rec(2.5), NULL, (3.7, 4.95)),
    ("closed 0.3 s late", rec(3.3), NULL, (3.7, 4.95)),
    ("sync during REC", rec(3.0) + [ev(2.0, mtsync=1)], NULL, (3.7, 4.95)),
    ("overdub", rec(3.0) + dub(), NULL, (7.2, 12.5)),
    ("overdub, -1x", rec(3.0) + [ev(3.6, mspeed=-1)] + dub(), NULL, (7.2, 12.5)),
    ("overdub at 1.5x: nothing", rec(3.0) + [ev(4.5, mspeed=1.5)] + dub()
     + [ev(6.5, mspeed=1)], KEEP, ((3.5, 4.4), (9.0, 11.0), 0.0)),
    ("overdub keep 0.5", rec(3.0) + [ev(4.0, mdub=0.5), ev(4.0, mloop=3), ev(6.0, mloop=2)],
     KEEP, ((3.5, 4.0), (6.5, 8.5), -6.02)),
    ("the join, a sine", [ev(0, sine=1)] + rec(3.0), SINE, (3.7, 12.5)),
    ("let go during REC", [ev(1.0, mlock=1, mplay=2, mloop=1, mloopt=1),
                           ev(2.0, mloop=0, mlock=0), ev(3.0, on=0)], QUIET, (4.0, 12.0)),
]


def db(x):
    return 20 * math.log10(max(x, 1e-9))


def main():
    if not G.D.find_sclang():
        print("SKIP: no sclang")
        return 0
    work = tempfile.mkdtemp(prefix="pappus-loop-")
    text = G.script(work, False, [(c[0], BASE, "level") for c in CASES], True)
    i, j = text.index("~srcdef = SynthDef("), text.index("~srcdef.writeDefFile")
    text = text[:i] + SRC % dict(l=G.SRC_L, r=G.SRC_R) + "\n" + text[j:]
    k = text.index("fork {")
    text = text[:k] + (
        'fork {\n~late = [%s];\n~scen.do({ arg row, i;\n'
        '\tvar sc = ~newscore.(row[1], %s, false);\n'
        '\t~late[i].do({ arg e; sc.add(e) }); sc.sort;\n'
        '\t~render.(sc, "l" ++ i);\n});\n"ALL DONE".postln; 0.exit;\n};\n'
        % (",\n".join("[" + ", ".join(c[1]) + "]" for c in CASES), SECS))
    path = os.path.join(work, "loop.scd")
    open(path, "w").write(text)
    out = subprocess.run([G.D.find_sclang(), "-i", "none", path],
                         stdin=subprocess.DEVNULL, capture_output=True, text=True,
                         timeout=600)
    if "ALL DONE" not in out.stdout:
        print((out.stdout + out.stderr)[-3000:])
        raise SystemExit("FAIL: harness did not finish")

    fails = []
    for n, (name, _e, kind, a) in enumerate(CASES):
        x = G.read_wav(os.path.join(work, "l%d.wav" % n))[0]
        if os.environ.get("LOOP_DEBUG"):
            for t in range(65, 250):
                q = int(t * G.SR / 20)
                r = db(G.rms([x[m] - x[m - L] for m in range(q, q + G.SR // 20)]))
                if r > -75:
                    worst = max(range(q, q + G.SR // 20), key=lambda m: abs(x[m] - x[m - L]))
                    print("     %.2f s: %.1f dB, worst at %.4f" % (t / 20, r, worst / G.SR))
        cut = lambda p: x[int(p[0] * G.SR):int(p[1] * G.SR)]  # noqa: E731
        if kind == NULL:
            seg = cut(a)
            was = x[int(a[0] * G.SR) - L:int(a[1] * G.SR) - L]
            level, rest = db(G.rms(seg)), db(G.rms([p - q for p, q in zip(seg, was)]))
            ok = level > -30 and rest < level - 40
            said = "level %6.1f dB, the difference %6.1f dB" % (level, rest)
        elif kind == KEEP:
            got = db(G.rms(cut(a[1]))) - db(G.rms(cut(a[0])))
            ok = abs(got - a[2]) < 0.7
            said = "level moved %5.2f dB (want %5.2f)" % (got, a[2])
        elif kind == SINE:
            at = []
            cps, peak, _ = C.clicks(os.path.join(work, "l%d.wav" % n),
                                    int(a[0] * G.SR), at)
            if os.environ.get("LOOP_DEBUG"):
                print(at, [round(v, 3) for v in x[int(at[0] * G.SR) - 6:int(at[0] * G.SR) + 6]] if at else "")
            ok = cps == 0 and db(G.rms(cut(a))) > -30
            said = "clicks %.2f/s, peak %.4f" % (cps, peak)
        else:
            level = db(G.rms(cut(a)))
            ok = level < -60
            said = "level %6.1f dB" % level
        if not ok:
            fails.append(name)
        print("  %-26s %s  %s" % (name, said, "ok" if ok else "FAIL"))
    print("\n%s" % ("PASS" if not fails else "FAIL: " + ", ".join(fails)))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
