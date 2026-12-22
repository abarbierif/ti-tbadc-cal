# Makefile
ROOT       := $(PWD)/../../../..
RTL_ROOT   := $(ROOT)/src/rtl
NETLIST    := $(ROOT)/flow/fc/outputs/tt_um_ti_tbadc_cal_post_routing.nl.v
SDF_DIR    := $(ROOT)/flow/signoff/outputs
HD_VERILOG ?= /opt/eda/pdks/sky130A/libs.ref/sky130_fd_sc_hd/verilog

SIM ?= vcs
TOPLEVEL_LANG ?= verilog
# no | func | ss | ff
GL ?= no
# one build per mode
SIM_BUILD := sim_build_$(GL)

ifeq ($(GL),no)
  VERILOG_SOURCES += $(RTL_ROOT)/tt_um_ti_tbadc_cal/*.sv
  VERILOG_SOURCES += $(RTL_ROOT)/frame_io/*.sv
  VERILOG_SOURCES += $(RTL_ROOT)/gain_offset/*.sv
  VERILOG_SOURCES += $(RTL_ROOT)/skew/*.sv
else
  VERILOG_SOURCES += $(PWD)/gl_models/primitives.v $(NETLIST)
  COMPILE_ARGS    += -v $(HD_VERILOG)/sky130_fd_sc_hd.v +lint=TFIPC-L
  COCOTB_HDL_TIMEUNIT      := 1ns
  COCOTB_HDL_TIMEPRECISION := 1ps
  ifeq ($(GL),func)
    COMPILE_ARGS += +define+FUNCTIONAL +define+UNIT_DELAY=\#1 +notimingcheck +nospecify
  else
    CORNER := $(if $(filter ss,$(GL)),ss_100C_1v60,ff_n40C_1v95)
    MTM    := $(if $(filter ss,$(GL)),max,min)
    SDF    := $(SDF_DIR)/$(CORNER)/tt_um_ti_tbadc_cal.$(CORNER).sdf
    COMPILE_ARGS += -sdf $(MTM):tt_um_ti_tbadc_cal:$(SDF) +neg_tchk -negdelay +sdfverbose
  endif
endif

COMPILE_ARGS += -kdb -debug_access+all
COCOTB_TOPLEVEL     := tt_um_ti_tbadc_cal
COCOTB_TEST_MODULES := test_tt_um_ti_tbadc_cal

include $(shell cocotb-config --makefiles)/Makefile.sim

# primitives.v with `default_nettype wire (VCS X-2025.06 workaround, as in the kit)
$(PWD)/gl_models/primitives.v: $(HD_VERILOG)/primitives.v
	mkdir -p $(dir $@)
	sed 's/^`default_nettype none/`default_nettype wire/' $< > $@
