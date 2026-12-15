-- The achene script (lib/achene/pappus.lua) against pappus itself, round
-- trip: achene's simulator runs the script, what it sends goes through
-- pappus in the norns mock (test/achene_bridge.lua), and what pappus sends
-- back is handed to the script. Needs an achene checkout; from it:
--
--   lua tools/sim/run.lua PAPPUS/lib/achene/pappus.lua \
--       firmware/third_party/iii/lua/lib.lua PAPPUS/test/achene_sim.lua [-v]
--
-- (test/achene_sim.sh does that.) Each step replays the whole session into a
-- fresh pappus, so the script ends up with what pappus would send by then.

local here = debug.getinfo(1, "S").source:match("^@(.*)/test/[^/]+$") or "."
local hist = {}

local function has(s) return screen():find(s, 1, true) ~= nil end

-- what the script sent goes to pappus; what pappus answers comes back
local function rt(extra)
  for m in (midi() .. " | "):gmatch("(.-) | ") do
    if m ~= "" then hist[#hist + 1] = m end
  end
  if extra then hist[#hist + 1] = extra end
  local tmp = os.tmpname()
  local f = assert(io.open(tmp, "w"))
  f:write(table.concat(hist, "\n"), "\n")
  f:close()
  local p = assert(io.popen("cd '" .. here .. "' && lua test/achene_bridge.lua < '" .. tmp .. "'"))
  local n = 0
  for line in p:lines() do
    local bytes = {}
    for h in line:gmatch("%x%x") do bytes[#bytes + 1] = tonumber(h, 16) end
    event_sysex(string.char(table.unpack(bytes)), "usb")
    n = n + 1
  end
  p:close()
  os.remove(tmp)
  tick(2)
  show()
  return n
end

-- the slot's value text, as drawn: line y, the cell at x
local function cell_text(x, y)
  for l in screen():gmatch("[^\n]+") do
    if tonumber(l:match("^%s*(%d+)|")) == y then
      return l:match("%[" .. x .. "%]([^%[]-)%s*%[") or l:match("%[" .. x .. "%]([^%[]-)%s*$")
    end
  end
end

-- before pappus answers
tick(2)
show()
check("waits for the norns", has("waiting for the norns"), screen())
snap("achene_waiting")
local m = midi()
check("says hello at start", m:find("BF 100 127", 1, true) ~= nil, m)
tick(100)
m = midi()
check("and again while nobody answers", m:find("BF 100 127", 1, true) ~= nil, m)
hist[#hist + 1] = "BF 100 127"

-- pappus answers with the page
check("pappus answered", rt() > 0)
check("the first page", has("SWARM 1 GRAIN") and has("1/"), screen())
snap("achene_page")
check("its labels", has("PITCH") and has("SIZE") and has("SWARM"), screen())
check("the status", has("%"), screen())
tick(150)
check("no more hellos once answered", not midi():find("BF 100", 1, true))

-- E5 turns PITCH
local before = cell_text(0, 20)
enc(5, 3)
m = midi()
check("E5 three right is CC 5 at 67", m == "BF 5 67", m)
hist[#hist + 1] = m
rt()
local after = cell_text(0, 20)
check("PITCH's value changes on the screen", before and after and before ~= after,
  tostring(before) .. " -> " .. tostring(after))
check("its label is lit while touched", screen():find("[1]~PITCH", 1, true) ~= nil, screen())

-- a fast spin is split, never past 127
enc(6, 100)
m = midi()
check("a spin of 100 is 63 + 37", m == "BF 6 127 | BF 6 101", m)
hist[#hist + 1] = "BF 6 127"
hist[#hist + 1] = "BF 6 101"

-- E1: the next page
enc(1, 1)
rt()
check("E1: SWARM 1 BUFFER", has("SWARM 1 BUFFER") and has("BUFFR"), screen())

-- K5: LOCK 1 lights amber
key(5)
rt()
check("K5 lights LOCK 1 amber", leds[5][1] > 200 and leds[5][3] == 0,
  table.concat(leds[5], ","))
key(5)
rt()
check("K5 again: dim", leds[5][1] < 40, table.concat(leds[5], ","))

-- K2: RESONATOR, its key lit
key(2)
rt()
check("K2: RESONATOR", has("RESONATOR") and has("FREQ"), screen())
check("K2 lit, K1 dim", leds[2][3] > 100 and leds[1][1] < 40)

-- E2: SOS in a popup
enc(2, 4)
rt()
check("E2 pops up SOS", has("SOS"), screen())
snap("achene_popup")
tick(60)
show()
check("and the popup goes", not has("SOS"), screen())

-- a change made on the norns shows up here
rt("SET p_wet 0.5")
local wet = cell_text(96, 44)
check("a norns-side change reaches the screen", wet == "0.50", tostring(wet))

-- other SysEx and USB's 3-byte pieces of ours are ignored
event_sysex("\xF0\x7D\x01\x02\xF7", "usb")
event_midi(0xF0, 0x7D, 0x50, "usb")
event_midi(0x41, 0x01, 0x02, "usb")
tick(2)
check("stray SysEx changes nothing", has("RESONATOR"), screen())
