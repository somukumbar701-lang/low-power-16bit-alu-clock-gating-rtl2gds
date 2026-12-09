#!/usr/bin/env bash
# Independent slow / typical / fast STA on final netlist + extracted SPEF (run inside nix shell)
set -euo pipefail
PDK=${PDK:-sky130A}; RUN=${RUN:-gated}
if [ -z "${PDK_ROOT:-}" ] || [ ! -d "$PDK_ROOT/$PDK/libs.ref/sky130_fd_sc_hd" ]; then
  PDK_ROOT=$(dirname "$(dirname "$(find "$HOME/.volare" "$HOME/.ciel" -path "*/$PDK/libs.ref/sky130_fd_sc_hd" 2>/dev/null | head -1)")")
fi
LIBDIR=$PDK_ROOT/$PDK/libs.ref/sky130_fd_sc_hd/lib
FINAL=openlane/runs/$RUN/final
mkdir -p build
fail=0
run() {   # tag  liberty-corner  spef-folder
  local spef sdc
  spef=$(ls "$FINAL"/spef/"$3"/*.spef 2>/dev/null | head -1 || true)
  sdc=$(ls "$FINAL"/sdc/*.sdc 2>/dev/null | head -1 || true)
  [ -n "$spef" ] && [ -n "$sdc" ] || { echo "missing SPEF/SDC for $3 in $FINAL"; fail=1; return; }
  TAG=$1 CORNER_LIB=$LIBDIR/sky130_fd_sc_hd__$2.lib NETLIST=$FINAL/nl/alu16_top.nl.v SDC=$sdc SPEF=$spef \
    sta -exit sta/sta.tcl | tee build/sta_$1.log
  if grep -Eq 'worst slack (max|min) -[0-9]' build/sta_$1.log; then echo "!! NEGATIVE SLACK in corner $1"; fail=1; fi
}
run typical tt_025C_1v80 nom
run slow    ss_100C_1v60 max
run fast    ff_n40C_1v95 min
[ $fail -eq 0 ] && echo "STA: setup and hold slack >= 0 in typical, slow and fast corners" || { echo "STA FAILED"; exit 1; }
