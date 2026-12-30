#!/usr/bin/env python3
"""The manual's norns screens, saved by a real norns.

It runs pappus through test/norns_check.py's connection: the DAC is muted, a
patch is set up for each page, norns writes its screen to a PNG, and the PNGs
come back 4x into docs/manual/images/screens/. IT RELOADS PAPPUS, so an unsaved
patch is lost. PSETs, snapshots, macros and settings are left as they were.

Needs websocket-client and Pillow.

Usage:  python3 docs/manual/tools/norns_shots.py HOST [name ...]
"""
import io
import os
import sys
import time
import urllib.request

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "images", "screens")
WANT = sys.argv[2:]
sys.argv = sys.argv[:2]                  # norns_check reads its own from here
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "test"))
import norns_check as nc                 # noqa: E402

lua, setp = nc.lua, nc.setp
# eight plucks, made on the norns: a waveform with something to see
PLUCKS = " ".join('"|sox -n -r 48000 -c 2 -p synth %s pluck %s fade 0 %s %s"' % (d, n, d, d * 0.8)
                  for d, n in ((1.4, "C3"), (0.6, "G3"), (1.0, "E4"), (0.5, "C4"),
                               (1.5, "A2"), (0.5, "E3"), (1.2, "B3"), (1.3, "G2")))


def shot(name, wait=1.2):
    """What the norns shows now, as docs/manual/images/screens/NAME.png."""
    if WANT and name not in WANT:
        return
    time.sleep(wait)
    lua.do('redraw() _norns.screen_export_png("%sshot.png")' % nc.DIR)
    time.sleep(0.25)
    with urllib.request.urlopen(nc.WEB + "shot.png", timeout=20) as r:
        im = Image.open(io.BytesIO(r.read())).convert("RGBA")
    black = Image.new("RGBA", im.size, (0, 0, 0, 255))
    grey = Image.alpha_composite(black, im).convert("L")
    # the OLED's dim levels are easier to see than a printed page's: lift them
    grey = grey.point([round(255 * (v / 255) ** 0.72) for v in range(256)])
    big = grey.resize((im.width * 4, im.height * 4), Image.NEAREST)
    big.save(os.path.join(OUT, name + ".png"), optimize=True)
    print("  " + name, flush=True)


def go(kind, sw=None, sel=None):
    lua.do('CHK_go("%s", %s)' % (kind, sw or "nil"))
    if sel is not None:
        lua.do("CHK_sel(%d)" % sel)


def lfo(n):
    lua.do('for i, p in ipairs(CHK_up(redraw, "PAGES")) do '
           "if p.lfo == %d then goto_page_index(i) end end CHK_sel(5)" % n)


def route(src, k, dest, amount):
    lua.do('local s = MX.slots(%d)[%d] params:set(s[1], MX.index_of("%s")) '
           "params:set(s[2], %s)" % (src, k, dest, amount))


def shots():
    # nothing recorded yet: the hints
    go("grain", 1, 0)
    shot("norns-start")

    nc.sox('sox %s a.wav gain -n -3' % PLUCKS.replace('"', '\\"'))
    setp(**dict(nc.QUIET, m_lock=1, n_lock=1))
    nc.sample("a.wav", 1), nc.sample("a.wav", 2)
    setp(m_voices=5, m_vspread=0.5, m_spray=0.35, m_size=0.4, m_scale=5,
         m_scan=0.5, n_voices=3, n_spray=0.2, m_euclid=0)
    go("grain", 1, 0)
    shot("norns-file")
    # the same sound, held by SOS: without FILE's own hint over it, or LOCK's
    setp(m_sos=1, n_sos=1)
    setp(m_src=2, n_src=2)
    go("grain", 1, 4)
    shot("norns-grain", 2)
    go("grain2", 1, 4)
    shot("norns-buffer")
    setp(m_euclid=0.5, m_elen=8, m_strum=0.3)
    go("grain2", 1, 5)
    shot("norns-euclid")
    setp(m_euclid=0, m_rpitch=7, m_rsize=0.5, m_rtime=0.4, m_rlevel=0.5)
    go("grain3", 1, 1)
    shot("norns-random")
    setp(m_rpitch=0, m_rsize=0, m_rtime=0, m_rlevel=0, m_play=2, m_speed=1)
    go("grain", 1, 1)
    shot("norns-tape")
    lua.do("CHK_sel(0) k1_down = true")
    shot("norns-loop")
    lua.do("k1_down = false")
    setp(m_play=1)

    lua.do("goto_page_index(1) CHK_sel(1) key(1, 1) enc(1, 3)")
    shot("norns-picker", 0.4)
    lua.do("key(2, 1) key(2, 0) key(1, 0)")

    setp(p_wet=0.7, p_damp=0.6, p_structure=0.2, p_model=2)
    go("spettru", None, 1)
    shot("norns-resonator", 2)
    setp(p_wet=0, f_wet=1, f_res=0.55, f_freq=900, f_spread=0.35)
    go("filter", None, 1)
    shot("norns-filter")
    setp(f_wet=0, f_spread=0, f_res=0.2, f_freq=800, s_wet=0.5,
         s_feedback=0.55, s_spread=0.8, s_euclid=0.45)
    go("delay", None, 1)
    shot("norns-delay")
    setp(s_wet=0, drive=0.45, crush=0.25, k_wow=0.3, noise=0.2)
    go("shader", None, 1)
    shot("norns-colour", 2)
    setp(drive=0, crush=0, k_wow=0, noise=0, r_verb=0.7, r_decay=0.55, r_shimmer=0.4)
    go("space", None, 2)
    shot("norns-space", 2)
    setp(mx_dj=-0.4)
    go("space", None, 4)
    shot("norns-dj")
    setp(mx_dj=0, r_shimmer=0, r_verb=0.3)

    setp(lfo1_shape=3, lfo1_rate=42, lfo2_shape=1, lfo2_rate=56, lfo2_machine=0.6)
    route(1, 1, "m_spray", 0.8), route(1, 2, "f_freq", 0.6)
    route(2, 1, "m_pitch", 0.5), route(9, 1, "r_verb", -0.6)
    route(2, 2, "drive", 0.4), route(3, 1, "s_feedback", 0.4)
    go("grain", 1, 4)
    shot("norns-modulated", 2)
    lfo(1)
    shot("norns-lfo", 2)
    lfo(2)
    shot("norns-lfo-step", 4)
    go("envmod", None, 1)
    shot("norns-env", 3)
    setp(adsr_atk=0.06, adsr_dec=0.4, adsr_sus=0.55, adsr_rel=1.2)
    route(10, 1, "f_freq", 0.7), route(10, 2, "m_spray", 0.5)
    go("adsrmod", None, 1)
    lua.do('ADSR.press("shot")')
    shot("norns-adsr", 1)
    lua.do('ADSR.lift("shot")')
    go("matrix")
    lua.do("enc(2, -20) enc(1, -20) enc(2, 1)")
    shot("norns-matrix")
    setp(s_in1=0.3, o_in2=0.4)
    lua.do("params:set('clock_tempo', 96)")
    go("hallat", None, 1)
    shot("norns-signal", 2)
    setp(s_in1=0, o_in2=0)
    go("perform", None, 1)
    lua.do("enc(1, -20) params:set('macro1', 0.6) params:set('macro4', 0.4)")
    shot("norns-perform")
    lua.do("for i = 1, 8 do params:set('macro' .. i, 0) end")
    go("ritratt")
    shot("norns-snapshots")
    lua.do('k1_down = true params:set("snap_launch", 3)')
    shot("norns-snapshots-k1", 0.3)
    lua.do('k1_down = false params:set("snap_launch", 1)')
    setp(m_voices=8, m_rate=6)
    go("pappus")
    shot("norns-pappus", 12)


nc.PHASES = [("shots", shots)]
nc.main()
