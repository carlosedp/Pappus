-- PERFORM's macros (lib/macros.lua) on the norns side: the params, what they
-- do to the engine, mapping with K3, and where they are kept.
--
-- Asserts:
--   * at 0 a macro changes nothing; off 0 it adds depth x value of a param's
--     range, to the engine, and the param and its knob stay
--   * a knob turned under a macro keeps the macro's offset, at once
--   * two macros and an LFO on one param add up; an LFO can move a macro
--   * LFO BYPASS leaves macros alone
--   * a button is in while held, switches (LOCK) included
--   * long K3 on PERFORM arms mapping, turning maps on any page, long K2
--     unmaps, long K3 ends it; a macro can't map a macro
--   * snapshots don't hold them, TEMP does
--   * mappings survive a reload, and go with a pset
--   * the page draws, empty, mapped and with more than fit

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
os.execute("mkdir -p " .. norns.state.data)
local FILE = norns.state.data .. "macros.txt"
os.remove(FILE)
dofile("pappus.lua")
init()

local fails = {}
local function check(cond, msg) if not cond then fails[#fails + 1] = msg end end
local function near(a, b, e) return a and math.abs(a - b) < (e or 1e-6) end
local MC = macros
local last = mock.calls.last
local function perform()
  for i, pg in ipairs(pappus.pages) do
    if pg.kind == "perform" then goto_page_index(i); return i end
  end
end
local function long(n) key(n, 1); mock.advance_time(0.6); key(n, 0) end
local function tick() mock.advance_time(0.1); mock.metros[2].event() end

-- every default maps something real
for i = 1, MC.N do check(#MC.map[i] > 0, "macro " .. i .. " has no default mapping") end

for i = 1, MC.N do MC.clear(i) end
params:set("r_verb", 0.2)
tick()
check(near(last["rverb"] and last["rverb"][1], 0.2), "VERB is not at its own setting")
MC.turn(1, "r_verb", 50)                       -- 50 %
check(near(last["rverb"][1], 0.2), "a macro at 0 changed VERB")
params:set("macro1", 1)
check(near(params:get("r_verb"), 0.2), "a macro moved the setting")
check(near(pval("r_verb"), 0.7) and near(last["rverb"][1], 0.7), "macro 1 full is not +50 % on VERB: "
      .. tostring(last["rverb"][1]))
params:set("macro1", -0.2)
check(near(pval("r_verb"), 0.1), "a macro does not go down")
params:set("macro1", 0.4)
-- the knob under it
params:set("r_verb", 0.3); tick()
check(near(last["rverb"][1], 0.5), "turning VERB lost the macro's offset: " .. last["rverb"][1])
-- two add up, bypass doesn't touch them
MC.turn(2, "r_verb", 20)
params:set("macro2", 1); tick()
check(near(pval("r_verb"), 0.7), "two macros do not add up")
params:set("mod_bypass", 2); tick()
check(near(pval("r_verb"), 0.7), "LFO BYPASS stopped the macros")
params:set("mod_bypass", 1)
params:set("macro1", 0); params:set("macro2", 0); tick()
check(near(last["rverb"][1], 0.3) and pval("r_verb") == params:get("r_verb"), "macros at 0 left VERB moved")

-- an LFO on a macro moves what the macro moves
params:set("lfo1_d1", MX.index_of("macro1")); params:set("lfo1_a1", 1)
local lo, hi = 1, 0
for _ = 1, 60 do
  tick()
  lo, hi = math.min(lo, pval("r_verb")), math.max(hi, pval("r_verb"))
end
check(hi - lo > 0.1, "an LFO on a macro does not move VERB: " .. lo .. " " .. hi)
params:set("lfo1_d1", 1); params:set("lfo1_a1", 0); tick()

-- a button
MC.turn(9, "m_lock", 100)
MC.press(9, 1)
check(pval("m_lock") == 2 and params:get("m_lock") == 1, "a button did not hold LOCK")
MC.press(9, 0)
check(pval("m_lock") == 1, "a button let go left LOCK in")

-- mapping on the norns
local pp = perform()
check(pp, "no PERFORM page")
redraw()
if #MC.map[current_cell()] > 0 then MC.clear(current_cell()) end
redraw()          -- with nothing mapped
long(3)
check(MC.armed == current_cell(), "long K3 did not arm the macro")
redraw()
check(MC.turn(3, "macro2", 5) == nil, "a macro mapped a macro")
local target
for i, pg in ipairs(pappus.pages) do if pg.kind == "delay" then target = i end end
goto_page_index(target)
local id = pappus.pages[target].cells[current_cell()].id
local v0 = params:get(id)
enc(2, 5)
check(near(MC.depth(MC.armed, id), 0.05), "E2 on another page did not map " .. id)
check(params:get(id) == v0, "mapping also turned it")
long(2)
check(MC.depth(MC.armed, id) == nil, "long K2 did not unmap")
enc(2, 5)
long(3)
check(MC.armed == nil and params:get(id) == v0, "long K3 did not end mapping")
enc(2, 1)
check(params:get(id) ~= v0, "E2 does not turn after mapping")

-- armed, everywhere the cursor can be: nothing breaks, and no cell with a
-- param of its own turns it
perform(); long(3)
for i, pg in ipairs(pappus.pages) do
  if pg.kind ~= "perform" and pg.kind ~= "matrix" and pg.kind ~= "ritratt" then
    goto_page_index(i)
    for _ = 1, 14 do enc(1, -1); if current_page() ~= i then goto_page_index(i) break end end
    for _ = 1, 14 do
      local before = {}
      for _, c in ipairs(pg.cells) do before[c.id] = params:get(c.id) end
      local ok, err = pcall(function() enc(2, 2); enc(3, 2); redraw(); long(2) end)
      check(ok, pg.name .. ": mapping raised " .. tostring(err))
      for id, v in pairs(before) do
        check(params:get(id) == v, pg.name .. ": mapping turned " .. id)
      end
      enc(1, 1)
      if current_page() ~= i then break end
    end
  end
end
if macros.armed then perform(); long(3) end
check(not macros.armed, "mapping did not end")
MC.clear(MC.sel)

-- the page, at its fullest
perform()
for _, d in ipairs({ "m_pitch", "n_pitch", "m_size", "n_size", "drive", "crush", "p_wet" }) do
  MC.turn(1, d, -10)
end
params:set("macro1", 0.5)
redraw()
params:set("macro1", 0)

-- TEMP has the knobs, snapshots don't
do
  local t = {}
  for _, i in ipairs(temp_ids()) do t[i] = true end
  check(t.macro1 and t.r_verb, "TEMP does not have the macros")
  local n = 0
  for _, snap in pairs(scene_table()) do
    for k in pairs(type(snap) == "table" and snap or {}) do
      if tostring(k):find("^macro") then n = n + 1 end
    end
  end
  check(n == 0, "a snapshot holds a macro")
end

-- kept
params:set("macro3_name", "MINE\n too long a name")
check(MC.names[3] == "MINE too", "the name is '" .. MC.names[3] .. "'")
MC.turn(3, "drive", -40)
params.action_write("x.pset", "x", "07")
MC.clear(3)
MC.turn(3, "crush", 20)
cleanup()
mock.install("lib/Engine_Pappus.sc")
dofile("pappus.lua")
init()
MC = macros
check(MC.label(3) == "MINE too" and near(MC.depth(3, "crush"), 0.2) and not MC.depth(3, "drive"),
      "the mappings did not survive a reload")
params.action_read("x.pset", false, "07")
check(near(MC.depth(3, "drive"), -0.4) and not MC.depth(3, "crush"), "a pset did not bring its mappings")
params.action_read("y.pset", false, "08")
check(near(MC.depth(3, "drive"), -0.4), "a pset without mappings cleared them")
params.action_delete("x.pset", "x", "07")
check(not io.open(MC.path(7), "r"), "a deleted pset left its mappings")
cleanup()
os.remove(FILE)

if #fails > 0 then
  for _, f in ipairs(fails) do print("  FAIL " .. f) end
  print("MACRO TEST FAILED (" .. #fails .. ")")
  os.exit(1)
end
print("MACRO TEST OK")
