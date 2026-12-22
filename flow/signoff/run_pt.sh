#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")"

CORNERS=${CORNERS:-"tt_025C_1v80 ss_100C_1v60 ff_n40C_1v95"}

for c in $CORNERS; do
    mkdir -p outputs/$c
    CORNER=$c pt_shell -file pt.tcl | tee outputs/$c/pt.log
done
