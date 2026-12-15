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
check(cell_at(pg, 8).id == "m_play", "TAPE page cell 8 is not PLAY")
params:set("m_play", 1)
check(cell_at(pg, 1).id == "m_pitch", "GRAINS page cell 1 is not PITCH")
-- E3 on the waveform (cell zero) switches PLAY
for _ = 1, 10 do enc(2, -1) end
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
check((VS[1].tpos or 0) > 0.05, "the tape playhead did not move")
redraw()

if #fails > 0 then
  for _, f in ipairs(fails) do print("  FAIL " .. f) end
  print("TAPE TEST FAILED (" .. #fails .. ")")
  os.exit(1)
end
print("TAPE TEST OK")
