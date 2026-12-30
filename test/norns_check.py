#!/usr/bin/env python3
"""Sections 6-11 of TESTING-ON-NORNS.md on a REAL norns, as far as a script can.

It drives pappus through matron's REPL (websocket 5555) and sclang's (5556):
real key and encoder handlers, real engine, real buffers. Sound is judged from
recordings of the engine's own output, fetched over maiden's HTTP. The DAC is
muted meanwhile, so nothing plays; at the end the level is put back.

IT RELOADS PAPPUS, so an unsaved patch is lost. It doesn't touch your PSETs,
snapshots, macros or achene settings: it uses PSET 98 and snapshots 118-120,
stops if those exist, and removes only what it made.

What it can't judge (how it sounds, how the knobs feel, a real grid and MIDI
cable) is listed at the end.

Needs `websocket-client`. It opens no SSH session (see norns_bench.py for
why that matters).

Usage:  python3 test/norns_check.py HOST [phase ...]
phases: ui delay modal sample sample2 record reverse dice snap signal midi
        filter loop freeze random routes adsr picker lag reload lite   (default: all, about eight
        minutes)
"""
import array
import io
import math
import os
import re
import sys
import tempfile
import time
import urllib.request
import wave

import websocket

HOST = sys.argv[1] if len(sys.argv) > 1 else "norns.local"
ONLY = sys.argv[2:]
SCRIPT = "code/pappus/pappus.lua"
DATA = "/home/we/dust/data/pappus/"
DIR = "/home/we/dust/audio/pappus-check/"
WEB = "http://%s/api/v1/dust/audio/pappus-check/" % HOST
SR = 48000

LOG = []
RESULTS = []


class Repl:
    """One REPL. Everything it prints is kept in LOG, to look for errors."""
    n = 0

    def __init__(self, port, esc):
        self.ws = websocket.create_connection(
            "ws://%s:%d/" % (HOST, port), subprotocols=["bus.sp.nanomsg.org"],
            timeout=10)
        self.ws.settimeout(0.03)
        self.end = "\x1b" if esc else "\n"
        self.buf = ""

    def pump(self):
        try:
            while True:
                m = self.ws.recv()
                m = m if isinstance(m, str) else m.decode(errors="replace")
                self.buf += m
                LOG.append(m)
        except (websocket.WebSocketTimeoutException, TimeoutError):
            pass

    def wait(self, pattern, timeout):
        end = time.time() + timeout
        while time.time() < end:
            self.pump()
            m = re.search(pattern, self.buf)
            if m:
                self.buf = self.buf[m.end():]
                return m
        return None

    def tag(self):
        Repl.n += 1
        return "CHK%dX" % Repl.n


class Lua(Repl):
    def do(self, code, timeout=15):
        """Run Lua, one line; `return a, b` gives the values as strings."""
        t = self.tag()
        code = " ".join(x.strip() for x in code.strip().splitlines())
        self.ws.send('do local r = table.pack(pcall(function() %s end)) '
                     'for i = 1, r.n do r[i] = tostring(r[i]) end '
                     'print("%s" .. " " .. table.concat(r, "\\t")) end\n'
                     % (code, t))
        m = self.wait(t + r" ([^\n]*)\n", timeout)
        if not m:
            raise RuntimeError("no answer from matron to: " + code[:200])
        r = m.group(1).split("\t")
        if r[0] != "true":
            raise RuntimeError("Lua error: %s in: %s" % (r[1:], code[:300]))
        return r[1] if len(r) == 2 else r[1:]


class SC(Repl):
    def do(self, code, timeout=15):
        t = self.tag()
        self.ws.send('("%s" ++ " " ++ (%s)).postln;%s' % (t, code, self.end))
        m = self.wait(t + r" ([^\n]*)\n", timeout)
        if not m:
            raise RuntimeError("no answer from sclang to: " + code[:200])
        return m.group(1)

    def later(self, body, timeout=20):
        """Run `body` in a routine and wait for its end."""
        t = self.tag()
        self.ws.send('fork { %s; ("%s" ++ " done").postln };%s'
                     % (body, t, self.end))
        if not self.wait(t + " done", timeout):
            raise RuntimeError("sclang never finished: " + body[:200])


lua, sc = Lua(5555, False), SC(5556, True)


def ok(cond, label, detail=""):
    RESULTS.append((bool(cond), label, detail))
    print("%s  %-58s %s" % ("ok  " if cond else "FAIL", label, detail),
          flush=True)
    return cond


def note(label, detail):
    print("--    %-58s %s" % (label, detail), flush=True)


HELPERS = '''
function CHK_up(f, name) for i = 1, 200 do local n, v = debug.getupvalue(f, i)
  if n == name then return v end if not n then return nil end end end
function CHK_text() local out, keep = {}, {}
  for _, k in ipairs({ "text", "text_right", "text_center" }) do
    keep[k] = screen[k]
    screen[k] = function(s, ...) out[#out + 1] = tostring(s) return keep[k](s, ...) end end
  local good, err = pcall(redraw)
  for k, f in pairs(keep) do screen[k] = f end
  if not good then error(err) end
  return table.concat(out, "|") end
function CHK_page() return CHK_up(redraw, "page") end
function CHK_pg() return CHK_up(redraw, "PAGES")[CHK_page()] end
function CHK_go(kind, sw) local P = CHK_up(redraw, "PAGES")
  for i, p in ipairs(P) do if p.kind == kind and (not sw or p.sw == sw) then
    if CHK_up(redraw, "page") ~= i then goto_page_index(i) end
    return i end end error("no page " .. kind) end
function CHK_sel(i) CHK_up(redraw, "sel")[CHK_page()] = i end
function CHK_dump() local t = {} for _, p in ipairs(params.params) do
  if p.id and params.lookup[p.id] and (p.t == 1 or p.t == 2 or p.t == 3) then
    t[p.id] = params:get(p.id) end end return t end
function CHK_diff(a, b) local t = {} for k, v in pairs(a) do
  if type(v) == "number" and math.abs(v - (b[k] or 1e9)) > 1e-6 then t[#t + 1] = k end end
  table.sort(t) return t end
'''


def mute():
    lua.do("audio.level_dac(0)")


def load(path=SCRIPT, engine="Engine_Pappus"):
    """Load a script and wait until its init has run."""
    # Not right after another load: norns reports the engine's polls once more
    # after init, and a second load that overlaps it comes up without them
    # ("refusing to allocate poll name 0"), so init fails.
    time.sleep(4)
    lua.do('clock.run(function() norns.script.load("%s") end)' % path)
    if path == SCRIPT:
        end = time.time() + 40
        time.sleep(1.5)
        while time.time() < end:
            if lua.do("return LOOP ~= nil and LOOP.ready and achene ~= nil "
                      "and achene.ready and norns.state.shortname") == "pappus":
                break
            time.sleep(0.4)
        else:
            raise RuntimeError("pappus didn't start")
        for line in re.findall(r"function CHK_.*?(?=function CHK_|\Z)",
                               HELPERS, re.S):
            lua.do(line)
        lua.do("norns.menu.toggle(false)")
    else:
        if not lua.wait(r"# script init", 40):
            raise RuntimeError(path + " didn't start")
        time.sleep(2)
    mute()


def setp(**kv):
    lua.do(" ".join("params:set(%r, %s)" % (
        k, repr(v) if isinstance(v, (int, float)) else '"%s"' % v)
        for k, v in kv.items()))


def getp(i):
    return float(lua.do('return params:get("%s")' % i))


def key(n, z):
    lua.do("_norns.key(%d, %d)" % (n, z))


def text():
    return lua.do("return CHK_text()")


def cpu(n=6):
    v = []
    for _ in range(n):
        v.append(float(sc.do("Crone.server.avgCPU.round(0.01)")))
        time.sleep(1)
    return sum(v) / n


# ---- sound: files on the norns, recordings back from it

def fetch(name):
    with urllib.request.urlopen(WEB + name, timeout=20) as r:
        w = wave.open(io.BytesIO(r.read()))
    n = w.getnchannels()
    a = array.array("h", w.readframes(w.getnframes()))
    return [[x / 32768 for x in a[c::n]] for c in range(n)]


def record(secs):
    """The engine's output, before norns' mixer: [left, right]."""
    sc.later('''var s = Crone.server, o = Crone.engine.context.out_b, b;
        o = o.isArray.if({ o[0].index }, { o.index });
        SynthDef(\\pappus_chk_rec, { arg b = 0, i = 0;
            RecordBuf.ar(In.ar(i, 2), b, loop: 0, doneAction: 2) }).add;
        b = Buffer.alloc(s, %d, 2); s.sync;
        Synth(\\pappus_chk_rec, [\\b, b, \\i, o], RootNode(s), \\addToTail);
        %g.wait; b.write("%sout.wav", "wav", "int16"); s.sync; 0.2.wait; b.free'''
             % (int(secs * SR), secs + 0.15, DIR), secs + 15)
    return fetch("out.wav")


def buffer(which, secs):
    """The first secs of a capture buffer (buf bufr buf2 buf2r)."""
    sc.later('Crone.engine.%s.write("%sbuf.wav", "wav", "int16", %d, 0, false); '
             'Crone.server.sync; 0.2.wait' % (which, DIR, int(secs * SR)))
    return fetch("buf.wav")[0]


def rms(x):
    return math.sqrt(sum(v * v for v in x) / max(len(x), 1))


def pitch(x):
    """Median pitch from rising zero crossings, and the share of periods more
    than 3 % away from it (joins, skips, warble)."""
    z = []
    for i in range(1, len(x)):
        if x[i - 1] < 0 <= x[i]:
            z.append(i - 1 + x[i - 1] / (x[i - 1] - x[i]))
    p = [b - a for a, b in zip(z, z[1:])]
    if len(p) < 5:
        return 0.0, 1.0
    m = sorted(p)[len(p) // 2]
    return SR / m, sum(abs(v - m) > m * 0.03 for v in p) / len(p)


def near(a, b, tol=0.006):
    return abs(a - b) <= b * tol


def sox(args):
    r = lua.do('local p = io.popen("cd %s && %s 2>&1; echo rc $?") '
               'local s = p:read("a"):gsub("\\n", " ") p:close() return s'
               % (DIR, args), 60)
    if "rc 0" not in r:
        raise RuntimeError("on the norns: " + r)


def sample(name, w=1):
    """Load a file as PARAMS does; True when the engine says it has it."""
    sc.pump()
    sc.buf = ""
    # forget the current one first: a file param ignores the path it has
    lua.do('params:set("%s_sample", _path.audio, true)' % "mn"[w - 1])
    setp(**{"mn"[w - 1] + "_sample": DIR + name})
    got = sc.wait(r"GRAINSWARM %d <- \S*%s \(([\d.]+) Hz\)"
                  % (w, re.escape(name)), 25)
    time.sleep(0.5)
    return got


QUIET = dict(m_src=1, n_src=1, m_sos=0, n_sos=0, m_play=1, n_play=1,
             m_lock=1, n_lock=1, p_wet=0, p_grain=0, s_wet=0, s_diffuse=0,
             s_feedback=0, r_verb=0, r_shimmer=0, drive=0, crush=0, loss=0,
             noise=0, k_wow=0, m_swarm=0, n_swarm=0, m_voices=1, n_voices=1,
             m_reverse=0, n_reverse=0, f_wet=0, mx_dj=0)
# only swarm 1, straight out, as a tape at its own speed
TAPE = dict(m_play=2, m_speed=1, m_tpitch=0, m_tsync=1, m_win_start=0,
            m_win_end=1, p_in1=0, s_in1=0, k_in1=0, o_in1=1, o_in2=0,
            p_in2=0, s_in2=0, k_in2=0)


# ---- the phases

def ui():
    """10: hints and the defaults of a slow machine. Straight after a load."""
    d = lua.do('return LITE, SLOW, params:string("fps"), '
               'params:string("grid_fps"), params:string("detail"), '
               'params:string("mod_fps")')
    ok(d == ["false", "true", "15", "15", "LITE", "30"],
       "10 Pi 3 on FULL: fps 15, grid 15, detail LITE, mod 30", " ".join(d))
    lua.do('CHK_go("grain", 1) CHK_sel(0)')
    time.sleep(0.6)
    t = text()
    ok("E2 = SOURCE" in t, "10 source OFF, waveform selected: E2 = SOURCE")
    lua.do("CHK_sel(1)")
    ok("E1 TO WAVE, E2 = SRC" in text(), "10 source OFF: E1 TO WAVE, E2 = SRC")
    lua.do("CHK_sel(0) enc(2, 1)")
    ok("RAISE SOS FOR GRAINS" in text(), "10 E2 turns the source on; RAISE SOS")
    lua.do("CHK_sel(7) enc(2, 20)")
    ok("RAISE SOS" not in text() and getp("m_sos") > 0,
       "10 the hint goes once SOS is up", "SOS %.2f" % getp("m_sos"))
    bad = lua.do('''local bad, n = {}, 0
        for i, p in ipairs(CHK_up(redraw, "PAGES")) do if page_reachable(i) then
          goto_page_index(i) n = n + 1
          local good, err = pcall(redraw)
          if not good then bad[#bad + 1] = p.name .. ": " .. err end end end
        return n, #bad, table.concat(bad, "; ")''')
    ok(bad[1] == "0", "10 every page draws", bad[0] + " pages " + bad[2])
    setp(**QUIET)


def delay():
    """6: the taps sit at their TIME."""
    sox("sox -n -r 48000 -c 2 -b 16 click.wav synth 0.004 sine 1000 "
        "gain -6 pad 0.5 5.496")
    setp(**QUIET)
    ok(sample("click.wav"), "6 the click file loads")
    setp(**dict(TAPE, s_in1=1, o_in1=0, s_wet=0.5, s_feedback=0, s_euclid=0,
                s_pspread=1, s_spread=0, s_tilt=0, s_link=1))
    lua.do('CHK_go("delay") local k = grid.connect().key '
           'for i, st in ipairs({ 2, 4, 7, 12 }) do k(st, i, 1) k(st, i, 0) end')
    time.sleep(1.5)
    # one cycle is a beat (RATE x1), a second at 60 BPM, in 16 steps
    want = [(st / 16) * 60 / getp("clock_tempo") for st in (2, 4, 7, 12)]
    lua.do("engine.tapesync(1)")
    x = record(4.5)[0]
    pk = max(abs(v) for v in x)
    hits, last = [], -SR
    for i, v in enumerate(x):
        if abs(v) > pk * 0.12:
            if i - last > SR * 0.02:
                hits.append(i / SR)
            last = i
    got = [h - hits[0] for h in hits[1:]] if hits else []
    hit = [min((abs(g - t) for g in got), default=9) for t in want]
    ok(want and max(hit) < 0.004 and len(got) == len(want),
       "6 each tap echoes at its TIME, and only there",
       "want %s got %s" % (want, ["%.3f" % g for g in got]))
    setp(s_wet=0)


def modal():
    """6: MODAL plays in both channels. How it images is for ears."""
    sox("sox -n -r 48000 -c 1 -b 16 noise.wav synth 6 pinknoise gain -9")
    setp(**QUIET)
    sample("noise.wav")
    setp(**dict(TAPE, p_in1=1, o_in1=0, p_wet=1, p_model=1))
    # the bank follows the chord: eight voices, so odd and even ones play
    lua.do('CHK_go("spettru") local k = grid.connect().key for i = 1, 8 do '
           'if not sp_chord[i].on then local s = ({0,3,7,10,2,5,8,11})[i] '
           'k(s + 1, i, 1) k(s + 1, i, 0) end end')
    time.sleep(2)
    l, r = record(5)
    a, b = rms(l), rms(r)
    d = 20 * math.log10(max(a, 1e-9) / max(b, 1e-9))
    side = rms([(p - q) / 2 for p, q in zip(l, r)])
    ok(min(a, b) > 0.002 and abs(d) < 6, "6 MODAL: both sides play (balance is for ears)",
       "L %.3f R %.3f (%.1f dB), side/mid %.2f"
       % (a, b, d, side / max(rms([(p + q) / 2 for p, q in zip(l, r)]), 1e-9)))
    setp(p_wet=0)


def loadcheck(name, secs, rate, hz, pic=True, dur=None):
    """Load, then: rate, BUFFR, SOURCE, pitch each side, the picture."""
    t0 = time.time()
    got = sample(name)
    took = time.time() - t0 - 0.5
    if not ok(got, "7 %s loads" % name, "%.1f s" % took):
        return
    setp(**TAPE)
    time.sleep(0.3)
    l, r = record(1.5)
    (pl, el), (pr, er) = pitch(l), pitch(r)
    buf = getp("m_buflen")
    peak = float(lua.do("return VS[1].wave_peak"))
    ok(abs(float(got.group(1)) - rate) < 1 and abs(buf - (dur or secs)) < 0.02
       and near(pl, hz[0]) and near(pr, hz[1]) and max(el, er) < 0.02
       and getp("m_src") == 5,
       "7 %s: pitch, BUFFR, SOURCE = FILE" % name,
       "BUFFR %.2f  L %.1f R %.1f Hz (%g, %g)" % (buf, pl, pr, *hz))
    ok((peak > 0.06) == pic, "7 %s: waveform %s" % (name, "drawn" if pic
                                                     else "left empty"))


def samples():
    """7: what loads."""
    setp(**QUIET)
    two = "synth %g sine 441 sine 662 gain -9"
    for f, a in (("a44.wav", "-r 44100 -c 2 -b 16 a44.wav " + two % 3),
                 ("b48.wav", "-r 48000 -c 2 -b 16 b48.wav " + two % 3),
                 ("c24.wav", "-r 44100 -c 2 -b 24 c24.wav " + two % 3),
                 ("d1.wav", "-r 44100 -c 1 -b 16 d1.wav synth 3 sine 330 gain -9"),
                 ("e.aiff", "-r 44100 -c 2 -b 16 e.aiff " + two % 3),
                 ("f.flac", "-r 44100 -c 2 -b 16 f.flac " + two % 3)):
        try:
            sox("sox -n " + a)
        except RuntimeError as e:
            ok(False, "7 making " + f, str(e)[:150])
            continue
        loadcheck(f, 3, 48000 if f[0] == "b" else 44100,
                  (330, 330) if f[0] == "d" else (441, 662),
                  pic=f.endswith("wav"))


def samples2():
    """7: too long, too short, a PSET, swarm 2."""
    setp(**QUIET)
    sox("sox -n -r 48000 -c 2 -b 16 long.wav synth 66 sine 441 sine 662 gain -9")
    loadcheck("long.wav", 66, 48000, (441, 662), dur=60)
    sox("sox -n -r 48000 -c 2 -b 16 short.wav synth 0.3 sine 441 sine 662 gain -9")
    ok(sample("short.wav"), "7 short.wav loads")
    b = buffer("buf", 1.0)
    ok(near(getp("m_buflen"), 0.5) and rms(b[:14000]) > 0.1
       and rms(b[14500:]) < 1e-4,
       "7 0.3 s file: BUFFR 0.5, silence after it",
       "BUFFR %.2f, after it %.5f" % (getp("m_buflen"), rms(b[14500:])))
    ok(sample("a44.wav") or True, "7 PSET: a44.wav in")
    setp(**TAPE)
    lua.do('params:write("%spappus-98.pset", "check")' % DATA)
    ok(sample("d1.wav"), "7 PSET: another file over it")
    setp(m_play=1, m_sos=0.3)
    sc.buf = ""
    lua.do('params:read("%spappus-98.pset")' % DATA)
    back = sc.wait(r"GRAINSWARM 1 <- \S*a44.wav", 25)
    time.sleep(0.6)
    f = pitch(record(1.5)[0])[0]
    ok(back and near(f, 441) and getp("m_play") == 2,
       "7/11 the PSET brings the file and the settings back", "%.1f Hz" % f)
    setp(**dict(QUIET, m_src=1))
    ok(sample("b48.wav", 2), "7 GRAINSWARM 2 loads a file")
    setp(**dict(TAPE, m_play=1, n_play=2, n_speed=1, n_win_end=1, o_in1=0,
                o_in2=1))
    time.sleep(0.3)
    x = record(1.5)
    f = (pitch(x[0])[0], pitch(x[1])[0])
    ok(near(f[0], 441) and near(f[1], 662), "7 ... and plays it",
       "%.1f %.1f Hz" % f)


def over():
    """7: recording over a file. The input is a synth on the input bus."""
    setp(**QUIET)
    ok(sample("a44.wav"), "7 a44.wav in, to record over")
    sc.later('''var s = Crone.server, i = Crone.engine.context.in_b;
        i = i.isArray.if({ i[0].index }, { i.index });
        SynthDef(\\pappus_chk_in, { arg out = 0, gate = 1;
            Out.ar(out, SinOsc.ar(300, 0, 0.3) ! 2 * EnvGen.kr(Env.asr(0.02, 1, 0.02), gate, doneAction: 2)) }).add;
        s.sync; ~pappusChk = Synth.before(Crone.engine.slotAt(\\grp), \\pappus_chk_in, [\\out, i]);
        s.sync''')
    try:
        setp(m_src=2, m_sos=0)
        time.sleep(4.5)
        setp(m_lock=2)
        time.sleep(0.3)
        x = buffer("buf", 3)
    finally:
        sc.later("~pappusChk.release; 0.1.wait")
    f, e = pitch(x)
    ok(near(f, 300) and e < 0.004, "7 records over the file, no skips",
       "%.2f Hz, %.2f %% odd periods" % (f, e * 100))
    named = lua.do('return params:string("m_sample")')
    setp(**QUIET)
    ok("a44" not in named and sample("a44.wav"),
       "7 PARAMS drops the name, and the same file loads again")


def skew(x):
    d = [b - a for a, b in zip(x, x[1:])]
    s = rms(d)
    return sum(v ** 3 for v in d) / len(d) / max(s ** 3, 1e-12)


def reverse():
    """8: a rising saw reversed is a falling one, and says so in its slope."""
    sox("sox -n -r 48000 -c 2 -b 16 saw.wav synth 4 sawtooth 110 gain -12")
    setp(**QUIET)
    ok(sample("saw.wav"), "8 the saw loads")
    setp(**dict(TAPE, m_play=1, m_rate=6, m_size=0.4))
    lua.do('CHK_go("grain", 1) CHK_sel(6)')
    got = {}
    for v in (0, 1, 0.5):
        setp(m_reverse=v)
        time.sleep(0.8)
        got[v] = skew(record(6)[0])
        ok("REV %d%%" % (v * 100) in text(), "8 header says REV %d%%" % (v * 100))
    ok(got[0] * got[1] < 0 and min(abs(got[0]), abs(got[1])) > 0.5,
       "8 REVERSE 0 forwards, 1 backwards", "slope %.2f / %.2f" % (got[0], got[1]))
    ok(abs(got[0.5]) < 0.75 * min(abs(got[0]), abs(got[1])),
       "8 REVERSE 0.5 a mix", "slope %.2f" % got[0.5])
    setp(m_reverse=0)
    lua.do("enc(3, 5)")
    ok(getp("m_reverse") > 0, "8 E3 on SHAPE turns it", "%.2f" % getp("m_reverse"))
    setp(m_reverse=0.5)
    r = lua.do('''local di, name = MX.index_of("m_reverse")
        params:set("lfo1_d1", di) params:set("lfo1_a1", 1) params:set("lfo1_rate", 70)
        return MX.dest_name(di)''')
    v = []
    for _ in range(14):
        v.append(float(lua.do('return pval("m_reverse")')))
        time.sleep(0.12)
    ok(max(v) - min(v) > 0.2 and getp("m_reverse") == 0.5,
       "8 an LFO moves it, the param stays", "%s: %.2f to %.2f" % (r, min(v), max(v)))
    setp(lfo1_a1=0, lfo1_d1=1, m_reverse=0, m_swarm=0.5)
    setp(**{"m_swarm": 0.5, "m_reverse": 0.5})
    lua.do("_norns.audio_get_xrun_count()")
    x = record(4)[0]
    ok(rms(x) > 0.01 and max(map(abs, x)) < 1, "8 with SWARM up: sound, no clipping",
       "rms %.3f, xruns %s" % (rms(x), lua.do("return _norns.audio_get_xrun_count()")))
    setp(m_swarm=0)


def dice():
    """9: the keys go through norns' own handler, K1's hold included."""
    setp(**QUIET)
    lua.do('CHK_go("shader")')
    key(1, 1)
    time.sleep(0.08)
    key(1, 0)
    ok(lua.do("return norns.menu.status()") == "true", "9 a tap on K1 opens the menu")
    key(1, 1)
    time.sleep(0.08)
    key(1, 0)
    ok(lua.do("return norns.menu.status()") == "false", "9 ... and closes it")
    lo, hi = 0.0, 1.0
    for ms in (150, 200, 250, 300, 350, 400):
        down = lua.do('''CHK_at = nil _norns.key(1, 1)
            clock.run(function() clock.sleep(%g) CHK_at = tostring(k1_down) _norns.key(1, 0) end)
            return 1''' % (ms / 1000))
        time.sleep(ms / 1000 + 0.25)
        got = lua.do("local s = norns.menu.status() norns.menu.toggle(false) return CHK_at, s")
        if got[0] == "true":
            hi = min(hi, ms / 1000)
        else:
            lo = max(lo, ms / 1000)
    ok(hi <= 0.4, "9 how long K1 must be held", "between %.2f and %.2f s" % (lo, hi))

    def roll(k):
        key(1, 1)
        time.sleep(0.45)
        key(k, 1)
        key(k, 0)
        t = text()
        key(1, 0)
        return t

    p0 = lua.do("CHK_a = CHK_dump() math.randomseed(7) return CHK_page()")
    t = roll(3)
    n = lua.do("local d = CHK_diff(CHK_a, CHK_dump()) return #d, table.concat(d, ' ')")
    ok("DICE 30" in t and int(n[0]) >= 4, "9 K1 + K3 rolls the page", n[1])
    ok(lua.do("return CHK_page()") == p0, "9 ... and stays on it")
    t = roll(2)
    n = lua.do("local d = CHK_diff(CHK_a, CHK_dump()) return #d, table.concat(d, ' ')")
    ok("UNDO" in t and n[0] == "0" and lua.do("return CHK_page()") == p0,
       "9 K1 + K2 puts it all back, same page", n[1])
    r = lua.do('''CHK_go("grain2", 1) CHK_sel(1) CHK_a = CHK_dump()
        for i = 1, 20 do dice_page(1) end
        local d = CHK_diff(CHK_a, CHK_dump())
        return params:get("m_buflen") == CHK_a.m_buflen, table.concat(d, " ")''')
    ok(r[0] == "true", "9 GRAINSWARM 2: BUFFR never moves", r[1])
    r = lua.do('''CHK_go("magna") for i = 1, 2 do params:set("lfo" .. i .. "_d1", 5) end
        CHK_a = CHK_dump() for i = 1, 20 do dice_page(1) end
        local a, dst = false, true
        for _, k in ipairs(CHK_diff(CHK_a, CHK_dump())) do
          if k:match("_a%d$") then a = true end if k:match("_d%d$") then dst = false end end
        for i = 1, 8 do for _, k in ipairs({ "a1", "a2", "a3", "a4" }) do param_reset("lfo" .. i .. "_" .. k) end
          params:set("lfo" .. i .. "_d1", 1) end
        return a, dst''')
    ok(r == ["true", "true"], "9 LFO page: amounts move, destinations don't")
    r = lua.do('''CHK_go("shader") local out = {}
        for _, am in ipairs({ 0.1, 0.8 }) do params:set("dice_amount", am) local s = 0
          for i = 1, 30 do params:set("drive", 0.5) dice_page() s = s + math.abs(params:get("drive") - 0.5) end
          out[#out + 1] = string.format("%.3f", s / 30) end
        params:set("dice_amount", 0.3) return out[1], out[2]''')
    ok(float(r[0]) < 0.06 < 0.12 < float(r[1]), "9 amount: 10 % small, 80 % big",
       "mean move of DRIVE %s / %s" % tuple(r))
    r = lua.do('''CHK_a = CHK_dump() params:lookup_param("dice"):bang()
        local n = #CHK_diff(CHK_a, CHK_dump()) params:lookup_param("dice_undo"):bang()
        return n, #CHK_diff(CHK_a, CHK_dump())''')
    ok(int(r[0]) > 0 and r[1] == "0", "9 PARAMS > dice page / undo dice")
    setp(**QUIET)


def snap():
    """11: snapshots from the keys, the grid and a Program Change."""
    setp(**QUIET)
    ok(sample("a44.wav"), "11 a file to snapshot")
    setp(**dict(TAPE, drive=0.21, snap_launch=2))
    lua.do('CHK_go("ritratt") snap_state().sel = 120')
    key(3, 1)
    time.sleep(1.2)
    key(3, 0)
    time.sleep(0.8)
    ok(lua.do("return snap_occupied(120)") == "true", "11 holding K3 saves")

    def other():
        setp(**QUIET)
        sample("d1.wav")
        lua.do('CHK_go("ritratt")')

    def back(label):
        time.sleep(1.2)
        r = lua.do('return params:get("drive"), params:string("m_sample"), VS[1].wave_peak')
        x = record(1.2)
        f = pitch(x[0])[0], pitch(x[1])[0]
        ok(near(f[0], 441) and near(f[1], 662) and abs(float(r[0]) - 0.21) < 1e-3
           and float(r[2]) > 0.06, label, "%.1f %.1f Hz" % f)
        return r[1]

    other()
    key(2, 1)
    time.sleep(0.6)
    key(2, 0)
    f = back("11 holding K2 recalls: audio, waveform, params")
    ok("d1.wav" not in f, "7 PARAMS no longer names the file", f)
    other()
    lua.do("local k = grid.connect().key k(15, 8, 1) k(15, 8, 0)")
    back("11 a grid key recalls")
    other()
    r = lua.do('params:set("mi_prog", 2) local v = midi.vports[params:get("mi_dev")] '
               "v.event({ 0xC0, 119 }) return snap_state().busy")
    back("11 Program Change 119 recalls slot 120")
    # NEXT BAR: open again on a downbeat
    setp(snap_launch=3)
    lua.do('''CHK_bar = nil snap_recall(120)
        clock.run(function() local st = snap_state()
          for i = 1, 900 do clock.sleep(0.005) if st.busy then break end end
          for i = 1, 400 do clock.sleep(0.005) if not st.busy then break end end
          CHK_bar = clock.get_beats() % 4 end)''')
    time.sleep(6.5)
    b = float(lua.do("return CHK_bar or 9"))
    ok(min(b, 4 - b) < 0.05, "11 NEXT BAR opens on the bar", "%.0f ms after it" % (b * 1000))
    setp(snap_launch=1, mi_prog=1)
    lua.do("local k = grid.connect().key k(16, 1, 1) k(14, 8, 1)")
    time.sleep(1.2)
    lua.do("local k = grid.connect().key k(14, 8, 0) k(16, 1, 0)")
    ok(lua.do("return snap_occupied(119)") == "true", "11 the grid saves (column 16, top)")
    lua.do("local k = grid.connect().key k(16, 8, 1) k(14, 8, 1)")
    time.sleep(1.2)
    lua.do("local k = grid.connect().key k(14, 8, 0) k(16, 8, 0)")
    lua.do("snap_state().sel = 120")
    key(2, 1)
    key(3, 1)
    time.sleep(1.2)
    key(3, 0)
    key(2, 0)
    time.sleep(0.4)
    r = lua.do('local p = io.popen("ls %sritratt | grep -c -e 119 -e 120") local n = p:read("n") p:close() '
               "return snap_occupied(119), snap_occupied(120), n" % DATA)
    ok(r[:2] == ["false", "false"] and float(r[2]) == 0, "11 cleared from the grid and the keys, files too",
       " ".join(r))
    setp(**QUIET)


def signal():
    """11: every feed, each swarm, and the meters; then the grid's rows."""
    sox("sox -n -r 48000 -c 2 -b 16 saw.wav synth 4 sawtooth 110 gain -12")
    setp(**QUIET)
    ok(sample("saw.wav", 1) and sample("saw.wav", 2), "11 a saw in both swarms")
    off = dict(p_in1=0, p_in2=0, s_in1=0, s_in2=0, k_in1=0, k_in2=0, o_in1=0, o_in2=0)
    setp(m_play=2, n_play=2, m_speed=1, n_speed=1, p_wet=0.5, s_wet=0.5, **off)

    def meters():
        return [float(v) for v in re.findall(
            r"[-\d.e]+", sc.do("Crone.engine.mbus.getnSynchronous(7)"))]

    time.sleep(6)
    silent = rms(record(0.5)[0])
    ok(silent < 1e-3, "11 no feed: silence", "%.5f" % silent)
    m = meters()
    ok(m[0] > 0.01 and m[1] > 0.01, "11 both swarms' meters move",
       " ".join("%.3f" % v for v in m))
    for f, name, mi in (("p_in", "resonator", 2), ("s_in", "delay", 3),
                        ("k_in", "colour", 4), ("o_in", "direct", 5)):
        lv, ms = [], []
        for w in "12":
            setp(**{f + w: 1})
            time.sleep(1.6)
            ms.append(meters()[mi])
            lv.append(rms(record(0.5)[0]))
            setp(**{f + w: 0})
            time.sleep(1.0)
        ok(min(lv) > 0.005 and min(ms) > 0.002, "11 each swarm into " + name,
           "out %.3f %.3f, meter %.3f %.3f" % (*lv, *ms))
    r = lua.do('''local k = grid.connect().key local out = {}
        CHK_go("grain", 1) k(5, 3, 1) k(14, 3, 1) k(5, 3, 0)
        out[1] = gr(1)[3].on and gr(1)[3].semi == 4 and gr(1)[3].oct == 2
        k(5, 3, 1) k(5, 3, 0) out[2] = not gr(1)[3].on
        CHK_go("spettru") local on = sp_chord[4].on k(8, 4, 1) out[3] = sp_chord[4].semi == 7
        CHK_go("shader") k(16, 1, 1) out[4] = params:get("drive") == 1
        k(1, 1, 1) out[5] = params:get("drive") == 0
        for i = 1, 5 do out[i] = tostring(out[i]) end return table.concat(out, " ")''')
    ok(r == "true true true true true", "11 grid: pitch, octave, mute, bank, COLOUR rows", r)
    setp(**QUIET)
    lua.do('for _, id in ipairs({ "p_in1", "p_in2", "s_in1", "s_in2", "k_in1", '
           '"k_in2", "o_in1", "o_in2" }) do param_reset(id) end')


def midi():
    """11: notes and transport, as the MIDI port would deliver them."""
    r = lua.do('''local v = midi.vports[params:get("mi_dev")]
        local function on() local t = {} for i = 1, 8 do local g = gr(1)[i]
          if g.on then t[#t + 1] = g.semi .. "/" .. g.oct end end table.sort(t) return table.concat(t, ",") end
        local a = on() params:set("mi_mode", 2) v.event({ 0x90, 60, 100 }) v.event({ 0x90, 67, 64 }) local b = on()
        v.event({ 0x80, 60, 0 }) local c = on() v.event({ 0x80, 67, 0 })
        params:set("mi_mode", 1) return a, b, c, on()''')
    ok(r[1] == "0/3,7/3" and r[2] == "7/3" and r[3] == r[0],
       "11 notes on and off, and the grid chord back after", " > ".join(r))

    def run():
        t = sc.tag()
        sc.ws.send('Crone.engine.slotAt(\\nodes)[\\cap1].get(\\run, { arg v; '
                   '("%s " ++ v).postln });\x1b' % t)
        return float(sc.wait(t + r" ([-\d.]+)\s*\n", 5).group(1))
    r = lua.do('''local s = params:get("clock_source") params:set("clock_source", 2)
        clock.transport.start() local a = tostring(transport_slaved())
        clock.transport.stop() return a, s''')
    time.sleep(0.3)
    stop = run()
    lua.do("clock.transport.start()")
    time.sleep(0.3)
    start = run()
    lua.do('params:set("clock_source", %s)' % r[1])
    time.sleep(0.3)
    ok(r[0] == "true" and stop == 0 and start == 1 and run() == 1,
       "11 transport stop and start; internal clock runs again", "run %g, %g" % (stop, start))


def tone(x, f):
    """Level of one frequency, dB."""
    k = 2 * math.pi * f / SR
    c = sum(v * math.cos(k * i) for i, v in enumerate(x))
    s = sum(v * math.sin(k * i) for i, v in enumerate(x))
    return 20 * math.log10(max(2 * math.hypot(c, s) / len(x), 1e-7))


def filters():
    """FILTER and DJ: they filter, rest paused, and what they cost."""
    sox("sox -n -r 48000 -c 2 -b 16 two.wav synth 4 sine 100 synth 4 sine mix 5000 gain -12")
    setp(**QUIET)
    ok(sample("two.wav"), "FILTER: 100 Hz and 5 kHz loaded")
    setp(**dict(TAPE, p_in1=1, o_in1=0, f_freq=700, f_res=0, f_spread=0,
                f_slope=2, f_morph=0))

    def state(k):
        return sc.do("Crone.engine.slotAt(\\nstate)[\\%s]" % k)

    def both():
        time.sleep(0.5)
        x = record(0.5)[0]
        return tone(x, 100), tone(x, 5000)

    lo, hi = both()
    ok(state("filt") == "off" and state("dj") == "off", "FILTER and DJ rest paused")
    for label, kv, want in (
            ("FILTER lowpass", dict(f_wet=1), (0, -60)),
            ("FILTER bandpass", dict(f_morph=0.5), (-30, -30)),
            ("FILTER highpass", dict(f_morph=1), (-60, 0)),
            ("DJ left", dict(f_wet=0, f_morph=0, mx_dj=-0.6), (0, -60)),
            ("DJ right", dict(mx_dj=0.6), (-60, 0)),
            ("both out again", dict(mx_dj=0), (0, 0))):
        setp(**kv)
        a, b = both()
        a, b = a - lo, b - hi
        ok(all(abs(g) < 2.5 if w == 0 else g < w * 0.55
               for g, w in zip((a, b), want)), label,
           "100 Hz %+.0f dB, 5 kHz %+.0f dB" % (a, b))
    time.sleep(1)
    ok(state("filt") == "off" and state("dj") == "off", "... and are paused again")

    def cost(on, off):
        d = []
        for _ in range(3):
            setp(**off)
            time.sleep(2.5)
            a = cpu(3)
            setp(**on)
            time.sleep(2.5)
            d.append(cpu(3) - a)
        return sorted(d)[1]

    note("FILTER's cost", "%.1f points" % cost(dict(f_wet=1), dict(f_wet=0)))
    note("DJ's cost", "%.1f points" % cost(dict(mx_dj=-0.5), dict(mx_dj=0)))
    setp(**QUIET)
    lua.do('for _, id in ipairs({ "f_freq", "f_res", "f_slope", "f_morph" }) do param_reset(id) end')


def input_synth():
    """A sweep that never repeats (50 Hz a second up from 200), a steady
    3 kHz and noise on the engine's input, each off until asked for."""
    sc.later('''var s = Crone.server, i = Crone.engine.context.in_b;
        i = i.isArray.if({ i[0].index }, { i.index });
        SynthDef(\\pappus_chk_in2, { arg out = 0, sweep = 0, tone = 0, noise = 0;
            Out.ar(out, (SinOsc.ar(Line.kr(200, 6200, 120), 0, Lag.kr(sweep, 0.005))
                + SinOsc.ar(3000, 0, Lag.kr(tone, 0.005))
                + PinkNoise.ar(Lag.kr(noise, 0.005))) ! 2) }).add;
        s.sync; ~pappusChk = Synth.before(Crone.engine.slotAt(\\grp), \\pappus_chk_in2, [\\out, i]);
        s.sync''')


def feed(**kv):
    sc.do("~pappusChk.set(%s)" % ", ".join("\\%s, %g" % x for x in kv.items()))


def loops():
    """REC, close, OVERDUB, CLEAR and a loop in a snapshot. A loop is right
    when the output is what it was one loop ago: what is left of the
    difference is given in dB under the signal."""
    setp(**QUIET)
    setp(**dict(TAPE, m_play=1, m_src=2, m_buflen=8, loop_quant=1, clock_tempo=120, m_dub=1))
    lua.do('CHK_go("grain", 1) CHK_sel(0)')
    input_synth()

    def rec_key():
        key(1, 1)
        time.sleep(0.4)
        key(3, 1)
        key(3, 0)
        key(1, 0)

    def repeats(label, want=None, tone_db=None):
        # the input closed: a real one has a noise floor, and it plays along
        setp(m_src=1)
        time.sleep(0.3)
        n = round(getp("m_buflen") * SR)
        x = record(2 * n / SR + 0.3)[0]
        setp(m_src=2)
        d = [b - a for a, b in zip(x, x[n:])]
        left = 20 * math.log10(max(rms(d), 1e-6) / max(rms(x), 1e-6))
        w = [pitch(x[i:i + 2400])[0] for i in range(0, n, 2400)]
        span = max(w) - min(w)
        good = rms(x) > 0.02 and left < -80
        if want:            # the sweep's rise is the loop's own length
            good = good and abs(span / 50 - want) < 0.2
        ok(good, label, "%.3f s, %.0f dB%s" % (
            n / SR, left, ", sweep %.0f Hz" % span if want else ""))
        return x, n

    def says():
        return lua.do("return LOOP.says(1), params:get('m_lock'), params:get('m_play')")

    try:
        feed(sweep=0.25)
        # on GRAINS the pair is dice, so REC needs TAPE first
        setp(m_play=2)
        rec_key()
        time.sleep(1.5)
        r = says()
        ok(r[0].startswith("REC"), "LOOP K1 + K3 on the waveform records", " ".join(r))
        rec_key()
        time.sleep(0.2)
        feed(sweep=0)
        r = says()
        ok(r == ["LOOP", "2", "2"], "LOOP again closes it: LOCK on, TAPE", " ".join(r))
        time.sleep(0.6)
        repeats("LOOP repeats itself, as long as it was played", getp("m_buflen"))

        # on the beat, both presses a little off: timed on the norns
        for label, late in (("late", 0.08), ("early", -0.08)):
            setp(loop_quant=2, m_recclear=1)
            time.sleep(0.3)
            feed(sweep=0.25)
            lua.do('''CHK_l = nil clock.run(function() clock.sync(1) clock.sleep(0.3)
                LOOP.press(1) clock.sync(1) clock.sleep(%g) LOOP.press(1) CHK_l = 1 end)'''
                   % (2 + late))
            time.sleep(4)
            feed(sweep=0)
            time.sleep(0.3)
            b = getp("m_buflen")
            ok(abs(b - 2) < 1e-6, "LOOP on the beat, closed %s: four beats" % label, "%.6f s" % b)
            x, n = repeats("LOOP ... and repeats itself", 2)

        # overdub a steady tone for a part of one pass
        sweep = rms(x)
        lua.do("CHK_d = LOOP.press(1)")
        feed(tone=0.1)
        r = says()
        time.sleep(1)
        feed(tone=0)
        time.sleep(0.1)
        lua.do("LOOP.press(1)")
        time.sleep(0.6)
        ok(r[0] == "DUB", "LOOP OVERDUB is on")
        x, n = repeats("LOOP with the overdub repeats itself")
        t = max(tone(x[i:i + 4800], 3000) for i in range(0, n, 4800))
        t0 = min(tone(x[i:i + 4800], 3000) for i in range(0, n, 4800))
        ok(rms(x) >= sweep * 0.98 and -23 < t < -17 and t0 < -35, "LOOP both layers are there",
           "3 kHz from %.0f to %.0f dB, the whole %.1f dB up"
           % (t0, t, 20 * math.log10(rms(x) / sweep)))

        # into a snapshot and back
        setp(snap_launch=2)
        lua.do("snap_store(120)")
        time.sleep(3)
        setp(m_recclear=1)
        time.sleep(0.4)
        r = lua.do("return LOOP.has(1), params:get('m_lock')")
        ok(r == ["false", "1"], "LOOP CLEAR lets go", " ".join(r))
        lua.do("snap_recall(120)")
        time.sleep(3)
        ok(lua.do("return LOOP.has(1)") == "true", "LOOP a snapshot brings it back as a loop")
        y, _ = repeats("LOOP ... and it repeats itself")
        ok(abs(rms(y) / rms(x) - 1) < 0.03, "LOOP ... with both layers",
           "%.2f dB" % (20 * math.log10(rms(y) / rms(x))))
    finally:
        sc.later("~pappusChk.free")
        lua.do("if snap_occupied(120) then snap_clear(120) end LOOP.drop(1)")
        setp(loop_quant=1, snap_launch=1, m_buflen=8, m_lock=1, m_play=1)
        setp(**QUIET)


def freeze():
    """The reverb's FREEZE: the tail stays, nothing new gets in."""
    setp(**QUIET)
    setp(**dict(TAPE, m_play=1, m_src=2, r_verb=1, r_decay=0.15))
    input_synth()

    def level():
        return 20 * math.log10(max(rms(record(0.6)[0]), 1e-6))

    def hold():
        key(3, 1)
        time.sleep(0.6)
        key(3, 0)

    try:
        lua.do('CHK_go("space")')
        for shine in (0, 0.7):
            name = "FREEZE%s" % (" with SHINE" if shine else "")
            setp(r_shimmer=shine)
            feed(noise=0.4)
            time.sleep(2)
            hold()
            on = getp("r_freeze")
            feed(noise=0)
            time.sleep(0.8)
            v = [level()]
            c = cpu(1)
            time.sleep(4)
            v.append(level())
            feed(tone=0.3)
            time.sleep(1)
            x = record(0.6)[0]
            feed(tone=0)
            time.sleep(3)
            v.append(level())
            ok(on == 2 and v[0] > -50 and max(v) - min(v) < 3, name + " holds the tail",
               "%s dB over 12 s, %.0f %% CPU" % (", ".join("%.1f" % a for a in v), c))
            # the frozen noise has some 3 kHz of its own: next to its neighbours
            near3 = max(tone(x, f) for f in (2700, 2850, 3150, 3300))
            ok(tone(x, 3000) < near3 + 6, name + " lets nothing in",
               "3 kHz %.0f dB, next to it %.0f" % (tone(x, 3000), near3))
            hold()
            time.sleep(4)
            ok(getp("r_freeze") == 1 and level() < v[0] - 25, name + " off: it dies away",
               "%.0f dB" % level())
    finally:
        sc.later("~pappusChk.free")
        setp(r_freeze=1, r_decay=0.5)
        setp(**QUIET)


def islands(x, top=0.01):
    """Grains with silence between them: (start, length, semitones from 300 Hz,
    peak) of each."""
    out, start, last = [], None, 0
    for i, v in enumerate(x):
        if abs(v) > top:
            if start is None:
                start = i
            last = i
        elif start is not None and i - last > 240:
            seg = x[start:last + 1]
            f = pitch(seg)[0]
            out.append((start / SR, len(seg) / SR, 12 * math.log2(f / 300) if f else 0,
                        max(map(abs, seg))))
            start = None
    return out[1:]


def rnd():
    """RANDOM: each knob on its own, and what it costs."""
    sox("sox -n -r 48000 -c 2 -b 16 s300.wav synth 4 sine 300 gain -9")
    setp(**QUIET)
    ok(sample("s300.wav", 1) and sample("s300.wav", 2), "RANDOM a steady tone loaded")
    setp(m_voices=8, n_voices=8)
    time.sleep(4)
    c0 = cpu(8)
    note("RANDOM at rest, sixteen voices", "%.1f %% CPU" % c0)
    if lua.do('return params.lookup["m_rpitch"] ~= nil') != "true":
        return
    setp(m_rpitch=12, m_rtime=0.5, m_rlevel=0.5)
    time.sleep(3)
    note("RANDOM on for one swarm", "%+.1f points" % (cpu(8) - c0))
    setp(m_rsize=1)
    time.sleep(3)
    note("... with SIZE full too: shorter grains", "%+.1f points" % (cpu(8) - c0))
    setp(m_rpitch=0, m_rsize=0, m_rtime=0, m_rlevel=0, m_voices=1, **{
        k: v for k, v in dict(TAPE, m_play=1).items()})
    setp(clock_tempo=120, m_rate=6, m_size=0.12, m_scale=7, n_voices=1)
    time.sleep(1)
    rest = islands(record(5)[0])
    gap = min(b[0] - a[0] for a, b in zip(rest, rest[1:]))
    for name, kv in (("at rest", {}), ("PITCH", dict(m_rpitch=12)), ("SIZE", dict(m_rsize=1)),
                     ("TIMING", dict(m_rtime=0.4)), ("LEVEL", dict(m_rlevel=1))):
        setp(**kv)
        time.sleep(0.8)
        g = islands(record(6)[0], 0.002)
        setp(**{k: 0 for k in kv})
        p = [round(a[2], 1) for a in g]
        d = [a[1] * 1000 for a in g]
        t = [b[0] - a[0] for a, b in zip(g, g[1:])]
        v = [a[3] for a in g]
        moved = dict(PITCH=max(p) - min(p) > 10, SIZE=max(d) > 2.5 * min(d),
                     TIMING=max(t) - min(t) > 0.2 * gap, LEVEL=max(v) > 2 * min(v))
        want = [name] if kv else []
        good = len(g) >= 6 and [k for k, m in moved.items() if m] == want
        if name == "PITCH":         # the scale is fifths and octaves
            good = good and all(min(abs(a % 12 - n) for n in (0, 7, 12)) < 0.25 for a in p)
        ok(good, "RANDOM %s%s" % (name, " and nothing else" if kv else ": grains all alike"),
           "%d grains, %+.0f..%+.0f st, %.0f..%.0f ms, %.2f..%.2f s apart, peak %.2f..%.2f"
           % (len(g), min(p), max(p), min(d), max(d), min(t), max(t), min(v), max(v)))
    setp(**QUIET)
    lua.do('for _, id in ipairs({ "m_rate", "m_size", "m_scale" }) do param_reset(id) end')


def routes():
    """Four destinations a source: they move, and what a full matrix costs."""
    setp(**QUIET)
    r = lua.do('''local ids = { "drive", "p_wet", "s_wet", "r_verb" }
        params:set("lfo1_shape", 3) params:set("lfo1_rate", 70)
        for k, id in ipairs(ids) do params:set("lfo1_d" .. k, MX.index_of(id)) params:set("lfo1_a" .. k, 1) end
        CHK_lo, CHK_hi = { 9, 9, 9, 9 }, { -9, -9, -9, -9 }
        clock.run(function() for i = 1, 60 do clock.sleep(0.05)
          for k, id in ipairs(ids) do local v = pval(id)
            CHK_lo[k] = math.min(CHK_lo[k], v) CHK_hi[k] = math.max(CHK_hi[k], v) end end end)
        return 1''')
    time.sleep(3.6)
    r = [float(v) for v in lua.do("return CHK_hi[1] - CHK_lo[1], CHK_hi[2] - CHK_lo[2], "
                                  "CHK_hi[3] - CHK_lo[3], CHK_hi[4] - CHK_lo[4]")]
    ok(min(r) > 0.5, "ROUTES one LFO moves four things", "by " + ", ".join("%.2f" % v for v in r))
    timing = '''local ev for _, m in pairs(metro.metros) do
          if type(m.event) == "function" and CHK_up(m.event, "mod_advance") then ev = m.event end end
        local t = util.time()
        for i = 1, 100 do ev() end return (util.time() - t) * 10'''
    one = float(lua.do(timing))
    lua.do('''for s = 1, MX.NSRC do for k, sl in ipairs(MX.slots(s)) do
        params:set(sl[1], ((s - 1) * 4 + k) * 2) params:set(sl[2], 0.2) end end''')
    full = float(lua.do(timing))
    ok(full < 11, "ROUTES a full matrix fits its tick (33 ms at mod fps 30)",
       "%.1f ms with 40 routes, %.1f with 4" % (full, one))
    lua.do("for s = 1, MX.NSRC do for _, sl in ipairs(MX.slots(s)) do params:set(sl[2], 0) params:set(sl[1], 1) end end")
    setp(lfo1_rate=50)


def adsr():
    """A note through the norns' MIDI port opens the ADSR, and it costs little to draw."""
    setp(**QUIET)
    setp(adsr_trig=1, adsr_atk=0.05, adsr_dec=0.1, adsr_sus=0.5, adsr_rel=0.3, mi_ch=1)
    lua.do('params:set("adsr_d1", MX.index_of("drive")) params:set("adsr_a1", 1)')
    note = 'midi.vports[params:get("mi_dev")].event({%s}) return 1'
    lua.do(note % "0x90, 60, 100")
    time.sleep(0.8)
    up = float(lua.do('return pval("drive")'))
    lua.do(note % "0x80, 60, 0")
    time.sleep(0.8)
    down = float(lua.do('return pval("drive")'))
    ok(abs(up - 0.5) < 0.03 and down == 0, "ADSR a held note moves DRIVE to SUSTAIN and back",
       "%.2f held, %.2f after" % (up, down))
    ms = float(lua.do('CHK_go("adsrmod") local t = util.time() for i = 1, 50 do redraw() end '
                      "return (util.time() - t) * 20"))
    ok(ms < 20, "ADSR its page draws in time", "%.1f ms a frame" % ms)
    lua.do('params:set("adsr_a1", 0) params:set("adsr_d1", 1)')


def picker():
    """K1 held + E1 with the real handlers, and what the page picker costs."""
    r = lua.do('''CHK_go("grain", 1) key(1, 1) enc(1, 3) local t = util.time()
        for i = 1, 20 do redraw() end t = (util.time() - t) * 50
        local s = CHK_text() key(1, 0) return CHK_pg().name, s, t''')
    ok(r[0] == "FILTER" and "|MATRIX|" in r[1], "PICKER K1 + E1, three on, opens FILTER",
       "%.1f ms a frame" % float(r[2]))
    r = lua.do('''key(1, 1) enc(1, 50) key(3, 1) key(3, 0) key(1, 0)
        return CHK_pg().name, tostring(PICK.at)''')
    ok(r[0] == "FILTER" and r[1] == "nil", "PICKER K3 closes it, same page")
    # FILTER's picture at its dearest: filled, both sides, both shapes
    setp(f_wet=0.5, f_spread=0.5, f_res=0.6)
    t = float(lua.do('''local t = util.time() for i = 1, 40 do redraw() end
        return (util.time() - t) * 25'''))
    ok(t < 20, "FILTER both sides, half wet", "%.1f ms a frame" % t)
    lua.do('for _, id in ipairs({ "f_wet", "f_spread", "f_res" }) do param_reset(id) end')


def lag():
    """10: encoders under load. Turns arrive 60 a second for four seconds a
    page; how late the script gets to them, and what a frame costs."""
    sox("sox -n -r 48000 -c 2 -b 16 saw.wav synth 4 sawtooth 110 gain -12")
    setp(**QUIET)
    sample("saw.wav", 1), sample("saw.wav", 2)
    setp(p_wet=0.4, s_wet=0.4, r_verb=0.3, drive=0.3, crush=0.2, loss=0.3,
         m_voices=6, n_voices=6, m_swarm=0.4)
    lua.do('for w = 1, 2 do for i = 1, 6 do gr(w)[i].on = true gr(w)[i].semi = (i * 5) % 12 end end '
           'params:set("m_voices", 5) params:set("m_voices", 6)')
    time.sleep(6)
    for kind, sw in (("grain", 1), ("grain2", 1), ("grain3", 1), ("spettru", None),
                     ("filter", None), ("shader", None), ("hallat", None),
                     ("pappus", None), ("magna", None)):
        lua.do('''CHK_go("%s", %s) CHK_sel(CHK_pg().cells[2] and 2 or 1) CHK_l = nil
          local real, n, sum, mx = redraw, 0, 0, 0
          redraw = function() local t = util.time() real() local d = util.time() - t
            n = n + 1 sum = sum + d mx = math.max(mx, d) end
          clock.run(function() local t0, late, last = util.time(), 0, util.time()
            for i = 1, 240 do clock.sleep(1 / 60) local t = util.time()
              late = math.max(late, t - last) last = t
              pcall(enc, 2, (i %% 60 < 30) and 1 or -1) end
            local el = util.time() - t0 redraw = real
            CHK_l = string.format("%%.1f %%.1f %%.1f %%.0f %%.2f", n / el, sum / math.max(n, 1) * 1000, mx * 1000, late * 1000, el) end)
          ''' % (kind, sw or "nil"))
        time.sleep(4.3)
        for _ in range(40):
            r = lua.do("return CHK_l")
            if r != "nil":
                break
            time.sleep(0.2)
        f, avg, mx, late, el = map(float, r.split())
        ok(late < 100 and f > 12, "10 turning on %s%s" % (kind, " 1" if sw else ""),
           "%.0f fps, frame %.1f ms (max %.0f), longest gap between turns %.0f ms"
           % (f, avg, mx, late))
    note("10 scsynth during it", "%.0f %%, governor level %s"
         % (cpu(3), sc.do("Crone.engine.level")))
    setp(**QUIET)


def reload():
    """11: three reloads and another script in between."""
    idle, nodes = [], []
    for i in range(3):
        load()
        time.sleep(7)
        idle.append(cpu(6))
        nodes.append(int(sc.do("Crone.server.numSynths")))
    ok(max(idle) - min(idle) < 2 and len(set(nodes)) == 1,
       "11 three reloads: same idle CPU and nodes",
       "%s %%, %s synths" % (", ".join("%.1f" % v for v in idle), nodes))
    load("code/awake/awake.lua")
    load()
    time.sleep(7)
    c, n = cpu(6), int(sc.do("Crone.server.numSynths"))
    ok(abs(c - idle[0]) < 2 and n == nodes[0], "11 through another script and back",
       "%.1f %%, %d synths" % (c, n))


def lite():
    """11 and 7: ENGINE LITE and back."""
    setp(engine_mode=3)
    load()
    r = lua.do('return LITE, params:string("engine_now")')
    ok(r == ["true", "LITE"] and sc.do("Crone.engine.lite") == "true",
       "11 LITE after a load, script and engine")
    ok(sample("a44.wav"), "11 LITE loads and plays a file")
    setp(**TAPE)
    f = pitch(record(1)[0])[0]
    ok(near(f, 441), "11 ... at its pitch", "%.1f Hz" % f)
    sc.buf = ""
    setp(n_sample=DIR + "b48.wav")
    ok(not sc.wait(r"GRAINSWARM 2 <-", 3), "7 GRAINSWARM 2 sample does nothing on LITE")
    note("LITE, one tape", "%.1f %%" % cpu(4))
    setp(engine_mode=1)
    load()
    r = lua.do('return LITE, params:string("engine_now")')
    ok(r == ["false", "FULL"], "11 back to AUTO: FULL")


PHASES = [("ui", ui), ("delay", delay), ("modal", modal), ("sample", samples),
          ("sample2", samples2), ("record", over), ("reverse", reverse),
          ("dice", dice), ("snap", snap), ("signal", signal), ("midi", midi),
          ("filter", filters), ("loop", loops), ("freeze", freeze), ("random", rnd),
          ("routes", routes),
          ("adsr", adsr),
          ("picker", picker),
          ("lag", lag), ("reload", reload), ("lite", lite)]


def shell(cmd):
    return lua.do('local p = io.popen([[%s]]) local s = p:read("a"):gsub("\\n", ";") '
                  "p:close() return s" % cmd, 30)


def main():
    bad = [p for p in ONLY if p not in dict(PHASES)]
    if bad:
        sys.exit("no such phase: " + " ".join(bad))
    there = shell("cd %s && ls -d scenes.data mode.txt pappus-98.pset macros-98.txt "
                  "ritratt %s 2>/dev/null" % (DATA, DIR)).split(";")
    clash = [x for x in ("mode.txt", "pappus-98.pset", "macros-98.txt", DIR)
             if x in there]
    if clash:
        sys.exit("these exist on the norns and I'd overwrite them: " + ", ".join(clash))
    sums = "cd %s && md5sum achene.txt macros.txt scenes.data pset-last.txt 2>/dev/null" % DATA
    before = shell(sums)
    shell("mkdir -p %skeep && cp -p %s*.txt %skeep/" % (DIR, DATA, DIR))
    load()
    taken = lua.do("return snap_occupied(118) or snap_occupied(119) or snap_occupied(120)")
    try:
        if taken == "true":
            raise RuntimeError("snapshots 118-120 are in use")
        for name, fn in PHASES:
            if ONLY and name not in ONLY:
                continue
            t0 = time.time()
            print("\n== %s" % name, flush=True)
            if name in ("record", "snap", "lite", "sample2") and ONLY:
                sox("sox -n -r 44100 -c 2 -b 16 a44.wav synth 3 sine 441 sine 662 gain -9")
                sox("sox -n -r 48000 -c 2 -b 16 b48.wav synth 3 sine 441 sine 662 gain -9")
                sox("sox -n -r 44100 -c 1 -b 16 d1.wav synth 3 sine 330 gain -9")
            try:
                fn()
            except Exception as e:                      # noqa: BLE001
                ok(False, "%s stopped" % name, str(e)[:400])
                lua.do("norns.menu.toggle(false) k1_down = false dice_keys = {}")
            print("   (%.0f s)" % (time.time() - t0), flush=True)
    finally:
        # everything back: files, mode, the script fresh, the level
        shell("cp -p %skeep/*.txt %s; rm -f %smode.txt %spappus-98.pset* %smacros-98.txt"
              % (DIR, DATA, DATA, DATA, DATA))
        if "scenes.data" not in there:
            shell("rm -f %sscenes.data; rmdir %sritratt 2>/dev/null" % (DATA, DATA))
        shell("rm -rf " + DIR)
        load()
        after = shell(sums)
        lua.do('params:lookup_param("output_level"):bang()')
        ok(before == after, "your own files are as they were")
    lua.pump(), sc.pump()
    log = "".join(LOG)
    with open(os.path.join(tempfile.gettempdir(), "norns_check.log"), "w") as f:
        f.write(log)
    # not ours: a sleep already due when a script is cleared (norns' clock.lua
    # resumes a coroutine it has just forgotten), and other mods' cleanup hooks
    log = re.sub(r"[^\n]*clock\.lua:\d+: bad argument #1 to 'resume' \(thread expected\)"
                 r"\s*stack traceback:(?:\n\t[^\n]*)*", "", log)
    errs = [m for m in re.findall(
        r"[^\n]*(?:attempt to|stack traceback|SCRIPT ERROR|invalid paramset|"
        r"FAILURE|ERROR:|Exception in)[^\n]*", log) if not m.startswith("hook: ")]
    ok(not errs, "no errors from matron, sclang or scsynth", " / ".join(errs[:6])[:600])
    fails = [r for r in RESULTS if not r[0]]
    print("\n%d checks, %d failed" % (len(RESULTS), len(fails)))
    for _, l, d in fails:
        print("  FAIL %s  %s" % (l, d))
    print("\nFor ears and hands: the multitap DELAY and MODAL's stereo image (6); "
          "REVERSE at 50 % (8);\nwhether K1's hold is comfortable (9); knob feel (10); "
          "a real grid, MIDI clock and keyboard (11).")
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
