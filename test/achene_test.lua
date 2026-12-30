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
--   * E1 pages, the five module keys jump to a module and step through
--     it, K9 swaps swarms
--   * push + turn moves a slot's second value, fine where it has none
--   * K1-K4 do what ACTIONS says, and SHIFT changes what that is
--   * MARKS says what is modulated and where; MOD held maps by turning, a
--     push unmaps, and letting go stays, or goes to the source's page
--   * TEMP puts everything back, held or latched, around a punch-in too
--   * the norns follows achene's pages and achene the norns', or either, or
--     neither; achene waits while something on it is held
--   * SNAPSHOTS saves on a hold only, and won't load an empty slot
--   * E2-E4 move the globals and send a POPUP
--   * the switches toggle and light their keys, and say so in a popup
--   * counts (VOICES) are kind 4, so achene doesn't accelerate them
--   * REVERSE and FREEZE punch-ins put everything back on release
--   * DICE rolls only this page and UNDO restores it exactly
--   * SHIFT + push puts a parameter back to its default
--   * sharing the notes port: achene's channel is never notes, notes still play
--   * PERFORM is the macros: turned, held, mapped with K10, picked, cleared,
--     renamed, modulated
--   * cleanup lets go of a held punch-in, and says BYE
--   * PLAY = TAPE turns the GRAIN page into the TAPE page, and back
--   * MOD MATRIX: a PAGE then a MATRIX with the grid; E5-E8 drive the
--     cursor, amount and destination; SHIFT + push removes
--   * LITE: no swarm 2 pages, E3 is SWARM
--   * the settings outlive the script (achene.txt), not in psets

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
local SETTINGS = norns.state.data .. "achene.txt"
os.execute("mkdir -p " .. norns.state.data)   -- norns makes it
os.remove(SETTINGS)   -- a fresh norns: achene on AUTO
os.remove(norns.state.data .. "macros.txt")
dofile("pappus.lua")
init()

local fails = {}
local function check(cond, msg)
  if not cond then fails[#fails + 1] = msg end
end

local A = achene
local S = A.state
PORT, CH = 2, 16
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
  check(pg.matrix or pg.key == 11 or pg.name == "FILTER" or #pg.slots == 8, pg.name .. " has " .. #pg.slots .. " slots, not 8")
  for _, sl in ipairs(pg.slots) do
    for _, k in ipairs({ 1, 3 }) do
      if sl[k] then
        check(pcall(params.lookup_param, params, sl[k]), pg.name .. ": no param " .. sl[k])
      end
    end
    check(not sl[4] or #sl[4] <= 16, pg.name .. ": popup label too long: " .. tostring(sl[4]))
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
  check(pg.name == "SWARM 1 BUFFER", "first page is " .. tostring(pg.name))
  check(pg.index == 1 and pg.count == #S.pages, "page index/count wrong")
  check(pg.slots[1].label == "SOS", "slot 1 label " .. tostring(pg.slots[1].label))
  check(pg.slots[1].value == params:string("m_sos"),
        "slot 1 value '" .. tostring(pg.slots[1].value) .. "' is not what the norns shows")
  check(pg.slots[8].kind == 1, "TILT is not drawn as bipolar")
  check(find(msgs, 8) and find(msgs, 9) and find(msgs, 10), "hello got no ACTIONS, MARKS and MAP")
end

-- LEVELS: E2-E4, and what each swarm's buffer is doing
do
  local function lv()
    S.sent_levels = ""
    A.tick(); A.tick()
    local m = find(messages(), 11)
    return m and m.bytes or {}
  end
  local two = LITE and 0 or 1
  params:set("m_sos", 0.5)
  local b = lv()
  check(b[1] == 64 and b[4] == 1 and b[5] == two, "LEVELS: " .. table.concat(b, ","))
  params:set("m_src", 2); check(lv()[4] == 2, "a recording swarm is not state 2")
  params:set("m_sos", 1); check(lv()[4] == 3, "SOS full is not held")
  params:set("m_sos", 0.5); params:set("m_lock", 2); check(lv()[4] == 3, "LOCK is not held")
  params:set("m_lock", 1); params:set("m_src", 5); check(lv()[4] == 4, "FILE is not state 4")
  params:set("m_src", 1); params:set("m_sos", params:lookup_param("m_sos").controlspec.default)
  -- the keys that move by themselves
  local function key_of(n)
    A.tick(); local t = {}
    for v in S.sent_keys:gmatch("%d+") do t[#t + 1] = tonumber(v) end
    return t[n]
  end
  local input, beat = A.input, A.beat
  local level, on_beat = 0.3, true
  A.input = function() return level end
  A.beat = function() return on_beat end
  tap(7)
  check(key_of(5) == A.COLOURS.DIM, "K5 shows an input nobody records")
  params:set("m_src", 2)
  check(key_of(5) == A.COLOURS.AMBER + 32, "K5 does not show the input: " .. key_of(5))
  level = 1; check(key_of(5) == A.COLOURS.RED, "K5 is not red at clipping")
  params:set("m_src", 1)
  local a = key_of(9); on_beat = false
  check(a ~= key_of(9), "K9 does not beat")
  local M, live = A.matrix, A.matrix.live
  M.live = function() return 1 end
  check(key_of(15) == A.COLOURS.DIM, "K15 moves with nothing routed")
  M.turn(M.src, "p_wet", 90)
  -- fine steps all the way up: the amount's cube must not swallow one
  check(math.abs(M.turn(M.src, "p_wet", 1) - 0.91) < 1e-6
        and math.abs(M.depth(M.src, "p_wet") - 0.91) < 1e-6, "one detent is not 1 % near the top")
  check(key_of(15) == A.COLOURS.MAGENTA + 80, "K15 does not swing with its source")
  M.unroute(M.src, "p_wet"); M.live = live
  A.input, A.beat = input, beat
  tap(5); A.tick(); A.tick(); messages()
end

-- nothing changed: nothing goes out
A.tick()
check(#messages() == 0, "an idle tick sent something")

-- -------------------------------------------------------------------- turns
tap(6); A.tick(); messages()   -- SWARM 1 GRAIN
local p0 = params:get("m_pitch")
turn(5, 3)
check(params:get("m_pitch") == p0 + 3, "three detents of PITCH are not three semitones: "
      .. tostring(params:get("m_pitch")))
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

-- pushed and turned: SPRAY's mode, not SPRAY, with the whole word popped up
do
  local v, m = params:get("m_spray"), params:get("m_spray_mode")
  messages()
  push(8, 1); turn(8, 1); push(8, 0)
  check(params:get("m_spray") == v and params:get("m_spray_mode") == m + 1,
        "push + turn did not move SPRAY's mode alone")
  local pop = find(messages(), 5)
  local r = pop and reader(pop.bytes)
  check(r and r.str() == "SPRAY MODE" and r.str() == "RND MONO", "the mode did not pop up")
  params:set("m_spray_mode", m)
end

-- ------------------------------------------------------------------- paging
S.page = 1; S.dirty = true
turn(1, 1)
check(S.page == 2, "E1 did not page forward")
A.tick()
pm = find(messages(), 1)
check(pm and page_msg(pm).name == "SWARM 1 GRAIN", "paging did not send the new PAGE")
turn(1, -5)
check(S.page == 1, "E1 went below the first page")
local function at() return S.pages[S.page].name end
tap(7); check(at() == "RESONATOR", "K7 did not jump to RESONATOR")
tap(7); check(at() == "FILTER", "K7 again did not step to FILTER")
do
  local function act(k) key(k, 1); key(k, 0) end
  act(2); check(params:get("f_morph") == 0.5, "K2 on FILTER is not BP")
  act(3); check(params:get("f_morph") == 1, "K3 on FILTER is not HP")
  act(1); check(params:get("f_morph") == 0, "K1 on FILTER is not LP")
  act(4); check(params:get("f_slope") == 2, "K4 on FILTER is not 24 dB")
  act(4); check(params:get("f_slope") == 1, "K4 again is not 12 dB")
end
tap(13); check(at() == "DELAY", "K13 did not jump to DELAY")
tap(13); check(at() == "SPACE", "K13 again did not step to SPACE")
tap(13); check(at() == "DELAY", "K13 did not wrap within its module")
tap(8); check(at() == "COLOUR", "K8 did not jump to COLOUR")
tap(10); check(at() == "PERFORM", "K10 did not jump to PERFORM")
tap(12); check(at() == "SIGNAL", "K12 did not jump to SIGNAL")
tap(6); check(at() == "SWARM 1 GRAIN", "K6 did not jump to GRAIN")
tap(6); check(at() == "SWARM 1 EUCLID", "K6 again did not step to EUCLID")
tap(9)
if LITE then
  check(at() == "SWARM 1 EUCLID" and S.swarm == 1, "K9 found a second swarm on LITE")
else
  check(at() == "SWARM 2 EUCLID", "K9 did not go to the same page of swarm 2")
  tap(5); check(at() == "SWARM 2 BUFFER", "K5 forgot which swarm was up")
  tap(9); check(at() == "SWARM 1 BUFFER", "K9 did not come back")
end
tap(5)

-- the norns follows, with its cursor on the knob turned
do
  local function np() return pappus.pages[current_page()] end
  tap(7); A.tick()
  check(np().kind == "spettru", "the norns did not follow to RESONATOR")
  turn(12, 1)
  check(np().cells[current_cell()].id == "p_wet", "the norns' cursor did not follow WET")
  params:set("p_wet", 0)
  params:set("achene_follow", 1); A.tick()
  tap(8); A.tick()
  check(np().kind == "spettru", "the norns followed though told not to")
  params:set("achene_follow", 2)
  tap(5); A.tick()
  check(np().kind == "grain2" and np().sw == 1, "the norns did not follow to SWARM 1 BUFFER")

  -- the other way: K2/K3 on the norns, not achene
  local function go(kind, sw, lfo)
    for i, pg in ipairs(pappus.pages) do
      if pg.kind == kind and (not sw or pg.sw == sw) and (not lfo or pg.lfo == lfo) then
        leave_page(); goto_page_index(i); return i
      end
    end
  end
  local src = MX.src
  local where = { { "RESONATOR", "spettru" }, { "DELAY", "delay" }, { "FILTER", "filter" }, { "COLOUR", "shader" },
    { "SPACE", "space" }, { "MOD MATRIX", "matrix" }, { "SIGNAL", "hallat" },
    { "PERFORM", "perform" }, { "SNAPSHOTS", "ritratt" }, { "LFO 5", "magna", nil, 5 },
    { "SWARM 2 BUFFER", "grain2", 2 }, { "SWARM 1 GRAIN", "grain", 1 },
    { "SWARM 1 RANDOM", "grain3", 1 } }
  if LITE then table.remove(where, 11) end     -- no swarm 2
  for _, w in ipairs(where) do
    local i = go(w[2], w[3], w[4])
    A.tick(); A.tick()
    check(at() == w[1], "achene did not follow the norns to " .. w[1] .. ", it is on " .. at())
    check(current_page() == i, "the norns was pulled off " .. w[1])
    if w[3] then check(S.swarm == w[3], "achene's swarm did not follow to " .. w[1]) end
  end
  go("envmod"); A.tick()
  check(MX.src == 9 and S.pages[S.page].source, "achene did not follow to ENV")
  go("adsrmod"); A.tick()
  check(MX.src == 10 and at() == "ADSR", "achene did not follow to ADSR: " .. at())
  -- a key press: the real way round
  go("spettru"); A.tick()
  _G.key(3, 1); _G.key(3, 0); A.tick()
  check(at() == "FILTER", "K3 on the norns did not take achene along")
  -- no page of its own for it: stay
  go("pappus"); A.tick()
  check(at() == "FILTER", "achene left its page for one it does not have")
  -- EUCLID shares BUFFER's norns page and is not swapped for it
  tap(6); A.tick(); tap(6); A.tick(); A.tick()
  check(at() == "SWARM 1 EUCLID", "achene was pulled off EUCLID to " .. at())
  -- a knob that turns the norns elsewhere (SPACE's LEVEL) leaves achene there
  go("space"); A.tick()
  local out = params:get("mx_out")
  turn(11, 1); A.tick(); A.tick()
  check(np().kind == "hallat" and at() == "SPACE", "LEVEL on SPACE moved achene to " .. at())
  params:set("mx_out", out)
  -- held: not under a hand, but after it
  key(16, 1); go("shader"); A.tick()
  check(at() == "SPACE", "achene changed page while SHIFT was held")
  key(16, 0); A.tick()
  check(at() == "COLOUR", "achene did not catch up when SHIFT was let go")
  -- one way only, each way
  params:set("achene_follow", 3); go("delay"); A.tick()
  check(at() == "COLOUR", "achene followed on NORNS FOLLOWS")
  tap(7); A.tick(); check(np().kind == "spettru", "NORNS FOLLOWS does not")
  params:set("achene_follow", 4); tap(8); A.tick()
  check(np().kind == "spettru" and at() == "COLOUR", "the norns followed on ACHENE FOLLOWS")
  go("delay"); A.tick(); check(at() == "DELAY", "ACHENE FOLLOWS does not")
  params:set("achene_follow", 1); go("spettru"); A.tick()
  check(at() == "DELAY", "achene followed on OFF")
  params:set("achene_follow", 2); A.tick()
  check(at() == "DELAY", "turning it on moved a page by itself")
  MX.pick(src)
  tap(5); A.tick()
end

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
tap(4)
check(params:get("m_lock") ~= lock0, "K4 did not toggle LOCK 1")
do
  local pm5 = find(messages(), 5)
  local r = pm5 and reader(pm5.bytes)
  local label, text = r and r.str(), r and r.str()
  check(label == "LOCK 1" and text == "ON",
        "K4 popup said " .. tostring(label) .. " " .. tostring(text))
end
A.tick()
local km = find(messages(), 3)
check(km and km.bytes[4] == A.COLOURS.AMBER, "K4 not lit when LOCK 1 is on")
tap(4)
check(params:get("m_lock") == lock0, "K4 did not toggle back")

-- counts are kind 4 (whole steps), never accelerated on achene
S.dirty = true   -- SWARM 1 BUFFER: VOICES is slot 6
A.tick()
do
  local pm2 = find(messages(), 1)
  local pg2 = pm2 and page_msg(pm2)
  check(pg2 and pg2.slots[6].label == "VOICES" and pg2.slots[6].kind == 4,
        "VOICES is not kind 4")
end

-- ----------------------------------------------------------------- actions
local function acts_msg()
  A.tick(); S.sent_acts = ""; S.keys_dirty = true; A.tick()
  local r, t = reader((find(messages(), 8) or { bytes = {} }).bytes), {}
  for i = 1, 4 do t[i] = { r.str(), r.byte() } end
  return t
end
do
  local a = acts_msg()
  check(a[1][1] == "REC" and a[4][1] == "LOCK" and a[4][2] == 0, "SWARM's actions are wrong")
  -- K1 is the loop: REC, close, DUB, and held it clears. FILE makes it LOAD.
  tap(1); a = acts_msg()
  check(LOOP.st[1] == "rec" and a[1][1] == "PLAY" and a[1][2] == 1, "K1 did not record")
  mock.advance_time(3); tap(1); a = acts_msg()
  check(LOOP.has(1) and a[1][1] == "DUB" and a[1][2] == 0, "K1 did not close the loop")
  tap(1); check(LOOP.st[1] == "dub", "K1 did not overdub"); tap(1)
  key(1, 1); mock.advance_time(0.8); A.tick(); key(1, 0)
  check(not LOOP.has(1) and LOOP.st[1] == nil, "K1 held did not clear the loop")
  params:set("m_src", 5); check(acts_msg()[1][1] == "LOAD", "K1 is not LOAD on FILE")
  params:set("m_src", 1); params:set("m_play", 1); params:set("m_buflen", 8)
  params:set("m_lock", 2)
  check(acts_msg()[4][2] == 1, "LOCK is not on in ACTIONS")
  params:set("m_lock", 1)
  key(16, 1)
  a = acts_msg()
  check(a[1][1] == "DICE" and a[2][1] == "UNDO", "SHIFT did not change the actions")
  key(16, 0)
  -- REV: full on, and back to what it was
  params:set("m_reverse", 0.3)
  tap(3); check(params:get("m_reverse") == 1, "REV did not reverse the grains")
  tap(3); check(math.abs(params:get("m_reverse") - 0.3) < 1e-9, "REV did not come back")
  tap(2); check(params:get("m_play") == 2, "TAPE did not switch the swarm to tape")
  params:set("m_speed", 1.5)
  tap(3); check(params:get("m_speed") == -1.5, "REV did not turn the tape round")
  tap(3); tap(2)
  check(params:get("m_speed") == 1.5 and params:get("m_play") == 1, "TAPE and REV did not come back")
  params:set("m_speed", 1)
end

-- --------------------------------------------------------------- punch-ins
params:set("m_reverse", 0.2)
messages()
key(16, 1); key(3, 1); key(16, 0)   -- SHIFT let go first: K3 is still REVERSE ALL
do
  local pm5 = find(messages(), 5)
  local r = pm5 and reader(pm5.bytes)
  check(r and r.str() == "REVERSE ALL" and r.str() == "ON", "REVERSE ALL popup missing")
end
check(params:get("m_reverse") == 1, "SHIFT + K3 held did not reverse everything")
key(3, 0)
check(math.abs(params:get("m_reverse") - 0.2) < 1e-9, "K3 release did not put REVERSE back")

local hold0 = params:get("s_hold")
tap(10)          -- PERFORM has them without SHIFT
key(2, 1)
check(pval("m_lock") == 2 and pval("s_hold") == 2, "FREEZE held did not freeze")
check(params:get("m_lock") == lock0 and params:get("s_hold") == hold0,
      "FREEZE moved the settings under it")
key(2, 0)
check(pval("m_lock") == lock0 and pval("s_hold") == hold0,
      "FREEZE release did not unfreeze")

-- ----------------------------------------------------------------- macros
local function keys_now()
  local k = {}
  S.keys_dirty = true; A.tick()
  for v in S.sent_keys:gmatch("%d+") do k[#k + 1] = tonumber(v) end
  return k
end
do
  local MC = macros
  check(S.pages[S.page].slots[1][2] == "SIZE", "PERFORM's first macro is not SIZE")
  local a = acts_msg()
  check(a[1][1] == "REV" and a[2][1] == "FREEZE" and a[4][1] == "CLEAN", "PERFORM's buttons are wrong")
  turn(5, 10)
  check(params:get("macro1") > 0 and pval("m_size") > params:get("m_size"), "E5 did not turn macro 1")
  params:set("macro1", 0)
  -- K10 held: E5-E12 pick on PERFORM, map on any other page
  mock.advance_time(1)
  key(10, 1); turn(8, 1)
  check(MC.sel == 4 and params:get("macro4") == 0, "K10 + E8 did not pick macro 4")
  A.tick()
  check(S.sent_map == "0", "MAP hides the macros on PERFORM")
  tap(8); check(at() == "COLOUR", "a page key does not work with K10 held")
  local crush = params:get("crush")
  turn(6, 20)
  check(math.abs((MC.depth(4, "crush") or 0) - 0.2) < 1e-6, "K10 + CRUSH is not mapped 20 %")
  check(params:get("crush") == crush, "the mapped knob also turned CRUSH")
  A.tick(); messages(); S.dirty = true; A.tick()
  local r = reader(find(messages(), 10).bytes)
  check(r.byte() == 2 and r.str() == "MAP RING", "MAP's title is wrong")
  r.byte(); r.byte()
  check(r.byte() == 1 and r.byte() == 20, "MAP does not show the macro's depth")
  local k = keys_now()
  check(k[8] == A.COLOURS.WHITE and k[7] == A.COLOURS.WHITE and k[13] == A.COLOURS.DIM
        and k[10] == A.COLOURS.WHITE and k[15] == A.COLOURS.DIM,
        "the modules a macro reaches are not lit: " .. S.sent_keys)
  push(6, 1); push(6, 0)
  check(MC.depth(4, "crush") == nil, "K10 + push did not unmap")
  turn(6, 2); turn(6, -2)
  -- a button, and a switch, which has no knob
  a = acts_msg()
  check(a[4][1] == "CLEAN" and a[1][2] == 0, "K10 held does not offer the buttons")
  tap(1); check(MC.sel == 9, "K10 + K1 did not pick the first button")
  key(16, 1)
  a = acts_msg()
  check(a[4][1] == "BYP" and a[4][2] == 0 and a[1][1] == "", "K10 + SHIFT does not offer the switches")
  tap(4); check(MC.depth(9, "bypass") == 1, "K10 + SHIFT + K4 did not map BYPASS")
  tap(4); check(MC.depth(9, "bypass") == nil, "again did not unmap it")
  key(16, 0)
  MC.sel = 4
  key(15, 1); key(15, 0)
  check(S.map and S.map.macro, "MOD tapped while mapping ended it")
  key(10, 0)
  check(S.map == nil and at() == "COLOUR", "letting go of K10 turned the page")
  check(MC.depth(4, "crush") == nil, "a depth turned back to 0 is still mapped")
  -- a macro is modulated like anything else
  tap(10); check(at() == "PERFORM", "K10 tapped did not go to PERFORM")
  MX.pick(3)
  key(15, 1); turn(5, 10); mock.advance_time(1); key(15, 0)
  check(params:get("lfo3_d1") == MX.index_of("macro1"), "MOD + E5 did not modulate macro 1")
  params:set("lfo3_d1", 1); params:set("lfo3_a1", 0)
  -- renamed: the page goes out again
  A.tick(); A.tick(); messages()
  params:set("macro2_name", "GRIT")
  A.tick()
  local pm = find(messages(), 1)
  check(pm and page_msg(pm).slots[2].label == "GRIT", "a new name did not reach achene")
  -- SHIFT + push with K10 held clears one
  key(10, 1); key(16, 1); push(6, 1); push(6, 0); key(16, 0); mock.advance_time(1); key(10, 0)
  check(#MC.map[2] == 0 and #MC.map[1] > 0, "K10 + SHIFT + push did not clear macro 2")
  -- unplugged with a button held: let go
  key(2, 1); cc(100, 127)
  check(params:get("macro10") == 0, "a restart left a button in")
end

-- ------------------------------------------------------------------- dice
tap(6)   -- SWARM 1 GRAIN
local before, other = {}, params:get("p_wet")
for _, sl in ipairs(S.pages[S.page].slots) do before[sl[1]] = params:get(sl[1]) end
params:set("dice_amount", 1)
math.randomseed(7)
key(16, 1); tap(1); key(16, 0)
local moved = 0
for id, v in pairs(before) do if params:get(id) ~= v then moved = moved + 1 end end
check(moved >= 3, "DICE moved only " .. moved .. " params")
check(params:get("p_wet") == other, "DICE touched a param off the page")
key(16, 1); tap(2); key(16, 0)
for id, v in pairs(before) do
  check(params:get(id) == v, "UNDO did not restore " .. id)
end
params:set("dice_amount", 0.3)

-- -------------------------------------------------------- SHIFT+push reset
tap(8); tap(6)   -- SWARM 1 GRAIN: E6 is SIZE
local spec = params:lookup_param("m_size").controlspec
params:set_raw("m_size", 0.9)
key(16, 1); push(6, 1); push(6, 0); key(16, 0)
check(math.abs(params:get("m_size") - spec.default) < 1e-6, "SHIFT + push did not reset SIZE")

-- -------------------------------------------------------------------- TEMP
do
  local v0 = params:get("m_size")
  params:set("m_win_start", 0.2); params:set("m_win_end", 0.4)
  key(14, 1)
  turn(6, 20)
  params:set("m_win_start", 0.8)            -- pushes the end up
  check(params:get("m_size") ~= v0, "nothing turned during TEMP")
  mock.advance_time(1)
  key(14, 0)
  check(params:get("m_size") == v0, "TEMP did not put SIZE back")
  check(math.abs(params:get("m_win_start") - 0.2) < 1e-9
        and math.abs(params:get("m_win_end") - 0.4) < 1e-9, "TEMP did not put the window back")
  params:set("m_win_start", 0); params:set("m_win_end", 1)
  -- two taps latch it, a third ends it
  tap(14); mock.advance_time(0.1); tap(14)
  check(S.temp and S.temp.latched, "two taps did not latch TEMP")
  turn(6, 20)
  mock.advance_time(1)
  check(params:get("m_size") ~= v0, "latched TEMP let go by itself")
  tap(14)
  check(S.temp == nil and params:get("m_size") == v0, "a tap did not end a latched TEMP")
  mock.advance_time(1)
  -- a punch-in held across TEMP's start is not what TEMP goes back to
  params:set("m_reverse", 0.2)
  key(16, 1); key(3, 1)
  key(14, 1); mock.advance_time(1)
  key(3, 0); key(16, 0)
  key(14, 0)
  check(math.abs(params:get("m_reverse") - 0.2) < 1e-9, "TEMP kept a punch-in's REVERSE")
  -- and one still held when TEMP ends stays in, then goes back
  key(14, 1); mock.advance_time(1)
  key(16, 1); key(3, 1)
  key(14, 0)
  check(params:get("m_reverse") == 1, "TEMP's end took a held punch-in away")
  key(3, 0); key(16, 0)
  check(math.abs(params:get("m_reverse") - 0.2) < 1e-9, "the punch-in did not go back after TEMP")
  params:set("m_reverse", 0)
end

-- --------------------------------------------------------------- SNAPSHOTS
do
  tap(11)
  local st = snap_state()
  st.sel = 1
  turn(5, 6); check(st.sel == 7, "E5 did not move the slot")
  turn(6, 1); check(st.sel == 22, "E6 did not move a row")
  local had = snap_occupied(22)
  scene_table()[22] = nil
  local size = params:get("m_size")
  tap(1)
  check(params:get("m_size") == size and st.last ~= 22, "LOAD loaded an empty slot")
  tap(4)
  check(not snap_occupied(22), "a tap on SAVE saved")
  key(4, 1); mock.advance_time(0.7); key(4, 0)
  check(snap_occupied(22), "a hold on SAVE did not save")
  tap(3)
  check(snap_occupied(22), "a tap on CLEAR cleared")
  -- NAME is to read, LAUNCH is a choice, and LOAD says what it did
  snap_set_name(22, "dawn"); turn(7, 5)
  check(snap_name(22) == "dawn", "turning NAME changed it")
  turn(8, 1); check(params:get("snap_launch") > 1, "E8 did not move LAUNCH")
  params:set("snap_launch", 3)
  local beats, sleep = clock.get_beats, clock.sleep
  clock.get_beats = function() return 1 end
  clock.get_beat_sec = function() return 0.5 end
  clock.sleep = function() coroutine.yield() end
  tap(1); check(st.next == 22, "LOAD did not wait for the bar")
  tap(1); check(st.next == nil, "LOAD again did not call it off")
  clock.get_beats, clock.sleep = beats, sleep
  params:set("snap_launch", 1)
  key(3, 1); mock.advance_time(0.7); key(3, 0)
  check(not snap_occupied(22), "a hold on CLEAR did not clear")
  params:set("m_lock", 1)
  st.sel = 1
  tap(6)
end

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
mock.midi_in(1, { 0xB0 | 15, 46, 127 })          -- K6 on achene's channel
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
S.page = 2
S.dirty = true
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
  for i = 1, math.min(4, t.total - t.top + 1) do
    local row = { name = r.str(), amt = {} }
    for s = 1, MX.NSRC do row.amt[s] = r.byte() end
    t.rows[i] = row
  end
  return t
end
do
  local mp
  for i, pg in ipairs(S.pages) do if pg.matrix then mp = i end end
  check(mp ~= nil, "achene has no MOD MATRIX page")
  S.page = mp; S.dirty = true
  A.tick()
  local msgs = messages()
  local pm, mm = find(msgs, 1), find(msgs, 7)
  check(pm and page_msg(pm).name == "MOD MATRIX", "no PAGE for MOD MATRIX")
  local t = mm and matrix_msg(mm)
  check(t and t.total == 1 and t.rows[1].name == "+ ADD", "an empty MATRIX is not just + ADD")
  -- E8: a destination for the new row; E6: LFO 1; E7: its amount
  turn(6, -10)                             -- the names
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
  -- more rows than four: the window follows the cursor
  for i = 1, 6 do turn(5, 50); turn(8, 1) end
  A.tick()
  t = matrix_msg(find(messages(), 7) or { bytes = {} })
  check(t.total == 7 and t.top == 3 and t.cursor == 4, "MATRIX's window did not follow the cursor: "
        .. t.total .. " " .. t.top .. " " .. t.cursor)
  for i = 1, 6 do turn(5, -50); key(16, 1); push(8, 1); push(8, 0); key(16, 0) end

  -- MOD held: how far a knob is turned is the depth
  local function map_msg()
    local m = find(messages(), 10)
    if not m then return nil end
    local r = reader(m.bytes)
    local o = { on = r.byte() == 1 }
    if o.on then o.name = r.str(); for i = 1, 8 do o[i] = { r.byte(), r.byte() } end end
    return o
  end
  MX.pick(2)
  tap(7)                                   -- RESONATOR
  A.tick(); messages()
  local wet = params:get("p_wet")
  key(15, 1)
  A.tick()
  local m = map_msg()
  check(m and m.on and m.name == "LFO 2" and m[8][1] == 0, "MOD held sent no MAP for LFO 2")
  turn(12, 20)
  check(params:get("lfo2_d1") == MX.index_of("p_wet"), "MOD + WET did not route LFO 2 to it")
  check(math.abs(MX.depth(2, "p_wet") - 0.2) < 1e-6, "twenty detents are not a depth of 20 %: "
        .. tostring(MX.depth(2, "p_wet")))
  check(params:get("p_wet") == wet, "the mapped knob also turned WET")
  A.tick()
  m = map_msg()
  check(m and m[8][1] == 1 and m[8][2] == 20, "MAP does not show the depth")
  local k = {}
  S.keys_dirty = true; A.tick()
  for v in S.sent_keys:gmatch("%d+") do k[#k + 1] = tonumber(v) end
  check(k[7] == A.COLOURS.MAGENTA and k[8] == A.COLOURS.DIM and k[15] == A.COLOURS.MAGENTA,
        "MOD held does not light the modules LFO 2 reaches: " .. S.sent_keys)
  turn(12, -40)
  check(math.abs(MX.depth(2, "p_wet") + 0.2) < 1e-6, "a depth does not go negative")
  mock.advance_time(1); key(15, 0)
  check(at() == "RESONATOR", "letting go of MOD after mapping turned the page")
  check(S.map == nil, "MOD let go is still mapping")
  -- what is modulated is marked, where it is
  mock.metros[2].event(); mock.advance_time(0.2); mock.metros[2].event()
  S.sent_marks = ""; A.tick(); A.tick()
  local mk = find(messages(), 9)
  check(mk and mk.bytes[15] == 1 and mk.bytes[1] == 2, "MARKS is wrong: " .. table.concat(mk and mk.bytes or {}, ","))
  -- a push takes it away
  key(15, 1); push(12, 1); push(12, 0); mock.advance_time(1); key(15, 0)
  check(params:get("lfo2_d1") == 1 and params:get("lfo2_a1") == 0, "MOD + push did not remove the route")
  -- turned back to nothing: no route left behind
  key(15, 1); turn(12, 3); turn(12, -3); key(15, 0)
  check(params:get("lfo2_d1") == 1, "a depth turned back to 0 kept its slot")
  -- four routes, and a fifth: FULL, nothing lost
  key(15, 1); for _, e in ipairs({ 5, 6, 7, 8, 12 }) do turn(e, 5) end; key(15, 0)
  for k, id in ipairs({ "p_freq", "p_structure", "p_bright", "p_damp" }) do
    check(params:get("lfo2_d" .. k) == MX.index_of(id), "LFO 2's route " .. k .. " is not " .. id)
  end
  check(MX.said and MX.said.text == "L2 FULL", "a fifth route did not say FULL")
  -- the source's page has them under their names, and push + turn moves one
  do
    local page
    for _, pg in ipairs(S.pages) do if pg.source then page = pg end end
    local slots = page.pick()
    check(#slots == 8 and slots[8][1] == "lfo2_a4" and slots[8][2] == "F.DAMP" and slots[8][3] == "lfo2_d4",
          "LFO 2's page does not name its fourth destination")
    check(page.pick() == slots, "the source's page is sent again though nothing changed")
  end
  key(15, 1); for e = 5, 8 do push(e, 1) end; key(15, 0)
  for e = 5, 8 do push(e, 0) end
  check(params:get("lfo2_d4") == 1, "a push did not take the fourth route off")
  -- a tap: MOD MATRIX, then the source's page; a source picked: its page
  mock.advance_time(1)
  tap(15); check(at() == "MOD MATRIX", "a tap on MOD did not go to MOD MATRIX")
  tap(15); A.tick(); check(at() == "LFO 2", "MOD again did not go to LFO 2: " .. at())
  tap(2); A.tick(); check(at() == "LFO 3" and S.pages[S.page].slots[1][1] == "lfo3_rate",
                          "SRC + did not go to LFO 3")
  tap(7)
  key(15, 1); tap(1); mock.advance_time(1); key(15, 0); A.tick()
  check(at() == "LFO 2", "a source picked with MOD held did not open its page")
  -- LEARN, as armed on the norns, takes achene's knobs too
  MX.pick(4); MX.arm(); tap(7); turn(12, 1)
  check(params:get("lfo4_d1") == MX.index_of("p_wet") and params:get("lfo4_a1") == MX.LEARN_AMT,
        "LEARN did not take achene's knob")
  check(params:get("p_wet") == wet, "the learnt knob also turned WET")
  params:set("lfo4_d1", 1); params:set("lfo4_a1", 0)
  -- the header's word comes over as a popup
  A.tick(); messages()
  MX.say("L3 FULL")
  A.tick()
  local pp = find(messages(), 5)
  check(pp and reader(pp.bytes).str() == "MOD MATRIX", "MX.say did not pop up on achene")
  S.page = 1; S.dirty = true
end

-- ---------------------------------------------------------------- settings
params:set("achene_dev", 5)
do
  local f = io.open(SETTINGS, "r")
  local line = f and f:read("l")
  if f then f:close() end
  check(line == "2 5 16 2", "achene.txt says " .. tostring(line) .. ", not 2 5 16 2")
end
-- ----------------------------------------------------------------- cleanup
params:set("m_reverse", 0.4)
PORT = 5   -- where the settings test left achene
key(16, 1); key(3, 1); key(16, 0)
check(params:get("m_reverse") == 1, "REVERSE ALL is not in before cleanup")
tap(10); key(4, 1)
check(params:get("macro12") == 1, "CLEAN is not in before cleanup")
key(14, 1); params:set("m_size", 0.9)
mock.midi_port(5).sent = {}
cleanup()
check(params:get("macro12") == 0, "cleanup left a button in")
check(math.abs(params:get("m_reverse") - 0.4) < 1e-9, "cleanup left REVERSE punched in")
check(params:get("m_size") ~= 0.9, "cleanup left TEMP's changes in")
do
  local sent = mock.midi_port(5).sent
  local last = sent[#sent]
  check(last and last[5] == 6, "cleanup did not say BYE to achene")
end

-- -------------------------------------------------------------------- LITE
local n2 = 0
for _, pg in ipairs(S.pages) do if pg.sw == 2 then n2 = n2 + 1 end end
if LITE then
  check(n2 == 0, "LITE has swarm 2 pages")
  check(S.globals[3][1] == "m_swarm", "LITE's E3 is not SWARM")
else
  check(n2 == 4, "FULL is missing swarm 2 pages")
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
