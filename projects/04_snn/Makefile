TOP  := top
BUILD := build
SRCS := rtl/top.v rtl/snn.v $(addprefix ../../common/rtl/,sync2.v uart_tx.v uart_rx.v packet.v)

include ../../common/mk/project.mk

PY := $(ROOT)/.tools/venv/bin/python

.PHONY: raster prove sim formal
raster:
	$(PY) host/raster.py

formal: | $(BUILD)
	cd ../../common/formal && sby -f --prefix $(CURDIR)/$(BUILD)/formal snn.sby

prove: formal
	cd lean && lake build

$(BUILD)/expected.hex: lean/Snn.lean lean/Vectors.lean | $(BUILD)
	cd lean && lake exe vectors > ../$@

sim: $(BUILD)/expected.hex
	iverilog -g2012 -o $(BUILD)/tb.vvp tb/tb.v $(SRCS)
	cd $(BUILD) && vvp -N tb.vvp $(if $(WAVES),+vcd)
