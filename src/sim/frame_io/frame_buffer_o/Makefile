# Makefile
RTL_ROOT := $(PWD)/../../../rtl

# defaults
SIM ?= vcs
WAVES = 1
TOPLEVEL_LANG ?= verilog

VERILOG_SOURCES += $(RTL_ROOT)/frame_io/*.sv
COMPILE_ARGS += -kdb -debug_access+all
SIM_ARGS += -verdi
COCOTB_TOPLEVEL := frame_buffer_o
COCOTB_TEST_MODULES := test_frame_buffer_o

# include cocotb's make rules to take care of the simulator setup
include $(shell cocotb-config --makefiles)/Makefile.sim
