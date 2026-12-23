-- LAUNCH: how a snapshot comes in, its name, and Program Change.
--
--   * FADE is the long duck it always was, QUICK is a fraction of a second
--   * NEXT BAR waits, and is open again ON the bar, with the clocks lined up
--   * while it waits: another slot takes its place, the same one calls it
--     off, clearing it calls it off, leaving NEXT BAR calls it off
--   * a Program Change picks slot = program + 1, on the MIDI channel, never
--     an empty slot, never twice, and only when asked for
--   * a name goes with the slot, survives saving over it, and is typed
--     without the editor's keys leaking into the page

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
dofile("pappus.lua")
init()

local fails = {}
local function check(cond, msg) if not cond then fails[#fails + 1] = msg end end

-- A clock that really waits: time moves only in run_to, and every sleeper
-- wakes at its own moment. The mock's own sleep runs straight through.
local T, sleepers = 100.0, {}          -- 120 bpm, so T = 100 is beat 200
local function resume(co)
  local ok, dt = coroutine.resume(co)
  if not ok then error(dt, 0) end
  if coroutine.status(co) ~= "dead" then
    sleepers[#sleepers + 1] = { at = T + (dt or 0), co = co }
  end
end
clock.run = function(f) resume(coroutine.create(f)) end
clock.sleep = function(dt) coroutine.yield(dt) end
clock.get_beats = function() return T * 2 end
clock.get_beat_sec = function() return 0.5 end
local function run_to(t)
  while true do
    local first
    for i, s in ipairs(sleepers) do
      if s.at <= t and (not first or s.at < sleepers[first].at) then first = i end
    end
    if not first then break end
    local s = table.remove(sleepers, first)
    T = math.max(T, s.at)
    resume(s.co)
  end
  T = t
end

local log = {}
local real_fade, real_sync = engine.fade, engine.sync
engine.fade = function(x) log[#log + 1] = { t = T, x = x }; return real_fade(x) end
local synced
engine.sync = function(x) synced = T; return real_sync(x) end
local function dark()                  -- when it closed, and when it opened
  return log[1] and log[1].t, log[#log] and log[#log].t
end

-- three slots told apart by DRIVE
for i, d in ipairs({ 0.1, 0.2, 0.3 }) do
  params:set("drive", d); snap_store(i)
end
local function loaded() return math.floor(params:get("drive") * 10 + 0.5) end
local st = snap_state()

-- FADE
check(params:get("snap_launch") == 1, "FADE is not the default")
params:set("drive", 0.9)
check(snap_recall(1) == "LOAD", "a fade load did not say LOAD")
check(snap_recall(2) == nil, "a load was accepted while another was under way")
run_to(T + 5)
local a, b = dark()
check(loaded() == 1 and b - a > 2, "FADE is not the two second duck, " .. (b - a))

-- QUICK
params:set("snap_launch", 2); log = {}
snap_recall(2); run_to(T + 3)
a, b = dark()
check(loaded() == 2, "QUICK did not load")
check(b - a < 0.35 and b - a > 0.15, "QUICK took " .. (b - a) .. " s")
check(log[1].x == 0 and log[#log].x == 1, "QUICK did not duck and come back")

-- NEXT BAR: from beat 1.5 of a bar
params:set("snap_launch", 3)
T = 200.75; log = {}; synced = nil     -- beat 401.5; the bar is 404, at 202
check(snap_recall(3) == "NEXT BAR", "NEXT BAR did not say so")
check(st.next == 3 and #log == 0, "NEXT BAR did not wait")
run_to(201.5)
check(loaded() == 2 and #log == 0, "NEXT BAR started early")
run_to(203)
a, b = dark()
check(loaded() == 3 and st.next == nil, "NEXT BAR never loaded")
check(math.abs(b - 202) < 0.001, "it opened at " .. b .. ", the bar is at 202")
check(202 - a < 0.35, "it went dark " .. (202 - a) .. " s before the bar")
check(synced and math.abs(synced - 202) < 0.001, "the clocks were not lined up on the bar")

-- too close to the bar to duck in time: the one after
T = 203.9; log = {}
snap_recall(1); run_to(205)
check(#log == 0 and loaded() == 3, "a press on top of the bar cut into it")
run_to(207)
a, b = dark()
check(loaded() == 1 and math.abs(b - 206) < 0.001, "it did not take the next bar")

-- another slot takes its place, and only one load happens
T = 208.1; log = {}
snap_recall(2); snap_recall(3); run_to(214)
check(loaded() == 3, "the second press did not replace the first")
check(#log == 2, "two presses made " .. #log .. " fades")

-- the same slot calls it off; asking again after that still works, once
T = 220.1; log = {}
snap_recall(1)
check(snap_recall(1) == "CANCELLED" and st.next == nil, "a second press did not cancel")
snap_recall(2); run_to(226)
check(loaded() == 2 and #log == 2, "a press after a cancel loaded " .. loaded()
  .. " with " .. #log .. " fades")

-- clearing the slot, or leaving NEXT BAR, calls it off
T = 230.1; log = {}
snap_store(4); snap_recall(4); snap_clear(4); run_to(234)
check(#log == 0, "a slot cleared while waiting was loaded")
T = 240.1
snap_recall(3); params:set("snap_launch", 2); run_to(244)
check(#log == 0 and st.next == nil, "leaving NEXT BAR left a load waiting")

-- PROGRAM CHANGE
local function pc(n, ch) midi.vports[params:get("mi_dev")].event({ 0xc0 + (ch or 1) - 1, n }); run_to(T + 1) end
params:set("drive", 0.9)
pc(0)
check(loaded() == 9, "a Program Change loaded something with the param off")
params:set("mi_prog", 2)
pc(0)
check(loaded() == 1, "program 0 did not load slot 1 (with notes off)")
pc(60); pc(125)
check(loaded() == 1, "a Program Change on an empty slot wiped the patch")
params:set("mi_ch", 3)                 -- channel 2
pc(1, 1); check(loaded() == 1, "a Program Change on another channel was heard")
pc(1, 2); check(loaded() == 2, "a Program Change on its own channel was not")
params:set("mi_ch", 1); params:set("snap_launch", 3)
T = 260.1
pc(2); T = 260.2; pc(2)
check(st.next == nil and loaded() == 3 or st.next == 3, "a repeated Program Change cancelled itself")
run_to(266)
check(loaded() == 3, "a repeated Program Change never loaded")
params:set("snap_launch", 1)

-- NAMES
snap_set_name(1, "  a very long name indeed ")
check(snap_name(1) == "a very long", "name came out as '" .. tostring(snap_name(1)) .. "'")
snap_set_name(1, "dawn"); snap_store(1)
check(snap_name(1) == "dawn", "saving over a slot lost its name")
snap_set_name(1, ""); check(snap_name(1) == nil, "an empty name is still a name")
snap_set_name(50, "ghost"); check(snap_name(50) == nil, "an empty slot took a name")

-- the editor, opened with K1 + K3 and left with a K3 it swallowed
local te = {}
package.loaded["textentry"] = { enter = function(cb, default, head)
  te.cb, te.default, te.head = cb, default, head
end }
for i, pg in ipairs(pappus.pages) do if pg.kind == "ritratt" then goto_page_index(i) end end
st.sel = 2
key(1, 1); key(3, 1)
check(te.cb and te.head == "NAME 002", "K1 + K3 did not open the editor")
if te.cb then te.cb("rain") end
local drew = snap_name(2)
key(3, 0)                              -- the release the editor left behind
check(drew == "rain", "the editor's text did not become the name")
local was = snap_recall
local said
snap_recall = function() said = true end
key(2, 1); mock.advance_time(0.6); key(2, 0)
snap_recall = was
check(said, "after the editor the page had moved, or K1 was still held")
key(1, 1); key(2, 1); key(2, 0); key(1, 0)
check(params:get("snap_launch") == 2, "K1 + K2 did not move LAUNCH on")
redraw()

if #fails == 0 then print("LAUNCH OK") else
  for _, f in ipairs(fails) do print("FAIL " .. f) end
  os.exit(1)
end
