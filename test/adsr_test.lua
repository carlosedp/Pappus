-- The ADSR: a modulation source that MIDI notes and the grid's note keys play.
--
--   * attack, decay, sustain and release take the time and reach the level
--     their knobs say, heard as a parameter that moves
--   * MIDI notes open it with "notes" off, on the channel set there
--   * the last key up lets it go, not the first; a new note starts it again
--     from where it is, with no step
--   * a note shorter than a tick is not lost
--   * TRIG picks who may play it; the grid's note keys do, others don't
--   * a page turned, a port changed or a grid gone never leaves it open
--   * LFO HOLD stops it where it is; dice leaves TRIG alone; snapshots keep it

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
dofile("pappus.lua")
init()

local fails = {}
local function check(cond, msg) if not cond then fails[#fails + 1] = msg end end
local function near(a, b, tol) return math.abs(a - b) <= tol end
local mmod = mock.metros[2]
local DT = 1 / 60
local function run(sec)
  for _ = 1, math.floor(sec / DT + 0.5) do mock.advance_time(DT); mmod.event() end
end
local function on(n, ch) mock.midi.send({ type = "note_on", note = n, vel = 100, ch = ch or 1 }) end
local function off(n, ch) mock.midi.send({ type = "note_off", note = n, ch = ch or 1 }) end
local function quiet() run(3); check(ADSR.val == 0 and ADSR.stage == "off", "it does not come to rest: " .. ADSR.stage) end
local function page(kind)
  for i, p in ipairs(pappus.pages) do if p.kind == kind then goto_page_index(i); return i end end
end

params:set("mi_mode", 1)
params:set("drive", 0)
params:set("adsr_d1", MX.index_of("drive")); params:set("adsr_a1", 1)
params:set("adsr_atk", 0.5); params:set("adsr_dec", 0.5)
params:set("adsr_sus", 0.4); params:set("adsr_rel", 1)

-- the stages, on DRIVE
run(0.1); check(pval("drive") == 0, "it moves with nothing played")
on(60); run(0.25)
check(near(pval("drive"), 0.5, 0.05), "half the attack is not half way up: " .. pval("drive"))
run(0.25); check(near(pval("drive"), 1, 0.05), "the attack does not get to the top: " .. pval("drive"))
run(0.6); check(near(pval("drive"), 0.4, 0.02), "the decay does not get to SUSTAIN: " .. pval("drive"))
run(2); check(near(pval("drive"), 0.4, 0.001), "SUSTAIN does not hold")
params:set("adsr_sus", 0.7); run(0.3)
check(near(pval("drive"), 0.7, 0.01), "SUSTAIN's knob does not move a held note")
params:set("adsr_sus", 0.4); run(0.3)
off(60); run(0.5)
check(pval("drive") > 0.01 and pval("drive") < 0.2, "half the release: " .. pval("drive"))
run(0.6); check(pval("drive") == 0 and params:get("drive") == 0, "the release does not get to 0")

-- the last key up
on(60); run(1.5); on(64); run(1.5); off(60); run(1)
check(ADSR.stage == "sustain", "one of two keys up let it go")
off(64); run(0.1); check(ADSR.stage == "release", "the last key up did not let it go")

-- again before it is down: from where it is
local was = ADSR.val
on(62); run(DT); check(ADSR.val >= was and ADSR.val < was + 0.1, "a new note steps")
off(62); quiet()

-- shorter than a tick
params:set("adsr_atk", 0.01)
on(60); off(60); run(DT); check(ADSR.val > 0.9, "a very short note is lost: " .. ADSR.val)
quiet()

-- the channel set for notes
params:set("mi_ch", 3)          -- channel 2
on(60, 1); run(0.1); check(ADSR.val == 0, "a note on another channel opened it")
on(60, 2); run(0.1); check(ADSR.val > 0, "a note on its channel did not")
off(60, 2); params:set("mi_ch", 1); quiet()

-- TRIG, MIDI and the grid
local function press(x, y) mock.grid.key(x, y, 1) end
local function lift(x, y) mock.grid.key(x, y, 0) end
page("grain")
press(3, 2); run(0.1); check(ADSR.val > 0, "a grid note did not open it")
lift(3, 2); quiet()
press(14, 2); run(0.1); check(ADSR.val == 0, "an octave key opened it"); lift(14, 2)
params:set("adsr_trig", 2)
press(3, 2); run(0.1); check(ADSR.val == 0, "TRIG MIDI: the grid opened it"); lift(3, 2)
params:set("adsr_trig", 3)
on(60); run(0.1); check(ADSR.val == 0, "TRIG GRID: a note opened it"); off(60)
params:set("adsr_trig", 1)
page("spettru"); press(5, 1); run(0.1); check(ADSR.val > 0, "RESONATOR's keys do not open it")
page("shader"); lift(5, 1); run(0.1)
check(ADSR.stage == "release", "a page turned under a key left it open")
press(5, 1); run(0.1); check(ADSR.stage == "release" or ADSR.stage == "off", "a value key opened it")
lift(5, 1); quiet()

-- what goes away takes its keys along
on(60); run(1); params:set("mi_dev", 2); run(0.1)
check(ADSR.stage == "release", "another port left a note open")
params:set("mi_dev", 1); quiet()
on(60); run(1); mock.midi.send({ type = "cc", cc = 123, val = 0, ch = 1 }); run(0.1)
check(ADSR.stage == "release", "all notes off left it open"); quiet()

-- HOLD, and a note meanwhile
on(60); run(1); params:set("mod_hold", 2); off(60)
local v = ADSR.val; run(1); check(ADSR.val == v, "LFO HOLD does not stop it")
on(61); run(DT); off(61); run(DT); params:set("mod_hold", 1); run(DT)
check(ADSR.stage == "release", "a note under HOLD was saved up"); quiet()

-- BYPASS (the value key above was DRIVE's)
params:set("drive", 0)
on(60); run(1); params:set("mod_bypass", 2); run(0.1)
check(pval("drive") == 0, "LFO BYPASS does not reach it")
params:set("mod_bypass", 1); off(60); quiet()

-- the page: it draws in every stage; dice leaves TRIG and the destinations
local ai = page("adsrmod")
check(ai and pappus.pages[ai].src == 10, "no ADSR page")
on(60); for _ = 1, 5 do redraw(); run(0.15) end
off(60); redraw(); run(0.2); redraw(); quiet(); redraw()
params:set("adsr_trig", 2)
for _ = 1, 40 do dice_page() end
check(params:get("adsr_trig") == 2, "dice changed TRIG")
check(params:get("adsr_d1") == MX.index_of("drive"), "dice changed a destination")
local keep = {}
for _, id in ipairs(temp_ids()) do keep[id] = true end
for _, id in ipairs({ "adsr_atk", "adsr_dec", "adsr_sus", "adsr_rel", "adsr_trig", "adsr_d4", "adsr_a4" }) do
  check(keep[id], id .. " is not in snapshots")
end

if #fails > 0 then
  for _, f in ipairs(fails) do print("FAIL " .. f) end
  os.exit(1)
end
print("adsr: ok")
