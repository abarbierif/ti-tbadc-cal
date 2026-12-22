#!/usr/bin/env bash
set -uo pipefail
TOP=tt_um_ti_tbadc_cal
TT=/opt/eda/tt-sky130-synopsys
HERE=$(dirname "$(readlink -f "$0")")
OUTS=$HERE/../fc/outputs
WORK=$HERE/work

# environment: TT tools, PDK, and no KLayout from ~/.nix-profile
source "$TT/flow/scripts/env.sh"
export PDK_ROOT=/opt/eda/pdks PDK=sky130A
export PATH="$TT/precheck/.venv/bin:$(tr ':' '\n' <<< "$PATH" | grep -v '/.nix-profile/bin' | paste -sd:)"

# inputs side by side with the same name, and a writable copy of the precheck
rm -rf "$WORK"; mkdir -p "$WORK/stage"
cp "$OUTS/$TOP.gds"              "$WORK/stage/$TOP.gds"
cp "$OUTS/$TOP.lef"              "$WORK/stage/$TOP.lef"
cp "$OUTS/${TOP}_post_routing.v" "$WORK/stage/$TOP.v"
cp -r "$TT/external/tt-support-tools" "$WORK/tools"; chmod -R u+w "$WORK/tools"

# run
cd "$WORK/tools/precheck" && mkdir -p reports
nix-shell "$HERE/precheck_shell.nix" --run \
  "python precheck.py --gds $WORK/stage/$TOP.gds --tech sky130A" > "$WORK/precheck.log" 2>&1
rc=$?
cat reports/results.md 2>/dev/null || tail -20 "$WORK/precheck.log"
exit $rc
