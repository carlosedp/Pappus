"""FREEZE holds the reverb's tail, and lets nothing new into it.

Wet only (VERB 1). Noise goes in for 2 s, then silence, then a 1 kHz tone
from 5 s. Three renders: never frozen, frozen at 1.9 s with TIME short, and
the same with SHINE up. Unfrozen, the noise is gone by 4 s and the tone comes
through; frozen, the level holds from 3 s to the end and the tone adds nothing.

Usage:  python3 test/freeze_test.py
"""
import math
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import graph_test as G  # noqa: E402

SECS = 9.0
SRC = r'''~srcdef = SynthDef(\pappus_testsrc, {
	var t = Line.ar(0, %(d)s, %(d)s);
	var s = (PinkNoise.ar(0.4) * (t < 2)) + (SinOsc.ar(1000, 0, 0.3) * (t > 5));
	Out.ar(%(l)d, s); Out.ar(%(r)d, s);
});'''
WET = {"rverb": 1, "rtime": 0.15}
CASES = [("open", dict(WET), False), ("frozen", dict(WET), True),
         ("frozen + SHINE", dict(WET, rshimmer=0.7), True)]


def db(ch, a, b):
    seg = ch[int(a * G.SR):int(b * G.SR)]
    return 10 * math.log10(sum(v * v for v in seg) / len(seg) + 1e-20)


def main():
    work = tempfile.mkdtemp(prefix="pappus-frz-")
    text = G.script(work, False, [(n, s, "level") for n, s, _f in CASES], True)
    i, j = text.index("~srcdef = SynthDef("), text.index("~srcdef.writeDefFile")
    text = text[:i] + SRC % dict(l=G.SRC_L, r=G.SRC_R, d=SECS) + "\n" + text[j:]
    k = text.index("fork {")
    text = text[:k] + ("""fork {
~scen.do({ arg row, i;
	var sc = ~newscore.(row[1], %s, true);
	if(i > 0) { sc = Score(sc.score.add([1.9, ['/n_set', 2000, \\rfreeze, 1]]).sort({ arg a, b; a[0] <= b[0] })) };
	~render.(sc, "f" ++ i);
});
"ALL DONE".postln; 0.exit;
};
""" % SECS).replace("\\\\", "\\")
    path = os.path.join(work, "frz.scd")
    open(path, "w").write(text)
    out = subprocess.run([G.D.find_sclang(), "-i", "none", path], stdin=subprocess.DEVNULL,
                         capture_output=True, text=True, timeout=100)
    if "ALL DONE" not in out.stdout + out.stderr:
        print((out.stdout + out.stderr)[-3000:])
        return 1
    ok = True
    for n, (name, _s, frozen) in enumerate(CASES):
        ch, _r = G.read_wav(os.path.join(work, "f%d.wav" % n))
        early, mid, late = db(ch, 2.5, 3.5), db(ch, 4, 4.9), db(ch, 7.5, 8.5)
        print("  %-15s 3 s %6.1f dB   4.5 s %6.1f   8 s %6.1f" % (name, early, mid, late))
        if frozen:
            ok = ok and early > -50 and abs(mid - early) < 1.5 and abs(late - early) < 2.5
        else:
            ok = ok and mid < -60 and late > -40
    print("PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
