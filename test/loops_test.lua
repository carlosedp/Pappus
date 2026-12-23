-- LOOP RECORDING, the script's half (loop_test.py has the engine's).
--
--   * REC starts at once: loopstart before anything else is set, and the
--     tape is put back to 1x, whole window, no SYNC
--   * REC again: BUFFR is the time between, sent BEFORE the engine is told
--     it's a loop; then OVERDUB on and off; CLEAR lets LOCK go
--   * on the beat or bar, the start waits and the length is whole units,
--     whichever side of one the press lands
--   * the buffer's end closes it; half a second is the shortest
--   * OVERDUB only at 1x, either way; the input comes back from OFF or FILE
--   * LOCK let go, BUFFR moved, a file or a snapshot: no loop any more
--   * a snapshot brings a loop back, and won't save half of one
--   * K1 + K3 records on TAPE's waveform only; elsewhere it's dice
--   * SYNC is exact for a loop (XFADE takes nothing off it)

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
dofile("pappus.lua")
init()

local fails = {}
local function check(cond, msg) if not cond then fails[#fails + 1] = msg end end
local function near(a, b, e) return math.abs(a - b) < (e or 1e-6) end

-- every engine command, in order
local log = {}
for _, n in ipairs({ "loopstart", "mloop", "mbuflen", "mlock", "mplay", "nloop", "mdub", "tapesync", "gsync" }) do
  local real = engine[n]
  engine[n] = function(...) log[#log + 1] = { n, ... }; return real(...) end
end
local function sent(n)
  local at, v
  for i, c in ipairs(log) do if c[1] == n then at, v = i, c[2] end end
  return v, at
end
local function wait(s)
  local n = math.floor(s * 50 + 0.5)
  for _ = 1, n do mock.advance_time(s / n); LOOP.tick() end
end

-- a plain loop
params:set("m_speed", -2); params:set("m_win_end", 0.4); params:set("m_tsync", 4)
params:set("m_src", 3); params:set("m_src", 1)
check(LOOP.next(1) == "REC", "an empty swarm doesn't offer REC")
log = {}
check(LOOP.press(1) == "REC", "a press did not start REC")
check(log[1][1] == "loopstart", "something was sent before the loop started: " .. log[1][1])
check(sent("mloop") == nil, "mode 1 was sent twice")
check(params:get("m_src") == 3, "the input did not come back from OFF")
check(params:get("m_lock") == 2 and params:get("m_play") == 2, "REC did not set LOCK and TAPE")
check(tape_speed(1) == 1 and params:get("m_win_end") == 1 and params:get("m_tsync") == 1,
  "the tape was left bent or cut")
check(swarm_state(1) == 2, "the mark doesn't say recording")
wait(3.2)
check(LOOP.says(1) == "REC 3.2", "it says " .. tostring(LOOP.says(1)))
log = {}
check(LOOP.press(1) == "PLAY", "the second press did not close it")
check(near(params:get("m_buflen"), 3.2), "the loop is " .. params:get("m_buflen") .. " s, not 3.2")
local v, at = sent("mloop")
local _, before = sent("mbuflen")
check(v == 2 and before and before < at, "the engine was told of a loop before its length")
check(LOOP.has(1) and swarm_state(1) == 3 and LOOP.next(1) == "DUB", "a closed loop isn't one")

-- overdub
log = {}
check(LOOP.press(1) == "OVERDUB" and sent("mloop") == 3, "no overdub")
check(swarm_state(1) == 2, "the mark doesn't say overdub")
check(LOOP.press(1) == "PLAY" and sent("mloop") == 2, "overdub did not stop")
params:set("m_speed", 1.5)
check(LOOP.press(1) == "SPEED NOT 1X" and LOOP.st[1] == nil, "it overdubbed at 1.5x")
params:set("m_speed", -1)
check(LOOP.press(1) == "OVERDUB", "it won't overdub backwards"); LOOP.press(1)
params:set("m_speed", 1)
params:set("m_src", 5)
LOOP.press(1); check(params:get("m_src") == 3, "overdub did not bring the input back"); LOOP.press(1)

-- SYNC: the loop itself, not the loop less XFADE
params:set("clock_tempo", 75)          -- 4 beats are 3.2 s
params:set("m_tsync", 4)
check(tape_speed(1) == 1, "1 BAR of a 1 bar loop is " .. tape_speed(1) .. "x")
params:set("clock_tempo", 150)
check(near(tape_speed(1), 2), "at twice the tempo it is " .. tape_speed(1) .. "x")
params:set("m_win_end", 0.5)
check(not near(tape_speed(1), 1), "a cut loop lost its XFADE")
params:set("m_win_end", 1); params:set("m_tsync", 1)

-- what ends it being a loop
local len = params:get("m_looplen")
log = {}
params:set("m_buflen", 5); check(sent("mloop") == 0 and not LOOP.has(1), "BUFFR moved and it's still a loop")
params:set("m_buflen", len); check(LOOP.has(1), "BUFFR put back and it isn't one")
params:set("m_lock", 1); check(sent("mloop") == 0 and params:get("m_looplen") == 0, "LOCK let go of nothing")
check(LOOP.clear(1) == "NO LOOP", "CLEAR cleared nothing")

-- clear, from each state
LOOP.press(1); wait(1)
check(LOOP.clear(1) == "CLEARED" and LOOP.st[1] == nil and params:get("m_lock") == 1 and sent("mloop") == 0,
  "CLEAR during REC left something on")

-- the shortest and the longest
LOOP.press(1); wait(0.1); LOOP.press(1)
check(near(params:get("m_buflen"), 0.5), "the shortest loop is " .. params:get("m_buflen"))
LOOP.clear(1); LOOP.press(1); wait(61)
check(LOOP.st[1] == nil and params:get("m_buflen") > 59.5 and params:get("m_buflen") <= LOOP.MAX, "the buffer's end did not close it: "
  .. params:get("m_buflen"))
LOOP.clear(1)

-- on the bar
params:set("clock_tempo", 120)
local T0 = util.time()
clock.get_beats = function() return (util.time() - T0) * 2 end
local waiting
clock.run = function(f) waiting = coroutine.create(f); coroutine.resume(waiting) end
local waiting_unit
clock.sync = function(u) waiting_unit = u; coroutine.yield() end
params:set("loop_quant", 3)
log = {}
check(LOOP.press(1) == "WAIT" and #log == 0 and waiting_unit == 4, "it did not wait for the bar")
check(LOOP.press(1) == "CANCELLED", "a second press did not call it off")
coroutine.resume(waiting); check(LOOP.st[1] == nil, "a cancelled REC started anyway")
for _, c in ipairs({ { 3.7, 4 }, { 4.4, 4 }, { 0.3, 2 }, { 5.1, 6 } }) do
  LOOP.press(1); coroutine.resume(waiting)
  check(LOOP.st[1] == "rec", "it never started")
  wait(c[1]); LOOP.press(1)
  check(near(params:get("m_buflen"), c[2]), "pressed at " .. c[1] .. " s the loop is "
    .. params:get("m_buflen") .. ", not " .. c[2])
  LOOP.clear(1)
end
LOOP.press(1); coroutine.resume(waiting); wait(61)
check(near(params:get("m_buflen"), 58), "a full buffer is not whole bars: " .. params:get("m_buflen"))

-- snapshots
params:set("loop_quant", 1)
clock.run = function(f) local co = coroutine.create(f); assert(coroutine.resume(co)) end
clock.sync = function() coroutine.yield() end
wait(1); LOOP.clear(1); LOOP.press(1); wait(2.5)
snap_store(7); check(not snap_occupied(7), "a snapshot was taken in the first pass")
LOOP.press(1); wait(0.1); LOOP.press(1)
snap_store(7); check(snap_occupied(7) and LOOP.st[1] == nil, "saving did not end the overdub")
params:set("m_lock", 1); params:set("m_buflen", 9)
snap_recall(7)
check(LOOP.has(1) and near(params:get("m_buflen"), 2.5) and sent("mloop") == 2, "the snapshot's loop isn't one")
snap_recall(99)
check(not LOOP.has(1) and sent("mloop") == 0, "an empty slot left a loop")

-- the keys
for i, pg in ipairs(pappus.pages) do if pg.kind == "grain" and pg.sw == 1 then goto_page_index(i) end end
local function k1(n) key(1, 1); key(n, 1); key(n, 0); key(1, 0) end
params:set("m_play", 1); k1(3)
check(LOOP.st[1] == nil, "K1 + K3 on GRAINS recorded instead of rolling")
params:set("m_play", 2); redraw()
key(1, 1); key(3, 1); check(LOOP.st[1] == "rec", "K1 + K3 on TAPE's waveform did not record on the press")
key(3, 0); redraw(); key(1, 0); wait(5); redraw()
k1(3); check(LOOP.has(1), "K1 + K3 again did not close it"); redraw()
k1(3); check(LOOP.st[1] == "dub", "no overdub from the keys"); redraw()
k1(2); check(not LOOP.has(1) and LOOP.st[1] == nil, "K1 + K2 did not clear"); redraw()

-- the footswitch param
local act = params:lookup_param("m_rec").action
act(1); act(0); check(LOOP.st[1] == "rec", "the rec param did not record"); LOOP.clear(1)

if LITE then check(LOOP.press(2) == nil, "LITE recorded a swarm it hasn't got") end
if #fails == 0 then print("LOOPS TEST OK") else
  for _, f in ipairs(fails) do print("  FAIL " .. f) end
  os.exit(1)
end
