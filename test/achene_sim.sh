#!/bin/sh
# The achene script against pappus, in achene's simulator (see
# test/achene_sim.lua). ACHENE: an achene checkout (default ../achene).
# Extra arguments go to the simulator (-v prints the screens). With
# SIM_SNAPS=dir, the screens are saved there as .pbm.
here=$(cd "$(dirname "$0")/.." && pwd)
achene=${ACHENE:-$here/../achene}
cd "$achene" || { echo "no achene checkout at $achene (set ACHENE)"; exit 1; }
exec lua tools/sim/run.lua "$here/achene/lib/pappus.lua" \
  firmware/third_party/iii/lua/lib.lua "$here/test/achene_sim.lua" "$@"
