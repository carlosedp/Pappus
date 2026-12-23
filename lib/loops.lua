-- LOOP RECORDING: REC starts a loop, REC again closes it, and then it is
-- OVERDUB, on and off. One loop per GRAINSWARM, in its buffer.
--
-- The engine does the parts that have to be exact (looplen, tapedef and
-- recdef in pappus_graph.scd). What it is told:
--
--   loopstart w     the loop's first sample is now
--   mbuflen, mloop  closed: this long, and 2 (playing) or 3 (overdubbing).
--                   The length can come before the tape gets there or after:
--                   it wraps at it either way, so a press rounded to the bar
--                   needs no waiting here.
--
-- A closed loop is LOCK on, MODE TAPE, and BUFFR at its length. m_looplen
-- says that length again, and that is what tells a recorded loop from any
-- other locked buffer: change BUFFR or let LOCK go and it is an ordinary
-- buffer again. Being a param, it goes into snapshots with the audio.
--
-- st[w]: nil, "wait" (for the beat), "rec" (first pass) or "dub".

LOOP = {
  st = {}, t0 = {}, b0 = {}, till = {}, tok = {}, view = {},
  src = { 2, 2 },               -- the input to go back to, from OFF or FILE
  UNITS = { 0, 1, 4 },          -- loop_quant, in beats
  MAX = 59.8,                   -- s: the buffer, less what the join needs
  MIN = 0.5,
}

local function id(w, name) return (w == 2 and "n_" or "m_") .. name end
local function cmd(w, name, ...) engine[(w == 2 and "n" or "m") .. name](...) end
local function spb() return 60 / clock.get_tempo() end

-- is a finished loop in there?
function LOOP.has(w)
  local len = params:get(id(w, "looplen"))
  return len > 0 and params:get(id(w, "lock")) == 2
    and math.abs(params:get(id(w, "buflen")) - len) < 0.00001
end

-- the engine's mloop / nloop
function LOOP.mode(w)
  if LOOP.st[w] == "rec" then return 1 end
  if not LOOP.has(w) then return 0 end
  return LOOP.st[w] == "dub" and 3 or 2
end

-- the whole loop plays, at its exact length: XFADE has nothing to do
function LOOP.seamless(w)
  return LOOP.has(w) and params:get(id(w, "win_start")) <= 0
    and params:get(id(w, "win_end")) >= 1
end

-- what a press would do, for the hint on the waveform and achene's key
function LOOP.next(w)
  local st = LOOP.st[w]
  if st == "wait" then return "CANCEL" elseif st == "rec" then return "PLAY" end
  if st == "dub" then return "PLAY" end
  return LOOP.has(w) and "DUB" or "REC"
end

-- what is going on, or nil
function LOOP.says(w)
  local st = LOOP.st[w]
  if st == "wait" then return "WAIT" end
  if st == "rec" then
    return string.format("REC %.1f", math.min(util.time() - LOOP.t0[w], LOOP.MAX))
  end
  if st == "dub" then return "DUB" end
  return LOOP.has(w) and "LOOP" or nil
end

-- still writing its first pass: the length may have been sent already
function LOOP.busy()
  for w = 1, 2 do
    if LOOP.st[w] == "rec" or util.time() < (LOOP.till[w] or 0) then return true end
  end
  return false
end

local function input_on(w)
  local s = params:get(id(w, "src"))
  if s == 1 or s == 5 then params:set(id(w, "src"), LOOP.src[w]) end
end

function LOOP.start(w)
  LOOP.st[w], LOOP.tok[w] = "rec", nil
  LOOP.t0[w] = util.time()
  LOOP.b0[w] = LOOP.unit(w) > 0 and clock.get_beats() or nil
  -- first, so the rest of this takes no time off the loop
  engine.loopstart(w)
  LOOP.sent(w, 1)
  -- the tape, as it was played: nothing left over to bend or cut it
  for _, v in ipairs({ { "lock", 2 }, { "play", 2 }, { "looplen", 0 }, { "speed", 1 },
                       { "tpitch", 0 }, { "tsync", 1 }, { "win_start", 0 }, { "win_end", 1 } }) do
    params:set(id(w, v[1]), v[2])
  end
  params:set(id(w, "sample"), _path.audio, true)     -- it isn't a file's any more
  LOOP.view[w] = { span = 4, last = 1 }
  for i = 1, #VS[w].wave do VS[w].wave[i] = 0 end
  VS[w].wave_peak = 0.05
  VS[w].marks = {}                -- the grains still on the screen
end

function LOOP.unit(w) return LOOP.UNITS[params:get("loop_quant")] end

-- the length a press now makes
function LOOP.length(w)
  local unit = LOOP.unit(w)
  if unit > 0 and LOOP.b0[w] then
    local s = unit * spb()
    local most = math.max(1, math.floor(LOOP.MAX / s))
    local n = util.clamp(math.floor((clock.get_beats() - LOOP.b0[w]) / unit + 0.5), 1, most)
    while n * s < LOOP.MIN do n = n * 2 end
    return math.min(n * s, LOOP.MAX)
  end
  return util.clamp(util.time() - LOOP.t0[w], LOOP.MIN, LOOP.MAX)
end

function LOOP.close(w)
  local len, el = LOOP.length(w), util.time() - LOOP.t0[w]
  -- still "rec" for these two, so nothing says loop until it is one
  params:set(id(w, "buflen"), len)
  -- the param's own idea of it, or has() would be comparing two roundings
  params:set(id(w, "looplen"), params:get(id(w, "buflen")))
  LOOP.st[w] = nil
  LOOP.till[w] = LOOP.t0[w] + len + 0.05
  LOOP.send(w)
  -- the picture: from the seconds it was drawn over to the loop's own
  local wave, span, old, n = VS[w].wave, LOOP.view[w].span, {}, #VS[w].wave
  for i = 1, n do old[i] = wave[i] end
  for i = 1, n do
    wave[i] = old[math.floor((i - 0.5) / n * len / span * n) + 1] or 0
  end
  VS[w].tpos = (el / len) % 1
end

-- the picture while the length isn't known: from the left, and when it is
-- full it shrinks to half and goes on
function LOOP.draw(w, V, level)
  local v, n = LOOP.view[w], #V.wave
  local el = util.time() - LOOP.t0[w]
  while el >= v.span do
    for i = 1, n do
      V.wave[i] = i <= n / 2 and math.max(V.wave[i * 2 - 1], V.wave[i * 2]) or 0
    end
    v.span, v.last = v.span * 2, math.floor(v.last / 2)
  end
  local slot = util.clamp(math.floor(el / v.span * n) + 1, 1, n)
  for i = math.min(v.last + 1, slot), slot do V.wave[i] = math.max(V.wave[i], level) end
  v.last = slot
  V.wpos, V.tpos, V.last_slot = el / v.span, el / v.span, slot
  V.wave_peak = math.max(V.wave_peak, level)
end

-- The key: REC, close, OVERDUB, stop overdubbing. Returns what it did, or
-- why it didn't.
function LOOP.press(w)
  if LITE and w == 2 then return nil end
  local st = LOOP.st[w]
  if st == "wait" then
    LOOP.st[w], LOOP.tok[w] = nil, nil
    return "CANCELLED"
  elseif st == "rec" then
    LOOP.close(w)
    return "PLAY"
  elseif st == "dub" then
    LOOP.st[w] = nil
    LOOP.send(w)
    return "PLAY"
  elseif LOOP.has(w) then
    -- written one sample at a time, so not at any other speed
    if math.abs(tape_speed(w)) ~= 1 then return "SPEED NOT 1X" end
    input_on(w)
    LOOP.st[w] = "dub"
    LOOP.send(w)
    return "OVERDUB"
  end
  input_on(w)
  local unit = LOOP.unit(w)
  if unit > 0 then
    local tok = {}
    LOOP.st[w], LOOP.tok[w] = "wait", tok
    clock.run(function()
      clock.sync(unit)
      if LOOP.tok[w] == tok then LOOP.start(w) end
    end)
    return "WAIT"
  end
  LOOP.start(w)
  return "REC"
end

-- Not a loop any more, whatever it was: LOCK let go, a file or a snapshot
-- loaded over it. The buffer is left as it is.
function LOOP.drop(w)
  if not LOOP.st[w] and params:get(id(w, "looplen")) == 0 then return end
  LOOP.st[w], LOOP.tok[w], LOOP.till[w] = nil, nil, nil
  params:set(id(w, "looplen"), 0)
  LOOP.send(w)
end

-- CLEAR: the loop goes, and the swarm records as it did before it
function LOOP.clear(w)
  if not (LOOP.st[w] or LOOP.has(w)) then return "NO LOOP" end
  LOOP.drop(w)
  params:set(id(w, "lock"), 1)
  for i = 1, #VS[w].wave do VS[w].wave[i] = 0 end
  return "CLEARED"
end

-- The end of the buffer closes the loop by itself, a little early: in whole
-- units that is as good as on time, and at once it is what was played.
function LOOP.tick()
  for w = 1, 2 do
    if LOOP.st[w] == "rec" then
      local unit, most = LOOP.unit(w), LOOP.MAX
      if unit > 0 then
        local s = unit * spb()
        most = math.max(1, math.floor(LOOP.MAX / s)) * s
      end
      if util.time() - LOOP.t0[w] > most - 0.2 then LOOP.close(w) end
    end
  end
end

function LOOP.add_params()
  params:add_separator("loops", "LOOP RECORDING")
  params:add_option("loop_quant", "rec starts and ends", { "AT ONCE", "ON THE BEAT", "ON THE BAR" }, 1)
  for w = 1, LITE and 1 or 2 do
    -- a binary, not a trigger: those can't be MIDI mapped, and a footswitch
    -- is what this is for
    params:add_binary(id(w, "rec"), w .. " rec / overdub", "trigger", 0)
    params:set_action(id(w, "rec"), function(x) if x == 1 and LOOP.ready then LOOP.press(w) end end)
    params:add_binary(id(w, "recclear"), w .. " clear loop", "trigger", 0)
    params:set_action(id(w, "recclear"), function(x) if x == 1 and LOOP.ready then LOOP.clear(w) end end)
    if params.set_save then
      params:set_save(id(w, "rec"), false)
      params:set_save(id(w, "recclear"), false)
    end
  end
  for w = 1, 2 do
    params:add_control(id(w, "dub"), w .. " overdub keeps",
      controlspec.new(0, 1, "lin", 0, 1, ""))
    params:set_action(id(w, "dub"), function(x) cmd(w, "dub", x) end)
    params:add_control(id(w, "looplen"), w .. " loop length",
      controlspec.new(0, 60, "lin", 0, 0, "s"))
    -- a snapshot's loop is one as soon as its length is back
    params:set_action(id(w, "looplen"), function() if LOOP.ready then LOOP.send(w) end end)
    if params.hide then params:hide(id(w, "looplen")) end
  end
end

return LOOP
