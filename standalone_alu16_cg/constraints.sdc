# 100 MHz primary clock (10 ns period)
create_clock -name clk -period 10.0 [get_ports clk]

# Clock modeling for pre-CTS and sign-off margin
set_clock_uncertainty 0.25 [get_clocks clk]
set_clock_transition 0.15 [get_clocks clk]

# Clock-gating enable setup/hold checks
set_clock_gating_check -setup 0.30 -hold 0.15 [get_clocks clk]

# Input/output boundary timing (20% of period)
set non_clk_inputs [remove_from_collection [all_inputs] [get_ports clk]]
set_input_delay -clock clk 2.0 $non_clk_inputs
set_input_transition 0.15 $non_clk_inputs
set_output_delay -clock clk 2.0 [all_outputs]
set_load 0.05 [all_outputs]

# Asynchronous active-low reset
set_false_path -from [get_ports rst_n]
