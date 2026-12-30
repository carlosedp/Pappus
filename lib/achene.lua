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
--     03 KEYS    16 colours, one per key (see COLOURS below), plus 16 x a
--                brightness: 0 full, 1-7 that many eighths
--     04 STATUS  cpu %, governor level, LITE (0/1); every second, changed or
--                not, so achene can tell when pappus has gone quiet
--     05 POPUP   label, value, pos, kind: one of the global encoders moved,
--                or what a key just did (LOCK 1 ON, DICE 30%, ...)
--     06 BYE     (nothing): pappus is stopping
--     07 MATRIX  the MOD MATRIX page's grid: learn source (0 none), column
--                (0 the names, 1-10 the sources), cursor row (1-5, in the
--                rows shown), rows in all, first row shown, then for each
--                row shown (up to 5): name, and 10 amounts (0 no route,
--                1-127 = -1..+1, 64 is a route at 0). After a PAGE whose
--                name is "MOD MATRIX"; achene draws it instead of slots.
--                Four rows are sent: the K1-K4 names need the fifth's place.
--     08 ACTIONS what K1-K4 do now, 4 times: label ("" nothing), 1 when on.
--                Drawn along the bottom of the screen, over the keys.
--     09 MARKS   8 times, one per slot: flags (1 modulated, 2 has a second
--                value under push + turn), where modulation has it (0-127)
--     0A MAP     MOD held: 1, the source's name, then 8 depths: 0 no
--                route, 1 or 2 one going up or down, and its percent of the
--                parameter's range (0-100). Let go: 0. While a macro is
--                mapped (PERFORM held) the first byte is 2, and the name is
--                the whole title.
--     0B LEVELS  where E2, E3 and E4 are (0-127 each), then what each swarm's
--                buffer is doing: 0 there is no such swarm, 1 no input, 2
--                recording, 3 held (locked, or SOS full), 4 playing a file
--   A controller that doesn't know a command skips it, so 08-0B can be
--   missing on an old one.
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
-- THE LAYOUT: four keys under the screen that do what the screen says, and a
-- row of five under the parameter encoders, one per module.
--
--   E1  page          E2  SOS 1         E3  SOS 2 (LITE: SWARM)  E4  LEVEL
--   E5-E12            the page's eight parameters, two rows of four as the
--                     encoders sit. Push and turn: the second value (a mode,
--                     a scale, FREE's Hz); fine where there is none
--   K5 MATERIAL  K6 GRAIN  K7 RESONATOR  K8 COLOUR  K13 SPACE
--                     (again: the next page of that module; FILTER is
--                     RESONATOR's, DELAY is SPACE's)
--   K9 SWARM 1/2  K10 PERFORM  K11 SNAPSHOTS  K12 SIGNAL
--   K10 PERFORM       held: a knob turned is moved by the macro picked, that
--                     far; pushed, it isn't any more. On the PERFORM page
--                     E5-E12 pick the macro (SHIFT + push clears it), K1-K4
--                     pick a button anywhere. SHIFT + K1-K4 map the page's
--                     switches, which have no knob
--   K1-K4             the page's actions, named on the screen (ACTIONS)
--   K14 TEMP          held: what you change goes back on release. Tapped
--                     twice: stays on until the next tap
--   K15 MOD           held: a knob turned is modulated, that deep, by the
--                     source picked with K1/K2; pushed, it isn't any more.
--                     Tapped: MOD MATRIX, then the source's own page
--   K16 SHIFT         turns are fine, a push resets to default, and K1-K4
--                     are DICE, UNDO, REVERSE ALL and FREEZE ALL everywhere
--
-- On MOD MATRIX, E5 moves between rows, E6 between columns, E7 sets the
-- amount (on a name: the destination), E8 the row's destination. SHIFT and
-- a push on E7 removes the route, on E8 the row.
--
-- Global, not local: the script's main chunk is at Lua's 200-local ceiling.

local A = {}

local SYSEX = { 0xF0, 0x7D, 0x50, 0x41 }
local CMD = { PAGE = 1, VALUE = 2, KEYS = 3, STATUS = 4, POPUP = 5, BYE = 6,
              MATRIX = 7, ACTIONS = 8, MARKS = 9, MAP = 10, LEVELS = 11 }
local CC_ENC, CC_PUSH, CC_KEY, CC_HELLO = 0, 20, 40, 100
local SHIFT, MOD, TEMP, SWARM, PERFORM = 16, 15, 14, 9, 10
local TAP = 0.35   -- s: shorter is a tap, and two within it a double tap

-- key colours, as indexes into achene's palette (achene/lib/pappus.lua)
local C = { OFF = 0, DIM = 1, WHITE = 2, AMBER = 3, RED = 4, GREEN = 5,
            BLUE = 6, CYAN = 7, MAGENTA = 8 }
A.COLOURS = C

-- The pages, in the order the sound goes through them. key: the key that reaches it. sw: whose swarm it is (2 only on
-- FULL). show: which norns page goes with it, for "norns follows". A slot is
-- { param, label, second param, its name }: the second is under push + turn.
-- A slot with `v` instead is not a param (SNAPSHOTS). pick(): the slots and
-- name to use now, for a page that changes with a setting; A.tick asks.
-- Labels are short: a slot is a quarter of 128 pixels.
local function kind_is(kind, sw)
  return function(pg) return pg.kind == kind and (sw == nil or pg.sw == sw) end
end

-- A swarm's GRAIN page is its TAPE page while its MODE is TAPE, the way the
-- norns page swaps its cells. MODE is also on the BUFFER page and on K2.
local function swarm_pages(n, p, sw2)
  local rate = sw2 and { "n_rate_div", "RATE", "n_rate", "RATE LINK" }
                    or { "m_rate", "RATE", "m_rate_free", "RATE FREE" }
  local grain = {
    { p .. "_pitch", "PITCH", "m_scale", "SCALE" }, { p .. "_size", "SIZE" }, rate,
    { p .. "_spray", "SPRAY", p .. "_spray_mode", "SPRAY MODE" },
    { p .. "_scan", "SLIDE", p .. "_scan_mode", "SLIDE MODE" },
    { p .. "_contour", "SHAPE" }, { p .. "_reverse", "REV" },
    { p .. "_swarm", "SWARM", p .. "_swarm_mode", "SWARM MODE" } }
  local tape = {
    { p .. "_speed", "SPEED" }, { p .. "_tpitch", "PITCH" },
    { p .. "_tsync", "SYNC" }, { p .. "_txfade", "XFADE" },
    { p .. "_sos", "SOS" }, { p .. "_win_start", "WIN.ST" },
    { p .. "_win_end", "WIN.EN" }, { p .. "_play", "MODE" } }
  local pre = "SWARM " .. n
  return
    { name = pre .. " BUFFER", key = 5, sw = n, acts = "swarm", show = kind_is("grain2", n), slots = {
      { p .. "_sos", "SOS" }, { p .. "_src", "SRC" }, { p .. "_buflen", "BUFFR" },
      { p .. "_win_start", "WIN.ST" }, { p .. "_win_end", "WIN.EN" },
      { p .. "_voices", "VOICES" }, { p .. "_play", "MODE" },
      { p .. "_tilt", "TILT" } } },
    { name = pre .. " GRAIN", key = 6, sw = n, acts = "swarm", show = kind_is("grain", n),
      slots = grain, pick = function()
        if params:get(p .. "_play") == 2 then return tape, pre .. " TAPE" end
        return grain, pre .. " GRAIN"
      end },
    { name = pre .. " EUCLID", key = 6, sw = n, acts = "swarm", show = kind_is("grain2", n), slots = {
      { p .. "_euclid", "EUCLID" }, { p .. "_elen", "LEN" }, { p .. "_strum", "PHASE" },
      rate, { p .. "_voices", "VOICES" }, { p .. "_vspread", "V.SPRD" },
      { "m_scale", "SCALE" }, { p .. "_pitch", "PITCH" } } },
    { name = pre .. " RANDOM", key = 6, sw = n, acts = "swarm", show = kind_is("grain3", n), slots = {
      { p .. "_rpitch", "PITCH", "m_scale", "SCALE" }, { p .. "_rsize", "SIZE" },
      { p .. "_rtime", "TIMING" }, { p .. "_rlevel", "LEVEL" },
      { p .. "_spray", "SPRAY", p .. "_spray_mode", "SPRAY MODE" },
      { p .. "_reverse", "REV" }, { p .. "_swarm", "SWARM", p .. "_swarm_mode", "SWARM MODE" },
      rate } }
end

-- The modulation source's own page: the one last picked, on K15 or MATRIX.
-- What it is on the top row, its four destinations below: the depth, under the
-- name of what it moves; push + turn, where it goes. A new table when a
-- destination changes, which is how A.tick knows to send the page again.
local SOURCE_TOP, SOURCES = {}, {}
for n = 1, 8 do
  local l = "lfo" .. n .. "_"
  SOURCE_TOP[n] = { { l .. "rate", "RATE" }, { l .. "shape", "SHAPE" },
                    { l .. "phase", "PHASE" }, { l .. "machine", "MACH" } }
end
SOURCE_TOP[9] = { { "env_atk", "ATTACK" }, { "env_rel", "RELEAS" }, { "env_src", "SRC" },
                  { "env_sens", "SENS" } }
SOURCE_TOP[10] = { { "adsr_atk", "ATTACK", "adsr_trig", "TRIG" }, { "adsr_dec", "DECAY" },
                   { "adsr_sus", "SUST" }, { "adsr_rel", "RELEAS" } }
local function source_slots(s)
  local pre = s == 9 and "env_" or s == 10 and "adsr_" or ("lfo" .. s .. "_")
  local to, key = {}, ""
  for k = 1, 4 do
    to[k] = params:get(pre .. "d" .. k)
    key = key .. to[k] .. " "
  end
  local was = SOURCES[s]
  if was and was.key == key then return was.slots end
  local slots = { table.unpack(SOURCE_TOP[s]) }
  for k = 1, 4 do
    local name = "DEST " .. ("ABCD"):sub(k, k)
    slots[4 + k] = { pre .. "a" .. k, to[k] > 1 and A.matrix and A.matrix.dest_name(to[k]) or name,
                     pre .. "d" .. k, name }
  end
  SOURCES[s] = { key = key, slots = slots }
  return slots
end

-- SNAPSHOTS' two knobs move its cursor, which is no param
local SNAP_N, SNAP_W = 120, 15
local function snap_slot(label, by)
  return { label = label, [2] = label, v = {
    get = function()
      local st = A.snap.state()
      return st.sel * 2 + (A.snap.has(st.sel) and 1 or 0)
    end,
    describe = function()
      local sel = A.snap.state().sel
      if by == 1 then
        return string.format("%03d%s", sel, A.snap.has(sel) and " *" or ""), sel / SNAP_N, 4
      end
      return tostring((sel - 1) // SNAP_W + 1), ((sel - 1) // SNAP_W) / 7, 4
    end,
    turn = function(d)
      local st = A.snap.state()
      st.sel = util.clamp(st.sel + d * by, 1, SNAP_N)
    end } }
end

-- the slot's name, to read: it is typed on the norns
local SNAP_NAME = { label = "NAME", [2] = "NAME", v = {
  get = function() return A.snap.name(A.snap.state().sel) or "" end,
  describe = function() return A.snap.name(A.snap.state().sel) or "-", 0, 4 end,
  turn = function() end } }

-- PERFORM's slots: the eight macro knobs, a new table when one is renamed,
-- which is how A.tick knows to send the page again
local MACRO_SLOTS, MACRO_REV = nil, nil
local function macro_slots()
  local MC = A.macros
  if not MC then return {} end
  if MACRO_REV ~= MC.rev then
    MACRO_REV = MC.rev
    local new, same = {}, MACRO_SLOTS ~= nil
    for i = 1, MC.KNOBS do
      new[i] = { MC.IDS[i], MC.label(i) }
      same = same and MACRO_SLOTS[i][2] == new[i][2]
    end
    if not same then MACRO_SLOTS = new end
  end
  return MACRO_SLOTS
end

local ALL_PAGES = {}
do
  local function add(...) for _, pg in ipairs({ ... }) do ALL_PAGES[#ALL_PAGES + 1] = pg end end
  add(swarm_pages(1, "m", false))
  add(swarm_pages(2, "n", true))
  add(
  { name = "RESONATOR", key = 7, acts = "reson", show = kind_is("spettru"), slots = {
    { "p_freq", "FREQ", "p_freqmode", "FREQ MODE" }, { "p_structure", "STRUCT" },
    { "p_bright", "BRIGHT" }, { "p_damp", "DAMP" }, { "p_pos", "POSN" },
    { "p_model", "MODEL" }, { "p_grain", "GRAIN", "p_grain_type", "GRAIN TYPE" },
    { "p_wet", "WET" } } },
  { name = "FILTER", key = 7, acts = "filter", show = kind_is("filter"),
    show_for = { mx_dj = kind_is("space") }, slots = {
    { "f_freq", "CUTOFF" }, { "f_res", "RES" }, { "f_morph", "MORPH" },
    { "f_spread", "SPREAD" }, { "f_slope", "SLOPE" }, { "f_wet", "WET" },
    { "mx_dj", "DJ" } } },
  { name = "DELAY", key = 13, acts = "delay", show = kind_is("delay"), slots = {
    { "s_rate", "RATE", "s_link", "FOLLOW GRAIN" }, { "s_feedback", "FEEDBK" },
    { "s_spread", "SPREAD", "s_pspread", "PITCH SPREAD" },
    { "s_euclid", "EUCLID", "s_steps", "STEPS" },
    { "s_tilt", "TILT", "s_tilt_mode", "TILT BAND" },
    { "s_diffuse", "DIFFUS" }, { "s_wet", "WET" }, { "r_verb", "VERB" } } },
  { name = "COLOUR", key = 8, acts = "colour", show = kind_is("shader"), slots = {
    { "drive", "DRIVE" }, { "crush", "CRUSH", "crush_mode", "CRUSH MODE" },
    { "loss", "LOSS" }, { "k_wow", "WOW" },
    { "noise", "NOISE", "noise_type", "NOISE TYPE" },
    { "noise_decay", "N.DEC", "noise_dyn", "NOISE DYN" },
    { "noise_tone", "N.TONE" }, { "mx_comp", "COMP" } } },
  { name = "SPACE", key = 13, acts = "verb", show = kind_is("space"),
    -- the way out's knobs are on the norns' SIGNAL page
    show_for = { mx_comp = kind_is("hallat"), mx_limit = kind_is("hallat"),
                 mx_out = kind_is("hallat"), clock_tempo = kind_is("hallat") }, slots = {
    { "r_verb", "VERB" }, { "r_decay", "TIME" },
    { "r_shimmer", "SHINE", "r_shimmer_mode", "SHINE INTERVAL" }, { "mx_dj", "DJ" },
    { "mx_comp", "COMP" }, { "mx_limit", "LIMIT" }, { "mx_out", "LEVEL" },
    { "clock_tempo", "BPM" } } },
  -- the macros, under their names
  { name = "PERFORM", key = PERFORM, acts = "perform", show = kind_is("perform"),
    slots = {}, pick = function() return macro_slots(), "PERFORM" end },
  { name = "SNAPSHOTS", key = 11, acts = "snap", show = kind_is("ritratt"),
    slots = { snap_slot("SLOT", 1), snap_slot("ROW", SNAP_W), SNAP_NAME,
              { "snap_launch", "LAUNCH" }, { "dice_amount", "DICE" } } },
  { name = "SIGNAL", key = 12, acts = "signal", show = kind_is("hallat"), slots = {
    { "p_in1", "RES 1" }, { "p_in2", "RES 2", sw2 = true }, { "s_in1", "DLY 1" },
    { "s_in2", "DLY 2", sw2 = true }, { "k_in1", "COL 1" }, { "k_in2", "COL 2", sw2 = true },
    { "o_in1", "DIR 1" }, { "o_in2", "DIR 2", sw2 = true } } },
  -- no slots: the grid comes in its own message (send_matrix), and the
  -- encoders drive A.matrix (the script's MX) directly
  { name = "MOD MATRIX", key = MOD, acts = "matrix", matrix = true,
    show = kind_is("matrix"), slots = {} },
  { name = "LFO 1", key = MOD, acts = "source", source = true, slots = SOURCE_TOP[1],
    show = function(pg)
      local s = A.matrix and A.matrix.src or 1
      return pg.src == s
    end,
    pick = function()
      local s = A.matrix and A.matrix.src or 1
      return source_slots(s), A.matrix and A.matrix.src_name(s) or "LFO 1"
    end })
end

-- E2-E4: the performance knobs, whatever page is up
local GLOBALS_FULL = { [2] = { "m_sos", "SOS 1" }, [3] = { "n_sos", "SOS 2" },
                       [4] = { "mx_out", "LEVEL" } }
local GLOBALS_LITE = { [2] = { "m_sos", "SOS" }, [3] = { "m_swarm", "SWARM" },
                       [4] = { "mx_out", "LEVEL" } }

-- the page keys' colours while their page is up
local PAGE_COLOUR = { [5] = C.AMBER, [6] = C.GREEN, [7] = C.CYAN, [8] = C.RED,
                      [13] = C.BLUE, [10] = C.WHITE, [11] = C.WHITE, [12] = C.WHITE }

-- what the script tells us, set by A.setup
A.status_fn = nil   -- returns cpu %, governor level
A.dice_fn = nil     -- dice(ids, amount) -> undo list; nil: no dice
A.matrix = nil      -- the script's MX (pappus.lua): the MOD MATRIX page
A.macros = nil      -- the script's macros (lib/macros.lua): PERFORM
A.mod = nil         -- where modulation has a param, 0-1, or nil
A.show = nil        -- turn the norns to a page
A.at = nil          -- the page the norns is on: its number and the page
A.snap = nil        -- the snapshots
-- and A.turn_fn, A.temp, A.load, A.clear, A.tempo_locked: see achene.setup in init()

local S = {
  on = false, port = 0, ch = 16, dev = nil,
  pages = {}, page = 1, globals = GLOBALS_FULL,
  sent = {}, raw = {}, n = 0, keys_dirty = false, sent_keys = "", sent_status = "", dirty = true,
  held = {}, pushed = {}, undo = nil, punch = {},
  swarm = 1,        -- the swarm K5 and K6 go to
  acts = {},        -- the action each of K1-K4 was pressed for
  rev = {},         -- REVERSE as it was before K3 turned it full on, per swarm
  map = nil,        -- MOD held: { t, used, picked, ids }; PERFORM: macro too
  temp = nil,       -- TEMP: { vals = { {id, value}, ... }, latched, t }
  lights = { beat = false, input = 0, swing = 0 },   -- see read_lights
  sent_levels = "", sent_acts = "", sent_marks = "", sent_map = "",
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
local function describe(sl)
  if sl and type(sl) == "table" and sl.v then
    local text, pos, kind = sl.v.describe()
    return text, math.floor(util.clamp(pos, 0, 1) * 127 + 0.5), kind
  end
  local id = sl
  if type(sl) == "table" then id = sl[1] end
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
local function body_value(t, sl)
  local text, pos, kind = describe(sl)
  push_str(t, text)
  t[#t + 1] = pos
  t[#t + 1] = kind
  return text .. "|" .. pos
end

-- what to compare to know a slot has changed
local function raw_of(sl)
  if sl.v then return sl.v.get() end
  return exists(sl[1]) and params:get(sl[1]) or nil
end

local function send_page()
  local pg = S.pages[S.page]
  local t = { S.page, #S.pages }
  push_str(t, pg.name)
  for i = 1, 8 do
    local sl = pg.slots[i]
    push_str(t, sl and sl[2] or "")
    if sl then
      S.sent[i] = body_value(t, sl)
      S.raw[i] = raw_of(sl)
    else
      push_str(t, ""); t[#t + 1] = 0; t[#t + 1] = 2
      S.sent[i], S.raw[i] = nil, nil
    end
  end
  sysex(CMD.PAGE, t)
end

local function send_value(i)
  local sl = S.pages[S.page].slots[i]
  -- the raw value first: formatting all eight 25 times a second was most of
  -- an idle tick (0.5 ms on a Pi 3)
  if not sl then return end
  local v = raw_of(sl)
  if v == nil or v == S.raw[i] then return end
  S.raw[i] = v
  local t = { i }
  local key = body_value(t, sl)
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

-- ---------------------------------------------------------------------------
-- what K1-K4 do
-- ---------------------------------------------------------------------------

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

-- An action: label, lit() (nil: never), col, fn(z). z is 1 pressed, 0 let go.
local function tog(id, label, name, col)
  return { id = id, label = label, col = col, lit = function() return on(id) end,
           fn = function(z)
             if z ~= 1 or not exists(id) then return end
             params:set(id, on(id) and 1 or 2)
             say_switch(name, on(id))
           end }
end
local function held(label, name, col, sets)
  return { label = label, col = col, lit = function() return S.punch[name] ~= nil end,
           fn = function(z) punch(name, z, sets); say_switch(name, z == 1) end }
end
local function press(label, fn)
  return { label = label, fn = function(z) if z == 1 then fn() end end }
end

local function page_ids()
  local ids = {}
  for _, sl in ipairs(S.pages[S.page].slots) do
    if exists(sl[1]) then ids[#ids + 1] = sl[1] end
    if exists(sl[3]) then ids[#ids + 1] = sl[3] end
  end
  return ids
end

local function dice()
  if not A.dice_fn then return end
  local ids = page_ids()
  if #ids == 0 then say("DICE", "NOT HERE") return end
  local amount = params:get("dice_amount")
  S.undo = A.dice_fn(ids, amount)
  say(S.pages[S.page].name, "DICE " .. math.floor(amount * 100 + 0.5) .. "%")
end

local function undo()
  if not S.undo then say("UNDO", "nothing") return end
  for i = #S.undo, 1, -1 do params:set(S.undo[i][1], S.undo[i][2]) end
  S.undo = nil
  say("UNDO", "DICE")
end

-- K3 on a swarm: the tape turned round (SPEED's sign), or every grain
-- backwards and back to however many were
local function swarm_rev(p)
  local id = p .. "_reverse"
  return { id = id, label = "REV", col = C.RED,
    lit = function()
      if on(p .. "_play") then return params:get(p .. "_speed") < 0 end
      return params:get(id) == 1
    end,
    fn = function(z)
      if z ~= 1 then return end
      if on(p .. "_play") then
        local v = -params:get(p .. "_speed")
        params:set(p .. "_speed", v)
        say_switch("REVERSE", v < 0)
      elseif params:get(id) == 1 then
        params:set(id, S.rev[p] or 0)
        S.rev[p] = nil
        say_switch("REVERSE", false)
      else
        S.rev[p] = params:get(id)
        params:set(id, 1)
        say_switch("REVERSE", true)
      end
    end }
end

local function swarm_acts(w)
  local p = w == 2 and "n" or "m"
  return {
    -- REC and OVERDUB, down at once and held to clear (A.tick); with SRC on
    -- FILE it picks the file, as K3 does on the norns
    { label = function()
        if params:get(p .. "_src") == 5 then return "LOAD" end
        return A.loop.next(w)
      end,
      col = C.RED,
      lit = function() local st = A.loop.st[w] return st == "rec" or st == "dub" end,
      fn = function(z)
        S.looping = nil
        if z ~= 1 then return end
        if params:get(p .. "_src") == 5 then
          if A.load then say("LOAD " .. w, "ON NORNS"); A.load(w) end
          return
        end
        S.looping = { w = w, t = util.time() }
        say("LOOP " .. w, A.loop.press(w) or "--")
      end },
    { label = "TAPE", col = C.GREEN, lit = function() return on(p .. "_play") end,
      fn = function(z)
        if z ~= 1 then return end
        params:set(p .. "_play", on(p .. "_play") and 1 or 2)
        say("SWARM " .. w, on(p .. "_play") and "TAPE" or "GRAINS")
      end },
    swarm_rev(p),
    tog(p .. "_lock", "LOCK", "LOCK " .. w, C.AMBER) }
end

local function pick_source(d)
  local M = A.matrix
  if not M then return end
  M.pick((M.src - 1 + d) % M.NSRC + 1)
  if S.map then S.map.picked = true
  elseif S.pages[S.page].source then S.follow = true end
end

-- load, save and clear a snapshot. Saving and clearing are a hold, as on
-- the norns: they replace what's there.
local function snap_hold(label, mode)
  return { label = label, col = C.RED, lit = function() return S.snapping == mode end,
    fn = function(z)
      if z == 1 then
        S.snapping = mode
        A.snap.hold(A.snap.state().sel, mode)
      elseif S.snapping == mode then
        S.snapping = nil
        local n = string.format("%03d", A.snap.state().sel)
        say("SNAPSHOT " .. n, A.snap.release() and (mode == "save" and "SAVED" or "CLEARED")
                              or "HOLD LONGER")
      end
    end }
end

local LFO_HOLD = tog("mod_hold", "HOLD", "LFO HOLD", C.MAGENTA)
local LFO_BYP = tog("mod_bypass", "BYP", "LFO BYPASS", C.RED)
local SRC_PREV = press("SRC -", function() pick_source(-1) end)
local SRC_NEXT = press("SRC +", function() pick_source(1) end)
local REV_ALL = held("REV", "REVERSE ALL", C.RED, { { "m_reverse", 1 }, { "n_reverse", 1 } })
local FREEZE_ALL = held("FREEZE", "FREEZE ALL", C.CYAN,
                        { { "m_lock", 2 }, { "n_lock", 2 }, { "s_hold", 2 } })
local DLY_HOLD = tog("s_hold", "HOLD", "DELAY HOLD", C.BLUE)

-- PERFORM's four buttons: held, the macro is in. With K10 held they pick the
-- macro to map instead.
local function macro_acts(pick)
  local t = {}
  for b = 1, 4 do
    local function i() return A.macros.KNOBS + b end
    t[b] = { label = function() return A.macros.label(i()) end,
      col = pick and C.WHITE or ({ C.RED, C.CYAN, C.BLUE, C.AMBER })[b],
      lit = function()
        if pick then return A.macros.sel == i() end
        return params:get(A.macros.IDS[i()]) == 1
      end,
      fn = function(z)
        if not pick then
          A.macros.press(i(), z)
          say_switch(A.macros.label(i()), z == 1)
        elseif z == 1 then
          A.macros.sel = i()
          if S.map then S.map.used = true end
          say("MAP", A.macros.label(i()))
        end
      end }
  end
  return t
end

-- K10 and SHIFT held: the page's switches, to map all the way
local function switch_acts(set)
  local MC, t = A.macros, {}
  for b = 1, 4 do
    local a = set[b]
    if a and a.id and MC.can(a.id) then
      t[b] = { label = a.label, col = C.WHITE,
        lit = function() return MC.depth(MC.sel, a.id) ~= nil end,
        fn = function(z)
          if z ~= 1 then return end
          if S.map then S.map.used = true end
          local gone = MC.unmap(MC.sel, a.id)
          if not gone then MC.turn(MC.sel, a.id, 100) end   -- 100 detents: 100 %
          say(MC.label(MC.sel) .. " > " .. a.label, gone and "REMOVED" or "MAPPED")
        end }
    end
  end
  return t
end

local function label_of(a)
  return type(a.label) == "function" and a.label() or a.label
end

local function morph_to(label, at)
  return { label = label, col = C.CYAN,
    lit = function() return math.abs(params:get("f_morph") - at) < 0.005 end,
    fn = function(z)
      if z == 1 then params:set("f_morph", at); say("MORPH", label) end
    end }
end

local ACTS = {
  swarm1 = swarm_acts(1), swarm2 = swarm_acts(2),
  reson = { [1] = { label = "STRING", col = C.CYAN, lit = function() return on("p_model") end,
                    fn = function(z)
                      if z ~= 1 then return end
                      params:set("p_model", on("p_model") and 1 or 2)
                      say("MODEL", params:string("p_model"))
                    end },
            [4] = tog("p_freeze", "FREEZE", "RES FREEZE", C.CYAN) },
  -- MORPH's three landmarks, and the steeper slope
  filter = { morph_to("LP", 0), morph_to("BP", 0.5), morph_to("HP", 1),
    { label = "24 DB", id = "f_slope", col = C.AMBER, lit = function() return on("f_slope") end,
      fn = function(z)
        if z ~= 1 then return end
        params:set("f_slope", on("f_slope") and 1 or 2)
        say("SLOPE", params:string("f_slope"))
      end } },
  colour = { [4] = tog("bypass", "BYP", "COLOUR BYPASS", C.RED) },
  delay = { [1] = press("CLEAR", function()
                    if A.clear then A.clear(); say("DELAY", "CLEARED") end
                  end),
            [4] = DLY_HOLD },
  verb = { [4] = tog("r_freeze", "FREEZE", "VERB FREEZE", C.BLUE) },
  perform = macro_acts(false),
  pickmacro = macro_acts(true),
  snap = { [1] = press("LOAD", function()
                   local sel = A.snap.state().sel
                   if S.temp then say("SNAPSHOT", "TEMP IS ON")
                   elseif not A.snap.has(sel) then say("SNAPSHOT", "EMPTY")
                   else
                     S.undo = nil
                     local did = A.snap.recall(sel)
                     if did == "LOAD" then A.snap.pulse(sel) end
                     say("SNAPSHOT " .. string.format("%03d", sel), did or "BUSY")
                   end
                 end),
           [3] = snap_hold("CLEAR", "clear"), [4] = snap_hold("SAVE", "save") },
  signal = { [4] = tog("mx_dim", "DIM", "DIM", C.AMBER) },
  matrix = { [1] = press("REMOVE", function() A.matrix.remove() end),
             [2] = { label = "LEARN", col = C.MAGENTA,
                     lit = function() return A.matrix.learn ~= nil end,
                     fn = function(z) if z == 1 then A.matrix.arm() end end },
             [3] = LFO_HOLD, [4] = LFO_BYP },
  source = { SRC_PREV, SRC_NEXT, LFO_HOLD, LFO_BYP },
  map = { SRC_PREV, SRC_NEXT },
  shift = { press("DICE", dice), press("UNDO", undo), REV_ALL, FREEZE_ALL },
}

local function actions()
  local pg = S.pages[S.page]
  local own = (pg.acts == "swarm" and ACTS["swarm" .. pg.sw]) or ACTS[pg.acts] or {}
  if S.map and S.map.macro then
    return S.held[SHIFT] and switch_acts(own) or ACTS.pickmacro
  end
  if S.map then return ACTS.map end
  if S.held[SHIFT] then return ACTS.shift end
  return own
end

-- how deep what is being mapped reaches a param, or nil
local function map_depth(id)
  if S.map.macro then return A.macros.depth(A.macros.sel, id) end
  return A.matrix.depth(A.matrix.src, id)
end

local function send_actions(force)
  local a, t = actions(), {}
  for i = 1, 4 do
    push_str(t, a[i] and label_of(a[i]) or "")
    t[#t + 1] = (a[i] and a[i].lit and a[i].lit()) and 1 or 0
  end
  local key = table.concat(t, ",")
  if force or key ~= S.sent_acts then
    S.sent_acts = key
    sysex(CMD.ACTIONS, t)
  end
end

local function send_marks(force)
  local pg, t = S.pages[S.page], {}
  for i = 1, 8 do
    local sl = pg.slots[i]
    local at = sl and sl[1] and A.mod and A.mod(sl[1])
    t[#t + 1] = (at and 1 or 0) + ((sl and sl[3]) and 2 or 0)
    t[#t + 1] = at and math.floor(at * 127 + 0.5) or 0
  end
  local key = table.concat(t, ",")
  if force or key ~= S.sent_marks then
    S.sent_marks = key
    sysex(CMD.MARKS, t)
  end
end

local function send_map(force)
  local t = { 0 }
  local pg = S.pages[S.page]
  -- on PERFORM the knobs pick the macro: their values stay up
  if S.map and not (S.map.macro and pg.key == PERFORM) then
    if S.map.macro then
      t[1] = 2
      push_str(t, "MAP " .. A.macros.label(A.macros.sel))
    else
      t[1] = 1
      push_str(t, A.matrix.src_name(A.matrix.src))
    end
    for i = 1, 8 do
      local sl = pg.slots[i]
      local e = sl and sl[1] and map_depth(sl[1])
      t[#t + 1] = not e and 0 or (e < 0 and 2 or 1)
      t[#t + 1] = e and math.floor(math.abs(e) * 100 + 0.5) or 0
    end
  end
  local key = table.concat(t, ",")
  if force or key ~= S.sent_map then
    S.sent_map = key
    sysex(CMD.MAP, t)
  end
end

local function send_levels(force)
  local t = {}
  for n = 2, 4 do
    local id = S.globals[n][1]
    local at = A.mod and A.mod(id) or params:get_raw(id)
    t[n - 1] = math.floor(util.clamp(at, 0, 1) * 127 + 0.5)
  end
  t[4] = A.swarm(1)
  t[5] = LITE and 0 or A.swarm(2)
  local key = table.concat(t, ",")
  if force or key ~= S.sent_levels then
    S.sent_levels = key
    sysex(CMD.LEVELS, t)
  end
end

-- ---------------------------------------------------------------------------
-- the keys' lights
-- ---------------------------------------------------------------------------

-- Three keys move by themselves: K9 beats, K5 has the input's level (red:
-- clipping) and K15 the picked source's swing. In few steps, so a message
-- goes out only when one can be seen to change.
local function read_lights()
  local L = S.lights
  local beat = (A.beat and A.beat()) or false
  local input, swing = 0, 0
  if A.input and (params:get("m_src") > 1 and params:get("m_src") < 5
      or not LITE and params:get("n_src") > 1 and params:get("n_src") < 5) then
    local p = A.input()
    input = p >= 0.98 and 5 or math.min(4, math.floor(math.sqrt(p) * 4.5))
  end
  local M = A.matrix
  if M and M.routed(M.src) then
    swing = 1 + math.floor(util.clamp(M.live(M.src), 0, 1) * 4 + 0.5)
  end
  if beat ~= L.beat or input ~= L.input or swing ~= L.swing then
    L.beat, L.input, L.swing = beat, input, swing
    S.keys_dirty = true
  end
end

-- MOD or PERFORM held: the modules the source or macro already reaches
local function mapped_keys()
  local out = {}
  for _, pg in ipairs(S.pages) do
    if not pg.source then
      for _, sl in ipairs(pg.slots) do
        if sl[1] and map_depth(sl[1]) then out[pg.key] = true; break end
      end
    end
  end
  return out
end

local function key_colours()
  local k = {}
  for i = 1, 16 do k[i] = C.OFF end
  local acts = actions()
  for i = 1, 4 do
    local a = acts[i]
    if a then k[i] = (a.lit and a.lit()) and a.col or C.DIM end
  end
  if S.held[SHIFT] and not S.map and S.undo then k[2] = C.WHITE end
  local cur = S.pages[S.page].key
  local mapped = S.map and mapped_keys()
  local macro = S.map and S.map.macro
  for n, col in pairs(PAGE_COLOUR) do
    if mapped then k[n] = mapped[n] and (macro and C.WHITE or C.MAGENTA) or C.DIM
    else k[n] = (cur == n) and col or C.DIM end
  end
  local L = S.lights
  if not mapped then
    if L.input == 5 then k[5] = C.RED
    elseif L.input > 0 and cur ~= 5 then k[5] = C.AMBER + 16 * L.input end
  end
  -- LITE has one swarm, so K9 is only the beat
  if LITE then k[SWARM] = L.beat and C.DIM or C.OFF
  else k[SWARM] = (S.swarm == 2 and C.CYAN or C.GREEN) + (L.beat and 0 or 32) end
  k[TEMP] = S.temp and C.AMBER or C.DIM
  if macro then k[PERFORM] = C.WHITE end
  k[MOD] = ((S.map and not macro) or cur == MOD) and C.MAGENTA or C.DIM
  if k[MOD] == C.DIM and L.swing > 0 then k[MOD] = C.MAGENTA + 16 * L.swing end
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

-- The MOD MATRIX grid, four rows of it (the norns shows five). Sent whole when it
-- changes: it is small (under 100 bytes), and a route moving changes rows.
local function send_matrix(force)
  local M = A.matrix
  if not M then return end
  local _, rows = M.cursor()
  local top = util.clamp(S.mtop or 1, math.max(1, M.row - 3), M.row)
  top = util.clamp(top, 1, math.max(1, #rows - 3))
  S.mtop = top
  local last = math.min(#rows, top + 3)
  local t = { M.learn or 0, M.col, M.row - top + 1, math.min(#rows, 127), top }
  for r = top, last do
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

-- PAGES FOLLOW (achene_follow): 1 off, 2 both, 3 the norns follows achene,
-- 4 achene follows the norns. 1 and 2 are what off and on were in achene.txt
-- when only the norns could follow.
local function follows(only)
  local f = exists("achene_follow") and params:get("achene_follow")
  return f == 2 or f == only
end

-- the norns shows the page that goes with achene's
local function follow(id)
  local pg = S.pages[S.page]
  if not (A.show and pg.show and follows(3)) then return end
  A.show(id and pg.show_for and pg.show_for[id] or pg.show, id)
  S.npage = A.at and A.at()       -- achene's doing: nothing to follow back
end

-- ...and achene the module that goes with the norns'. Looked at every tick
-- rather than called from the script, which turns pages in several places.
-- Only a page turned THERE counts: S.npage is the last one seen, or the one
-- follow() went to. It waits while anything on achene is held, so knobs don't
-- change under a hand; the norns' last page is the one that counts then.
local function follow_norns()
  if not A.at then return end
  local at, np = A.at()
  if at == S.npage then return end
  if follows(4) then
    if next(S.held) or next(S.pushed) then return end
    -- the source's page is one page for all ten: point it at the norns' first
    local M = A.matrix
    if M and np.src then M.pick(np.src) end
    local to
    for i, pg in ipairs(S.pages) do
      -- already on one that goes with it (BUFFER and EUCLID share a norns page)
      if pg.show and pg.show(np) and (not to or i == S.page) then to = i end
    end
    if to and to ~= S.page then
      S.page, S.dirty = to, true
      if S.pages[to].sw then S.swarm = S.pages[to].sw end
    end
  end
  S.npage = at
end

-- 25 times a second: what changed since the last look goes out
function A.tick()
  -- an unplug is only visible once norns has updated its ports, after the
  -- remove callback returns: look again on the next tick
  if S.rescan then S.rescan = false; A.connect() end
  if not (S.on and S.dev) then return end
  if not S.follow then follow_norns() end     -- both at once: achene's counts
  -- a page that changes with a setting: GRAIN and TAPE, the LFO picked
  local pg = S.pages[S.page]
  if pg.pick then
    local slots, name = pg.pick()
    if pg.slots ~= slots then
      pg.slots, pg.name = slots, name
      S.dirty = true
    end
  end
  if S.follow then S.follow = nil; follow() end
  if S.looping and util.time() - S.looping.t > 0.7 then
    say("LOOP " .. S.looping.w, A.loop.clear(S.looping.w))
    S.looping = nil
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
    send_actions(true)
    send_marks(true)
    send_map(true)
    send_levels(true)
    send_keys(true)
    send_status(true)
    return
  end
  if pg.matrix then
    send_matrix(false)
  else
    for i = 1, 8 do send_value(i) end
  end
  if S.map or S.sent_map ~= "0" then send_map(false) end
  -- the keys follow a press here at once, a change on the norns within 0.2 s
  S.n = S.n + 1
  -- LFOs move all the time: 12 a second is smooth enough, and half the work
  if S.n % 2 == 0 then
    if not pg.matrix then send_marks(false) end
    send_levels(false)
  end
  read_lights()
  if S.keys_dirty or S.n % 5 == 0 then
    S.keys_dirty = false
    send_actions(false)
    send_keys(false)
  end
end

-- ---------------------------------------------------------------------------
-- receiving
-- ---------------------------------------------------------------------------

local function goto_page(i)
  i = util.clamp(i, 1, #S.pages)
  if i ~= S.page then S.follow = true end
  S.page = i
  S.dirty = true
  if S.pages[i].sw then S.swarm = S.pages[i].sw end
end

-- a page key: its first page, or the next one when already there. The
-- swarms' pages are the current swarm's.
local function page_key(n)
  local first, after
  local cur = S.pages[S.page]
  for i, pg in ipairs(S.pages) do
    if pg.key == n and (not pg.sw or pg.sw == S.swarm) then
      first = first or i
      if cur.key == n and i > S.page and not after then after = i end
    end
  end
  if first then goto_page(after or first) end
end

-- K9: the other swarm; on a swarm's page, the same page of the other one
local function swarm_key()
  if LITE then return end
  local cur = S.pages[S.page]
  S.swarm = 3 - S.swarm
  if cur.sw then
    local nth = 0
    for i, pg in ipairs(S.pages) do
      if pg.sw == cur.sw then
        nth = nth + 1
        if i == S.page then break end
      end
    end
    for i, pg in ipairs(S.pages) do
      if pg.sw == S.swarm then
        nth = nth - 1
        if nth == 0 then goto_page(i); break end
      end
    end
  end
  say("K5 K6", "SWARM " .. S.swarm)
end

local function turn(id, d, fine)
  local p = param(id)
  if not p then return end
  if id == "clock_tempo" and A.tempo_locked and A.tempo_locked() then
    say("BPM", "CLOCK IS EXT")
    return
  end
  -- the norns encoders' own steps: whole semitones, round numbers
  if A.turn_fn then A.turn_fn(id, d, fine)
  else params:delta(id, (p.controlspec and fine) and d * 0.1 or d) end
end

-- TEMP: everything as it is now, put back by temp_end. A punch-in held
-- meanwhile counts as what it will go back to, not as what it sets.
local function punched(id)
  for _, b in pairs(S.punch) do
    for _, kv in ipairs(b) do if kv[1] == id then return kv end end
  end
end

local function temp_start()
  local vals = {}
  for _, id in ipairs(A.temp and A.temp() or {}) do
    if exists(id) then
      local kv = punched(id)
      vals[#vals + 1] = { id, kv and kv[2] or params:get(id) }
    end
  end
  S.temp = { vals = vals, t = util.time() }
end

local function temp_end()
  local vals = S.temp.vals
  S.temp = nil
  S.undo = nil      -- a roll made meanwhile is gone already
  -- twice: a window's ends push each other, so one pass can leave one short
  for _ = 1, 2 do
    for _, v in ipairs(vals) do
      local kv = punched(v[1])
      if kv then kv[2] = v[2]
      elseif params:get(v[1]) ~= v[2] then params:set(v[1], v[2]) end
    end
  end
end

-- held: until let go. Two taps: until the next one.
local function temp_key(z)
  local now = util.time()
  if z == 1 then
    if S.temp then
      temp_end()
      S.temp_tap = nil
      say_switch("TEMP", false)
      return
    end
    local again = S.temp_tap and now - S.temp_tap < TAP
    S.temp_tap = nil
    temp_start()
    S.temp.latched = again
    say("TEMP", again and "ON" or "HOLD", 3, 127)
  elseif S.temp and not S.temp.latched then
    if now - S.temp.t < TAP then S.temp_tap = now end
    temp_end()
    say("TEMP", "BACK")
  end
end

-- MOD let go. Something was mapped, or a page turned to: stay there. Only a
-- source was picked: its page. Neither, and quick: MOD MATRIX and on.
local function map_end()
  local m = S.map
  S.map = nil
  if m.macro then
    A.macros.tidy(A.macros.sel)
    if not m.used and util.time() - m.t < TAP then page_key(PERFORM) end
    return
  end
  -- a route turned back to nothing is no route
  local M = A.matrix
  for id in pairs(m.ids) do
    if M.depth(m.ids[id], id) == 0 then M.unroute(m.ids[id], id) end
  end
  if m.used then return end
  if m.picked then
    for i, pg in ipairs(S.pages) do if pg.source then goto_page(i) end end
  elseif util.time() - m.t < TAP then
    page_key(MOD)
  end
end

-- the same with PERFORM held; n is the encoder
local function macro_knob(n, sl, d, fine)
  local MC, id = A.macros, sl and sl[1]
  S.map.used = true
  if n > 4 and S.pages[S.page].key == PERFORM then
    if MC.sel ~= n - 4 then
      MC.tidy(MC.sel)
      MC.sel = n - 4
    end
    if not d and S.held[SHIFT] then
      MC.clear(n - 4)
      say(MC.label(n - 4), "CLEARED")
    else
      say("MAP", MC.label(n - 4))
    end
    return
  end
  if not id then return end
  local who = MC.label(MC.sel) .. " > " .. sl[2]
  if not d then
    say(who, MC.unmap(MC.sel, id) and "REMOVED" or "--")
    return
  end
  local e = MC.turn(MC.sel, id, d, fine)
  if not e then say(sl[2], "NO MACRO")
  elseif n <= 4 then
    say(who, string.format("%+.0f%%", e * 100), 1, math.floor(e * 63 + 0.5) + 64)
  end
end

-- a knob turned (or pushed: d nil) with MOD held
local function map_knob(n, sl, d, fine)
  if S.map.macro then return macro_knob(n, sl, d, fine) end
  local global = n <= 4
  local M, id = A.matrix, sl and sl[1]
  if not id then return end
  S.map.used = true
  local who = M.TAG[M.src] .. " > " .. sl[2]
  if not d then
    say(who, M.unroute(M.src, id) and "REMOVED" or "--")
    S.map.ids[id] = nil
    return
  end
  local e = M.turn(M.src, id, d, fine)
  if not e then return end
  S.map.ids[id] = M.src
  M.pick(M.src)               -- MOD MATRIX opens on it
  M.follow(M.index_of(id))
  -- the page's cells show their depth; E2-E4 have none
  if global then say(who, string.format("%+.0f%%", e * 100), 1, math.floor(e * 63 + 0.5) + 64) end
end

-- let go of everything held: achene unplugged, restarted, or pappus closing
local function release_all()
  for name in pairs(S.punch) do punch(name, 0) end
  if A.macros then
    A.macros.release()
    if S.map and S.map.macro then A.macros.tidy(A.macros.sel) end
  end
  if S.temp then temp_end() end
  if S.snapping then S.snapping = nil; A.snap.release() end
  S.looping = nil
  S.map, S.held, S.pushed, S.acts = nil, {}, {}, {}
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
  if n <= 4 then
    -- let go of what was pressed, though SHIFT or the page has changed since
    local a
    if z == 1 then a = actions()[n]; S.acts[n] = a
    else a = S.acts[n]; S.acts[n] = nil end
    if a then a.fn(z) end
    return
  end
  if n == MOD then
    if not A.matrix then return end
    if z == 1 and not S.map then S.map = { t = util.time(), ids = {} }
    elseif z == 0 and S.map and not S.map.macro then map_end() end
    return
  elseif n == PERFORM and A.macros and not (S.map and not S.map.macro) then
    if z == 1 then S.map = { t = util.time(), macro = true, ids = {} }
    elseif S.map then map_end() end
    return
  elseif n == TEMP then
    temp_key(z)
    return
  end
  if z ~= 1 then return end
  if n == SWARM then swarm_key()
  elseif PAGE_COLOUR[n] then page_key(n) end
  if S.map and n ~= SHIFT then S.map.used = true end
end

local function enc(n, d)
  local fine = S.held[SHIFT] or S.pushed[n]
  local M = A.matrix
  local pg = S.pages[S.page]
  if n == 1 then
    goto_page(S.page + (d > 0 and 1 or -1))
    if S.map then S.map.used = true end
    return
  end
  local sl
  if n <= 4 then sl = S.globals[n] else sl = pg.slots[n - 4] end
  if S.map then
    map_knob(n, sl, d, fine)
  elseif n > 4 and pg.matrix then
    matrix_enc(n, d)
  elseif not sl then
    return
  elseif sl.v then
    sl.v.turn(d)
  elseif A.macros and A.macros.armed and pg.key ~= PERFORM then
    macro_map(sl[1], d)       -- being mapped on the norns (pappus.lua)
  elseif M and M.learn then
    -- armed on the norns, or by LEARN on MOD MATRIX
    M.touch(sl[1])
  elseif n <= 4 then
    turn(sl[1], d, fine)
    popup(n)
  elseif S.pushed[n] and sl[3] and not S.held[SHIFT] then
    -- pushed: the second value, big, since the cell doesn't show it
    turn(sl[3], d)
    local text, pos, kind = describe(sl[3])
    say(sl[4] or sl[2], text, kind, pos)
  else
    turn(sl[1], d, fine)
    follow(sl[1])
    -- a choice too long for its cell
    local text, pos, kind = describe(sl)
    if kind == 2 and #text > 6 then say(sl[2], text, kind, pos) end
  end
end

local function enc_push(n, z)
  S.pushed[n] = (z == 1) or nil
  if S.map then
    if z == 1 and n > 1 then
      map_knob(n, n <= 4 and S.globals[n] or S.pages[S.page].slots[n - 4], nil)
    end
    return
  end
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
    if sl and sl[1] == "clock_tempo" and A.tempo_locked and A.tempo_locked() then p = nil end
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
    release_all()   -- it has just started: it holds nothing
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
    if pg.pick then pg.slots, pg.name = pg.pick() end
    if not (pg.sw == 2 and LITE) then S.pages[#S.pages + 1] = pg end
    -- on LITE swarm 2's knobs on the shared pages are blanks
    for i, sl in ipairs(pg.slots) do
      if sl.sw2 and LITE then pg.slots[i] = { nil, "" } end
    end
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
  local was, was_on = S.port, S.on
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
  if was_on and not S.on then release_all() end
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

-- These settings belong to the norns and the controller plugged into
-- it, not to a sound: pappus loads no pset at start, so they are kept in
-- their own file (achene.txt in the script's data folder, "on dev ch follow") and
-- left out of psets, as engine_mode and cpu_budget are.
local function settings_path()
  return norns and norns.state and norns.state.data and
         (norns.state.data .. "achene.txt") or nil
end

local function load_settings()
  local path = settings_path()
  local f = path and io.open(path, "r")
  if not f then return 3, 2, 16, 2 end
  -- the fourth came later: a file without it says 2 (both)
  local on, dev, ch, fol = (f:read("l") or ""):match("^(%d+) (%d+) (%d+) ?(%d*)")
  f:close()
  on, dev, ch = tonumber(on), tonumber(dev), tonumber(ch)
  if not (on and dev and ch) then return 3, 2, 16, 2 end
  return util.clamp(on, 1, 3), util.clamp(dev, 1, 16), util.clamp(ch, 1, 16),
         util.clamp(tonumber(fol) or 2, 1, 4)
end

local function save_settings()
  local path = settings_path()
  if not path then return end
  local s = string.format("%d %d %d %d\n", params:get("achene"),
                          params:get("achene_dev"), params:get("achene_ch"),
                          params:get("achene_follow"))
  if s == S.saved then return end
  local f = io.open(path, "w")
  if f then f:write(s); f:close(); S.saved = s end
end

function A.add_params()
  local on, dev, ch, fol = load_settings()
  S.saved = string.format("%d %d %d %d\n", on, dev, ch, fol)
  params:add_separator("achene_sep", "ACHENE")
  params:add_option("achene", "achene control", { "off", "on", "auto" }, on)
  params:add_number("achene_dev", "achene device", 1, 16, dev)
  params:add_number("achene_ch", "achene channel", 1, 16, ch)
  params:add_option("achene_follow", "pages follow",
    { "off", "both", "norns follows", "achene follows" }, fol)
  params:set_action("achene_follow", function() if A.ready then save_settings() end end)
  if params.set_save then params:set_save("achene_follow", false) end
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
  A.matrix, A.macros = opts.matrix, opts.macros
  A.turn_fn = opts.turn
  A.input, A.beat, A.swarm = opts.input, opts.beat, opts.swarm
  A.at, A.loop = opts.at, opts.loop
  S.npage = A.at and A.at()
  A.mod, A.show, A.temp, A.load = opts.mod, opts.show, opts.temp, opts.load
  A.clear, A.tempo_locked, A.snap = opts.clear, opts.tempo_locked, opts.snap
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
  release_all()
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
