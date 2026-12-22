# Shared build rules. A project Makefile sets TOP, SRCS and optionally CST, then includes this.
ROOT    := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))../..)
OSS     ?= $(ROOT)/.tools/oss-cad-suite
export ELAN_HOME := $(ROOT)/.tools/elan
export PATH := $(OSS)/bin:$(ELAN_HOME)/bin:$(PATH)

ifeq ($(wildcard $(OSS)/bin/yosys),)
$(error toolchain not found, run tools/setup.sh)
endif

DEVICE  := GW1NR-LV9QN88PC6/I5
FAMILY  := GW1N-9C
FREQ    := 27
CST     ?= $(ROOT)/common/boards/tangnano9k.cst
BUILD   := build
OPEN    ?= xdg-open
WAVES   ?= gtkwave
PNR      = --device $(DEVICE) --vopt family=$(FAMILY) --vopt cst=$(CST) --freq $(FREQ) $(PNR_EXTRA)

.PHONY: all bitstream prove formal sim flash flash-persist check clean view gui wave help placement
all: check

bitstream: $(BUILD)/$(TOP).fs

$(BUILD):
	mkdir -p $@

$(BUILD)/$(TOP).json: $(SRCS) | $(BUILD)
	yosys -q -l $(BUILD)/yosys.log -p "read_verilog $(SRCS); synth_gowin -top $(TOP) -json $@"

$(BUILD)/$(TOP)_pnr.json: $(BUILD)/$(TOP).json $(CST)
	nextpnr-himbaechel -q -l $(BUILD)/nextpnr.log --json $< --write $@ \
	    $(PNR)

$(BUILD)/$(TOP).fs: $(BUILD)/$(TOP)_pnr.json
	gowin_pack -d $(FAMILY) -o $@ $<

# SRAM load: fast, lost at power off.
flash: $(BUILD)/$(TOP).fs
	openFPGALoader -b tangnano9k $<

flash-persist: $(BUILD)/$(TOP).fs
	openFPGALoader -b tangnano9k -f $<

check: prove sim bitstream

# Pictures: where the cells landed (used ones in red) and the logic diagram. Routing is not drawn.
view: $(BUILD)/$(TOP).json
	nextpnr-himbaechel -q --json $< $(PNR) --placed-svg $(BUILD)/placement.svg
	sed -i -e '0,/width="[0-9.]*" height="[0-9.]*"/s//width="100%" height="100%"/' \
	    -e 's/stroke="#FF3030"/stroke="#FF0000" stroke-width="40"/g' $(BUILD)/placement.svg
	yosys -q -p "read_verilog $(SRCS); hierarchy -top $(TOP); proc; opt; show -format svg -prefix $(BUILD)/schematic $(TOP)"
	$(OPEN) $(BUILD)/placement.svg
	$(OPEN) $(BUILD)/schematic.svg

# Interactive place and route. The window starts with an empty chip: the GUI does not run the
# flow by itself, and nextpnr crashes if given the already routed $(TOP)_pnr.json.
# Committed picture of the placement; run again after changing the design.
placement: $(BUILD)/$(TOP)_pnr.json
	$(ROOT)/.tools/venv/bin/python $(ROOT)/tools/placement.py $< placement.png $(notdir $(CURDIR))

gui: $(BUILD)/$(TOP).json
	@echo "The chip starts empty. In the toolbar click, in order:"
	@echo "  1. Pack (yellow box)  2. Place (gears)  3. Route (crossed arrows)"
	@echo "Then zoom into the left side of the chip, where this design lands."
	nextpnr-himbaechel --gui --json $< $(PNR)

# Simulation waveforms.
wave: sim
	vvp -N $(BUILD)/tb.vvp +vcd
	$(WAVES) $(BUILD)/tb.vcd

help:
	@echo "check       proofs, simulation, bitstream"
	@echo "flash       load into SRAM"
	@echo "view        placement and schematic pictures"
	@echo "placement   redraw the committed placement.png"
	@echo "gui         interactive place and route"
	@echo "wave        simulation waveforms"
	@echo "clean       remove build output"

clean:
	rm -rf $(BUILD)
