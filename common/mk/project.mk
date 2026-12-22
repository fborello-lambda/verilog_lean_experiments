# Shared build rules. A project Makefile sets TOP, SRCS and optionally CST, then includes this.
OSS     ?= $(HOME)/tools/oss-cad-suite
export PATH := $(OSS)/bin:$(HOME)/.elan/bin:$(PATH)

ROOT    := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))../..)
DEVICE  := GW1NR-LV9QN88PC6/I5
FAMILY  := GW1N-9C
FREQ    := 27
CST     ?= $(ROOT)/common/boards/tangnano9k.cst
BUILD   := build

.PHONY: all bitstream prove formal sim flash flash-persist check clean
all: check

bitstream: $(BUILD)/$(TOP).fs

$(BUILD):
	mkdir -p $@

$(BUILD)/$(TOP).json: $(SRCS) | $(BUILD)
	yosys -q -l $(BUILD)/yosys.log -p "read_verilog $(SRCS); synth_gowin -top $(TOP) -json $@"

$(BUILD)/$(TOP)_pnr.json: $(BUILD)/$(TOP).json $(CST)
	nextpnr-himbaechel -q -l $(BUILD)/nextpnr.log --json $< --write $@ \
	    --device $(DEVICE) --vopt family=$(FAMILY) --vopt cst=$(CST) --freq $(FREQ)

$(BUILD)/$(TOP).fs: $(BUILD)/$(TOP)_pnr.json
	gowin_pack -d $(FAMILY) -o $@ $<

# SRAM load: fast, lost at power off.
flash: $(BUILD)/$(TOP).fs
	openFPGALoader -b tangnano9k $<

flash-persist: $(BUILD)/$(TOP).fs
	openFPGALoader -b tangnano9k -f $<

check: prove sim bitstream

clean:
	rm -rf $(BUILD)
