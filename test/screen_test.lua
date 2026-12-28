-- What the norns screen says beyond the pictures, read back from the draw
-- calls.
--
-- Asserts:
--   * every page draws, on every cell
--   * a cell moved by something else says its value for a second, then its
--     name again; the selected one, and a page just turned to, do not
--   * many cells moved at once (a snapshot) don't
--   * a modulation slot in use is named for its destination
--   * the waveform's hint is on a black plate, clear of the LOCKED tag
--   * swarm_state: no input, recording, held, a file
--   * PERFORM's buttons: E1 reaches them, E2 holds one in and lets it go,
--     K3 maps one; dice leaves them alone
--   * a control has one name on the norns and achene, and one place on the
--     pages that go together
--   * SNAPSHOTS marks the slot last saved or loaded

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
os.execute("mkdir -p " .. norns.state.data)
os.remove(norns.state.data .. "macros.txt")
dofile("pappus.lua")
-- norns passes the keys on as soon as the file is read, seconds before init
for what, f in pairs({ key = function() key(3, 1); key(3, 0) end, enc = function() enc(1, 1); enc(2, 1) end }) do
  local ok, err = pcall(f)
  if not ok then print("SCREEN TEST FAILED: " .. what .. " before init: " .. tostring(err)); os.exit(1) end
end
init()

local fails = {}
local function check(c, m) if not c then fails[#fails + 1] = m end end
local function page_of(kind, sw)
  for i, pg in ipairs(pappus.pages) do
    if pg.kind == kind and (not sw or pg.sw == sw) then return i, pg end
  end
end
-- let the page wipe finish, then the texts of one frame, in order
local ops
local function frame()
  mock.advance_time(0.04)
  mock.ops = {}; mock.recording = true; redraw(); mock.recording = false
  ops = mock.ops
  local t = {}
  for _, o in ipairs(ops) do
    if o.op == "text" or o.op == "text_right" then t[#t + 1] = tostring(o.args[1]) end
  end
  return "|" .. table.concat(t, "|") .. "|"
end
local function goto_kind(kind, sw)
  local i, pg = page_of(kind, sw)
  goto_page_index(i)
  mock.advance_time(1); frame(); mock.advance_time(1.5)
  return pg
end
local function has(t, s) return t:find(s, 1, true) ~= nil end

for i, pg in ipairs(pappus.pages) do
  goto_page_index(i)
  for _ = 1, 14 do
    local ok, err = pcall(frame)
    check(ok, pg.name .. ": " .. tostring(err))
    enc(1, 1)
  end
end

-- a value in place of a name
goto_kind("shader")
for _ = 1, 14 do enc(1, -1) end               -- DRY IN
check(has(frame(), "|LOSS|"), "COLOUR does not say LOSS")
params:set("loss", 0.42)
local t = frame()
check(has(t, "|0.42|") and not has(t, "|LOSS|"), "a moved LOSS does not say its value: " .. t)
mock.advance_time(1.2)
check(has(frame(), "|LOSS|"), "LOSS did not get its name back")
params:set("loss", 0.1); params:set("drive", 0.1); params:set("k_wow", 0.3)
t = frame()
check(has(t, "|LOSS|") and has(t, "|DRIVE|"), "three at once lost their names")
params:set("loss", 0)
goto_kind("delay"); goto_kind("shader")
check(has(frame(), "|LOSS|"), "a page turned to says values")

-- a slot named for where it goes
goto_kind("magna")
params:set("lfo1_d1", MX.index_of("drive"))
t = frame()
check(has(t, "C.DRIV"), "DEST A does not say C.DRIVE: " .. t)
params:set("lfo1_d1", 1)

-- swarm states
check(swarm_state(1) == 1, "SOURCE OFF is not no input")
params:set("m_src", 2); params:set("m_sos", 0)
check(swarm_state(1) == 2, "STEREO is not recording")
goto_kind("grain", 1)
local function plate_y(s)
  for i = #ops, 1, -1 do       -- the last one: the header can say TAPE too
    local o = ops[i]
    if o.op == "text_right" and o.args[1] == s then
      for k = i, 1, -1 do
        if ops[k].op == "rect" then
          for j = k, 1, -1 do
            if ops[j].op == "level" then return ops[k].args[2], ops[j].args[1] end
          end
        end
      end
    end
  end
end
frame()
local y, lv = plate_y("RAISE SOS FOR GRAINS")
check(y and lv == 0, "RAISE SOS is not on a black plate")
params:set("m_play", 2); frame()
local y1, y2 = plate_y("RAISE SOS FOR GRAINS"), plate_y("TAPE")
check(y1 and y2 and y2 - y1 >= 8, "the hint is over the TAPE tag: " .. tostring(y1) .. " " .. tostring(y2) .. " " .. frame())
params:set("m_play", 1)
params:set("m_lock", 2); check(swarm_state(1) == 3, "LOCK is not held")
params:set("m_lock", 1); params:set("m_sos", 1); check(swarm_state(1) == 3, "SOS full is not held")
params:set("m_src", 5); check(swarm_state(1) == 4, "FILE is not a file")
params:set("m_src", 1)

-- PERFORM's buttons
goto_kind("perform")
t = frame()
check(has(t, "|REV|") and has(t, "|CLEAN|"), "PERFORM does not show the buttons: " .. t)
for _ = 1, 14 do enc(1, 1) end
if pappus.pages[current_page()].kind ~= "perform" then goto_kind("perform") end
check(current_cell() == 12, "E1 does not end on the last button")
enc(1, -1); enc(1, -1)
check(current_cell() == 10, "E1 does not reach the buttons: " .. current_cell())
enc(2, 1)
check(params:get("macro10") == 1 and pval("m_lock") == 2, "E2 did not hold FREEZE in")
check(has(frame(), "|IN|"), "the header does not say IN")
enc(2, -1)
check(params:get("macro10") == 0 and pval("m_lock") == 1, "E2 left did not let it go")
key(3, 1); mock.advance_time(0.6); key(3, 0)
check(macros.armed == 10, "K3 does not map a button")
key(3, 1); mock.advance_time(0.6); key(3, 0)
params:set("dice_amount", 1)
dice_roll({ "macro9", "macro10", "macro1" }, 1)
check(params:get("macro9") == 0 and params:get("macro10") == 0, "dice pressed a button")
params:set("macro1", 0)

-- one name and one place on both screens. achene cuts RELEASE to six letters,
-- splits a DEST cell into destination and amount, and names what it repeats
-- for each swarm (RES 1, DLY 1).
do
  local names, where = {}, {}
  for _, ap in ipairs(achene.state.pages) do
    for i, sl in ipairs(ap.slots) do
      if sl[1] and ap.acts ~= "signal" and not sl[1]:find("_in%d$") then
        names[sl[1]] = sl[2]
        where[ap.name .. "/" .. sl[1]] = i
      end
    end
  end
  local n = 0
  for _, pg in ipairs(pappus.pages) do
    for _, c in ipairs(pg.cells) do
      local a = names[c.id]
      if a and not c.id:find("_a%d$") then
        n = n + 1
        check(a == c.label:sub(1, 6), c.id .. " is " .. c.label .. " on the norns, " .. a .. " on achene")
      end
    end
  end
  check(n > 40, "only " .. n .. " names compared")
  for kind, name in pairs({ grain = "SWARM 1 GRAIN", spettru = "RESONATOR", delay = "DELAY", filter = "FILTER",
                            shader = "COLOUR", space = "SPACE", perform = "PERFORM" }) do
    local _, pg = page_of(kind)
    for i, c in ipairs(pg.cells) do
      local at = where[name .. "/" .. c.id]
      check(not at or at == i, name .. ": " .. c.id .. " is " .. i .. " on the norns, " .. tostring(at) .. " on achene")
    end
  end
end

-- SPACE: K3 freezes, and the picture stands still
goto_kind("space")
goto_cell(1)                       -- DJ's cell draws a curve there instead
params:set("r_verb", 0.6); params:set("r_decay", 0.4); params:set("r_shimmer", 0.5)
local function picture()
  frame()
  local t = {}
  for _, o in ipairs(ops) do
    if o.op == "rect" and o.args[2] < 49 and o.args[2] > 8 then t[#t + 1] = table.concat(o.args, ",") end
  end
  return table.concat(t, " ")
end
local function run(n) for _ = 1, n do mock.advance_time(0.04); mock.metros[1].event() end end
local p0 = picture(); run(12)
check(p0 ~= picture(), "SPACE's picture does not move")
key(3, 1); mock.advance_time(0.6); key(3, 0)
check(params:get("r_freeze") == 2 and mock.calls.last["rfreeze"][1] == 1, "K3 did not freeze the reverb")
run(2); p0 = picture(); run(12)
check(p0 == picture(), "a frozen SPACE moves")
check(has(frame(), "|FREEZE|"), "the header does not say FREEZE")
params:set("r_freeze", 1)

-- FILTER: the curve follows the knobs, both sides with SPREAD, and the values
-- say what they are
do
  local function curve()
    frame()
    local t, n = {}, 0
    for _, o in ipairs(ops) do
      if o.op == "line" then t[#t + 1] = table.concat(o.args, ",") end
      if o.op == "stroke" then n = n + 1 end
    end
    return table.concat(t, " "), n
  end
  goto_kind("filter")
  -- WET at 0: its shape is there to be set, and the dot is on the cutoff
  local function dot()
    frame()
    for _, o in ipairs(ops) do
      if o.op == "rect" and o.args[3] == 3 and o.args[4] == 3 then return o.args[1], o.args[2] end
    end
  end
  params:set("f_wet", 0)
  local still = curve()
  local x0, y0 = dot()
  params:set("f_freq", 3000)
  local x1 = dot()
  check(curve() ~= still, "at WET 0 CUTOFF moves nothing on the page")
  check(x0 and x1 and x1 > x0, "the dot does not follow CUTOFF")
  param_reset("f_freq")
  params:set("f_res", 0.8)
  local _, y1 = dot()
  check(y1 < y0, "RES does not lift the dot")
  param_reset("f_res")
  params:set("f_wet", 1)
  local c0, n0 = curve()
  params:set("f_freq", 3000)
  local c1 = curve()
  check(c0 ~= c1, "CUTOFF does not move the curve")
  params:set("f_morph", 1)
  check(curve() ~= c1, "MORPH does not change the curve")
  params:set("f_spread", 0.5)
  local _, n1 = curve()
  check(n1 == n0 + 1, "SPREAD does not draw the second side")
  local said = {}
  for _, m in ipairs({ 0, 0.25, 0.5, 0.75, 1 }) do params:set("f_morph", m); said[#said + 1] = params:string("f_morph") end
  check(table.concat(said, " ") == "LP LP/BP 50 BP BP/HP 50 HP", "MORPH reads " .. table.concat(said, " "))
  params:set("f_slope", 2)
  check(mock.calls.last["fslope"][1] == 1, "24 dB did not reach the engine")
  check(params:string("f_freq") == "3.0kHz", "CUTOFF reads " .. params:string("f_freq"))
  for _, id in ipairs({ "f_freq", "f_morph", "f_spread", "f_slope", "f_wet" }) do param_reset(id) end

  goto_kind("space")
  goto_cell(4)
  local flat = curve()
  params:set("mx_dj", -0.5)
  check(curve() ~= flat and params:string("mx_dj"):find("^LP "), "DJ to the left reads " .. params:string("mx_dj"))
  params:set("mx_dj", 0.5)
  check(params:string("mx_dj"):find("^HP "), "DJ to the right reads " .. params:string("mx_dj"))
  params:set("mx_dj", 0.02)
  check(params:string("mx_dj") == "OFF", "DJ next to the middle reads " .. params:string("mx_dj"))
  params:set("mx_dj", 0)
  -- turned slowly, a hundredth of its travel a step; quickly, much further;
  -- E3 is fine at any speed; the way back starts slow
  local real, now = util.time, 1000
  util.time = function() return now end
  local function turn(n, d, dt, times)
    params:set("mx_dj", 0); now = now + 1
    for _ = 1, times do now = now + dt; enc(n, d) end
    return params:get("mx_dj")
  end
  local function near(a, b) return math.abs(a - b) < 0.0051 end
  check(near(turn(2, 1, 0.2, 10), 0.2), "DJ turned slowly went to " .. params:get("mx_dj"))
  local r, l = turn(2, 1, 0.04, 15), turn(2, -1, 0.04, 15)
  if os.getenv("DJ_DEBUG") then print("DJ, 15 quick steps:", r, l) end
  check(r > 0.5 and r < 0.8, "DJ turned quickly went to " .. r)
  check(l < -0.5 and l > -0.8, "DJ turned quickly left went to " .. l)
  local at = params:get("mx_dj")
  now = now + 0.04; enc(2, 1)
  check(near(params:get("mx_dj"), at + 0.02), "DJ turned back jumped to " .. params:get("mx_dj"))
  check(turn(3, 1, 0.04, 20) < 0.05, "DJ's fine turn went to " .. params:get("mx_dj"))
  util.time = real
  params:set("mx_dj", 0)
  local v = params:get("mx_dj")
  for _ = 1, 20 do dice_page(1) end
  check(params:get("mx_dj") == v, "dice moved the DJ filter")
  dice_undo()
  goto_cell(1)
end

-- the pages follow the sound, on both
do
  local n, a = {}, {}
  for i, pg in ipairs(pappus.pages) do n[pg.name] = i end
  for i, pg in ipairs(achene.state.pages) do a[pg.name] = i end
  for _, o in ipairs({ n, a }) do
    check(o.RESONATOR < o.FILTER and o.FILTER < o.DELAY and o.DELAY < o.COLOUR and o.COLOUR < o.SPACE
          and o.SPACE < o.SIGNAL, "the pages are not in the sound's order")
  end
end

-- the slot last saved is solid: one filled 12 on the page
goto_kind("ritratt")
local function solid()
  frame()
  for i, o in ipairs(ops) do
    if o.op == "level" and o.args[1] == 12 and ops[i + 1].op == "rect" then return true end
  end
  return false
end
scene_table()[3] = nil
snap_state().last = 0
check(not solid(), "a slot is marked with none loaded")
snap_store(3)
snap_state().fill[3] = 0; snap_state().last = 3
check(solid(), "the slot last saved is not marked")

cleanup()
os.remove(norns.state.data .. "macros.txt")
if #fails > 0 then
  for _, f in ipairs(fails) do print("  FAIL " .. f) end
  print("SCREEN TEST FAILED (" .. #fails .. ")")
  os.exit(1)
end
print("SCREEN TEST OK")
