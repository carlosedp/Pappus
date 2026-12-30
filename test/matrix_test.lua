-- MOD MATRIX, the norns page (MX in pappus.lua).
--
--   * the page sits just before SIGNAL, and starts with only + ADD
--   * + ADD then E3 picks a destination; E3 on a crossing takes the
--     source's free slot and sets its amount; a third route on one source
--     says FULL and changes nothing
--   * every edit is a plain routing param (lfoN_dK / lfoN_aK / env_*)
--   * new rows go to the bottom, in the order added; browsing skips the
--     destinations that are rows already (it never lands on or takes over
--     one); several rows can wait for a route; E1 onto + ADD goes to its
--     name column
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
check(MX.cursor() == pitch, "E3 on + ADD did not pick PITCH (" .. tostring(MX.cursor()) .. ")")
-- a pending row is not a route yet
check(params:get("lfo1_d1") == 1, "picking a row already routed something")

-- a negative amount pulls the other way: ENV at -0.8 takes WET down (it used
-- to push it up as +0.8 does, the sign lost in the cube)
do
  params:set("p_wet", 0.5)
  params:set("env_d1", MX.index_of("p_wet"))
  local function at(a)
    params:set("env_a1", a)
    for _ = 1, 3 do
      mock.polls.amp_out_l.callback(1)
      mock.advance_time(0.1); mock.metros[2].event()
    end
    return pval("p_wet")
  end
  check(at(0.8) > 0.5, "a positive amount did not raise WET")
  check(at(-0.8) < 0.5, "a negative amount did not lower WET")
  params:set("env_a1", 0); params:set("env_d1", 1); params:set("p_wet", 0)
end

-- ------------------------------------------------- amounts, slots, FULL
enc(2, 1)                        -- LFO 1
enc(3, 5)
check(params:get("lfo1_d1") == pitch, "E3 on LFO 1 did not take its first slot")
check(params:get("lfo1_a1") > 0, "E3 on LFO 1 did not raise the amount")
check(MX.keep[pitch] == nil, "the row is still waiting after a route")
local a = params:get("lfo1_a1")
enc(3, -10)
check(params:get("lfo1_a1") < a, "E3 down did not lower the amount")
-- a second destination on LFO 1 takes slot 2, a third says FULL
-- a new row: E1 down to + ADD (which goes to the names), E3 one step;
-- returns where it landed, with the cursor on LFO 1
local function add_row()
  enc(1, 50)
  check(MX.col == 0, "E1 onto + ADD did not go to the name column")
  enc(3, 1)
  local di = MX.cursor()
  local rows = MX.rows()
  check(rows[#rows - 1] == di, "a new row did not go to the bottom")
  enc(2, 1)
  return di
end
local others = {}
others[1] = add_row()
check(others[1] ~= pitch, "browsing landed on the PITCH row")
enc(3, 3)
check(params:get("lfo1_d2") == others[1], "LFO 1's second route did not take slot 2")
-- the third and the fourth, and each really moves its own
local extra = { add_row() }
enc(3, 3)
extra[2] = add_row()
enc(3, 3)
check(params:get("lfo1_d3") == extra[1] and params:get("lfo1_d4") == extra[2],
      "LFO 1's third and fourth routes did not take slots 3 and 4")
do
  params:set("lfo1_a4", 1)
  local id, lo, hi = nil, 1, 0
  for _, pg in ipairs(pappus.pages) do
    for _, c in ipairs(pg.cells) do
      for _, cid in pairs({ c.id, c.alt, c.mode }) do if MX.index_of(cid) == extra[2] then id = cid end end
    end
  end
  assert(id, "no param for destination " .. extra[2])
  for _ = 1, 400 do
    mock.advance_time(1 / 60); mock.metros[2].event()
    local at = mod_pos(id)
    lo, hi = math.min(lo, at), math.max(hi, at)
  end
  check(hi - lo > 0.3, "the fourth route does not move " .. id)
end
others[2] = add_row()
local before = {}
for k = 1, 4 do before[k] = params:get("lfo1_d" .. k) end
dice_flash = nil
enc(3, 3)
for k = 1, 4 do
  check(params:get("lfo1_d" .. k) == before[k], "a fifth route on LFO 1 replaced one")
end
check(dice_flash and dice_flash.text == "L1 FULL", "a fifth route did not say L1 FULL")
for k = 3, 4 do params:set("lfo1_a" .. k, 0); params:set("lfo1_d" .. k, 1) end
MX.follow(others[2])
-- ENV is column 9
enc(2, 20)
check(MX.col == 10 and MX.info():match("^ADSR"), "the last column is not ADSR")
enc(2, -1)
enc(3, 4)
check(params:get("env_d1") == others[2], "E3 on ENV did not route it")
check(params:get("env_a1") > 0, "ENV's amount did not move")

-- ------------------------------------------------------- move a row
-- the row PITCH is on LFO 1 only; move it to the next destination up that
-- no one uses, and the route follows
MX.follow(pitch)
enc(2, -20)
local order = MX.rows()
enc(3, 1)
local free = MX.cursor()
check(free ~= others[1] and free ~= others[2], "moving a row landed on another row")
check(MX.rows()[1] == free and #MX.rows() == #order, "a moved row lost its place")
check(params:get("lfo1_d1") == free, "E3 on a name did not move its route ("
      .. tostring(params:get("lfo1_d1")) .. ")")
check(MX.cursor() == free, "the cursor did not follow the moved row")

-- ------------------------------------------------------------- remove
MX.follow(others[2])
enc(2, 1)                        -- LFO 1 has no route on this row
long(2)
check(params:get("env_d1") == others[2], "long K2 on an empty crossing removed ENV's route")
enc(2, 20); enc(2, -1)           -- ENV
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

-- --------------------------------------------- browsing past other rows
-- two new rows waiting at once, and browsing one through the other's
-- destination leaves that row alone
do
  local a1 = add_row()
  local a2 = add_row()
  local rows = MX.rows()
  check(rows[#rows - 2] == a1 and rows[#rows - 1] == a2,
        "two rows waiting for a route: one was lost")
  enc(2, -20)
  enc(3, -1)                     -- a2 back over a1
  check(MX.cursor() ~= a1, "browsing landed on another row")
  local still = false
  for _, r in ipairs(MX.rows()) do if r == a1 then still = true end end
  check(still, "browsing over a row removed it")
  -- clean up: both, from their names
  long(2)
  MX.follow(a1); long(2)
end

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
  check(params:get("lfo3_a1") == MX.LEARN_AMT, "a learned route did not start at MX.LEARN_AMT")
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

-- a destination's number is what psets and snapshots hold: these never move,
-- whatever the pages look like
for i, id in pairs({ [2] = "m_pitch",
  [3] = "m_scale",
  [4] = "m_rate",
  [7] = "m_contour",
  [11] = "m_spray",
  [19] = "m_win_end",
  [27] = "n_rate",
  [35] = "n_sos",
  [43] = "n_vspread",
  [51] = "p_structure",
  [59] = "s_in1",
  [67] = "s_feedback",
  [75] = "crush",
  [83] = "k_wow",
  [91] = "mx_limit",
  [99] = "m_speed",
  [108] = "macro8" }) do
  check(MX.index_of(id) == i, id .. " is destination " .. tostring(MX.index_of(id)) .. ", not " .. i)
end
-- and every control on the modules' pages is in the list
for _, pg in ipairs(pappus.pages) do
  if ({ grain = 1, grain2 = 1, grain3 = 1, spettru = 1, filter = 1, delay = 1, shader = 1, space = 1, hallat = 1 })[pg.kind] then
    for _, c in ipairs(pg.cells) do
      check(MX.index_of(c.id), c.id .. " can't be modulated: add it to the END of MOD_LIST")
    end
  end
end

if #fails > 0 then
  for _, f in ipairs(fails) do print("  FAIL " .. f) end
  print("MATRIX TEST FAILED (" .. #fails .. ")")
  os.exit(1)
end
print("MATRIX TEST OK")
