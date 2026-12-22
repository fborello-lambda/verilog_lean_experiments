TOP  := top
BUILD := build
SRCS := rtl/top.v rtl/node.v rtl/nodes.v rtl/raw_sync.v \
        $(addprefix ../../common/rtl/,sync2.v uart_tx.v uart_rx.v packet.v)
# The design is made of combinational loops, and their outputs enter a synchronizer with no
# timing relation. `timing` rejects any other hold violation.
PNR_EXTRA := --ignore-loops --timing-allow-fail

include ../../common/mk/project.mk

PY := $(ROOT)/.tools/venv/bin/python

.PHONY: run timing prove sim formal
run:
	$(PY) host/reservoir.py

prove:
	@echo "no proofs: the behaviour of unclocked loops is not modelled"

check: timing
# Paths through the loops are meaningless to the analyser, so the clocked logic is timed on a
# second netlist that has registers in place of the loops.
timing: $(BUILD)/$(TOP)_pnr.json
	yosys -q -p "read_verilog -DCUT $(SRCS); synth_gowin -top $(TOP) -json $(BUILD)/cut.json"
	nextpnr-himbaechel -q -l $(BUILD)/cut.log --json $(BUILD)/cut.json --device $(DEVICE) \
	    --vopt family=$(FAMILY) --vopt cst=$(CST) --freq $(FREQ)
	@python3 -I $(ROOT)/common/host/check_timing.py $(BUILD)/nextpnr.log

sim: | $(BUILD)
	iverilog -g2012 -DSIM -o $(BUILD)/tb.vvp tb/tb.v $(SRCS)
	cd $(BUILD) && vvp -N tb.vvp $(if $(WAVES),+vcd)
	$(PY) host/reservoir.py --check $(BUILD)/clocked.hex
