-- NORNS' INPUT MONITOR: muted while pappus runs (the engine passes the dry
-- signal itself), and back at the OWNER'S level afterwards - not at 0 dB,
-- which would open the input for somebody who keeps it down.

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
norns.state.mix.monitor = -20
dofile("pappus.lua")
init()

local fails = {}
local function check(cond, msg)
  if not cond then fails[#fails + 1] = msg end
end
local function near(a, b) return a and math.abs(a - b) < 1e-9 end

check(mock.calls.monitor == 0, "the monitor is not muted while running")
params:set("monitor", 2)
check(near(mock.calls.monitor, 0.1), "monitor on: " .. tostring(mock.calls.monitor) .. ", not -20 dB")
params:set("monitor", 1)
check(mock.calls.monitor == 0, "monitor off did not mute it")
cleanup()
check(near(mock.calls.monitor, 0.1), "after cleanup: " .. tostring(mock.calls.monitor) .. ", not -20 dB")
norns.state.mix.monitor = -math.huge
cleanup()
check(mock.calls.monitor == 0, "a monitor kept shut was opened by cleanup")
check(norns.state.mix.monitor == -math.huge, "the saved mix was written")

if #fails > 0 then
  for _, f in ipairs(fails) do print("  FAIL " .. f) end
  print(string.format("MONITOR TEST FAILED (%d)", #fails))
  os.exit(1)
end
print("MONITOR TEST OK")
