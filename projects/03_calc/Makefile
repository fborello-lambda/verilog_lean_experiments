TOP  := top
SRCS  = rtl/top.v rtl/calc.v $(addprefix $(ROOT)/common/rtl/,sync2.v uart_rx.v uart_tx.v)

include ../../common/mk/project.mk

prove: formal
	cd lean && lake build

formal: | $(BUILD)
	cd $(ROOT)/common/formal && sby -f --prefix $(CURDIR)/$(BUILD)/formal uart_tx.sby
	cd $(ROOT)/common/formal && sby -f --prefix $(CURDIR)/$(BUILD)/loopback uart_loopback.sby

$(BUILD)/expected.hex: lean/Vectors.lean lean/Calc.lean | $(BUILD)
	cd lean && lake build && lake env lean --run Vectors.lean ../$(BUILD)/stim.hex ../$@.tmp
	mv $@.tmp $@

sim: $(BUILD)/expected.hex
	iverilog -g2012 -o $(BUILD)/tb.vvp tb/tb.v rtl/calc.v
	vvp -N $(BUILD)/tb.vvp
	iverilog -g2012 -o $(BUILD)/tb_serial.vvp tb/tb_serial.v $(SRCS)
	vvp -N $(BUILD)/tb_serial.vvp

# Type calculations and see the board's answers. Ctrl-D quits.
repl:
	$(ROOT)/.tools/venv/bin/python host/repl.py
