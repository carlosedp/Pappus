#!/usr/bin/env python3
"""Drive pappus on a REAL norns over its REPLs and measure it.

Everything else in test/ runs on a desktop. This talks to a norns on the
network: it sets params through matron's REPL (websocket 5555, newline
terminated) and reads scsynth's avgCPU, the governor's level and its cuts
through sclang's (5556, code terminated by ESC). Xruns come from matron's
internal `_norns.audio_get_xrun_count()`, which returns AND resets the count
(the home screen's stats read it too, so keep the script's own screen up).

pappus must already be running on the norns. Needs `websocket-client`
(pip install websocket-client).

KEEP AN SSH SESSION OPEN while testing remotely. With logind's RemoveIPC on
and no linger for `we` (a stock norns), the last SSH logout deletes JACK's
shared memory, and the next service restart can't reconnect to JACK.

Usage:  python3 test/norns_bench.py HOST [phase ...]
phases: table restore crackle ratchet budget70 sample nodes (default: all)
  nodes: what each node of the graph costs on the device (patch D with
  fewer voices, governor off; each node paused alone, avgCPU before minus
  after). Extra args after "nodes" name the nodes to measure.
"""
import json
import re
import sys
import threading
import time

import websocket

HOST = sys.argv[1] if len(sys.argv) > 1 else "norns.local"
ONLY = sys.argv[2:]


class Repl:
    def __init__(self, port, esc):
        self.ws = websocket.create_connection(
            "ws://%s:%d/" % (HOST, port), subprotocols=["bus.sp.nanomsg.org"],
            timeout=10)
        self.ws.settimeout(0.05)
        self.esc = esc
        self.buf = ""

    def send(self, code):
        self.ws.send(code + ("\x1b" if self.esc else "\n"))

    def pump(self):
        try:
            while True:
                m = self.ws.recv()
                self.buf += m if isinstance(m, str) else m.decode(errors="replace")
        except (websocket.WebSocketTimeoutException, TimeoutError):
            pass

    def ask(self, code, tag, timeout=30):
        """Send code that prints `TAG payload`; return the payload."""
        self.buf = ""
        self.send(code)
        end = time.time() + timeout
        while time.time() < end:
            self.pump()
            m = re.search(re.escape(tag) + r" ([^\n]*)\n", self.buf)
            if m:
                return m.group(1)
        return None


lua = Repl(5555, False)
sc = Repl(5556, True)


def setp(**kv):
    lua.send("; ".join("params:set(%r, %s)" % (k, json.dumps(v))
                       for k, v in kv.items()))
    time.sleep(0.3)
    lua.pump()


def cpu():
    r = sc.ask('("PCPU " ++ Crone.server.avgCPU.round(0.1) ++ " "'
               ' ++ Crone.engine.level ++ " "'
               ' ++ Crone.engine.cut.asArray.sort.join(",")).postln;', "PCPU")
    if r is None:
        return None
    p = r.split()
    return float(p[0]), int(p[1]), (p[2] if len(p) > 2 else "")


def xruns():
    r = lua.ask('print("PXR " .. _norns.audio_get_xrun_count())', "PXR")
    return int(float(r)) if r else -1


def measure(label, settle=10, n=8):
    time.sleep(settle)
    xruns()  # reset the counter
    t0 = time.time()
    s = []
    for _ in range(n):
        c = cpu()
        if c:
            s.append(c)
        time.sleep(1)
    xr = xruns()
    cs = [c[0] for c in s]
    print("%-36s cpu avg %5.1f  min %5.1f  max %5.1f  gov %-7s cut [%s]  "
          "xruns %d in %.0fs"
          % (label, sum(cs) / len(cs), min(cs), max(cs),
             ",".join(map(str, sorted(set(c[1] for c in s)))),
             s[-1][2] if s else "", xr, time.time() - t0), flush=True)
    return s


def trace(label, secs):
    """Second-by-second cpu/level trace."""
    xruns()
    out = []
    t0 = time.time()
    while time.time() - t0 < secs:
        c = cpu()
        if c:
            out.append("%d:%.0f/L%d" % (time.time() - t0, c[0], c[1]))
        time.sleep(1)
    print("%-36s %s  xruns %d" % (label, " ".join(out), xruns()), flush=True)


def stall(label, setter, window=25):
    """Ping sclang and matron every 100 ms, on their own sockets, while
    `setter` runs; report the slowest reply on each."""
    worst = {}

    def pinger(name, port, esc, code, tag):
        r = Repl(port, esc)
        end = time.time() + window
        w = 0.0
        while time.time() < end:
            t = time.time()
            if r.ask(code, tag, timeout=window) is not None:
                w = max(w, time.time() - t)
            time.sleep(0.1)
        worst[name] = w

    th = [threading.Thread(target=pinger, args=(
              "sclang", 5556, True, '"PPING x".postln;', "PPING")),
          threading.Thread(target=pinger, args=(
              "matron", 5555, False, 'print("LPING x")', "LPING"))]
    for t in th:
        t.start()
    time.sleep(1)
    setter()
    for t in th:
        t.join()
    print("%-36s slowest reply: sclang %.1fs, matron %.1fs"
          % (label, worst["sclang"], worst["matron"]), flush=True)


FX0 = dict(p_wet=0, p_grain=0, s_wet=0, s_diffuse=0, r_verb=0, r_shimmer=0,
           drive=0, crush=0, loss=0, noise=0, k_wow=0)
C = dict(m_src=2, m_sos=0.8, m_voices=4, p_wet=0.5, s_wet=0.4, r_verb=0.3)
D = dict(m_src=2, n_src=2, m_sos=0.8, n_sos=0.8, m_voices=8, n_voices=8,
         m_swarm=0.5, n_swarm=0.5, p_wet=0.5, p_grain=0.5, s_wet=0.4,
         s_diffuse=0.5, drive=0.3, crush=0.3, loss=0.5, noise=0.3, k_wow=0.3,
         r_verb=0.3, r_shimmer=0.5)
# cpu_budget options: OFF 90 80 70 60; fps options: 25 20 15 10
BUDGET = {"OFF": 1, 90: 2, 80: 3, 70: 4, 60: 5}


def want(p):
    return not ONLY or p in ONLY


print("engine: LITE SLOW fps-option =",
      lua.ask('print("PENG " .. tostring(LITE) .. " " .. tostring(SLOW)'
              ' .. " " .. params:get("fps"))', "PENG"), flush=True)
setp(cpu_budget=BUDGET[80], fps=3, m_reverse=0, n_reverse=0)

if want("table"):
    setp(m_src=1, n_src=1, m_sos=0, n_sos=0, m_lock=1, n_lock=1, **FX0)
    measure("a idle, source OFF")
    setp(m_src=2)
    measure("b source STEREO, SOS 0")
    setp(**C)
    measure("c SOS .8, 4 voices, res/delay/verb")
    setp(**D)
    measure("d everything, budget 80", settle=20, n=10)
    setp(cpu_budget=BUDGET["OFF"])
    measure("e everything, budget OFF", settle=5, n=10)
    setp(cpu_budget=BUDGET[80])
    trace("budget 80 again (climb)", 15)

if want("restore"):
    setp(cpu_budget=BUDGET[80], **D)
    time.sleep(20)
    print("restore: start", cpu(), flush=True)
    setp(n_sos=0, n_src=1, loss=0, noise=0, m_voices=4, m_swarm=0)
    trace("lighter patch, budget 80", 40)

if want("ratchet"):
    # a steady heavy patch, nudged every few seconds by small changes that
    # don't change its real cost: the level should not creep. NOT the screen
    # rate: fps 25 really does raise scsynth's avgCPU on a Pi 3 (matron
    # competes for the cores), so toggling it changes the cost.
    setp(cpu_budget=BUDGET[80], fps=3, **D)
    time.sleep(20)
    print("ratchet: start", cpu(), flush=True)
    xruns()
    lv = []
    for i in range(12):
        setp(m_reverse=0.5 if i % 2 else 0, r_decay=0.6 if i % 2 else 0.5)
        for _ in range(5):
            c = cpu()
            if c:
                lv.append(c)
            time.sleep(1)
    print("ratchet: levels %s  cpu avg %.1f max %.1f  xruns %d in 60s"
          % ("".join(str(c[1]) for c in lv),
             sum(c[0] for c in lv) / len(lv), max(c[0] for c in lv),
             xruns()), flush=True)
    setp(m_reverse=0)

if want("crackle"):
    setp(cpu_budget=BUDGET[80], **D)
    time.sleep(20)
    for lab, kv in (("fps 15, reverse 0", dict(fps=3, m_reverse=0, n_reverse=0)),
                    ("fps 15, reverse .5", dict(fps=3, m_reverse=0.5, n_reverse=0.5)),
                    ("fps 25, reverse .5", dict(fps=1, m_reverse=0.5, n_reverse=0.5)),
                    ("fps 25, reverse 0", dict(fps=1, m_reverse=0, n_reverse=0))):
        setp(**kv)
        measure("crackle: " + lab, settle=8, n=30)
    setp(fps=3, m_reverse=0, n_reverse=0)

if want("budget70"):
    for b in (80, 70, 80, 70):
        setp(cpu_budget=BUDGET[b], **D)
        measure("budget %d, everything" % b, settle=20, n=60)

if want("sample"):
    setp(m_src=1, n_src=1, m_sos=0, n_sos=0, **FX0)
    time.sleep(3)
    stall("sample: 10.4 s 44.1k stereo", lambda: setp(
        m_sample="/home/we/dust/audio/tehn/drumev.wav"))
    stall("sample: 79 s 44.1k stereo (60 used)", lambda: setp(
        m_sample="/home/we/dust/audio/hermit_leaves.wav"))
    print("sample: BUFFR %s" % lua.ask('print("PBUF " .. params:get("m_buflen"))',
                                       "PBUF"), flush=True)

if want("nodes"):
    # Not overloaded: avgCPU stops meaning much near 100 %. String and modal
    # can't run together, so string is a second pass.
    keys = [a for a in ONLY if a != "nodes"]
    def nodecost(label, kv, skip):
        setp(cpu_budget=BUDGET["OFF"], **kv)
        time.sleep(15)
        names = sc.ask('("PNODES " ++ Crone.engine.slotAt(\\nodes).keys.asArray'
                       '.sort.join(",")).postln;', "PNODES").split(",")
        def avg(n=8):
            v = []
            for _ in range(n):
                c = cpu()
                if c:
                    v.append(c[0])
                time.sleep(1)
            return sum(v) / len(v)
        print("%s: all running %.1f" % (label, avg()), flush=True)
        rows = []
        for k in names:
            if (keys and k not in keys) or k in skip:
                continue
            # a node paused by the engine (not needed) costs nothing: skip it
            run = sc.ask('("PRUN " ++ Crone.engine.slotAt(\\nstate)[\\%s]).postln;' % k, "PRUN")
            if run and run.strip() not in ("on", "true", "nil"):
                continue
            # running and paused alternately, three times: avgCPU drifts
            bs, As = [], []
            for _ in range(3):
                bs.append(avg(4))
                sc.ask('Crone.engine.slotAt(\\nodes)[\\%s].run(false); "PDONE x".postln;' % k, "PDONE")
                time.sleep(1.5)
                As.append(avg(4))
                sc.ask('Crone.engine.slotAt(\\nodes)[\\%s].run(true); "PDONE x".postln;' % k, "PDONE")
                time.sleep(1.5)
            b, a = sum(bs) / 3, sum(As) / 3
            rows.append((b - a, k))
            print("  %-10s %5.1f  (%.1f -> %.1f)  [%s]" % (k, b - a, b, a, run), flush=True)
        print("%s, by cost:" % label, ", ".join("%s %.1f" % (k, c)
              for c, k in sorted(rows, reverse=True)), flush=True)
    # light enough to stay well under 100 % with everything running
    ND = dict(D, m_voices=3, n_voices=3, m_swarm=0.25, n_swarm=0.25)
    nodecost("nodes (modal)", dict(ND, p_model=1), [])
    nodecost("nodes (string)", dict(ND, p_model=2),
             [k for k in ("in", "sel1", "sel2", "cap1", "cap2", "voice1", "voice2",
                          "dwrite", "dtaps", "ddiff", "dmix", "cdry", "drive",
                          "crush", "colour", "loss", "losslite", "noise", "out",
                          "reverb", "shine", "final", "tilt1", "tilt2", "tape1", "tape2",
                          "rec1", "rec2")]
             + ["v%ds%d" % (w, i) for w in (1, 2) for i in range(8)])
    setp(cpu_budget=BUDGET[80])

# leave it quiet
setp(m_src=1, n_src=1, m_sos=0, n_sos=0, m_voices=1, n_voices=1, m_swarm=0,
     n_swarm=0, cpu_budget=BUDGET[80], fps=3, m_reverse=0, n_reverse=0, **FX0)
print("done", flush=True)
