-- MACHINE: the Turing machine on the sample and hold, and its cell.
--
-- The behaviour that has to be true:
--   MACHINE 0    every slot rewritten every lap - the free random it replaced
--   MACHINE 1    nothing rewritten: a sixteen step loop, repeating exactly
--   in between    some slots hold and some do not
--
-- and its cell: dim while the shape has no use for it, as PHASE is on the
-- shapes that have none, but always there

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
dofile("pappus.lua")
init()

local fails = {}
local function check(cond, msg)
  if not cond then fails[#fails + 1] = msg end
end

local mmod = mock.metros[2]
assert(mmod and mmod.event, "no modulation metro")

-- Collect the next n held values of LFO 1 by running the modulation tick.
-- The rate is set so a step lands well inside a tick, and rpos is watched
-- rather than the value, because a locked machine can hold the same number
-- twice in a row quite legitimately.
local function steps(n)
  local l = pappus.lfos[1]
  local out, last = {}, l.rpos
  local guard = 0
  while #out < n and guard < 200000 do
    guard = guard + 1
    mock.advance_time(1 / 60)
    mmod.event()
    if l.rpos ~= last then
      last = l.rpos
      out[#out + 1] = l.sh
    end
  end
  check(#out == n, "only collected " .. #out .. " steps of " .. n)
  return out
end

local function matches(a, b)
  local n = 0
  for i = 1, math.min(#a, #b) do
    if math.abs(a[i] - b[i]) < 1e-9 then n = n + 1 end
  end
  return n
end

params:set("lfo1_shape", 1)          -- STEP
params:set("lfo1_rate", 100)         -- fastest division, so laps come quickly

-- MACHINE 1: locked. Two consecutive laps must be identical.
params:set("lfo1_machine", 1)
steps(16)                            -- let it settle onto a lap boundary
local lap1 = steps(16)
local lap2 = steps(16)
check(matches(lap1, lap2) == 16,
  "MACHINE 1 is not locked: " .. matches(lap1, lap2) .. "/16 repeated")

-- MACHINE 0: free. Two laps should share almost nothing.
params:set("lfo1_machine", 0)
steps(16)
local f1 = steps(16)
local f2 = steps(16)
check(matches(f1, f2) <= 2,
  "MACHINE 0 is not free: " .. matches(f1, f2) .. "/16 repeated")

-- halfway: some hold, some do not. Averaged over several laps, because one
-- lap of sixteen coin flips is a noisy thing to assert on.
params:set("lfo1_machine", 0.5)
steps(16)
local held, total = 0, 0
local prev = steps(16)
for _ = 1, 8 do
  local cur = steps(16)
  held = held + matches(prev, cur)
  total = total + 16
  prev = cur
end
local frac = held / total
check(frac > 0.15 and frac < 0.85,
  string.format("MACHINE 0.5 held %.0f%% of slots, wanted somewhere between",
    frac * 100))

-- and it rises monotonically: 0.8 must hold more than 0.2
local function hold_frac(m)
  params:set("lfo1_machine", m)
  steps(16)
  local h, t = 0, 0
  local p = steps(16)
  for _ = 1, 8 do
    local c = steps(16)
    h = h + matches(p, c); t = t + 16; p = c
  end
  return h / t
end
local lo, hi = hold_frac(0.2), hold_frac(0.8)
check(hi > lo + 0.2,
  string.format("MACHINE is not monotonic: 0.2 held %.0f%%, 0.8 held %.0f%%",
    lo * 100, hi * 100))
params:set("lfo1_machine", 0)

-- ---------------------------------------------------------------------------
-- the cell
-- ---------------------------------------------------------------------------

-- One page an LFO: PHASE and MACH both there, and the one that does nothing
-- with this shape is drawn dim. E1 reaches every cell all the same.
local pg, pgi
for i, p in ipairs(pappus.pages) do
  if p.kind == "magna" and p.lfo == 1 then pg, pgi = p, i end
end
assert(pg, "no page for LFO 1")
local at = {}
for i, c in ipairs(pg.cells) do at[c.id] = i end
check(#pg.cells == 8, "LFO 1's page has " .. #pg.cells .. " cells")
for shape = 1, 6 do
  params:set("lfo1_shape", shape)
  local pattern = shape <= 2
  check(cell_idle(pg.cells[at.lfo1_phase]) == pattern, "PHASE dim or not, wrong on shape " .. shape)
  check(cell_idle(pg.cells[at.lfo1_machine]) == not pattern, "MACH dim or not, wrong on shape " .. shape)
  check(not cell_idle(pg.cells[at.lfo1_rate]) and not cell_idle(pg.cells[at.lfo1_a1]), "RATE or DEST A is dim")
end

-- step the cursor along the way a player would and see whether E2 ever
-- reaches the parameter
local function reachable(id)
  assert(goto_page_index(pgi), "no page " .. pgi)
  enc(1, -20)
  for _ = 1, 8 do
    local before = params:get(id)
    enc(2, 1); if params:get(id) == before then enc(2, -1) end
    local moved = params:get(id) ~= before
    params:set(id, before)
    if moved then return true end
    enc(1, 1)
  end
  return false
end
for _, id in ipairs({ "rate", "shape", "phase", "machine", "a1", "a2", "a3", "a4" }) do
  check(reachable("lfo1_" .. id), id .. " is not reachable")
end

-- the grid: a row a cell
goto_page_index(pgi)
params:set("lfo1_machine", 0); params:set("lfo1_phase", 0)
mock.grid.key(16, at.lfo1_phase, 1); mock.grid.key(16, at.lfo1_phase, 0)
check(params:get("lfo1_phase") == 1 and params:get("lfo1_machine") == 0, "the grid's PHASE row")
mock.grid.key(16, at.lfo1_machine, 1); mock.grid.key(16, at.lfo1_machine, 0)
check(params:get("lfo1_machine") == 1, "the grid's MACH row")

if #fails > 0 then
  for _, f in ipairs(fails) do print("  FAIL " .. f) end
  print(string.format("MACHINE TEST FAILED (%d)", #fails))
  os.exit(1)
end
print("MACHINE TEST OK")
