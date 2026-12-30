-- pappus.lua: hands-on control of the pappus norns script
--
-- A thin surface: the knobs and keys go to pappus as CCs, and pappus sends
-- back, as SysEx, what to draw - the page, its eight parameters, how their
-- values read on the norns, and the key colours. The pages live in pappus
-- (lib/achene.lua there), so this script never needs to change with them.
--
-- On the norns: PARAMS > ACHENE: achene control auto (or on, with achene
-- device = this controller's MIDI port), channel = cfg.ch below (16).
--
-- E1        page                E2-E4   SOS 1, SOS 2 (LITE: SWARM), LEVEL
-- E5-E12    the page's parameters, as drawn; push and turn: the second value
--           (marked with a dot by the name), or fine where there is none
-- K1-K4     what the bottom of the screen says
-- K5 MATERIAL  K6 GRAIN  K7 RESONATOR  K8 COLOUR  K13 SPACE (again: next)
-- K10 PERFORM: tapped, the macros' page; held, a turned knob is moved by the
--     macro picked (there: E5-E12, K1-K4), a pushed one no more
-- K9 SWARM 1/2  K11 SNAPSHOTS  K12 SIGNAL
-- K14 TEMP: held, changes go back on release (two taps: stays on)
-- K15 MOD: held, a turned knob is modulated that deep, a pushed one no more;
--     tapped, MOD MATRIX, then the source's page
-- K16 SHIFT: fine; push resets; K1-K4 are DICE, UNDO, REVERSE, FREEZE
-- MOD MATRIX page: E5 row, E6 column, E7 amount, E8 destination;
--   SHIFT + push E7 removes the route, E8 the row
--
-- Copy it to achene with greenhouse, as pappus.lua.

local VERSION = "2.3.0"

cfg = {
  ch = 16,      -- the channel pappus listens on (PARAMS > ACHENE > channel)
  accel = true, -- a fast turn moves a value further (up to 8 a detent)
}

local CC_ENC, CC_PUSH, CC_KEY, CC_HELLO = 0, 20, 40, 100
local CMD_PAGE, CMD_VALUE, CMD_KEYS, CMD_STATUS, CMD_POPUP, CMD_BYE = 1, 2, 3, 4, 5, 6
local CMD_MATRIX, CMD_ACTIONS, CMD_MARKS, CMD_MAP, CMD_LEVELS = 7, 8, 9, 10, 11
-- pappus sends STATUS every second: this long without a word, it's gone
local QUIET = 3.5

-- pappus's colour numbers (lib/achene.lua's COLOURS), as LED colours
local PALETTE = {
  [0] = {0, 0, 0},        -- off
  [1] = {10, 10, 12},     -- dim: there, not on
  [2] = {200, 200, 200},  -- white
  [3] = {255, 110, 0},    -- amber
  [4] = {255, 0, 0},      -- red
  [5] = {0, 200, 40},     -- green
  [6] = {0, 50, 255},     -- blue
  [7] = {0, 190, 200},    -- cyan
  [8] = {200, 0, 200},    -- magenta
}

-- what pappus told us; nil page until it has
local S = {
  page = nil,             -- {index, count, name, slots = {{label, value, pos, kind}}}
  matrix = nil,           -- MOD MATRIX's grid, when that is the page (see CMD_MATRIX)
  acts = {},              -- K1-K4: {{label, on}}
  marks = {},             -- per slot: {flags, pos} (see CMD_MARKS)
  map = nil,              -- MOD or PERFORM held: {name, amt = {8 percents, nil: no route}}
  levels = nil,           -- {E2, E3, E4 0-127, swarm 1, swarm 2} (see CMD_LEVELS)
  keys = {},
  cpu = nil, gov = 0, lite = false,
  popup = nil, popup_until = 0,
  touched = nil, touched_until = 0,
  held = {}, pushed = {},
  dirty = true,
  heard = 0,              -- get_time() of the last message from pappus
  lost = nil,             -- why there's no page: nil (never had one), "bye", "quiet"
}

-- ------------------------------------------------------------- the screen

-- text cut to fit w pixels: a value too wide loses its unit first
-- ("0.25 beats" -> "0.25"), and only then letters
local function fit(s, w)
  s = tostring(s)
  if screen_text_width(s) > w then
    s = s:match("^(%S+) ") or s:match("^([%-%d%.]+)%a+$") or s
  end
  while #s > 1 and screen_text_width(s) > w do s = s:sub(1, -2) end
  return s
end

-- text cut to w pixels, letters only
local function cut(s, w)
  while #s > 1 and screen_text_width(s) > w do s = s:sub(1, -2) end
  return s
end

-- kind 0 a level, 1 bipolar (from the middle), 2 a choice (no bar), 3 a
-- switch (a box, filled when on), 4 whole steps (a level)
local function bar(x, y, w, pos, kind)
  if kind == 2 then return end
  if kind == 4 then kind = 0 end
  if kind == 3 then
    screen_rect(x, y, 7, 4, 1, pos > 63)
    return
  end
  screen_rect(x, y, w, 4, 1, false)
  local inner = w - 2
  local at = math.floor(pos / 127 * inner + 0.5)
  local a, b = 0, at
  if kind == 1 then a = inner // 2 end
  if b < a then a, b = b, a end
  if b > a then screen_rect(x + 1 + a, y + 1, b - a, 2, 1, true) end
  if kind == 1 then screen_line(x + 1 + inner // 2, y - 1, x + 1 + inner // 2, y + 4, 1) end
end

-- A cell: name, value, bar. A dot after the name says push + turn has a
-- second value; a tick through the bar is where modulation has it now. With
-- MOD held the value and bar are the source's depth instead.
local ROW_Y = {10, 32}
local function cell(i, sl, now)
  local col, row = (i - 1) % 4, (i - 1) // 4
  local x, y = col * 32, ROW_Y[row + 1]
  local mk = S.marks[i] or {0, 0}
  local label = fit(sl.label, 28)
  local w = screen_text_width(label)
  if S.touched == i and now < S.touched_until then
    screen_rect(x, y, w + 1, 8, 1, true)
    screen_text(x + 1, y, label, 0)
  else
    screen_text(x, y, label)
  end
  if mk[1] & 2 ~= 0 then screen_rect(x + w + 1, y + 2, 2, 2, 1, true) end
  if S.map then
    local pc = S.map.amt[i]
    if not pc then
      screen_text(x, y + 8, "--")
    else
      screen_text(x, y + 8, (pc > 0 and "+" or "") .. pc .. "%")
      bar(x, y + 17, 29, 63.5 + pc * 0.635, 1)
    end
    return
  end
  screen_text(x, y + 8, fit(sl.value, 31))
  bar(x, y + 17, 29, sl.pos, sl.kind)
  if mk[1] & 1 ~= 0 then
    if sl.kind >= 2 then
      screen_rect(x + 27, y + 18, 2, 2, 1, true)   -- no bar to ride on
    else
      local tx = x + 1 + math.floor(mk[2] / 127 * 26 + 0.5)
      screen_line(tx, y + 16, tx, y + 21, -1)
    end
  end
end

-- K1-K4, named over the keys: boxed, filled while on
local function draw_actions()
  for i = 1, 4 do
    local a = S.acts[i]
    if a and a.label ~= "" then
      local x = (i - 1) * 32
      local t = fit(a.label, 29)
      screen_rect(x, 55, 31, 9, 1, a.on)
      screen_text(x + (32 - screen_text_width(t)) // 2, 56, t, a.on and 0 or 1)
    end
  end
end

-- MOD MATRIX: the sources across (LFOs 1-8, E the envelope follower, A the ADSR), the
-- destinations down, a square at each crossing as big as the amount,
-- filled when positive, an outline when negative, a dot where no route is
local MX_NW, MX_CW, MX_RH, MX_Y0 = 47, 8, 9, 19
local MX_LABEL = {"1", "2", "3", "4", "5", "6", "7", "8", "E", "A"}

local function draw_matrix(m, now)
  local blink = now % 0.5 < 0.25
  for s = 1, #MX_LABEL do
    local x = MX_NW + (s - 1) * MX_CW
    if m.learn == s and blink then
      screen_rect(x, 10, MX_CW - 1, 8, 1, true)
      screen_text(x + 2, 10, MX_LABEL[s], 0)
    elseif m.col == s then
      screen_text(x + 2, 10, MX_LABEL[s])
      screen_line(x + 1, 18, x + MX_CW - 3, 18, 1)
    else
      screen_text(x + 2, 10, MX_LABEL[s])
    end
  end
  for i, row in ipairs(m.rows) do
    local y = MX_Y0 + (i - 1) * MX_RH
    local here = i == m.cursor
    local name = fit(row.name, MX_NW - 3)
    if here and m.col == 0 then
      screen_rect(0, y, MX_NW - 2, MX_RH - 1, 1, true)
      screen_text(1, y, name, 0)
    else
      screen_text(1, y, name)
    end
    local add = row.name == "+ ADD"
    for s = 1, #MX_LABEL do
      local x = MX_NW + (s - 1) * MX_CW
      local v = row.amt[s]
      if not add then
        if v == 0 then
          screen_pixel(x + 3, y + 3, 1)
        else
          local a = (v - 64) / 63
          -- 2..7 px: even a route at 0 is bigger than an empty dot
          local n = 2 + math.floor(math.abs(a) * 5 + 0.5)
          local o = (8 - n) // 2
          if a >= 0 then
            screen_rect(x + o, y + o, n, n, 1, true)
          else
            screen_rect(x + o, y + o, math.max(n, 3), math.max(n, 3), 1, false)
          end
        end
      end
      if here and m.col == s then screen_rect(x - 1, y - 1, MX_CW, MX_RH, 1, false) end
    end
  end
  -- more rows than fit: a scroll mark
  if m.total > 4 then
    local h = 54 - MX_Y0
    local th = math.max(3, h * 4 // m.total)
    local ty = MX_Y0 + (h - th) * (m.top - 1) // math.max(1, m.total - 4)
    screen_line(127, ty, 127, ty + th - 1, 1)
  end
end

-- What a knob or key just did, in place of the top line: nothing on the
-- page is covered. Name, value, and a bar between where there's room.
local function draw_popup()
  local p = S.popup
  local v = fit(p.value, 80)
  local vw = screen_text_width(v)
  local l = cut(p.label, 120 - vw)
  local x0, x1 = screen_text_width(l) + 6, 122 - vw
  screen_rect(0, 0, 128, 9, 1, true)
  screen_text(2, 0, l, 0)
  screen_text(126 - vw, 0, v, 0)
  if (p.kind == 0 or p.kind == 1 or p.kind == 4) and x1 - x0 >= 20 then
    local w = x1 - x0
    screen_rect(x0, 2, w, 5, 0, false)
    local at = math.floor(p.pos / 127 * (w - 2) + 0.5)
    local a, b = 0, at
    if p.kind == 1 then a = (w - 2) // 2 end
    if b < a then a, b = b, a end
    if b > a then screen_rect(x0 + 1 + a, 3, b - a, 3, 0, true) end
    if p.kind == 1 then
      local m = x0 + 1 + (w - 2) // 2
      screen_line(m, 1, m, 7, 0)
    end
  end
end

-- a swarm's buffer: 1 no input (hollow), 2 recording (a dot), 3 held (two
-- bars), 4 a file (a triangle)
local function draw_state(x, st)
  if st == 1 then screen_rect(x, 1, 5, 5, 1, false)
  elseif st == 2 then
    screen_rect(x + 1, 1, 3, 5, 1, true)
    screen_rect(x, 2, 5, 3, 1, true)
  elseif st == 3 then
    screen_rect(x, 1, 2, 5, 1, true)
    screen_rect(x + 3, 1, 2, 5, 1, true)
  elseif st == 4 then
    for i = 0, 2 do screen_rect(x + i * 2, 1 + i, 2, 5 - 2 * i, 1, true) end
  end
end

-- the top line's right half, from the right: the CPU, E2-E4 as three
-- upright bars, the swarms' states. Returns where it starts.
local function draw_status()
  local x = 128
  if S.cpu then
    local st = S.cpu .. "%" .. (S.gov > 0 and " G" .. S.gov or "")
    x = x - screen_text_width(st)
    screen_text(x, 0, st)
  end
  local L = S.levels
  if L then
    x = x - 15
    for i = 1, 3 do
      local bx, h = x + (i - 1) * 4, math.floor(L[i] / 127 * 7 + 0.5)
      screen_line(bx, 7, bx + 2, 7, 1)
      if h > 0 then screen_rect(bx, 7 - h, 3, h, 1, true) end
    end
    x = x - 3
    for w = 2, 1, -1 do
      if L[3 + w] > 0 then
        x = x - 7
        draw_state(x, L[3 + w])
      end
    end
  end
  return x
end

local function redraw()
  local now = get_time()
  screen_clear()
  screen_font(1, 1)
  if not S.page then
    screen_text(0, 0, "pappus")
    screen_text(128 - screen_text_width("v" .. VERSION), 0, "v" .. VERSION)
    screen_line(0, 9, 127, 9, 1)
    if S.lost == "bye" then
      screen_text(0, 16, "pappus stopped")
      screen_text(0, 32, "load it on the norns:")
      screen_text(0, 40, "this comes back by itself")
    elseif S.lost == "quiet" then
      screen_text(0, 16, "pappus not answering")
      screen_text(0, 32, "norns off, unplugged,")
      screen_text(0, 40, "or busy: still listening")
    else
      screen_text(0, 16, "waiting for pappus")
      screen_text(0, 32, "start pappus on the norns")
      screen_text(0, 40, "PARAMS > ACHENE: control")
      screen_text(0, 48, "auto, channel " .. cfg.ch)
    end
    screen_refresh()
    return
  end
  local pg = S.page
  if S.popup and now < S.popup_until then
    draw_popup()
  else
    local x = draw_status()
    if S.map then
      local t = cut(S.map.name, x - 5)
      screen_rect(0, 0, screen_text_width(t) + 2, 8, 1, true)
      screen_text(1, 0, t, 0)
    else
      screen_text(0, 0, cut(pg.name, x - 3))
    end
  end
  screen_line(0, 9, 127, 9, 1)
  if S.matrix then
    draw_matrix(S.matrix, now)
  else
    for i = 1, 8 do
      if pg.slots[i] and pg.slots[i].label ~= "" then cell(i, pg.slots[i], now) end
    end
  end
  draw_actions()
  screen_refresh()
end

local leds

-- no page any more: back to the waiting screen, keys dark. The hello
-- metro starts asking for a page again, since there is none.
local function lose(why)
  S.page, S.popup, S.lost, S.cpu, S.matrix = nil, nil, why, nil, nil
  S.acts, S.marks, S.map, S.levels = {}, {}, nil, nil
  S.keys = {}
  leds()
  S.dirty = true
end

local frame = metro.init(function()
  local now = get_time()
  if S.page and now - S.heard > QUIET then lose("quiet") end
  -- a popup or a highlight running out needs a frame too
  if (S.popup and now >= S.popup_until) then S.popup = nil S.dirty = true end
  if (S.touched and now >= S.touched_until) then S.touched = nil S.dirty = true end
  if S.dirty then
    S.dirty = false
    redraw()
  end
end, 1 / 30)
if frame then frame:start() end

-- ------------------------------------------------------------- the keys

function leds()
  for k = 1, 16 do
    -- 16 x a brightness on top of the colour: 0 full, else eighths
    local v = S.keys[k] or 1
    local c, by = PALETTE[v % 16] or PALETTE[1], v // 16
    if by > 0 then c = {c[1] * by // 8, c[2] * by // 8, c[3] * by // 8} end
    if S.held[k] and (S.keys[k] or 1) <= 1 then c = PALETTE[2] end
    key_led(k, c[1], c[2], c[3])
  end
  key_led_refresh()
end

-- ------------------------------------------------------------- from pappus

-- a reader over the message's bytes after the command
local function reader(b, i)
  local r = {}
  function r.byte()
    local v = b:byte(i) or 0
    i = i + 1
    return v
  end
  function r.str()
    local j = b:find("\0", i, true) or #b
    local s = b:sub(i, j - 1)
    i = j + 1
    return s
  end
  return r
end

local function slot(r)
  return {label = r.str(), value = r.str(), pos = r.byte(), kind = r.byte()}
end

function event_sysex(b, port)
  if b:byte(2) ~= 0x7D or b:byte(3) ~= 0x50 or b:byte(4) ~= 0x41 then return end
  -- the F7 off the end, so it isn't read as data
  if b:byte(#b) == 0xF7 then b = b:sub(1, -2) end
  local cmd = b:byte(5)
  local r = reader(b, 6)
  S.heard = get_time()
  if cmd == CMD_BYE then
    lose("bye")
    return
  elseif cmd == CMD_PAGE then
    local pg = {index = r.byte(), count = r.byte(), name = r.str(), slots = {}}
    for i = 1, 8 do pg.slots[i] = slot(r) end
    S.page = pg
    S.popup = nil
    -- a MATRIX follows the MOD MATRIX page; any other page has slots
    if pg.name ~= "MOD MATRIX" then S.matrix = nil end
  elseif cmd == CMD_VALUE then
    local i = r.byte()
    if S.page and i >= 1 and i <= 8 then
      -- no label in a VALUE: it keeps the page's
      local sl = S.page.slots[i]
      sl.value, sl.pos, sl.kind = r.str(), r.byte(), r.byte()
    end
  elseif cmd == CMD_KEYS then
    for k = 1, 16 do S.keys[k] = r.byte() end
    leds()
  elseif cmd == CMD_STATUS then
    S.cpu, S.gov, S.lite = r.byte(), r.byte(), r.byte() == 1
  elseif cmd == CMD_MATRIX then
    local m = {learn = r.byte(), col = r.byte(), cursor = r.byte(),
               total = r.byte(), top = r.byte(), rows = {}}
    for i = 1, math.min(4, m.total - m.top + 1) do
      local row = {name = r.str(), amt = {}}
      for s = 1, #MX_LABEL do row.amt[s] = r.byte() end
      m.rows[i] = row
    end
    S.matrix = m
  elseif cmd == CMD_ACTIONS then
    for i = 1, 4 do S.acts[i] = {label = r.str(), on = r.byte() == 1} end
  elseif cmd == CMD_MARKS then
    for i = 1, 8 do S.marks[i] = {r.byte(), r.byte()} end
  elseif cmd == CMD_MAP then
    local by = r.byte()
    if by > 0 then
      -- 1 a modulation source, 2 a macro, whose name is the whole title
      S.map = {name = (by == 1 and "MOD " or "") .. r.str(), amt = {}}
      for i = 1, 8 do
        local sign, pc = r.byte(), r.byte()
        S.map.amt[i] = sign > 0 and (sign == 2 and -pc or pc) or nil
      end
    else
      S.map = nil
    end
  elseif cmd == CMD_LEVELS then
    S.levels = {r.byte(), r.byte(), r.byte(), r.byte(), r.byte()}
  elseif cmd == CMD_POPUP then
    S.popup = {label = r.str(), value = r.str(), pos = r.byte(), kind = r.byte()}
    S.popup_until = get_time() + 1.0
  else
    return
  end
  S.dirty = true
end

-- SysEx over USB also arrives here in 3-byte pieces: not ours to read
function event_midi(b1, b2, b3, port) end

-- ------------------------------------------------------------- to pappus

local function send(cc, v) midi_cc(cc, v, cfg.ch) end

-- until pappus has answered, say hello every two seconds: the norns may
-- start after achene does, or pappus may not be running yet
local hello = metro.init(function()
  if not S.page then send(CC_HELLO, 127) end
end, 2)
if hello then hello:start() end

-- encoder acceleration, as achene's opxy script does it: the speed in
-- detents a second, smoothed over the last turns; up to 12 a step a
-- detent, then one more for every 6, up to 8. A pause (0.15 s) or a turn
-- back starts slow again. Not for E1 (pages), choices, switches or counts
-- (kinds 2-4), nor while turning fine (SHIFT held or the knob pushed).
-- enc_steady is set by achene's PC simulator so its quick test turns stay
-- a step a detent.
local acc = {}   -- per encoder: the last turn's time, the speed
local function accel(n, d)
  local now, a = get_time(), acc[n]
  if not a then a = {now, 0} acc[n] = a end
  local dt, v = now - a[1], a[2]
  a[1] = now
  local kind = 0
  if n >= 5 and S.page and S.page.slots[n - 4] then kind = S.page.slots[n - 4].kind end
  -- on MOD MATRIX only E7 (the amount) is a level; the rest move a step
  -- mapping: every knob is a depth, a choice's too
  if S.map then kind = 1 end
  if S.matrix then kind = (n == 7 and S.matrix.col > 0) and 1 or 2 end
  if n == 1 or kind >= 2 or not cfg.accel or enc_steady or S.held[16] or S.pushed[n]
    or dt <= 0 then return d end
  if dt > 0.15 or v * d < 0 then a[2] = 0 return d end
  v = 0.6 * v + 0.4 * d / dt
  a[2] = v
  local m = clamp(1 + (math.abs(v) - 12) / 6, 1, 8)
  local by = math.floor(math.abs(d) * m + 0.5)
  return d > 0 and by or -by
end

function event_enc(n, d)
  d = accel(n, d)
  while d ~= 0 do   -- a fast spin can be more than one CC holds
    local step = math.max(-63, math.min(d, 63))
    send(CC_ENC + n, 64 + step)
    d = d - step
  end
  if n >= 5 and not S.matrix then
    S.touched, S.touched_until = n - 4, get_time() + 0.6
    S.dirty = true
  end
end

function event_enc_key(n, z)
  S.pushed[n] = z == 1 or nil
  send(CC_PUSH + n, z == 1 and 127 or 0)
end

function event_key(n, z)
  S.held[n] = z == 1 or nil
  send(CC_KEY + n, z == 1 and 127 or 0)
  leds()
end

leds()
redraw()
send(CC_HELLO, 127)
print("pappus " .. VERSION .. ": ch " .. cfg.ch)
