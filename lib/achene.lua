-- achene: hands-on control of pappus from an achene controller.
--
-- achene (vfmod.com/achene) is a MIDI controller run by Lua scripts: twelve
-- push encoders, sixteen lit keys and a 128 x 64 screen. Its script for pappus
-- (achene/lib/pappus.lua in this repository) is a THIN SURFACE: it sends what is
-- touched and draws what it is told. Everything about pappus - the pages, the
-- parameters on them, their names and how their values read - lives here, so
-- the two can't drift apart when pappus changes, and the screen shows the
-- value exactly as the norns would ("1/16", "-12.00 st"), not a guess at it
-- from a CC number.
--
-- THE PROTOCOL, on one MIDI channel (PARAMS > ACHENE > channel, 16 default):
--
--   achene -> pappus, control changes:
--     CC 1-12    encoder n turned: 64 + detents (63 one left, 66 two right)
--     CC 21-32   encoder n pushed (127) / released (0)
--     CC 41-56   key n pressed (127) / released (0)
--     CC 100     hello: send everything again (achene sends it at start-up)
--
--   pappus -> achene, SysEx F0 7D 50 41 <cmd> ... F7 (7D is the ID for
--   non-commercial use; 50 41 is "PA"). Strings are 7-bit ASCII, ended by 0.
--     01 PAGE    index, count, name, then 8 slots of: label, value, pos, kind
--     02 VALUE   slot (1-8), value, pos, kind
--     03 KEYS    16 colours, one per key (see COLOURS below)
--     04 STATUS  cpu %, governor level, LITE (0/1); every second, changed or
--                not, so achene can tell when pappus has gone quiet
--     05 POPUP   label, value, pos, kind: one of the global encoders moved,
--                or what a key just did (LOCK 1 ON, DICE 30%, ...)
--     06 BYE     (nothing): pappus is stopping
--     07 MATRIX  the MOD MATRIX page's grid: learn source (0 none), column
--                (0 the names, 1-9 the sources), cursor row (1-5, in the
--                rows shown), rows in all, first row shown, then for each
--                row shown (up to 5): name, and 9 amounts (0 no route,
--                1-127 = -1..+1, 64 is a route at 0). After a PAGE whose
--                name is "MOD MATRIX"; achene draws it instead of slots.
--   pos is 0-127; kind 0 a level, 1 bipolar (drawn from the middle), 2 a
--   choice (no bar), 3 a switch, 4 whole steps (a level, as VOICES). achene
--   accelerates fast turns of kinds 0 and 1 only: a choice or a count
--   should go one detent at a time.
--
-- WHY CCs ONE WAY AND SYSEX THE OTHER. Encoders are relative, so pappus
-- applies a turn with params:delta, at the parameter's own resolution - no
-- 7-bit steps, no jump when the norns has moved a value meanwhile. The way
-- back needs text, which only SysEx carries. Nothing comes in as SysEx: a
-- norns hands incoming SysEx to a script in pieces, so a CC is the safer
-- hello.
--
-- THE LAYOUT, as achene's panel is drawn:
--
--   E1  page          E2  SOS 1         E3  SOS 2 (LITE: SWARM)  E4  OUT
--   E5-E12            the page's eight parameters, two rows of four as the
--                     encoders sit; push and turn for fine steps
--   K1-K4             jump to a module: SWARM, RESONATOR, DELAY/COLOUR,
--                     SPACE/SIGNAL/MOD (again: the next page of that group)
--   K5  LOCK 1        K6  LOCK 2        K7  RES FREEZE    K8  DELAY HOLD
--   K9  COLOUR BYPASS K10 LFO BYPASS    K11 DICE page     K12 UNDO dice
--   K13 REVERSE while held (punch-in)   K14 FREEZE while held: both buffers
--                                       locked and the delay held
--   K15 LEARN: hold it and turn a knob, and that parameter becomes the
--       MOD MATRIX source's destination (the source last picked there)
--   K16 SHIFT: turns are fine, a push resets to default
--
-- On MOD MATRIX, E5 moves between rows, E6 between columns, E7 sets the
-- amount (on a name: the destination), E8 the row's destination. SHIFT and
-- a push on E7 removes the route, on E8 the row.
--
-- Global, not local: the script's main chunk is at Lua's 200-local ceiling.

local A = {}

local SYSEX = { 0xF0, 0x7D, 0x50, 0x41 }
local CMD = { PAGE = 1, VALUE = 2, KEYS = 3, STATUS = 4, POPUP = 5, BYE = 6,
              MATRIX = 7 }
local CC_ENC, CC_PUSH, CC_KEY, CC_HELLO = 0, 20, 40, 100
local SHIFT, LEARN = 16, 15

-- key colours, as indexes into achene's palette (achene/lib/pappus.lua)
local C = { OFF = 0, DIM = 1, WHITE = 2, AMBER = 3, RED = 4, GREEN = 5,
            BLUE = 6, CYAN = 7, MAGENTA = 8 }
A.COLOURS = C

-- The pages. group: which of K1-K4 reaches it. swarm2: only on FULL. Labels
-- are short because achene gives each slot a quarter of 128 pixels.
-- A swarm's GRAIN page is its TAPE page while its PLAY is TAPE (`play`):
-- A.tick swaps `slots` and `name` between the two sets below, the way the
-- norns page swaps its cells. MODE (PLAY) is also on the BUFFER page, so
-- it can be reached from either.
local function swarm_page(n, p, rate_id, swarm2)
  local grain = {
    { p .. "_pitch", "PITCH" }, { p .. "_size", "SIZE" }, { rate_id, "RATE" },
    { p .. "_spray", "SPRAY" }, { p .. "_scan", "SLIDE" }, { p .. "_contour", "SHAPE" },
    { p .. "_reverse", "REV" }, { p .. "_swarm", "SWARM" } }
  local tape = {
    { p .. "_speed", "SPEED" }, { p .. "_tpitch", "PITCH" },
    { p .. "_tsync", "SYNC" }, { p .. "_txfade", "XFADE" },
    { p .. "_sos", "SOS" }, { p .. "_win_start", "WIN.ST" },
    { p .. "_win_end", "WIN.EN" }, { p .. "_play", "MODE" } }
  return { name = "SWARM " .. n .. " GRAIN", group = 1, swarm2 = swarm2,
           slots = grain, grain = grain, tape = tape, play = p .. "_play",
           grain_name = "SWARM " .. n .. " GRAIN", tape_name = "SWARM " .. n .. " TAPE" }
end

local ALL_PAGES = {
  swarm_page(1, "m", "m_rate", false),
  { name = "SWARM 1 BUFFER", group = 1, slots = {
    { "m_sos", "SOS" }, { "m_src", "SRC" }, { "m_buflen", "BUFFR" },
    { "m_win_start", "WIN.ST" }, { "m_win_end", "WIN.EN" },
    { "m_voices", "VOICES" }, { "m_play", "MODE" }, { "m_tilt", "TILT" } } },
  swarm_page(2, "n", "n_rate_div", true),
  { name = "SWARM 2 BUFFER", group = 1, swarm2 = true, slots = {
    { "n_sos", "SOS" }, { "n_src", "SRC" }, { "n_buflen", "BUFFR" },
    { "n_win_start", "WIN.ST" }, { "n_win_end", "WIN.EN" },
    { "n_voices", "VOICES" }, { "n_play", "MODE" }, { "n_tilt", "TILT" } } },
  { name = "RESONATOR", group = 2, slots = {
    { "p_freq", "FREQ" }, { "p_structure", "STRUCT" }, { "p_bright", "BRIGHT" },
    { "p_damp", "DAMP" }, { "p_pos", "POS" }, { "p_model", "MODEL" },
    { "p_grain", "GRAIN" }, { "p_wet", "WET" } } },
  { name = "DELAY", group = 3, slots = {
    { "s_rate", "TIME" }, { "s_feedback", "FDBK" }, { "s_spread", "SPREAD" },
    { "s_euclid", "EUCLID" }, { "s_steps", "STEPS" }, { "s_tilt", "TILT" },
    { "s_diffuse", "DIFF" }, { "s_wet", "WET" } } },
  { name = "COLOUR", group = 3, slots = {
    { "drive", "DRIVE" }, { "crush", "CRUSH" }, { "crush_mode", "C.MODE" },
    { "loss", "LOSS" }, { "noise", "NOISE" }, { "noise_type", "N.TYPE" },
    { "noise_tone", "N.TONE" }, { "k_wow", "WOW" } } },
  { name = "SPACE", group = 4, slots = {
    { "r_verb", "VERB" }, { "r_decay", "TIME" }, { "r_shimmer", "SHINE" },
    { "r_shimmer_mode", "S.INT" }, { "mx_comp", "COMP" },
    { "mx_limit", "LIMIT" }, { "mx_out", "OUT" }, { "dice_amount", "DICE" } } },
  -- no slots: the grid comes in its own message (send_matrix), and the
  -- encoders drive A.matrix (the script's MX) directly
  { name = "MOD MATRIX", group = 4, matrix = true, slots = {} },
  { name = "SIGNAL", group = 4, slots = {
    { "p_in1", "RES 1" }, { "p_in2", "RES 2" }, { "s_in1", "DLY 1" },
    { "s_in2", "DLY 2" }, { "k_in1", "COL 1" }, { "k_in2", "COL 2" },
    { "o_in1", "DIR 1" }, { "o_in2", "DIR 2" } } },
  { name = "MOD", group = 4, slots = {
    { "env_atk", "ATK" }, { "env_rel", "REL" }, { "env_src", "SRC" },
    { "env_sens", "SENS" }, { "mod_hold", "HOLD" }, { "mod_bypass", "BYPASS" },
    { "cpu_budget", "BUDGET" }, { "s_pspread", "P.SPRD" } } },
}

-- E2-E4: the performance knobs, whatever page is up
local GLOBALS_FULL = { [2] = { "m_sos", "SOS 1" }, [3] = { "n_sos", "SOS 2" },
                       [4] = { "mx_out", "OUT" } }
local GLOBALS_LITE = { [2] = { "m_sos", "SOS" }, [3] = { "m_swarm", "SWARM" },
                       [4] = { "mx_out", "OUT" } }

-- K5-K10: switches, each an off/on option param, and its lit colour
-- (the third field names it in the popup a press brings up)
local TOGGLES = {
  [5] = { "m_lock", C.AMBER, "LOCK 1" },
  [6] = { "n_lock", C.AMBER, "LOCK 2", swarm2 = true },
  [7] = { "p_freeze", C.CYAN, "RES FREEZE" }, [8] = { "s_hold", C.BLUE, "DELAY HOLD" },
  [9] = { "bypass", C.RED, "COLOUR BYPASS" }, [10] = { "mod_bypass", C.MAGENTA, "LFO BYPASS" },
}
local GROUP_COLOUR = { C.GREEN, C.CYAN, C.BLUE, C.MAGENTA }

-- what the script tells us, set by A.setup
A.status_fn = nil   -- returns cpu %, governor level
A.dice_fn = nil     -- dice(ids, amount) -> undo list; nil: no dice
A.matrix = nil      -- the script's MX (pappus.lua): the MOD MATRIX page

local S = {
  on = false, port = 0, ch = 16, dev = nil,
  pages = {}, page = 1, globals = GLOBALS_FULL,
  sent = {}, raw = {}, n = 0, keys_dirty = false, sent_keys = "", sent_status = "", dirty = true,
  held = {}, pushed = {}, undo = nil, punch = {},
}
A.state = S   -- for tests

-- ---------------------------------------------------------------------------
-- reading a parameter the way achene draws it
-- ---------------------------------------------------------------------------

-- the param, or nil (lookup_param raises on an unknown id)
local function param(id)
  if not id then return nil end
  local ok, p = pcall(params.lookup_param, params, id)
  return ok and p or nil
end

local function exists(id) return param(id) ~= nil end

-- value text, pos 0-127, kind
local function describe(id)
  local p = param(id)
  if not p then return "--", 0, 2 end
  local text = params:string(id) or ""
  local pos, kind = 0, 2
  -- by shape, not by p.t, as the script's own is_option/is_number do
  if p.options then                             -- option
    local n = #p.options
    pos = n > 1 and (params:get(id) - 1) / (n - 1) or 0
    kind = (n == 2 and p.options[1] == "off") and 3 or 2
  elseif p.controlspec then                     -- control
    pos = params:get_raw(id)
    local r = p.controlspec
    kind = (r.minval < 0 and r.maxval > 0) and 1 or 0
  elseif p.min and p.max then                   -- number
    pos = p.max > p.min and (params:get(id) - p.min) / (p.max - p.min) or 0
    kind = 4
  end
  return text, math.floor(util.clamp(pos, 0, 1) * 127 + 0.5), kind
end

-- ---------------------------------------------------------------------------
-- sending
-- ---------------------------------------------------------------------------

local function push_str(t, s)
  s = tostring(s or "")
  for i = 1, math.min(#s, 16) do
    local b = s:byte(i)
    t[#t + 1] = (b < 32 or b > 126) and 63 or b   -- "?" for anything odd
  end
  t[#t + 1] = 0
end

local function sysex(cmd, body)
  if not S.dev then return end
  local t = { SYSEX[1], SYSEX[2], SYSEX[3], SYSEX[4], cmd }
  for i = 1, #body do t[#t + 1] = body[i] & 0x7F end
  t[#t + 1] = 0xF7
  S.dev:send(t)
end

-- body helpers append to a table and return it, so a message is one table
local function body_value(t, id)
  local text, pos, kind = describe(id)
  push_str(t, text)
  t[#t + 1] = pos
  t[#t + 1] = kind
  return text .. "|" .. pos
end

local function send_page()
  local pg = S.pages[S.page]
  local t = { S.page, #S.pages }
  push_str(t, pg.name)
  for i = 1, 8 do
    local sl = pg.slots[i]
    push_str(t, sl and sl[2] or "")
    S.sent[i] = body_value(t, sl and sl[1])
    S.raw[i] = sl and exists(sl[1]) and params:get(sl[1]) or nil
  end
  sysex(CMD.PAGE, t)
end

local function send_value(i)
  local sl = S.pages[S.page].slots[i]
  -- the raw value first: formatting all eight 25 times a second was most of
  -- an idle tick (0.5 ms on a Pi 3)
  if not (sl and exists(sl[1])) then return end
  local v = params:get(sl[1])
  if v == S.raw[i] then return end
  S.raw[i] = v
  local t = { i }
  local key = body_value(t, sl and sl[1])
  if key ~= S.sent[i] then
    S.sent[i] = key
    sysex(CMD.VALUE, t)
  end
end

local function popup(n)
  local g = S.globals[n]
  if not (g and exists(g[1])) then return end
  local t = {}
  push_str(t, g[2])
  body_value(t, g[1])
  sysex(CMD.POPUP, t)
end

-- a popup that says what a key did: a switch ON/OFF, or a word (kind 2)
local function say(label, text, kind, pos)
  local t = {}
  push_str(t, label)
  push_str(t, text)
  t[#t + 1] = pos or 0
  t[#t + 1] = kind or 2
  sysex(CMD.POPUP, t)
end
local function say_switch(label, is_on)
  say(label, is_on and "ON" or "OFF", 3, is_on and 127 or 0)
end

local function on(id)
  return exists(id) and params:get(id) == 2
end

local function key_colours()
  local k = {}
  for i = 1, 16 do k[i] = C.OFF end
  local g = S.pages[S.page].group
  for i = 1, 4 do
    k[i] = (g == i) and GROUP_COLOUR[i] or C.DIM
  end
  for n, tg in pairs(TOGGLES) do
    if exists(tg[1]) and not (tg.swarm2 and LITE) then
      k[n] = on(tg[1]) and tg[2] or C.DIM
    end
  end
  k[11] = C.DIM
  k[12] = S.undo and C.WHITE or C.OFF
  k[13] = S.punch.reverse and C.RED or C.DIM
  k[14] = S.punch.freeze and C.CYAN or C.DIM
  if A.matrix then k[LEARN] = A.matrix.learn and C.MAGENTA or C.DIM end
  k[SHIFT] = S.held[SHIFT] and C.WHITE or C.DIM
  return k
end

local function send_keys(force)
  local k = key_colours()
  local s = table.concat(k, ",")
  if force or s ~= S.sent_keys then
    S.sent_keys = s
    sysex(CMD.KEYS, k)
  end
end

local function send_status(force)
  if not A.status_fn then return end
  local cpu, gov = A.status_fn()
  local t = { util.clamp(math.floor((cpu or 0) + 0.5), 0, 127),
              util.clamp(gov or 0, 0, 127), LITE and 1 or 0 }
  local s = table.concat(t, ",")
  if force or s ~= S.sent_status then
    S.sent_status = s
    sysex(CMD.STATUS, t)
  end
end

-- The MOD MATRIX grid, the five rows norns shows too. Sent whole when it
-- changes: it is small (under 100 bytes), and a route moving changes rows.
local function send_matrix(force)
  local M = A.matrix
  if not M then return end
  local _, rows = M.scroll()
  local last = math.min(#rows, M.top + M.ROWS - 1)
  local t = { M.learn or 0, M.col, M.row - M.top + 1, math.min(#rows, 127), M.top }
  for r = M.top, last do
    local di = rows[r]
    push_str(t, di == 0 and "+ ADD" or M.dest_name(di))
    for s = 1, M.NSRC do
      local a = di > 0 and M.route(s, di)
      t[#t + 1] = a and util.clamp(math.floor(params:get(a) * 63 + 0.5) + 64, 1, 127) or 0
    end
  end
  local key = table.concat(t, ",")
  if force or key ~= S.sent_matrix then
    S.sent_matrix = key
    sysex(CMD.MATRIX, t)
  end
end

-- 25 times a second: what changed since the last look goes out
function A.tick()
  -- an unplug is only visible once norns has updated its ports, after the
  -- remove callback returns: look again on the next tick
  if S.rescan then S.rescan = false; A.connect() end
  if not (S.on and S.dev) then return end
  -- the GRAIN page becomes the TAPE page and back with its swarm's PLAY
  local pg = S.pages[S.page]
  if pg and pg.play then
    local tape = exists(pg.play) and params:get(pg.play) == 2
    local want = tape and pg.tape or pg.grain
    if pg.slots ~= want then
      pg.slots = want
      pg.name = tape and pg.tape_name or pg.grain_name
      S.dirty = true
    end
  end
  -- what MX said in the norns header (FULL, LEARN, a route learnt), as a
  -- popup here too
  local M = A.matrix
  if M and M.said and M.said ~= S.said then
    S.said = M.said
    say("MOD MATRIX", M.said.text)
  end
  if S.dirty then
    S.dirty = false
    send_page()
    if pg.matrix then send_matrix(true) end
    send_keys(true)
    send_status(true)
    return
  end
  if pg.matrix then
    send_matrix(false)
  else
    for i = 1, 8 do send_value(i) end
  end
  -- the keys follow a press here at once, a change on the norns within 0.2 s
  S.n = S.n + 1
  if S.keys_dirty or S.n % 5 == 0 then
    S.keys_dirty = false
    send_keys(false)
  end
end

-- ---------------------------------------------------------------------------
-- receiving
-- ---------------------------------------------------------------------------

local function goto_page(i)
  S.page = util.clamp(i, 1, #S.pages)
  S.dirty = true
end

local function group_key(g)
  -- first page of the group, or the next one if already in it
  local cur = S.pages[S.page]
  if cur.group == g then
    local i = S.page % #S.pages + 1
    while S.pages[i].group ~= g do i = i % #S.pages + 1 end
    goto_page(i)
  else
    for i, pg in ipairs(S.pages) do
      if pg.group == g then goto_page(i); return end
    end
  end
end

local function turn(id, d, fine)
  local p = param(id)
  if not p then return end
  if p.controlspec and fine then
    params:delta(id, d * 0.1)
  else
    params:delta(id, d)
  end
end

local function page_ids()
  local ids = {}
  for _, sl in ipairs(S.pages[S.page].slots) do
    if exists(sl[1]) then ids[#ids + 1] = sl[1] end
  end
  return ids
end

local function dice()
  if not A.dice_fn then return end
  local amount = params:get("dice_amount")
  S.undo = A.dice_fn(page_ids(), amount)
  say(S.pages[S.page].name, "DICE " .. math.floor(amount * 100 + 0.5) .. "%")
end

local function undo()
  if not S.undo then say("UNDO", "nothing") return end
  for i = #S.undo, 1, -1 do params:set(S.undo[i][1], S.undo[i][2]) end
  S.undo = nil
  say("UNDO", "DICE")
end

-- punch-ins: set while held, put back on release
local function punch(name, z, sets)
  if z == 1 then
    if S.punch[name] then return end
    local back = {}
    for _, kv in ipairs(sets) do
      if exists(kv[1]) then
        back[#back + 1] = { kv[1], params:get(kv[1]) }
        params:set(kv[1], kv[2])
      end
    end
    S.punch[name] = back
  elseif S.punch[name] then
    for _, kv in ipairs(S.punch[name]) do params:set(kv[1], kv[2]) end
    S.punch[name] = nil
  end
end

-- MOD MATRIX on achene's encoders: E5 row, E6 column, E7 the value (as
-- E3 on norns), E8 the destination wherever the cursor is
local function matrix_enc(n, d)
  local M = A.matrix
  if n == 5 then M.enc(1, d)
  elseif n == 6 then M.enc(2, d)
  elseif n == 7 then M.enc(3, d)
  elseif n == 8 then
    local c = M.col
    M.col = 0
    M.enc(3, d)
    M.col = c
  end
end

local function key(n, z)
  S.held[n] = (z == 1) or nil
  S.keys_dirty = true
  -- LEARN while held: armed for the source last picked on MOD MATRIX, and
  -- let go of on release if no knob was turned
  if n == LEARN and A.matrix then
    local M = A.matrix
    if z == 1 then
      if not M.learn then M.arm() end
    elseif M.learn then
      M.arm()
    end
  end
  if n == 13 then
    punch("reverse", z, { { "m_reverse", 1 }, { "n_reverse", 1 } })
    say_switch("REVERSE ALL", z == 1)
  elseif n == 14 then
    punch("freeze", z, { { "m_lock", 2 }, { "n_lock", 2 }, { "s_hold", 2 } })
    say_switch("FREEZE ALL", z == 1)
  end
  if z ~= 1 then return end
  if n <= 4 then
    group_key(n)
  elseif TOGGLES[n] then
    local id = TOGGLES[n][1]
    if exists(id) and not (TOGGLES[n].swarm2 and LITE) then
      params:set(id, on(id) and 1 or 2)
      say_switch(TOGGLES[n][3], on(id))
    end
  elseif n == 11 then
    dice()
  elseif n == 12 then
    undo()
  end
end

local function enc(n, d)
  local fine = S.held[SHIFT] or S.pushed[n]
  local M = A.matrix
  if n == 1 then
    goto_page(S.page + (d > 0 and 1 or -1))
  elseif M and M.learn and S.held[LEARN] then
    -- K15 held: the knob's parameter is learnt, not turned
    local id
    if n <= 4 then
      id = S.globals[n] and S.globals[n][1]
    elseif not S.pages[S.page].matrix then
      local sl = S.pages[S.page].slots[n - 4]
      id = sl and sl[1]
    end
    if id then M.touch(id) end
  elseif n <= 4 then
    local g = S.globals[n]
    if g then turn(g[1], d, fine); popup(n) end
  elseif M and S.pages[S.page].matrix then
    matrix_enc(n, d)
  else
    local sl = S.pages[S.page].slots[n - 4]
    if sl then turn(sl[1], d, fine) end
  end
end

local function enc_push(n, z)
  S.pushed[n] = (z == 1) or nil
  -- on MOD MATRIX, SHIFT and a push resets as elsewhere: the route (E7) or
  -- the whole row (E8) goes
  if z == 1 and S.held[SHIFT] and A.matrix and S.pages[S.page].matrix then
    local M = A.matrix
    if n == 7 then M.remove()
    elseif n == 8 then
      local c = M.col
      M.col = 0
      M.remove()
      M.col = c
    end
    return
  end
  if z == 1 and S.held[SHIFT] and n >= 5 then
    local sl = S.pages[S.page].slots[n - 4]
    local p = sl and param(sl[1])
    if p then
      if p.set_default then p:set_default()
      elseif p.controlspec then params:set(sl[1], p.controlspec.default)
      elseif p.default ~= nil then params:set(sl[1], p.default) end
    end
  end
end

-- One MIDI message from the port achene is on. True if it was achene's, so
-- the caller doesn't treat it as a note.
function A.handle(port, data)
  if not (S.on and port == S.port and data and data[1]) then return false end
  if data[1] ~= (0xB0 | (S.ch - 1)) then return false end
  local cc, v = data[2], data[3]
  if cc == CC_HELLO then
    S.dirty = true
  elseif cc > CC_ENC and cc <= CC_ENC + 12 then
    if v ~= 64 then enc(cc - CC_ENC, v - 64) end
  elseif cc > CC_PUSH and cc <= CC_PUSH + 12 then
    enc_push(cc - CC_PUSH, v > 0 and 1 or 0)
  elseif cc > CC_KEY and cc <= CC_KEY + 16 then
    key(cc - CC_KEY, v > 0 and 1 or 0)
  else
    return false
  end
  return true
end

-- ---------------------------------------------------------------------------
-- set-up
-- ---------------------------------------------------------------------------

local function build_pages()
  S.pages = {}
  for _, pg in ipairs(ALL_PAGES) do
    if not (pg.swarm2 and LITE) then S.pages[#S.pages + 1] = pg end
  end
  S.globals = LITE and GLOBALS_LITE or GLOBALS_FULL
  S.page = util.clamp(S.page, 1, #S.pages)
end

-- Which port and channel, and whether it's on at all. The port's MIDI
-- events: if it is also the notes port (mi_dev), the script's own handler
-- offers each message here first (see midi_connect); otherwise achene gets
-- the port to itself.
-- AUTO: the port achene is plugged into. norns names a port after the USB
-- device it holds (achene calls itself "achene"), and a port keeps that name
-- after the device is unplugged, so a port only counts while it's connected.
-- nil when no achene is plugged in, or when all 16 ports were taken before it.
local function find_port()
  if not (midi and midi.vports) then return nil end
  for i = 1, 16 do
    local v = midi.vports[i]
    if v and v.connected and type(v.name) == "string" and
       v.name:lower():find("achene", 1, true) then
      return i
    end
  end
  return nil
end
A.find_port = find_port

function A.connect()
  if not A.ready then return end
  local was = S.port
  local mode = params:get("achene")
  S.port = params:get("achene_dev")
  if mode == 3 then
    -- AUTO: on while an achene is plugged in, on whatever port it got. The
    -- device param follows it (silently: it is shown, not chosen, here).
    local found = find_port()
    S.on = found ~= nil
    if found and found ~= S.port then
      S.port = found
      params:set("achene_dev", found, true)
    end
  else
    S.on = mode == 2
  end
  S.ch = params:get("achene_ch")
  S.dev = midi.connect(S.port)
  local notes = params:get("mi_dev")
  if was ~= 0 and was ~= S.port and was ~= notes then
    midi.connect(was).event = nil
  end
  if S.port ~= notes then
    -- its own port: take its events while on, let go of them while off
    S.dev.event = S.on and function(data) A.handle(S.port, data) end or nil
  end
  S.dirty = true
end

-- The three settings belong to the norns and the controller plugged into
-- it, not to a sound: pappus loads no pset at start, so they are kept in
-- their own file (achene.txt in the script's data folder, "on dev ch") and
-- left out of psets, as engine_mode and cpu_budget are.
local function settings_path()
  return norns and norns.state and norns.state.data and
         (norns.state.data .. "achene.txt") or nil
end

local function load_settings()
  local path = settings_path()
  local f = path and io.open(path, "r")
  if not f then return 3, 2, 16 end
  local on, dev, ch = (f:read("l") or ""):match("^(%d+) (%d+) (%d+)")
  f:close()
  on, dev, ch = tonumber(on), tonumber(dev), tonumber(ch)
  if not (on and dev and ch) then return 3, 2, 16 end
  return util.clamp(on, 1, 3), util.clamp(dev, 1, 16), util.clamp(ch, 1, 16)
end

local function save_settings()
  local path = settings_path()
  if not path then return end
  local s = string.format("%d %d %d\n", params:get("achene"),
                          params:get("achene_dev"), params:get("achene_ch"))
  if s == S.saved then return end
  local f = io.open(path, "w")
  if f then f:write(s); f:close(); S.saved = s end
end

function A.add_params()
  local on, dev, ch = load_settings()
  S.saved = string.format("%d %d %d\n", on, dev, ch)
  params:add_separator("achene_sep", "ACHENE")
  params:add_option("achene", "achene control", { "off", "on", "auto" }, on)
  params:add_number("achene_dev", "achene device", 1, 16, dev)
  params:add_number("achene_ch", "achene channel", 1, 16, ch)
  for _, id in ipairs({ "achene", "achene_dev", "achene_ch" }) do
    params:set_action(id, function()
      A.connect()
      if A.ready then save_settings() end
    end)
    if params.set_save then params:set_save(id, false) end
  end
end

function A.setup(opts)
  A.status_fn = opts.status
  A.dice_fn = opts.dice
  A.matrix = opts.matrix
  build_pages()
  A.ready = true
  -- plugging and unplugging: norns calls midi.add after it has given the new
  -- device a port, and midi.remove before it takes the port away. It resets
  -- both to no-ops when the script goes; pappus sets neither itself.
  if midi then
    S.prev_add, S.prev_remove = midi.add, midi.remove
    midi.add = function(d)
      if S.prev_add then S.prev_add(d) end
      A.connect()
    end
    midi.remove = function(d)
      if S.prev_remove then S.prev_remove(d) end
      S.rescan = true
    end
  end
  A.connect()
  if metro and metro.init then
    S.metro = metro.init(function() A.tick() end, 1 / 25)
    if S.metro then S.metro:start() end
    -- forced: the STATUS is also the heartbeat achene listens for
    S.slow = metro.init(function() if S.on and S.dev then send_status(true) end end, 1)
    if S.slow then S.slow:start() end
  end
end

function A.cleanup()
  if S.metro then S.metro:stop() end
  if S.slow then S.slow:stop() end
  for _, b in pairs(S.punch) do
    for _, kv in ipairs(b) do params:set(kv[1], kv[2]) end
  end
  S.punch = {}
  -- achene says "pappus stopped" at once, instead of after the heartbeat
  -- has been missing for a few seconds
  if S.on and S.dev then sysex(CMD.BYE, {}) end
  if S.dev and S.port ~= params:get("mi_dev") then S.dev.event = nil end
  if midi and S.prev_add ~= nil then
    midi.add, midi.remove = S.prev_add, S.prev_remove
    S.prev_add, S.prev_remove = nil, nil
  end
  A.ready = false
end

return A
