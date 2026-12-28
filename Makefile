# pappus's manuals. The scripts need no build: norns runs them as they are.
#
# ACHENE: an achene checkout (its simulator and drawings). DOCS: the PDF
# builder, VFM-Website's tools/docs. NORNS: the device that makes the norns'
# screens (see docs/manual/tools/norns_shots.py: it reloads pappus).
ACHENE ?= ../achene
DOCS ?= ../VFM-Website/tools/docs
NORNS ?= norns.local
PYTHON ?= python3
SHOTS := docs/manual/tools/.shots
SIM := $(CURDIR)/docs/manual/tools/achene_shots.lua

.DEFAULT_GOAL := help
.PHONY: help manual shots norns-shots

help: ## list the targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{ printf "  make %-12s %s\n", $$1, $$2 }'

manual: ## both manuals as PDFs, beside their Markdown (git-ignored)
	@test -f $(DOCS)/pdf.mjs || { echo "needs VFM-Website's tools/docs (DOCS=path)"; exit 1; }
	@# one after the other: the builder has one temporary file
	node $(DOCS)/pdf.mjs docs/manual/books.mjs
	node $(DOCS)/pdf.mjs achene/books.mjs

shots: ## the achene manual's screens and drawing, from achene's simulator
	@rm -rf $(SHOTS) && mkdir -p $(SHOTS)
	cd $(ACHENE) && SIM_SNAPS=$(CURDIR)/$(SHOTS) lua tools/sim/run.lua $(CURDIR)/achene/lib/pappus.lua \
		firmware/third_party/iii/lua/lib.lua $(SIM) </dev/null >/dev/null
	SIM_SNAPS=$(CURDIR)/$(SHOTS) ACHENE=$(abspath $(ACHENE)) sh test/achene_sim.sh </dev/null >/dev/null
	$(PYTHON) $(ACHENE)/tools/sim/png.py $(SHOTS)
	@cd $(SHOTS) && for n in lock map mapmacro matrix perform popup source; do mv achene_$$n.png $$n.png; done; rm -f achene_*.png
	cp $(SHOTS)/*.png achene/images/screens/
	node docs/manual/tools/figures.mjs $(ACHENE) $(SHOTS) achene/images/achene.svg

norns-shots: ## the pappus manual's screens, from the norns at NORNS (reloads pappus)
	$(PYTHON) docs/manual/tools/norns_shots.py $(NORNS)
