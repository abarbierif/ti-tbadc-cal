# Makefile (flow/gds): final Tiny Tapeout GDS and LEF from the FC outputs
#   make        gds + lef
#   make gds    official cells, boundary, met4 pins, hole and nwell-gap fixes
#   make lef    abstract LEF from the TT template and the met4 stripes
TOP      := tt_um_ti_tbadc_cal
SCRIPTS  := $(CURDIR)
FC_OUT   := $(CURDIR)/../fc/outputs
PDK_GDS  := /opt/eda/pdks/sky130A/libs.ref/sky130_fd_sc_hd/gds/sky130_fd_sc_hd.gds
PINS_DEF := $(CURDIR)/../../def/tt_block_4x4_pg.def
RAW_GDS  := $(FC_OUT)/$(TOP).raw.gds
STRIPES  := $(FC_OUT)/lef_data.txt
GDS      := $(FC_OUT)/$(TOP).gds
LEF      := $(FC_OUT)/$(TOP).lef

.PHONY: all help gds lef clean
all: gds lef
help:
	@echo "make        gds + lef"
	@echo "make gds    write $(GDS)"
	@echo "make lef    write $(LEF)"
	@echo "make clean  remove the final GDS and LEF"

gds: $(GDS)
lef: $(LEF)

$(GDS): $(RAW_GDS) $(STRIPES) $(PINS_DEF) $(SCRIPTS)/finish_gds.py $(SCRIPTS)/tt_template.py \
        $(SCRIPTS)/fix_metal_holes.py $(SCRIPTS)/fix_nwell_gaps.py
	klayout -b -r $(SCRIPTS)/finish_gds.py \
	  -rd fc_raw=$(RAW_GDS) -rd pdk_gds=$(PDK_GDS) -rd out=$@ \
	  -rd pins_def=$(PINS_DEF) -rd stripes=$(STRIPES) \
	  -rd top=$(TOP) -rd flow=$(SCRIPTS)
	klayout -b -r $(SCRIPTS)/fix_metal_holes.py -rd gds=$@ -rd top=$(TOP)
	klayout -b -r $(SCRIPTS)/fix_nwell_gaps.py  -rd gds=$@ -rd top=$(TOP)

$(LEF): $(STRIPES) $(PINS_DEF) $(SCRIPTS)/write_tt_lef.py $(SCRIPTS)/tt_template.py
	python3 $(SCRIPTS)/write_tt_lef.py $(TOP) $(PINS_DEF) $(STRIPES) $@

clean:
	rm -f $(GDS) $(LEF)
