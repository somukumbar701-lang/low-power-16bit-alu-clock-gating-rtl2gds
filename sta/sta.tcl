# Independent multi-corner STA (env: CORNER_LIB NETLIST SDC SPEF TAG)
read_liberty $::env(CORNER_LIB)
read_verilog $::env(NETLIST)
link_design alu16_top
read_sdc $::env(SDC)
read_spef $::env(SPEF)
set_propagated_clock [all_clocks]
puts "===== $::env(TAG) : check_setup ====="
check_setup -verbose
puts "===== $::env(TAG) : SETUP ====="
report_checks -path_delay max -group_count 3 -digits 3
puts "===== $::env(TAG) : HOLD ====="
report_checks -path_delay min -group_count 3 -digits 3
puts "===== $::env(TAG) : worst slack ====="
report_worst_slack -max -digits 3
report_worst_slack -min -digits 3
report_tns -digits 3
puts "===== $::env(TAG) : clock skew ====="
report_clock_skew
puts "===== $::env(TAG) : slew / cap / fanout violators ====="
report_check_types -max_slew -max_capacitance -max_fanout -violators
