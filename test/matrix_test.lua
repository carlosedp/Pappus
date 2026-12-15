-- MOD MATRIX, the norns page (MX in pappus.lua).
--
--   * the page sits just before SIGNAL, and starts with only + ADD
--   * + ADD then E3 picks a destination; E3 on a crossing takes the
--     source's free slot and sets its amount; a third route on one source
--     says FULL and changes nothing
--   * every edit is a plain routing param (lfoN_dK / lfoN_aK / env_*)
--   * E3 on a name moves the whole row; long K2 removes a route, or on a
--     name the whole row
--   * long K3 arms LEARN; turning a cell on another page routes it there
--   * the page draws, with routes and with LEARN armed

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
dofile("pappus.lua")
init()

local fails = {}
local function check(cond, msg)
  if not cond then fails[#fails + 1] = msg end
end
local function long(k)
  key(k, 1); mock.advance_time(0.6); key(k, 0)
end
local function draw()
  mock.ops = {}; mock.recording = true; redraw(); mock.recording = false
  return #mock.ops
end

-- ------------------------------------------------------------- the page
local mp, sp
for i, p in ipairs(pappus.pages) do
  if p.kind == "matrix" then mp = i end
  if p.name == "SIGNAL" then sp = i end
end
check(mp ~= nil, "no MOD MATRIX page")
check(mp and sp and mp + 1 == sp, "MOD MATRIX is not just before SIGNAL")
goto_page_index(mp)
local rows = MX.rows()
check(#rows == 1 and rows[1] == 0, "a fresh patch has rows other than + ADD")
check(draw() > 0, "the empty page drew nothing")

-- -------------------------------------------------------- add a row
local pitch = MX.index_of("m_pitch")
check(pitch ~= nil, "G1 PITCH is not a destination")
enc(2, -20)                      -- the name column
check(MX.col == 0, "E2 did not reach the name column")
enc(3, pitch - 1)                -- from OFF up to PITCH
check(MX.pending == pitch, "E3 on + ADD did not pick PITCH (" .. tostring(MX.pending) .. ")")
check(MX.cursor() == pitch, "the cursor did not stay on the new row")
-- a pending row is not a route yet
check(params:get("lfo1_d1") == 1, "picking a row already routed something")

-- ------------------------------------------------- amounts, slots, FULL
enc(2, 1)                        -- LFO 1
enc(3, 5)
check(params:get("lfo1_d1") == pitch, "E3 on LFO 1 did not take its first slot")
check(params:get("lfo1_a1") > 0, "E3 on LFO 1 did not raise the amount")
check(MX.pending == nil, "the row is still pending after a route")
local a = params:get("lfo1_a1")
enc(3, -10)
check(params:get("lfo1_a1") < a, "E3 down did not lower the amount")
-- a second destination on LFO 1 takes slot 2, a third says FULL
local function add_row(di)
  enc(2, -20)
  MX.row = #MX.rows()            -- + ADD
  enc(3, di - 1)
  enc(2, 1)
end
local others = {}
for i = pitch + 1, MX.ndest() do others[#others + 1] = i end
add_row(others[1]); enc(3, 3)
check(params:get("lfo1_d2") == others[1], "LFO 1's second route did not take slot 2")
add_row(others[2])
local before = { params:get("lfo1_d1"), params:get("lfo1_d2") }
dice_flash = nil
enc(3, 3)
check(params:get("lfo1_d1") == before[1] and params:get("lfo1_d2") == before[2],
      "a third route on LFO 1 replaced one")
check(dice_flash and dice_flash.text == "L1 FULL", "a third route did not say L1 FULL")
-- ENV is column 9
enc(2, 20)
check(MX.col == 9, "the last column is not ENV")
enc(3, 4)
check(params:get("env_d1") == others[2], "E3 on ENV did not route it")
check(params:get("env_a1") > 0, "ENV's amount did not move")

-- ------------------------------------------------------- move a row
-- the row PITCH is on LFO 1 only; move it to the next destination up that
-- no one uses, and the route follows
MX.follow(pitch)
enc(2, -20)
local free = 2
local used = {}
for _, d in ipairs(MX.rows()) do used[d] = true end
while used[free] do free = free + 1 end
enc(3, free - pitch)
check(params:get("lfo1_d1") == free, "E3 on a name did not move its route ("
      .. tostring(params:get("lfo1_d1")) .. ")")
check(MX.cursor() == free, "the cursor did not follow the moved row")

-- ------------------------------------------------------------- remove
MX.follow(others[2])
enc(2, 1)                        -- LFO 1 has no route on this row
long(2)
check(params:get("env_d1") == others[2], "long K2 on an empty crossing removed ENV's route")
enc(2, 20)                       -- ENV
long(2)
check(params:get("env_d1") == 1 and params:get("env_a1") == 0,
      "long K2 on ENV's crossing did not remove it")
-- a row with routes from two sources goes whole from the name column
MX.follow(others[1])
enc(2, -20); enc(2, 2)           -- LFO 2
enc(3, 4)
check(params:get("lfo2_d1") == others[1], "LFO 2 did not join the row")
enc(2, -20)
long(2)
check(params:get("lfo1_d2") == 1 and params:get("lfo2_d1") == 1,
      "long K2 on a name did not remove the whole row")

-- -------------------------------------------------------------- LEARN
enc(2, -20); enc(2, 3)           -- LFO 3
long(3)
check(MX.learn == 3, "long K3 on LFO 3 did not arm LEARN")
check(draw() > 0, "the page did not draw with LEARN armed")
-- turn a cell on the RESONATOR page
local rp
for i, p in ipairs(pappus.pages) do if p.name == "RESONATOR" then rp = i end end
goto_page_index(rp)
local c = cell_at(pappus.pages[rp], current_cell() > 0 and current_cell() or 1)
local want = MX.index_of(c.mode or c.alt or c.id) or MX.index_of(c.id)
enc(3, 1)
if want then
  check(MX.learn == nil, "LEARN is still armed after a turn")
  check(params:get("lfo3_d1") == want, "LEARN did not route LFO 3 to " .. tostring(c.id))
  check(params:get("lfo3_a1") == 0.25, "a learned route did not start at 0.25")
else
  fails[#fails + 1] = "the RESONATOR page's first cell (" .. tostring(c.id) .. ") is not a destination"
end
-- arm, then disarm
goto_page_index(mp)
long(3)
check(MX.learn ~= nil, "long K3 did not arm LEARN again")
long(3)
check(MX.learn == nil, "a second long K3 did not cancel LEARN")

-- a full page draws, and the MODNI pages see the same params
check(draw() > 0, "the page with routes drew nothing")

if #fails > 0 then
  for _, f in ipairs(fails) do print("  FAIL " .. f) end
  print("MATRIX TEST FAILED (" .. #fails .. ")")
  os.exit(1)
end
print("MATRIX TEST OK")
