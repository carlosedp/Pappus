-- The achene manual's page screens: achene's simulator runs the script, with
-- pappus on the other end, as in test/achene_sim.lua (see there for how).
-- `make shots` runs it; the frames go to SIM_SNAPS as .pbm.
local here = debug.getinfo(1, "S").source:match("^@(.*)/docs/manual/tools/[^/]+$") or "."
local hist = {}

local function rt()
  for m in (midi() .. " | "):gmatch("(.-) | ") do
    if m ~= "" then hist[#hist + 1] = m end
  end
  local tmp = os.tmpname()
  local f = assert(io.open(tmp, "w"))
  f:write(table.concat(hist, "\n"), "\n")
  f:close()
  local p = assert(io.popen("cd '" .. here .. "' && lua test/achene_bridge.lua < '" .. tmp .. "'"))
  for line in p:lines() do
    local bytes = {}
    for h in line:gmatch("%x%x") do bytes[#bytes + 1] = tonumber(h, 16) end
    event_sysex(string.char(table.unpack(bytes)), "usb")
  end
  p:close()
  os.remove(tmp)
end

local function shot(name)
  rt()
  tick(70)                    -- a popup and the lit name are gone by then
  show()
  snap(name)
end

enc_steady = true
tick(2)
rt()
enc(6, 1) enc(2, 45) enc(3, 20) enc(10, 3)
shot("buffer")
key(6) rt()
enc(5, 7) enc(6, 6) enc(8, 35) enc(9, -20) enc(11, 25) enc(12, 30)
shot("grain")
key(6) rt() enc(5, 50) shot("euclid")
key(6) rt() enc(5, 7) enc(6, 40) enc(7, 25) enc(8, 50) shot("random")
key(6) rt() key(2) shot("tape")
key(2) rt()
key(7) rt() enc(6, 20) enc(8, 20) enc(12, 60) shot("resonator")
key(7) rt() enc(6, 30) enc(8, 30) enc(10, 70) shot("filter")
key(8) rt() enc(5, 40) enc(6, 20) enc(8, 30) enc(9, 15) shot("colour")
key(13) rt() enc(6, 20) enc(8, 10) enc(11, 40) shot("delay")
key(13) rt() enc(5, 50) enc(6, 40) enc(7, 30) shot("space")
key(12) rt() shot("signal")
key(11) rt() shot("snapshots")
-- the ADSR: MOD held, SRC + to the last source; let go, its page
key(12) rt()
key(15, 1) rt()
for _ = 1, 9 do key(2) rt() end
key(15, 0) rt()
enc(5, 20) enc(6, 10) enc(9, 60) shot("adsr")
