TOP  := top
BUILD := build
SRCS := rtl/top.v rtl/capsense.v ../../common/rtl/level.v \
        $(addprefix ../../common/rtl/,sync2.v uart_tx.v uart_rx.v packet.v)

include ../../common/mk/project.mk

PY := $(ROOT)/.tools/venv/bin/python

.PHONY: plot prove sim formal
plot:
	$(PY) host/touch.py

prove:
	cd lean && lake build

$(BUILD)/expected.hex: lean/Touch.lean lean/Vectors.lean | $(BUILD)
	cd lean && lake exe vectors > ../$@

sim: $(BUILD)/expected.hex
	iverilog -g2012 -o $(BUILD)/tb.vvp tb/tb.v $(SRCS)
	cd $(BUILD) && vvp -N tb.vvp $(if $(WAVES),+vcd)
