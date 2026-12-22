TOP  := top
BUILD := build
SRCS := rtl/top.v rtl/stoch.v $(addprefix ../../common/rtl/,sync2.v uart_tx.v uart_rx.v packet.v)

include ../../common/mk/project.mk

PY := $(ROOT)/.tools/venv/bin/python

.PHONY: plot prove sim formal
plot:
	$(PY) host/plot.py

prove:
	cd lean && lake build

$(BUILD)/expected.hex: lean/Stoch.lean lean/Vectors.lean | $(BUILD)
	cd lean && lake exe vectors > ../$@

sim: $(BUILD)/expected.hex
	iverilog -g2012 -o $(BUILD)/tb.vvp tb/tb.v $(SRCS)
	cd $(BUILD) && vvp -N tb.vvp $(if $(WAVES),+vcd)
