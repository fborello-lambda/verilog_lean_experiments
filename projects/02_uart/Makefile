TOP  := top
SRCS  = rtl/top.v rtl/report.v $(addprefix $(ROOT)/common/rtl/,sync2.v tick.v uart_tx.v)

include ../../common/mk/project.mk

prove: formal
	cd lean && lake build

formal: | $(BUILD)
	cd $(ROOT)/common/formal && sby -f --prefix $(CURDIR)/$(BUILD)/formal uart_tx.sby

$(BUILD)/expected.hex: lean/Vectors.lean lean/UartReport.lean | $(BUILD)
	cd lean && lake build && lake env lean --run Vectors.lean > ../$@

sim: $(BUILD)/expected.hex
	iverilog -g2012 -o $(BUILD)/tb.vvp tb/tb.v $(SRCS)
	vvp -N $(BUILD)/tb.vvp

# Print and check what the board sends. Close it before programming.
monitor:
	$(ROOT)/.tools/venv/bin/python host/monitor.py
