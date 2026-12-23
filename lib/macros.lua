-- macros: PERFORM's eight knobs and four buttons.
--
-- A macro moves any number of parameters at once, each by its own depth. It
-- ADDS to them: the parameters keep their settings and their knobs, and at 0
-- a macro does nothing. So it goes in where modulation does (mod_apply in
-- pappus.lua), as one more offset per parameter, and everything that already
-- shows a modulated value shows a macro's too.
--
--   macro1-8    knobs, -100 % to +100 %. Also modulation destinations.
--   macro9-12   buttons: all the way in while held, gone on release.
--
-- All twelve are params, so norns' PMAP puts them on any MIDI controller.
--
-- What they are mapped to is not a param and not in a snapshot: it belongs to
-- the set-up, not to one sound, and a snapshot changes the sound under the
-- same macros. It is kept in macros.txt in the script's data folder, and
-- beside each pset (macros-NN.txt). One line per thing:
--   name <macro> <name>
--   map <macro> <param id> <depth, -1..1 of the param's range>
--
-- Global, not local: the script's main chunk is at Lua's 200-local ceiling.

local MC = { KNOBS = 8, N = 12, map = {}, names = {}, sel = 1, armed = nil,
             rev = 0 }      -- rev: goes up when a name or a mapping changes

local IDS = {}
for i = 1, MC.N do IDS[i] = "macro" .. i; MC.map[i] = {}; MC.names[i] = "" end
MC.IDS = IDS

-- A first set to play with, until there is a macros.txt. At rest it changes
-- nothing. The buttons are the punch-ins achene had before macros.
local DEFAULTS = {
  { "SIZE",   { m_size = 0.4, n_size = 0.4 } },
  { "SCATTR", { m_spray = 0.6, n_spray = 0.6 } },
  { "SWARM",  { m_swarm = 0.7, n_swarm = 0.7 } },
  { "RING",   { p_wet = 0.6, p_damp = 0.3 } },
  { "DIRT",   { drive = 0.6, crush = 0.3 } },
  { "ECHO",   { s_wet = 0.6, s_feedback = 0.2 } },
  { "SPACE",  { r_verb = 0.6, r_shimmer = 0.2 } },
  { "WOW",    { k_wow = 0.5 } },
  { "REV",    { m_reverse = 1, n_reverse = 1 } },
  { "FREEZE", { m_lock = 1, n_lock = 1, s_hold = 1 } },
  { "HOLD",   { s_hold = 1 } },
  { "CLEAN",  { bypass = 1 } },
}

-- set by MC.setup: can(id) can a macro move it, refresh() apply now,
-- text(id) its short name
MC.can = function() return true end
MC.refresh = function() end
MC.text = function(id) return id end

local function changed() MC.rev = MC.rev + 1; MC.dirty = true end

function MC.label(i)
  local n = MC.names[i]
  if n and n ~= "" then return n end
  return i <= MC.KNOBS and ("MAC " .. i) or ("BTN " .. (i - MC.KNOBS))
end

local function find(i, id)
  for k, m in ipairs(MC.map[i]) do if m.id == id then return m, k end end
end

function MC.depth(i, id)
  local m = id and find(i, id)
  return m and m.d or nil
end

-- d detents on a mapped knob: 2 % of its range each, 0.2 % fine. Returns the
-- depth, or nil if a macro can't move it.
function MC.turn(i, id, d, fine)
  if not id or id:match("^macro%d") or not MC.can(id) then return nil end
  local m = find(i, id)
  if not m then
    m = { id = id, d = 0 }
    MC.map[i][#MC.map[i] + 1] = m
  end
  m.d = util.clamp(util.round(m.d + d * (fine and 0.002 or 0.02), 0.002), -1, 1)
  changed()
  MC.refresh()
  return m.d
end

function MC.unmap(i, id)
  local _, k = find(i, id)
  if not k then return false end
  table.remove(MC.map[i], k)
  changed()
  MC.refresh()
  return true
end

-- mappings turned back to nothing are no mappings
function MC.tidy(i)
  for k = #MC.map[i], 1, -1 do
    if MC.map[i][k].d == 0 then table.remove(MC.map[i], k); changed() end
  end
  MC.keep()
end

function MC.clear(i)
  MC.map[i] = {}
  changed()
  MC.refresh()
  MC.keep()
end

function MC.press(i, z)
  params:set(IDS[i], z)
  MC.refresh()
end

function MC.release()
  for i = MC.KNOBS + 1, MC.N do
    if params:get(IDS[i]) ~= 0 then MC.press(i, 0) end
  end
end

-- a macro's value, with what modulates it: offs is mod_apply's sums, in
-- fractions of the knob's range, which is 2 wide
function MC.value(i, offs)
  local v = params:get(IDS[i])
  if i > MC.KNOBS then return v end
  local o = offs and offs[IDS[i]]
  return o and util.clamp(v + 2 * o, -1, 1) or v
end

-- mod_apply's part: add every macro that is off 0 to the sums
function MC.apply(offs, seen)
  for i = 1, MC.N do
    local v = MC.value(i, offs)
    if v ~= 0 then
      local maps = MC.map[i]
      for k = 1, #maps do
        local m = maps[k]
        offs[m.id] = (offs[m.id] or 0) + v * m.d
        seen[m.id] = true
      end
    end
  end
end

-- ---------------------------------------------------------------------------
-- keeping them
-- ---------------------------------------------------------------------------

local function folder() return norns and norns.state and norns.state.data end
function MC.path(n)
  local f = folder()
  return f and (f .. (n and string.format("macros-%02d.txt", n) or "macros.txt"))
end

function MC.write(path)
  local f = path and io.open(path, "w")
  if not f then return false end
  for i = 1, MC.N do
    if MC.names[i] ~= "" then f:write("name ", i, " ", MC.names[i], "\n") end
    for _, m in ipairs(MC.map[i]) do
      f:write(string.format("map %d %s %.3f\n", i, m.id, m.d))
    end
  end
  f:close()
  return true
end

-- write macros.txt if anything changed since
function MC.keep()
  if MC.dirty and MC.ready and MC.write(MC.path()) then MC.dirty = false end
end

local function show_names()
  for i = 1, MC.N do params:set(IDS[i] .. "_name", MC.names[i], true) end
end

-- false, and nothing touched, if there is no such file
function MC.read(path)
  local f = path and io.open(path, "r")
  if not f then return false end
  local map, names = {}, {}
  for i = 1, MC.N do map[i] = {}; names[i] = "" end
  for line in f:lines() do
    local i, rest = line:match("^name (%d+) (.+)$")
    i = tonumber(i)
    if i and names[i] then names[i] = rest end
    local j, id, d = line:match("^map (%d+) (%S+) (%S+)$")
    j, d = tonumber(j), tonumber(d)
    -- a param this version hasn't got is left out
    if j and map[j] and d and MC.can(id) then
      map[j][#map[j] + 1] = { id = id, d = util.clamp(d, -1, 1) }
    end
  end
  f:close()
  MC.map, MC.names = map, names
  show_names()
  changed()
  MC.refresh()
  return true
end

function MC.defaults()
  for i, def in ipairs(DEFAULTS) do
    MC.names[i], MC.map[i] = def[1], {}
    -- in a fixed order: pairs has none
    local ids = {}
    for id in pairs(def[2]) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
      if MC.can(id) then MC.map[i][#MC.map[i] + 1] = { id = id, d = def[2][id] } end
    end
  end
  show_names()
  changed()
end

function MC.add_params()
  params:add_separator("macros_sep", "MACROS")
  for i = 1, MC.N do
    if i <= MC.KNOBS then
      params:add_control(IDS[i], "macro " .. i, controlspec.new(-1, 1, "lin", 0, 0, ""),
        function(p) local v = util.round(p:get() * 100)
          return v == 0 and "0%" or string.format("%+d%%", v)
        end)
    else
      params:add_binary(IDS[i], "button " .. (i - MC.KNOBS), "momentary", 0)
      -- a pset saved with one held would load with it stuck in
      if params.set_save then params:set_save(IDS[i], false) end
    end
    params:set_action(IDS[i], function() MC.refresh() end)
  end
  for i = 1, MC.N do
    local id = IDS[i] .. "_name"
    params:add_text(id, (i <= MC.KNOBS and "name " .. i or "button name " .. (i - MC.KNOBS)), "")
    params:set_action(id, function(x)
      if not MC.ready or x == MC.names[i] then return end
      -- it goes into a line of text, and on achene's screen
      MC.names[i] = (x or ""):gsub("[^\32-\126]", ""):sub(1, 8)
      changed()
      MC.keep()
    end)
    if params.set_save then params:set_save(id, false) end
  end
end

-- after the params exist and before the modulation runs
function MC.setup(opts)
  MC.can, MC.refresh, MC.text = opts.can, opts.refresh, opts.text
  if not MC.read(MC.path()) then MC.defaults() end
  MC.dirty = false
  MC.ready = true
  -- a pset takes the mappings with it
  params.action_write = function(_, _, n) MC.write(MC.path(tonumber(n))) end
  params.action_read = function(_, _, n)
    if MC.read(MC.path(tonumber(n) or 0)) then MC.keep() end
  end
  params.action_delete = function(_, _, n)
    local p = tonumber(n) and MC.path(tonumber(n))
    if p then os.remove(p) end
  end
end

function MC.cleanup()
  MC.release()
  MC.keep()
  MC.ready, MC.armed = false, nil
end

return MC
