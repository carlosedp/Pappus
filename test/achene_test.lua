-- achene, the hands-on controller (lib/achene.lua), driven as achene would
-- drive it: control changes in on its port, SysEx read back off the mock port.
--
-- Asserts:
--   * AUTO by default, and off while no achene is plugged in: its port has
--     no handler and nothing is sent
--   * AUTO turns on when a device called achene is plugged into any port,
--     follows it there, and turns off when it's unplugged
--   * every parameter on every page exists in the script
--   * hello gets a PAGE, KEYS and STATUS; the SysEx is framed and 7-bit
--   * a turn moves the parameter by its own steps and a VALUE follows
--   * fine turns (encoder held, or SHIFT) move a control less
--   * E1 pages, K1-K4 jump to a module and step through it
--   * E2-E4 move the globals and send a POPUP
--   * the switches toggle and light their keys, and say so in a popup
--   * counts (VOICES) are kind 4, so achene doesn't accelerate them
--   * REVERSE and FREEZE punch-ins put everything back on release
--   * DICE rolls only this page and UNDO restores it exactly
--   * SHIFT + push puts a parameter back to its default
--   * sharing the notes port: achene's channel is never notes, notes still play
--   * cleanup lets go of a held punch-in, and says BYE
--   * PLAY = TAPE turns the GRAIN page into the TAPE page, and back
--   * MOD MATRIX: a PAGE then a MATRIX with the grid; E5-E8 drive the
--     cursor, amount and destination; SHIFT + push removes; K15 held and a
--     knob turned learns that knob; K15 lights while LEARN is armed
--   * LITE: no swarm 2 pages, E3 is SWARM
--   * the settings outlive the script (achene.txt), not in psets

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
local SETTINGS = norns.state.data .. "achene.txt"
os.execute("mkdir -p " .. norns.state.data)   -- norns makes it
os.remove(SETTINGS)   -- a fresh norns: achene on AUTO
dofile("pappus.lua")
init()

local fails = {}
local function check(cond, msg)
  if not cond then fails[#fails + 1] = msg end
end

local A = achene
local S = A.state
local PORT, CH = 2, 16
local dev = mock.midi_port(PORT)

local function cc(n, v) mock.midi_in(PORT, { 0xB0 | (CH - 1), n, v }) end
local function turn(e, d) cc(e, 64 + d) end
local function key(k, z) cc(40 + k, z == 1 and 127 or 0) end
local function push(e, z) cc(20 + e, z == 1 and 127 or 0) end
local function tap(k) key(k, 1); key(k, 0) end

-- SysEx back into { cmd = n, bytes = {...} }, after checking the frame
local function messages()
  local out = {}
  for _, m in ipairs(dev.sent) do
    check(m[1] == 0xF0 and m[2] == 0x7D and m[3] == 0x50 and m[4] == 0x41,
          "SysEx without the F0 7D 50 41 header")
    check(m[#m] == 0xF7, "SysEx not ended by F7")
    for i = 2, #m - 1 do
      if m[i] > 0x7F then check(false, "SysEx data byte over 7 bits"); break end
    end
    local b = {}
    for i = 6, #m - 1 do b[#b + 1] = m[i] end
    out[#out + 1] = { cmd = m[5], bytes = b }
  end
  dev.sent = {}
  return out
end

local function reader(b)
  local i = 1
  local r = {}
  function r.byte() local v = b[i]; i = i + 1; return v end
  function r.str()
    local t = {}
    while b[i] and b[i] ~= 0 do t[#t + 1] = string.char(b[i]); i = i + 1 end
    i = i + 1
    return table.concat(t)
  end
  return r
end

local function find(msgs, cmd)
  for i = #msgs, 1, -1 do if msgs[i].cmd == cmd then return msgs[i] end end
end

local function page_msg(m)
  local r = reader(m.bytes)
  local p = { index = r.byte(), count = r.byte(), name = r.str(), slots = {} }
  for i = 1, 8 do
    p.slots[i] = { label = r.str(), value = r.str(), pos = r.byte(), kind = r.byte() }
  end
  return p
end

local function value_msg(m)
  local r = reader(m.bytes)
  return { slot = r.byte(), value = r.str(), pos = r.byte(), kind = r.byte() }
end

-- ------------------------------------------------------------ off by default
check(params:get("achene") == 3, "achene is not on AUTO by default")
check(not S.on, "AUTO turned achene on with no achene plugged in")
check(dev.event == nil, "achene took its port while off")
A.tick()
check(#dev.sent == 0, "achene sent while off")

-- --------------------------------------------- every page names real params
for _, pg in ipairs(S.pages) do
  check(pg.matrix or #pg.slots == 8, pg.name .. " has " .. #pg.slots .. " slots, not 8")
  for _, sl in ipairs(pg.slots) do
    local ok = pcall(params.lookup_param, params, sl[1])
    check(ok, pg.name .. ": no param " .. sl[1])
    check(#sl[2] <= 6, pg.name .. ": label too long for a slot: " .. sl[2])
  end
end

-- -------------------------------------------------------------------- AUTO
-- norns gives a new device the first free port and names the port after it
do
  local plug = mock.midi_port(7)
  plug.name, plug.connected = "achene", true
  check(midi.add ~= nil, "achene does not watch for devices being plugged in")
  if midi.add then midi.add(plug) end
  check(S.on and S.port == 7, "AUTO did not find achene on port 7")
  check(params:get("achene_dev") == 7, "the device param does not show port 7")
  check(plug.event ~= nil, "AUTO did not take achene's port")
  A.tick()
  check(#plug.sent > 0, "AUTO sent no page when achene was plugged in")
  -- a second device that only shares part of a name is not mistaken for it
  local other = mock.midi_port(8)
  other.name, other.connected = "some keyboard", true
  if midi.add then midi.add(other) end
  check(S.port == 7, "plugging a keyboard moved achene off its port")
  -- unplugged: norns calls midi.remove, then takes the port away
  if midi.remove then midi.remove(plug) end
  plug.connected = false
  plug.sent = {}
  A.tick()
  check(not S.on, "AUTO stayed on after achene was unplugged")
  check(plug.event == nil, "AUTO kept the port after achene was unplugged")
  check(#plug.sent == 0, "AUTO sent to an unplugged achene")
  plug.name, other.connected = "none", false
  check(params:get("achene") == 3, "AUTO changed itself")
end

-- ------------------------------------------------------------------- hello
params:set("achene_dev", 2)
params:set("achene", 2)
check(dev.event ~= nil, "achene did not take its port when switched on")
cc(100, 127)
A.tick()
local msgs = messages()
local pm = find(msgs, 1)
check(pm ~= nil, "hello got no PAGE")
check(find(msgs, 3) ~= nil, "hello got no KEYS")
check(find(msgs, 4) ~= nil, "hello got no STATUS")
local pg
if pm then
  pg = page_msg(pm)
  check(pg.name == "SWARM 1 GRAIN", "first page is " .. tostring(pg.name))
  check(pg.index == 1 and pg.count == #S.pages, "page index/count wrong")
  check(pg.slots[1].label == "PITCH", "slot 1 label " .. tostring(pg.slots[1].label))
  check(pg.slots[1].value == params:string("m_pitch"),
        "slot 1 value '" .. tostring(pg.slots[1].value) .. "' is not what the norns shows")
  check(pg.slots[7].kind == 0 or pg.slots[7].kind == 1, "REV is not drawn as a level")
end

-- nothing changed: nothing goes out
A.tick()
check(#messages() == 0, "an idle tick sent something")

-- -------------------------------------------------------------------- turns
local p0 = params:get("m_pitch")
turn(5, 3)
check(params:get("m_pitch") ~= p0, "E5 did not move PITCH")
A.tick()
local vm = find(messages(), 2)
check(vm ~= nil, "a turn sent no VALUE")
if vm then
  local v = value_msg(vm)
  check(v.slot == 1 and v.value == params:string("m_pitch"), "VALUE has the wrong slot or text")
end

-- coarse vs fine on a control
params:set("m_size", params:lookup_param("m_size").controlspec.default)
local r0 = params:get_raw("m_size")
turn(6, 1)
local coarse = math.abs(params:get_raw("m_size") - r0)
params:set_raw("m_size", r0)
push(6, 1); turn(6, 1); push(6, 0)
local fine = math.abs(params:get_raw("m_size") - r0)
check(coarse > 0 and fine > 0 and fine < coarse * 0.5,
      string.format("fine turn not finer: coarse %.4f fine %.4f", coarse, fine))
params:set_raw("m_size", r0)
key(16, 1); turn(6, 1); key(16, 0)
local shifted = math.abs(params:get_raw("m_size") - r0)
check(shifted > 0 and shifted < coarse * 0.5, "SHIFT turn not fine")

-- ------------------------------------------------------------------- paging
turn(1, 1)
check(S.page == 2, "E1 did not page forward")
A.tick()
pm = find(messages(), 1)
check(pm and page_msg(pm).name == "SWARM 1 BUFFER", "paging did not send the new PAGE")
turn(1, -5)
check(S.page == 1, "E1 went below the first page")
tap(2)
check(S.pages[S.page].name == "RESONATOR", "K2 did not jump to RESONATOR")
tap(3); check(S.pages[S.page].name == "DELAY", "K3 did not jump to DELAY")
tap(3); check(S.pages[S.page].name == "COLOUR", "K3 again did not step to COLOUR")
tap(3); check(S.pages[S.page].name == "DELAY", "K3 did not wrap within its group")
tap(1)

-- ----------------------------------------------------------------- globals
local sos0 = params:get("m_sos")
turn(2, 2)
check(params:get("m_sos") ~= sos0, "E2 did not move SOS")
local pop = find(messages(), 5)
check(pop ~= nil, "E2 sent no POPUP")
if pop then
  local r = reader(pop.bytes)
  check(r.str() == S.globals[2][2], "POPUP label wrong")
  check(r.str() == params:string("m_sos"), "POPUP value wrong")
end
params:set("m_sos", sos0)

-- ----------------------------------------------------------------- switches
A.tick(); messages()
local lock0 = params:get("m_lock")
tap(5)
check(params:get("m_lock") ~= lock0, "K5 did not toggle LOCK 1")
do
  local pm5 = find(messages(), 5)
  local r = pm5 and reader(pm5.bytes)
  local label, text = r and r.str(), r and r.str()
  check(label == "LOCK 1" and text == "ON",
        "K5 popup said " .. tostring(label) .. " " .. tostring(text))
end
A.tick()
local km = find(messages(), 3)
check(km and km.bytes[5] == A.COLOURS.AMBER, "K5 not lit when LOCK 1 is on")
tap(5)
check(params:get("m_lock") == lock0, "K5 did not toggle back")

-- counts are kind 4 (whole steps), never accelerated on achene
turn(1, 1)   -- SWARM 1 BUFFER: VOICES is slot 6
A.tick()
do
  local pm2 = find(messages(), 1)
  local pg2 = pm2 and page_msg(pm2)
  check(pg2 and pg2.slots[6].label == "VOICES" and pg2.slots[6].kind == 4,
        "VOICES is not kind 4")
end
turn(1, -1)

-- --------------------------------------------------------------- punch-ins
params:set("m_reverse", 0.2)
messages()
key(13, 1)
do
  local pm5 = find(messages(), 5)
  local r = pm5 and reader(pm5.bytes)
  check(r and r.str() == "REVERSE ALL" and r.str() == "ON", "K13 popup missing")
end
check(params:get("m_reverse") == 1, "K13 held did not reverse everything")
key(13, 0)
check(math.abs(params:get("m_reverse") - 0.2) < 1e-9, "K13 release did not put REVERSE back")

local hold0 = params:get("s_hold")
key(14, 1)
check(params:get("m_lock") == 2 and params:get("s_hold") == 2, "K14 held did not freeze")
key(14, 0)
check(params:get("m_lock") == lock0 and params:get("s_hold") == hold0,
      "K14 release did not unfreeze")

-- ------------------------------------------------------------------- dice
tap(1)   -- SWARM 1 GRAIN
local before, other = {}, params:get("p_wet")
for _, sl in ipairs(S.pages[S.page].slots) do before[sl[1]] = params:get(sl[1]) end
params:set("dice_amount", 1)
math.randomseed(7)
tap(11)
local moved = 0
for id, v in pairs(before) do if params:get(id) ~= v then moved = moved + 1 end end
check(moved >= 3, "DICE moved only " .. moved .. " params")
check(params:get("p_wet") == other, "DICE touched a param off the page")
tap(12)
for id, v in pairs(before) do
  check(params:get(id) == v, "UNDO did not restore " .. id)
end
params:set("dice_amount", 0.3)

-- -------------------------------------------------------- SHIFT+push reset
turn(1, -20)   -- back to SWARM 1 GRAIN: E6 is SIZE
local spec = params:lookup_param("m_size").controlspec
params:set_raw("m_size", 0.9)
key(16, 1); push(6, 1); push(6, 0); key(16, 0)
check(math.abs(params:get("m_size") - spec.default) < 1e-6, "SHIFT + push did not reset SIZE")

-- ------------------------------------------------------- shared notes port
params:set("mi_mode", 2)
params:set("achene_dev", 1)
check(mock.midi_port(2).event == nil, "the old achene port kept a handler")
local voices = 0
local function lit()          -- live voices, as the engine was last told
  local n = 0
  for _, v in ipairs(mock.calls.last["gates"] or {}) do if v > 0 then n = n + 1 end end
  return n
end
mock.midi_in(1, { 0xB0 | 15, 41, 127 })          -- K1 on achene's channel
mock.midi_in(1, { 0xB0 | 15, 5, 65 })            -- E5
mock.midi.send({ type = "note_on", note = 60, vel = 100, ch = 1 })
voices = lit()
check(voices >= 1, "notes stopped playing with achene on the same port")
mock.midi_in(1, { 0x90 | 15, 62, 100 })          -- a note on channel 16 is still a note
check(lit() > voices, "a note on achene's channel was eaten")
mock.midi.send({ type = "note_off", note = 60, ch = 1 })
mock.midi_in(1, { 0x80 | 15, 62, 0 })
params:set("mi_mode", 1)
params:set("achene_dev", 2)
check(mock.midi_port(2).event ~= nil, "achene did not take its own port back")

-- ------------------------------------------------------------- off again
params:set("achene", 1)
check(mock.midi_port(2).event == nil, "achene kept its port when switched off")
dev.sent = {}
A.tick()
check(#dev.sent == 0, "achene sent while switched off")
params:set("achene", 2)

-- -------------------------------------------------------------------- TAPE
S.page = 1
A.tick(); messages()
params:set("m_play", 2)
A.tick()
do
  local pm = find(messages(), 1)
  local t = pm and page_msg(pm)
  check(t and t.name == "SWARM 1 TAPE", "PLAY = TAPE: page is " .. tostring(t and t.name))
  check(t and t.slots[1].label == "SPEED", "the TAPE page's E5 is not SPEED")
end
params:set("m_play", 1)
A.tick()
do
  local pm = find(messages(), 1)
  local t = pm and page_msg(pm)
  check(t and t.name == "SWARM 1 GRAIN", "PLAY = GRAINS: page is " .. tostring(t and t.name))
end

-- ------------------------------------------------------------ MOD MATRIX
local function matrix_msg(m)
  local r = reader(m.bytes)
  local t = { learn = r.byte(), col = r.byte(), cursor = r.byte(),
              total = r.byte(), top = r.byte(), rows = {} }
  for i = 1, math.min(5, t.total - t.top + 1) do
    local row = { name = r.str(), amt = {} }
    for s = 1, 9 do row.amt[s] = r.byte() end
    t.rows[i] = row
  end
  return t
end
do
  local mp
  for i, pg in ipairs(S.pages) do if pg.matrix then mp = i end end
  check(mp ~= nil, "achene has no MOD MATRIX page")
  check(S.pages[mp + 1] and S.pages[mp + 1].name == "SIGNAL", "MOD MATRIX is not before SIGNAL")
  S.page = mp; S.dirty = true
  A.tick()
  local msgs = messages()
  local pm, mm = find(msgs, 1), find(msgs, 7)
  check(pm and page_msg(pm).name == "MOD MATRIX", "no PAGE for MOD MATRIX")
  local t = mm and matrix_msg(mm)
  check(t and t.total == 1 and t.rows[1].name == "+ ADD", "an empty MATRIX is not just + ADD")
  -- E8: a destination for the new row; E6: LFO 1; E7: its amount
  turn(6, -9)                              -- the names
  turn(8, 1); turn(6, 1); turn(7, 10)
  check(params:get("lfo1_d1") == MX.index_of("m_pitch"), "E6/E7/E8 did not route LFO 1 to G1 PITCH")
  check(params:get("lfo1_a1") > 0, "E7 did not raise LFO 1's amount")
  A.tick()
  t = matrix_msg(find(messages(), 7) or { bytes = {} })
  check(t.rows[1] and t.rows[1].name == "G1.PITCH", "MATRIX's first row is not G1.PITCH")
  check(t.rows[1] and t.rows[1].amt[1] > 64 and t.rows[1].amt[2] == 0,
        "MATRIX's amounts are wrong: " .. table.concat(t.rows[1] and t.rows[1].amt or {}, ","))
  check(t.col == 1 and t.cursor == 1, "MATRIX's cursor is not at row 1, LFO 1")
  -- nothing changed, nothing sent
  A.tick()
  check(find(messages(), 7) == nil, "an unchanged MATRIX was sent again")
  -- SHIFT + push E7 removes the route
  key(16, 1); push(7, 1); push(7, 0); key(16, 0)
  check(params:get("lfo1_d1") == 1, "SHIFT + push E7 did not remove the route")
  -- K15 held, a knob on RESONATOR turned: learnt for LFO 1, at 0.25
  S.page = mp; turn(6, -9); turn(6, 2)     -- LFO 2
  tap(2)                                   -- RESONATOR
  local wet = params:get("p_wet")
  key(15, 1)
  check(MX.learn == 2, "K15 did not arm LEARN for LFO 2")
  A.tick()
  local k = {}
  for v in S.sent_keys:gmatch("%d+") do k[#k + 1] = tonumber(v) end
  check(k[15] == A.COLOURS.MAGENTA, "K15 is not lit magenta while LEARN is armed: " .. S.sent_keys)
  turn(12, 3)                              -- WET
  key(15, 0)
  check(params:get("lfo2_d1") == MX.index_of("p_wet"), "K15 + WET did not learn F.WET")
  check(params:get("lfo2_a1") == 0.25, "a learnt route did not start at 0.25")
  check(params:get("p_wet") == wet, "the learnt knob also turned WET")
  check(MX.learn == nil, "LEARN still armed after K15 let go")
  -- K15 let go without a turn: LEARN off again
  key(15, 1); key(15, 0)
  check(MX.learn == nil, "K15 tapped left LEARN armed")
  -- the header's word comes over as a popup
  A.tick(); messages()
  MX.say("L3 FULL")
  A.tick()
  local pp = find(messages(), 5)
  check(pp and reader(pp.bytes).str() == "MOD MATRIX", "MX.say did not pop up on achene")
  params:set("lfo2_d1", 1); params:set("lfo2_a1", 0)
  S.page = 1; S.dirty = true
end

-- ---------------------------------------------------------------- settings
params:set("achene_dev", 5)
do
  local f = io.open(SETTINGS, "r")
  local line = f and f:read("l")
  if f then f:close() end
  check(line == "2 5 16", "achene.txt says " .. tostring(line) .. ", not 2 5 16")
end
-- ----------------------------------------------------------------- cleanup
params:set("m_reverse", 0.4)
key(13, 1)
mock.midi_port(5).sent = {}
cleanup()
check(math.abs(params:get("m_reverse") - 0.4) < 1e-9, "cleanup left REVERSE punched in")
do
  local sent = mock.midi_port(5).sent
  local last = sent[#sent]
  check(last and last[5] == 6, "cleanup did not say BYE to achene")
end

-- -------------------------------------------------------------------- LITE
local n2 = 0
for _, pg in ipairs(S.pages) do if pg.swarm2 then n2 = n2 + 1 end end
if LITE then
  check(n2 == 0, "LITE has swarm 2 pages")
  check(S.globals[3][1] == "m_swarm", "LITE's E3 is not SWARM")
else
  check(n2 == 2, "FULL is missing swarm 2 pages")
end

-- a second load of the script picks them up
cleanup()
mock.install("lib/Engine_Pappus.sc")
dofile("pappus.lua")
init()
check(params:get("achene") == 2 and params:get("achene_dev") == 5,
      "the settings were not restored on load")
cleanup()
os.remove(SETTINGS)

if #fails > 0 then
  for _, f in ipairs(fails) do print("  FAIL " .. f) end
  print("ACHENE TEST FAILED (" .. #fails .. ")")
  os.exit(1)
end
print("ACHENE TEST OK")
