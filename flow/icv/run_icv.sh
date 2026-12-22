#!/usr/bin/env bash
set -uo pipefail

MODE=${1:?usage: run_icv.sh drc|lvs}
TOP=tt_um_ti_tbadc_cal
ROOT=$(git rev-parse --show-toplevel)
ICV_DIR=$(dirname "$(readlink -f "$0")")
GDS=$ROOT/flow/fc/outputs/$TOP.gds
NETLIST=$ROOT/flow/fc/outputs/${TOP}_post_routing.v
source /opt/eda/bootcamp/env/eda.sh >/dev/null 2>&1
OUT=$ICV_DIR/out_$MODE; rm -rf "$OUT"; mkdir -p "$OUT"; cd "$OUT"

if [[ $MODE == drc ]]; then
    icv -f GDSII -i "$GDS" -c $TOP -host_init 4 "$ICV_DIR/tile_drc.rs" > icv.log 2>&1
    grep "RESULTS:" $TOP.RESULTS
else
    LVS_TOP=$TOP LVS_SCH_V=$NETLIST \
    icv -f GDSII -i "$GDS" -c $TOP -host_init 4 "$ICV_DIR/tile_lvs.rs" > icv.log 2>&1
    grep "LVS Compare Result" $TOP.RESULTS
fi
