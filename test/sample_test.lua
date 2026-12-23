-- SAMPLE LOADING: a file instead of a recording.
--
--   * pointing "1 sample" at a WAV sets GRAINSWARM 1's SOURCE to FILE (which
--     records nothing and plays the buffer), sends the engine the
--     path, and sets BUFFR to the file's length
--   * the waveform trace is drawn from the file - it is not flat
--   * the folder the param starts on (and a non-audio file) does nothing
--   * GRAINSWARM 2 loads the same way; on LITE it does nothing
--   * a snapshot recall forgets the file name, because the buffer is the
--     snapshot's now

package.path = "test/?.lua;" .. package.path
local mock = require("mock_norns")
mock.install("lib/Engine_Pappus.sc")
dofile("pappus.lua")
init()

local fails = {}
local function check(cond, msg)
  if not cond then fails[#fails + 1] = msg end
end

-- init's bang ran the actions with the default (a folder): nothing loaded
check((mock.calls.engine["sampleload"] or 0) == 0,
  "the default folder value loaded something")

params:set("m_sample", "audio/notes.txt")
check((mock.calls.engine["sampleload"] or 0) == 0, "a .txt was sent to the engine")

local fades0 = mock.calls.engine["fade"] or 0
params:set("m_sample", "audio/rain.wav")        -- 12.0 s, 44.1 kHz stereo
check((mock.calls.engine["sampleload"] or 0) == 1, "rain.wav was not loaded")
local last = mock.calls.last["sampleload"] or {}
check(last[1] == 1 and last[2] == "audio/rain.wav",
  "sampleload got " .. tostring(last[1]) .. ", " .. tostring(last[2]))
check(params:get("m_src") == 5, "GRAINSWARM 1's SOURCE is not FILE")
check(math.abs(params:get("m_buflen") - 12.0) < 0.05,
  "BUFFR is " .. params:get("m_buflen") .. ", not the file's 12 s")
-- the ENGINE ducks around its own swap (whenever its resample finishes);
-- a fade from the script would reopen the output in the middle of it
check((mock.calls.engine["fade"] or 0) == fades0,
  "the script sent fade during a sample load")

local lit = 0
for i = 1, #VS[1].wave do if VS[1].wave[i] > 0.01 then lit = lit + 1 end end
check(lit > #VS[1].wave * 0.9, "the trace is mostly flat: " .. lit .. " lit slots")

-- 24-bit, 16 s
params:set("n_sample", "audio/rice.wav")
if LITE then
  check((mock.calls.engine["sampleload"] or 0) == 1, "LITE loaded into GRAINSWARM 2")
else
  check((mock.calls.engine["sampleload"] or 0) == 2, "rice.wav was not loaded")
  check(params:get("n_src") == 5, "GRAINSWARM 2's SOURCE is not FILE")
  check(math.abs(params:get("n_buflen") - 16.0) < 0.05,
    "2 BUFFR is " .. params:get("n_buflen"))
  local lit2 = 0
  for i = 1, #VS[2].wave do if VS[2].wave[i] > 0.01 then lit2 = lit2 + 1 end end
  check(lit2 > #VS[2].wave * 0.5, "the 24-bit trace is flat: " .. lit2)
end

-- SOURCE FILE: K3 on the selected waveform opens the file browser in the
-- loaded file's folder, and what it picks is loaded
do
  local entered, cb
  package.loaded.fileselect = { enter = function(dir, f, filter)
    entered = { dir = dir, filter = filter }; cb = f end }
  for i, pg in ipairs(pappus.pages) do
    if pg.kind == "grain" and pg.sw == 1 then goto_page_index(i) break end
  end
  for _ = 1, 10 do enc(1, -1) end
  local pages_before = current_page and current_page() or nil
  key(3, 1); key(3, 0)
  check(entered ~= nil, "K3 on the waveform with SOURCE FILE did not open the browser")
  check(entered and entered.filter == "audio", "the browser does not show audio files")
  check(entered and entered.dir and entered.dir:find("audio/", 1, true),
        "the browser did not start in the sample's folder: " .. tostring(entered and entered.dir))
  -- the screen is the browser's while it is open: pappus's UI metro must not
  -- draw over it (on the device it did, 25 times a second)
  local drew = false
  local real = redraw
  redraw = function() drew = true end
  for _ = 1, 5 do mock.advance_time(1 / 25); mock.metros[1].event() end
  redraw = real
  check(not drew, "the UI metro drew over the open file browser")
  local n0 = mock.calls.engine["sampleload"] or 0
  if cb then cb("cancel") end
  check(sample_picking == false, "the browser closed, but pappus still doesn't draw")
  check((mock.calls.engine["sampleload"] or 0) == n0, "cancelling the browser loaded something")
  local f = params:get("m_sample")
  if cb then cb(f) end
  -- no clock in the mock: sample_load runs at once
  check((mock.calls.engine["sampleload"] or 0) == n0 + 1, "picking a file did not load it")
  -- not FILE: K3 is the page move again
  params:set("m_src", 2)
  entered = nil
  key(3, 1); key(3, 0)
  check(entered == nil, "K3 opened the browser with SOURCE STEREO")
  params:set("m_src", 5)
  package.loaded.fileselect = nil
end

-- recording over a file: PARAMS stops naming it, so the same one loads again
do
  local function loads() return mock.calls.engine["sampleload"] or 0 end
  params:set("m_sample", "audio/rain.wav")
  params:set("m_lock", 2)
  params:set("m_src", 2)
  check(params:get("m_sample"):find("rain", 1, true), "LOCK keeps the file, but PARAMS forgot it")
  params:set("m_lock", 1)
  check(not params:get("m_sample"):find("rain", 1, true), "recorded over, but PARAMS still names the file")
  local n0 = loads()
  params:set("m_sample", "audio/rain.wav")
  check(loads() == n0 + 1, "the same file doesn't load again after recording over it")
  check(params:get("m_src") == 5, "loading it again left SOURCE at " .. params:get("m_src"))
end

-- a snapshot recall forgets which file it was
snap_store(1)
snap_recall(1)
check(not tostring(params:get("m_sample")):find("rain", 1, true),
  "after a snapshot recall PARAMS still names " .. tostring(params:get("m_sample")))

if #fails > 0 then
  for _, f in ipairs(fails) do print("  FAIL " .. f) end
  print(string.format("SAMPLE TEST FAILED (%d)", #fails))
  os.exit(1)
end
print("SAMPLE TEST OK")
