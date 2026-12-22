TOP  := top
BUILD := build
SRCS := rtl/top.v rtl/mandel.v rtl/mul.v $(addprefix ../../common/rtl/,sync2.v uart_tx.v uart_rx.v)

include ../../common/mk/project.mk

PY := $(ROOT)/.tools/venv/bin/python

.PHONY: explore prove sim formal
explore:
	$(PY) host/explore.py

prove: formal
	cd lean && lake build

formal:
	mkdir -p $(BUILD)
	cd formal && sby -f -d ../$(BUILD)/formal mul.sby

$(BUILD)/expected.hex: lean/Mandel.lean lean/Vectors.lean | $(BUILD)
	cd lean && lake exe -q vectors > ../$@

sim: $(BUILD)/expected.hex
	iverilog -g2012 -o $(BUILD)/tb.vvp tb/tb.v $(SRCS)
	cd $(BUILD) && vvp -N tb.vvp $(if $(WAVES),+vcd)
	$(PY) host/explore.py --check $(BUILD)/expected.hex
