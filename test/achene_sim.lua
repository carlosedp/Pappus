-- The achene script (achene/lib/pappus.lua) against pappus itself, round
-- trip: achene's simulator runs the script, what it sends goes through
-- pappus in the norns mock (test/achene_bridge.lua), and what pappus sends
-- back is handed to the script. Needs an achene checkout; from it:
--
--   lua tools/sim/run.lua PAPPUS/achene/lib/pappus.lua \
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
check("waits for pappus", has("waiting for pappus"), screen())
snap("achene_waiting")
local m = midi()
check("says hello at start", m:find("BF 100 127", 1, true) ~= nil, m)
tick(100)
m = midi()
check("and again while nobody answers", m:find("BF 100 127", 1, true) ~= nil, m)
hist[#hist + 1] = "BF 100 127"

-- pappus answers with the page
check("pappus answered", rt() > 0)
check("the first page", has("SWARM 1 BUFFER"), screen())
check("its labels", has("SOS") and has("BUFFR") and has("TILT"), screen())
check("K1-K4 named at the bottom", has("REC") and has("TAPE") and has("LOCK"), screen())
snap("achene_buffer")
key(6)
rt()
check("K6: SWARM 1 GRAIN", has("SWARM 1 GRAIN") and has("PITCH") and has("SPRAY"), screen())
snap("achene_page")
check("the status", has("%"), screen())
tick(150)
check("no more hellos once answered", not midi():find("BF 100", 1, true))

-- E5 turns PITCH
local before = cell_text(0, 18)
enc(5, 3)
m = midi()
check("E5 three right is CC 5 at 67", m == "BF 5 67", m)
hist[#hist + 1] = m
rt()
local after = cell_text(0, 18)
check("PITCH's value changes on the screen", before and after and before ~= after,
  tostring(before) .. " -> " .. tostring(after))
check("its label is lit while touched", screen():find("[1]~PITCH", 1, true) ~= nil, screen())

-- a fast spin is split, never past 127
enc(6, 100)
m = midi()
check("a spin of 100 is 63 + 37", m == "BF 6 127 | BF 6 101", m)
hist[#hist + 1] = "BF 6 127"
hist[#hist + 1] = "BF 6 101"

-- pushed and turned: the second value, its whole name in a popup
push(8, 1)
enc(8, 1)
push(8, 0)
rt()
check("push + E8: SPRAY MODE", has("SPRAY MODE") and has("RND MONO"), screen())
tick(60)

-- E1: the next page
enc(1, 1)
rt()
check("E1: SWARM 1 EUCLID", has("SWARM 1 EUCLID") and has("PHASE"), screen())

-- something to record, so the top line has more than one state to show
rt("SET m_src 2")
rt("SET n_src 5")
rt("SET mx_out -6")

-- K4: LOCK 1 lights amber, and a popup says so
key(4)
rt()
check("K4 pops up LOCK 1 ON", has("LOCK 1") and has("ON"), screen())
snap("achene_lock")
check("K4 lights LOCK 1 amber", leds[4][1] > 200 and leds[4][3] == 0,
  table.concat(leds[4], ","))
tick(60)
show()
check("its name is lit at the bottom", screen():find("[1]~LOCK", 1, true) or screen():find("~LOCK", 1, true), screen())
key(4)
rt()
check("K4 again: dim", leds[4][1] < 40, table.concat(leds[4], ","))

-- SHIFT: the bottom row changes while it's held
key(16, 1)
rt()
check("SHIFT: DICE and UNDO", has("DICE") and has("UNDO") and has("FREEZE"), screen())
tick(60)
show()
snap("achene_shift")
key(16, 0)
rt()
check("and back", has("LOCK") and not has("DICE"), screen())

-- K7: RESONATOR, its key lit
key(7)
rt()
check("K7: RESONATOR", has("RESONATOR") and has("FREQ"), screen())
check("K7 lit, K6 dim", leds[7][3] > 100 and leds[6][1] < 40)

-- E2: SOS in a popup
enc(2, 4)
rt()
check("E2 pops up SOS", has("SOS"), screen())
check("over the top line only: every cell still shows",
  has("FREQ") and has("DAMP") and has("POS") and has("WET"), screen())
snap("achene_popup")
tick(60)
show()
check("and the popup goes", not has("SOS"), screen())

-- a change made on the norns shows up here
rt("SET p_wet 0.5")
local wet = cell_text(96, 40)
check("a norns-side change reaches the screen", wet == "0.50", tostring(wet))

-- acceleration: fast turns go further, slow ones and fine ones don't.
-- WET (E12, a level) on the RESONATOR page.
enc_steady = false
tick(20)
midi()
for _ = 1, 3 do enc(12, 1) tick(10) end
m = midi()
check("accel: slow turns, a step a detent", m == "BF 12 65 | BF 12 65 | BF 12 65", m)
for _ = 1, 6 do enc(12, 1) tick(1) end
m = midi()
check("accel: fast turns send more than a detent", m:find("BF 12 6[6-9]") or m:find("BF 12 7%d"), m)
tick(20)
push(12, 1)
for _ = 1, 6 do enc(12, 1) tick(1) end
push(12, 0)
m = midi()
check("accel: not while turning fine (pushed)", m == "BF 32 127" .. string.rep(" | BF 12 65", 6) .. " | BF 32 0", m)
tick(20)
key(16, 1)
for _ = 1, 6 do enc(12, 1) tick(1) end
key(16, 0)
m = midi()
check("accel: not with SHIFT", not (m:find("BF 12 6[6-9]") or m:find("BF 12 7%d")), m)
tick(20)
for _ = 1, 6 do enc(10, 1) tick(1) end   -- E10: MODEL, a choice
m = midi()
check("accel: never on a choice", m == string.rep("BF 10 65", 6, " | "), m)
for _ = 1, 6 do enc(1, 1) tick(1) end
m = midi()
check("accel: never on E1 (pages)", m == string.rep("BF 1 65", 6, " | "), m)
enc_steady = true

-- other SysEx and USB's 3-byte pieces of ours are ignored
event_sysex("\xF0\x7D\x01\x02\xF7", "usb")
event_midi(0xF0, 0x7D, 0x50, "usb")
event_midi(0x41, 0x01, 0x02, "usb")
tick(2)
check("stray SysEx changes nothing", has("RESONATOR"), screen())

-- MOD MATRIX: a tap on K15
key(15)
rt()
check("K15 tapped: MOD MATRIX", has("MOD MATRIX") and has("+ ADD") and has("REMOVE"), screen())
-- E8 picks a destination for a new row, E6 the first LFO, E7 the amount
enc(6, -10)  -- the names column, wherever the cursor was
enc(8, 1)
enc(6, 1)
enc(7, 50)
enc(5, 1)    -- down to + ADD
enc(8, 9)    -- a second row
enc(6, 9)    -- ENV (from the names)
enc(7, -30)
enc(5, -1)
rt()
check("a row named for its destination", has("G1.PITCH"), screen())
check("no slots drawn on the grid page", not has("FREQ"), screen())
snap("achene_matrix")
-- K15 held and a knob turned on another page: modulated, that deep
enc(6, -8)   -- LFO 1
key(7)
rt()
key(15, 1)
enc(12, 20)   -- RESONATOR WET
rt()
check("MOD held says which source", has("MOD LFO 1"), screen())
check("and how deep", cell_text(96, 40) == "+20%", tostring(cell_text(96, 40)))
tick(60)
show()
snap("achene_map")
-- a depth is accelerated, on a choice (E10, MODEL) too
enc_steady = false
midi()
tick(20)
for _ = 1, 6 do enc(10, 1) tick(1) end
m = midi()
check("accel: a depth, even on a choice", m:find("BF 10 6[6-9]") or m:find("BF 10 7%d"), m)
enc_steady = true
key(15, 0)
rt()
check("let go: the values again", not has("MOD LFO 1") and has("RESONATOR"), screen())
snap("achene_marks")
key(15)
rt()
check("the route is on the grid", has("F.WET"), screen())
-- again: the source's own page, its destinations under their names
key(15)
rt()
check("the source's page", has("LFO 1") and has("MACH") and has("F.WET") and has("DEST D"), screen())
tick(60)
show()
snap("achene_source")
key(15)
rt()
-- SHIFT + push E8 removes the row under the cursor
key(16, 1)
push(8, 1)
push(8, 0)
key(16, 0)
enc(5, -5)
rt()
check("SHIFT + push E8 removes a row", has("G1.PITCH") and not has("F.WET"), screen())
key(7)
rt()

-- PERFORM: the macros; K10 held maps the one picked
key(10)
rt()
check("K10: PERFORM", has("PERFORM") and has("SIZE") and has("SPACE") and has("CLEAN"), screen())
enc(5, 15)
enc(11, -10)
tick(60)
rt()
check("a macro reads in percent", cell_text(0, 18) == "+30%", tostring(cell_text(0, 18)))
tick(60)
show()
snap("achene_perform")
key(10, 1)
enc(5, 1)
rt()
check("K10 + E5 picks SIZE to map", has("MAP") and has("SIZE"), screen())
key(8)
enc(7, 30)
rt()
check("K10 held on COLOUR: MAP SIZE", has("MAP SIZE") and not has("MOD MAP"), screen())
check("LOSS is mapped 30 %", cell_text(64, 18) == "+30%", tostring(cell_text(64, 18)))
tick(60)
show()
snap("achene_mapmacro")
key(10, 0)
rt()
check("let go: COLOUR's values", not has("MAP SIZE") and has("COLOUR"), screen())
key(7)
rt()

-- pappus gone quiet (norns off, unplugged, busy): its STATUS heartbeat comes
-- every second, so after 3.5 s without a word achene stops showing a page
-- it can no longer trust, and says so
rt()
check("a page while pappus talks", has("RESONATOR"), screen())
tick(200)   -- 4 s of nothing
check("says pappus isn't answering", has("not answering"), screen())
snap("achene_quiet")
-- ...keeps asking (hello every 2 s), and comes back by itself once pappus
-- answers
tick(100)
m = midi()
check("asks again while it's quiet", m:find("BF 100 127", 1, true) ~= nil, m)
rt()
check("back when pappus answers", has("RESONATOR"), screen())

-- pappus stopping says BYE: achene knows at once
rt("BYE")
check("says pappus stopped", has("pappus stopped"), screen())
snap("achene_bye")
