# Makefile (RTL simulation; SAIF=1 also writes activity.saif)
RTL_ROOT := $(CURDIR)/../../../rtl

# defaults
SIM           ?= vcs
WAVES         ?= 1
TOPLEVEL_LANG ?= verilog
SAIF          ?= 0

VERILOG_SOURCES += $(RTL_ROOT)/tt_um_ti_tbadc_cal/*.sv
VERILOG_SOURCES += $(RTL_ROOT)/frame_io/*.sv
VERILOG_SOURCES += $(RTL_ROOT)/gain_offset/*.sv
VERILOG_SOURCES += $(RTL_ROOT)/skew/*.sv

# separate build for SAIF runs, so normal and SAIF builds never mix
SIM_BUILD := $(strip sim_build$(if $(filter 1,$(SAIF)),_saif))

ifeq ($(SIM),vcs)
  COMPILE_ARGS += -kdb -debug_access+all
  ifeq ($(GUI),1)
    SIM_ARGS += -verdi
  endif
endif

ifeq ($(SAIF),1)
  VERILOG_SOURCES += $(CURDIR)/saif_dump.sv
  COMPILE_ARGS    += -top saif_dump
endif

ifeq ($(SIM),verilator)
  EXTRA_ARGS += --timing -Wno-MULTITOP -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-TIMESCALEMOD -Wno-UNUSEDSIGNAL -Wno-UNUSEDPARAM
endif

COCOTB_MAJOR := $(firstword $(subst ., ,$(shell cocotb-config --version)))

ifeq ($(COCOTB_MAJOR),1)
  TOPLEVEL := tt_um_ti_tbadc_cal
  MODULE   := test_tt_um_ti_tbadc_cal
else
  COCOTB_TOPLEVEL     := tt_um_ti_tbadc_cal
  COCOTB_TEST_MODULES := test_tt_um_ti_tbadc_cal
endif

# include cocotb's make rules to take care of the simulator setup
include $(shell cocotb-config --makefiles)/Makefile.sim
