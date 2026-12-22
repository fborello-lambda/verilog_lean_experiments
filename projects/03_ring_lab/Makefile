TOP  := top
BUILD := build
SRCS  = rtl/top.v $(ROOT)/common/rtl/measure.v rtl/heater_ctl.v \
        $(addprefix ../../common/rtl/,sync2.v uart_tx.v uart_rx.v packet.v) $(BUILD)/ring.v
# The ring oscillators are combinational loops on purpose.
# The ring signals also reach a synchronizer, where hold time has no meaning. nextpnr cannot
# express that exception, so failures are allowed here and `timing` rejects any other one.
PNR_EXTRA := --ignore-loops --timing-allow-fail

include ../../common/mk/project.mk

PY := $(ROOT)/.tools/venv/bin/python
VIEW ?= camera

$(BUILD)/ring.v: $(ROOT)/common/gen/rings.py | $(BUILD)
	python3 -I $(ROOT)/common/gen/rings.py > $@

# Live viewers; see README.md. Example: make lab VIEW=speed
lab:
	$(PY) host/lab.py $(VIEW)

.PHONY: lab timing prove sim formal
check: timing
timing: $(BUILD)/$(TOP)_pnr.json
	! grep -E 'FAIL at' $(BUILD)/nextpnr.log
	@python3 -I $(ROOT)/common/host/check_timing.py $(BUILD)/nextpnr.log

formal: | $(BUILD)
	cd ../../common/formal && sby -f --prefix $(CURDIR)/$(BUILD)/formal heater_ctl.sby

prove: formal
	cd lean && lake build

$(BUILD)/packets.hex: ../../common/lean/Packet.lean lean/Vectors.lean | $(BUILD)
	cd lean && lake exe vectors > ../$@

sim: $(BUILD)/packets.hex $(BUILD)/$(TOP).json
	iverilog -g2012 -o $(BUILD)/tb.vvp tb/tb.v tb/ring_stub.v rtl/top.v $(ROOT)/common/rtl/measure.v rtl/heater_ctl.v \
	    $(addprefix ../../common/rtl/,sync2.v uart_tx.v uart_rx.v packet.v)
	cd $(BUILD) && vvp -N tb.vvp $(if $(WAVES),+vcd)
	$(PY) host/test_host.py $(BUILD)/packets.hex
