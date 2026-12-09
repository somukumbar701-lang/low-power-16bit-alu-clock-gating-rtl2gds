# Activity-based power from a gate-level VCD (env: LIB NETLIST SDC SPEF VCD)
read_liberty $::env(LIB)
read_verilog $::env(NETLIST)
link_design alu16_top
read_sdc $::env(SDC)
read_spef $::env(SPEF)
set_propagated_clock [all_clocks]
read_vcd -scope tb_activity/dut $::env(VCD)
report_power
