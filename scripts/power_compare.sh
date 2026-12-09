#!/usr/bin/env bash
# Gate-level activity power: clock-gated vs baseline at several enable duties.
# needs both runs: make pnr and make pnr_base (run inside nix shell)
set -euo pipefail
PDK=${PDK:-sky130A}
if [ -z "${PDK_ROOT:-}" ] || [ ! -d "$PDK_ROOT/$PDK/libs.ref/sky130_fd_sc_hd" ]; then
  PDK_ROOT=$(dirname "$(dirname "$(find "$HOME/.volare" "$HOME/.ciel" -path "*/$PDK/libs.ref/sky130_fd_sc_hd" 2>/dev/null | head -1)")")
fi
SCL=$PDK_ROOT/$PDK/libs.ref/sky130_fd_sc_hd
LIB=$SCL/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
mkdir -p build
out=build/power_summary.txt
printf "%-10s %-6s %s\n" variant duty total_power_W > $out
for variant in gated baseline; do
  FINAL=openlane/runs/$variant/final
  NET=$FINAL/nl/alu16_top.nl.v
  SPEF=$(ls $FINAL/spef/nom/*.spef | head -1)
  SDC=$(ls $FINAL/sdc/*.sdc | head -1)
  iverilog -g2012 -DFUNCTIONAL '-DUNIT_DELAY=#1' -s tb_activity -o build/act_$variant.vvp \
      $SCL/verilog/primitives.v $SCL/verilog/sky130_fd_sc_hd.v $NET tb/tb_activity.v
  for duty in 100 50 10; do
    vvp build/act_$variant.vvp +DUTY=$duty +CYCLES=5000 +VCD=build/act_${variant}_$duty.vcd
    LIB=$LIB NETLIST=$NET SDC=$SDC SPEF=$SPEF VCD=build/act_${variant}_$duty.vcd \
      sta -exit power/power.tcl | tee build/power_${variant}_$duty.log
    tot=$(awk '/^Total/{print $5}' build/power_${variant}_$duty.log | tail -1)
    printf "%-10s %-6s %s\n" $variant $duty "$tot" >> $out
  done
done
cat $out
