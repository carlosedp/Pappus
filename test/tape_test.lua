-- TAPE, the script side (the sound is test/tape_test.py's).
--
--   * PLAY and SPEED reach the engine; the defaults leave the grains alone
--   * SYNC sets the speed from the tempo and the loop's length, keeps
--     SPEED's direction, and follows a tempo or window change
--   * SPEED is a modulation destination
--   * PLAY = TAPE swaps the first GRAINSWARM page's cells for the tape's,
--     and back; E3 on the waveform switches PLAY
--   * no grain dots on TAPE, and the playhead moves

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
dofile("pappus.lua")
init()

local fails = {}
local function check(cond, msg)
  if not cond then fails[#fails + 1] = msg end
end
local function near(a, b, tol) return a and b and math.abs(a - b) <= (tol or 1e-6) end
local function last(cmd) return (mock.calls.last[cmd] or {})[1] end
local function frame()
  mock.advance_time(1 / 25)
  mock.metros[1].event()
end

-- ------------------------------------------------------------- defaults
check(params:get("m_play") == 1, "PLAY is not GRAINS by default")
check(params:get("m_speed") == 1, "SPEED is not 1x by default")
frame()
check(near(last("mspeed"), 1), "the engine was not sent 1x")

-- ------------------------------------------------------------ PLAY, SPEED
params:set("m_play", 2)
check(last("mplay") == 2, "PLAY = TAPE did not reach the engine")
params:set("m_speed", -1.5)
frame()
check(near(last("mspeed"), -1.5), "SPEED -1.5 was sent as " .. tostring(last("mspeed")))

-- ------------------------------------------------------------------ SYNC
-- 120 BPM, 1 bar = 2 s. An 8 s loop over the whole window must play 4x
-- faster than its length - clamped at the engine's 4x - and a 4 s loop at 2x.
params:set("clock_tempo", 120)
params:set("m_buflen", 4)
params:set("m_win_start", 0)
params:set("m_win_end", 1)
params:set("m_tsync", 4)   -- 1 BAR
frame()
check(near(last("mspeed"), -(3.99 / 2), 1e-3),
      "1 BAR of a 4 s loop at 120 BPM: speed " .. tostring(last("mspeed")))
params:set("m_speed", 0.3)   -- only the direction counts now
frame()
check(near(last("mspeed"), 3.99 / 2, 1e-3), "SYNC did not take SPEED's direction")
params:set("clock_tempo", 60)
frame()
check(near(last("mspeed"), 3.99 / 4, 1e-3), "SYNC did not follow the tempo")
params:set("m_win_end", 0.5)
frame()
check(near(last("mspeed"), 1.99 / 4, 1e-3), "SYNC did not follow the window")
params:set("m_tsync", 1)
frame()
check(near(last("mspeed"), 0.3), "FREE did not give SPEED back")

-- PITCH transposes SPEED in semitones, in FREE and in SYNC
params:set("m_tpitch", 12)
frame()
check(near(last("mspeed"), 0.6), "PITCH +12 did not double SPEED")
params:set("m_tsync", 4)
frame()
check(near(last("mspeed"), (1.99 / 4) * 2, 1e-3), "PITCH +12 did not double SYNC's speed")
-- XFADE reaches the engine, and SYNC allows for it
params:set("m_txfade", 0.2)
frame()
check(near(last("mxfade"), 0.2), "XFADE did not reach the engine")
check(near(last("mspeed"), (1.8 / 4) * 2, 1e-3), "SYNC did not allow for XFADE")
params:set("m_tpitch", 0)
params:set("m_txfade", 0.01)
params:set("m_tsync", 1)

-- --------------------------------------------------------- LFO on SPEED
do
  local found
  for i, name in ipairs(params:lookup_param("env_d1").options or {}) do
    if name == "G1.SPEED" then found = i end
  end
  check(found ~= nil, "SPEED is not a modulation destination")
end

-- ------------------------------------------------------------ the pages
local pg
for i, p in ipairs(pappus.pages) do
  if p.kind == "grain" and p.sw == 1 then pg = p; goto_page_index(i) break end
end
check(cell_at(pg, 1).id == "m_speed", "TAPE page cell 1 is not SPEED")
check(cell_at(pg, 2).id == "m_tpitch", "TAPE page cell 2 is not PITCH")
check(cell_at(pg, 8).id == "m_play", "TAPE page cell 8 is not MODE")
do
  local ids = {}
  for i = 1, 8 do ids[cell_at(pg, i).id] = true end
  check(not ids.m_buflen, "BUFFR is on the TAPE page (it is on page 2)")
end
params:set("m_play", 1)
check(cell_at(pg, 1).id == "m_pitch", "GRAINS page cell 1 is not PITCH")
-- E3 on the waveform (cell zero) switches PLAY
for _ = 1, 10 do enc(1, -1) end
check(current_cell() == 0, "could not select the waveform")
enc(3, 1)
check(params:get("m_play") == 2, "E3 on the waveform did not switch to TAPE")
check(params:get("m_src") == 1, "E3 on the waveform also moved SOURCE")

-- ---------------------------------------------------------- the picture
params:set("m_lock", 2)
VS[1].marks = {}
VS[1].tpos = 0
params:set("m_speed", 1)
for _ = 1, 25 do frame() end
check(#VS[1].marks == 0, "grain dots drawn on TAPE")
-- one playhead: the grains' scan position is not drawn on TAPE. Over a
-- flat trace, locked (no write head), a tall line is a playhead.
do
  params:set("m_win_start", 0); params:set("m_win_end", 1)
  for i = 1, 128 do VS[1].wave[i] = 0 end
  VS[1].spos, VS[1].tpos = 0.9, 0.3
  mock.ops = {}; mock.recording = true; redraw(); mock.recording = false
  local tall, mx, my = {}, nil, nil
  for _, o in ipairs(mock.ops) do
    if o.op == "move" then mx, my = o.args[1], o.args[2]
    elseif o.op == "line" and mx and o.args[1] == mx and math.abs(o.args[2] - my) > 10 then
      tall[math.floor(mx)] = true
    end
  end
  check(not tall[math.floor(0.9 * 128)], "the grains' playhead is drawn on TAPE")
  check(tall[math.floor(0.3 * 128)], "the tape's playhead is not drawn")
end
check((VS[1].tpos or 0) > 0.05, "the tape playhead did not move")
redraw()

if #fails > 0 then
  for _, f in ipairs(fails) do print("  FAIL " .. f) end
  print("TAPE TEST FAILED (" .. #fails .. ")")
  os.exit(1)
end
print("TAPE TEST OK")
