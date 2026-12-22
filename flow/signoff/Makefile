CORNERS ?= tt_025C_1v80 ss_100C_1v60 ff_n40C_1v95

.PHONY: pt clean

pt:
	CORNERS="$(CORNERS)" ./run_pt.sh

clean:
	rm -rf outputs
