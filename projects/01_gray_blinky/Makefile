TOP  := top
SRCS  = rtl/top.v $(addprefix $(ROOT)/common/rtl/,sync2.v tick.v gray_counter.v)

include ../../common/mk/project.mk

prove: formal
	cd lean && lake build

formal: | $(BUILD)
	cd $(ROOT)/common/formal && sby -f --prefix $(CURDIR)/$(BUILD)/formal gray_counter.sby

$(BUILD)/expected.hex: lean/Vectors.lean lean/GrayBlinky.lean | $(BUILD)
	cd lean && lake build && lake env lean --run Vectors.lean > ../$@

sim: $(BUILD)/expected.hex
	iverilog -g2012 -o $(BUILD)/tb.vvp tb/tb.v $(SRCS)
	vvp -N $(BUILD)/tb.vvp
