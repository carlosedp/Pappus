"""FILTER and DJ: the curves are what they say, and moving them doesn't click.

The two nodes alone, from the graph file that ships. An impulse gives each
setting's response, compared with the analogue filter: MORPH at both ends, in
the middle and between, RES up, SPREAD, and 12 against 24 dB. Then a 200 Hz
sine while the knobs are thrown about in steps, as modulation sends them: the
output must bend no more sharply than a sine that size can. At rest (WET 0, DJ in
the middle) what goes in must come out, sample for sample.

Usage:  python3 test/filter_test.py
"""
import cmath
import math
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import graph_test as G  # noqa: E402

SR = 48000
FREQS = [40, 80, 160, 300, 500, 800, 1200, 2000, 4000, 8000]
F = dict(fwet=1, ffreq=800, fres=0, fmorph=0, fslope=0, fspread=0)

# name, def, settings
CURVES = [
    ("lowpass", "filt", dict(F)),
    ("lowpass, RES .7", "filt", dict(F, fres=0.7)),
    ("lowpass 24 dB, RES .7", "filt", dict(F, fres=0.7, fslope=1)),
    ("half to bandpass", "filt", dict(F, fmorph=0.25, fres=0.4)),
    ("bandpass", "filt", dict(F, fmorph=0.5, fres=0.4)),
    ("half to highpass", "filt", dict(F, fmorph=0.75, fres=0.4)),
    ("highpass 24 dB", "filt", dict(F, fmorph=1, fslope=1)),
    ("SPREAD .5", "filt", dict(F, fspread=0.5)),
    ("lowpass at 30 Hz, RES 1", "filt", dict(F, ffreq=30, fres=1)),
    ("half WET", "filt", dict(F, fwet=0.5)),
    ("DJ -.5", "dj", dict(djf=-0.5)),
    ("DJ .5", "dj", dict(djf=0.5)),
    ("DJ -1", "dj", dict(djf=-1)),
    ("DJ 1", "dj", dict(djf=1)),
]
REST = [("the source", "none", {}), ("WET 0", "filt", dict(F, fwet=0)), ("DJ 0", "dj", dict(djf=0)),
        ("DJ .015", "dj", dict(djf=0.015))]


def tri(t, period, lo, hi):
    p = (t / period) % 1
    return lo + (hi - lo) * (1 - abs(2 * p - 1))


# name, def, settings, param -> value at t; sent 60 times a second
MOVES = [
    ("DJ across the middle", "dj", dict(djf=0), {"djf": lambda t: tri(t, 0.7, -0.5, 0.5)}),
    ("DJ thrown end to end", "dj", dict(djf=0),
     {"djf": lambda t: 0.3 if int(t * 4) % 2 else -0.3}),
    ("CUTOFF swept, RES .8", "filt", dict(F, fres=0.8),
     {"ffreq": lambda t: 60 * (100 ** tri(t, 0.8, 0, 1))}),
    ("MORPH swept, RES .8", "filt", dict(F, fres=0.8, ffreq=300, fmorph=1/3),
     {"fmorph": lambda t: tri(t, 0.6, 0, 1)}),
    ("SLOPE switched", "filt", dict(F, fres=0.6, ffreq=300),
     {"fslope": lambda t: int(t * 3) % 2}),
    ("WET swept", "filt", dict(F, ffreq=300), {"fwet": lambda t: tri(t, 0.5, 0, 1)}),
]


def theory(s, f, side):
    fc = min(max(s["ffreq"] * 2 ** (s["fspread"] * (-1, 1)[side]), 20), 18000)
    q = 28 ** s["fres"]
    each = (0.5 ** 0.5 * q) ** (0.5 if s["fslope"] else 1)
    m = s["fmorph"] * 2
    lp, hp = max(1 - m, 0), max(m - 1, 0)
    w = 1j * f / fc
    h = (lp + (1 - lp - hp) * w + hp * w * w) / (1 + w / each + w * w)
    h = (h * h if s["fslope"] else h) / math.sqrt(q)
    return abs(1 + (h - 1) * s["fwet"])


def db(x):
    return 20 * math.log10(max(x, 1e-6))


def response(ch):
    x = ch[SR // 2 - 100:]          # the impulse is just after 0.5 s
    out = []
    for f in FREQS:
        c, s, k = 0.0, 0.0, 2 * math.pi * f / SR
        for i, v in enumerate(x):
            if v:
                c += v * math.cos(k * i)
                s += v * math.sin(k * i)
        out.append(math.hypot(c, s) / 0.02)
    return out


def main():
    work = tempfile.mkdtemp(prefix="pappus-flt-")
    jobs = []
    for kind, rows in (("c", CURVES), ("r", REST), ("m", MOVES)):
        for i, row in enumerate(rows):
            sets = " ++ ".join("[\\%s, %.6f]" % kv for kv in row[2].items()) or "[]"
            ev = ""
            if kind == "m":
                for t in range(6, 180):
                    for k, fn in row[3].items():
                        ev += ", [%.5f, ['/n_set', 1001, \\%s, %.6f]]" % (
                            t / 60, k, fn(t / 60))
            jobs.append("""~render.([[0.0, ['/d_load', "%s/*.scsyndef"]],
 [0.01, ['/s_new', \\tsrc%s, 1000, 0, 0, \\out, 40]],
 [0.01, ['/s_new', \\pappus_%s, 1001, 1, 0, \\bout, 40] ++ %s],
 [0.01, ['/s_new', \\tout, 1002, 1, 0, \\in, 40]]%s, [%s, ['/c_set', 0, 0]]], "%s%d");"""
                        % (work, kind, row[1], sets, ev, "3.0" if kind == "m" else "1.5", kind, i))
    text = r'''
~g = "%s".load;
~g[\defs].value((lite: false, bufdur: 60.0, nloops: 0)).do({ arg d; d.writeDefFile("%s") });
// quiet, so that a peak stays under the bend at full scale
SynthDef(\tsrcc, { arg out; Out.ar(out, DelayN.ar(Impulse.ar(0), 0.6, 0.5) * 0.02 ! 2) }).writeDefFile("%s");
SynthDef(\tsrcr, { arg out; Out.ar(out, SinOsc.ar([330, 5000], 0, 0.7)) }).writeDefFile("%s");
SynthDef(\tsrcm, { arg out; Out.ar(out, SinOsc.ar(200, 0, 0.1) ! 2) }).writeDefFile("%s");
SynthDef(\pappus_none, { arg bout; ReplaceOut.ar(bout, In.ar(bout, 2)) }).writeDefFile("%s");
SynthDef(\tout, { arg in; Out.ar(0, In.ar(in, 2)) }).writeDefFile("%s");
~opts = ServerOptions.new.numOutputBusChannels_(2).numInputBusChannels_(2);
~render = { arg msgs, name; var c = Condition.new;
	Score(msgs).recordNRT("%s/" ++ name ++ ".osc", "%s/" ++ name ++ ".wav",
		nil, 48000, "WAV", "float", ~opts, action: { c.unhang });
	c.hang };
fork { %s "ALL DONE".postln; 0.exit };
''' % (G.GRAPH, work, work, work, work, work, work, work, work, "\n".join(jobs))
    path = os.path.join(work, "flt.scd")
    open(path, "w").write(text)
    # an SC error leaves sclang waiting: give up early, and show it
    log = os.path.join(work, "log")
    with open(log, "w") as f:
        try:
            subprocess.run([G.D.find_sclang(), "-i", "none", path], stdin=subprocess.DEVNULL,
                           stdout=f, stderr=subprocess.STDOUT, timeout=40)
        except subprocess.TimeoutExpired:
            pass
    said = open(log).read()
    if "ALL DONE" not in said:
        at = said.find("ERROR")
        print(said[at:at + 2500] if at >= 0 else said[-2500:])
        return 1
    ok = True

    def read(k, i):
        return G.read_wav(os.path.join(work, "%s%d.wav" % (k, i)))

    for i, (name, d, s) in enumerate(CURVES):
        got = [[db(v) for v in response(ch)] for ch in read("c", i)[:2]]
        if d == "filt":
            err = max(abs(g - db(theory(s, f, c))) for c in (0, 1)
                      for f, g in zip(FREQS, got[c]) if db(theory(s, f, c)) > -45)
            good = err < 1
            what = "worst %.2f dB off the analogue curve" % err
        else:
            at = dict(zip(FREQS, got[0]))
            x = s["djf"]
            good = {-0.5: at[80] > -1 and at[500] > -3 and at[8000] < -40,
                    0.5: at[80] < -40 + 25 and at[2000] > -3 and at[8000] > -1,
                    -1: at[40] > -2 and at[1200] < -60,
                    1: at[8000] > -2 and at[500] < -60}[x]
            what = " ".join("%g:%.0f" % (f, v) for f, v in at.items())
        ok = ok and good
        print("  %-24s %s%s" % (name, what, "" if good else "   <-- BAD"))
    for i, (name, _d, _s) in enumerate(REST):
        if i == 0:
            continue
        err = max(abs(a - b) for x, y in zip(read("r", 0)[:2], read("r", i)[:2])
                  for a, b in zip(x, y))
        good = err < 1e-6
        ok = ok and good
        print("  %-24s at rest: off by %.1e%s" % (name, err, "" if good else "   <-- BAD"))
    for i, (name, _d, _s, _m) in enumerate(MOVES):
        ch = read("m", i)[0][SR // 10:]
        # the sharpest bend, against that of a 200 Hz sine as loud as the loudest
        peak = max(abs(v) for v in ch)
        bend = max(abs(ch[j - 1] - 2 * ch[j] + ch[j + 1]) for j in range(1, len(ch) - 1))
        ratio = bend / (peak * (2 * math.pi * 200 / SR) ** 2)
        good = ratio < 4 and peak < 1
        ok = ok and good
        print("  %-24s moving: bend x%.2f, peak %.2f%s" % (name, ratio, peak, "" if good else "   <-- BAD"))
    print("PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
