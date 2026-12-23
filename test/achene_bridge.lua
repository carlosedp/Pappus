-- pappus's half of the achene round trip (test/achene_sim.lua drives
-- the other half in achene's simulator). Reads MIDI as achene's simulator
-- logs it, one message per line ("BF 5 67": status in hex, then decimal),
-- hands each to pappus on achene's port, ticks achene's sender, and prints
-- every SysEx pappus sent as hex bytes, one message per line. A line
-- "SET id value" sets a param on the norns side instead, as a knob there
-- would. A line "BYE" stops the script (cleanup(), as norns does).
--
--   printf 'BF 100 127\n' | lua test/achene_bridge.lua

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
local SETTINGS = norns.state.data .. "achene.txt"
os.remove(SETTINGS)
os.remove(norns.state.data .. "macros.txt")   -- the first set of macros
dofile("pappus.lua")
init()

params:set("achene", 2)
local port = params:get("achene_dev")
local dev = mock.midi_port(port)
dev.sent = {}

local function flush()
  achene.tick()
  for _, m in ipairs(dev.sent) do
    local t = {}
    for i, b in ipairs(m) do t[i] = string.format("%02X", b) end
    print(table.concat(t, " "))
  end
  dev.sent = {}
end

for line in io.lines() do
  local id, v = line:match("^SET (%S+) (%S+)")
  if line == "BYE" then
    cleanup()   -- the script stopping, as norns does it
  elseif id then
    params:set(id, tonumber(v))
  else
    local st, a, b = line:match("^(%x%x) (%d+) (%d+)")
    if st then mock.midi_in(port, { tonumber(st, 16), tonumber(a), tonumber(b) }) end
  end
  flush()
end
os.remove(SETTINGS)
