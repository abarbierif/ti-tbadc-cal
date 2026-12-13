# Makefile
RTL_ROOT := $(PWD)/../../../rtl

# defaults
SIM ?= vcs
WAVES = 1
TOPLEVEL_LANG ?= verilog

VERILOG_SOURCES += $(RTL_ROOT)/tt_um_ti_tbadc_cal/*.sv
VERILOG_SOURCES += $(RTL_ROOT)/frame_io/*.sv
VERILOG_SOURCES += $(RTL_ROOT)/gain_offset/*.sv
VERILOG_SOURCES += $(RTL_ROOT)/skew/*.sv

COMPILE_ARGS += -kdb -debug_access+all
SIM_ARGS += -verdi
COCOTB_TOPLEVEL := tt_um_ti_tbadc_cal
COCOTB_TEST_MODULES := test_tt_um_ti_tbadc_cal

# include cocotb's make rules to take care of the simulator setup
include $(shell cocotb-config --makefiles)/Makefile.sim
