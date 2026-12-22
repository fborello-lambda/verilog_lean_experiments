TOP  := top
BUILD := build
SRCS  = rtl/top.v rtl/ema.v $(BUILD)/ring.v \
        $(addprefix ../../common/rtl/,measure.v level.v sync2.v uart_tx.v uart_rx.v packet.v)
# The ring oscillators are combinational loops on purpose.
PNR_EXTRA := --ignore-loops

include ../../common/mk/project.mk

PY := $(ROOT)/.tools/venv/bin/python

$(BUILD)/ring.v: $(ROOT)/common/gen/rings.py | $(BUILD)
	python3 -I $(ROOT)/common/gen/rings.py > $@

.PHONY: plot prove sim formal
plot:
	$(PY) host/heat.py

prove:
	cd lean && lake build

$(BUILD)/expected.hex: lean/Filter.lean lean/Vectors.lean | $(BUILD)
	cd lean && lake exe vectors > ../$@

sim: $(BUILD)/expected.hex
	iverilog -g2012 -o $(BUILD)/tb.vvp tb/tb.v $(filter-out $(BUILD)/ring.v,$(SRCS))
	cd $(BUILD) && vvp -N tb.vvp $(if $(WAVES),+vcd)
