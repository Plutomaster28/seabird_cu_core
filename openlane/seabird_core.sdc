# SeaBird Core SDC (Synopsys Design Constraints)
# Timing constraints for 100 MHz operation @ 130nm

# Clock definition
create_clock -name clk -period 10.0 [get_ports clk]

# Clock uncertainty (jitter + skew)
set_clock_uncertainty -setup 0.5 [get_clocks clk]
set_clock_uncertainty -hold 0.2 [get_clocks clk]

# Clock transition time
set_clock_transition 0.1 [get_clocks clk]

# Input delays (assume 30% of clock period for external logic)
set_input_delay -clock clk -max 3.0 [all_inputs]
set_input_delay -clock clk -min 1.0 [all_inputs]

# Output delays (assume 30% of clock period for external logic)
set_output_delay -clock clk -max 3.0 [all_outputs]
set_output_delay -clock clk -min 1.0 [all_outputs]

# Reset is asynchronous, but recovery time needed
set_false_path -from [get_ports rst_n]

# Memory interface timing
# Assume single-cycle SRAM access
set_input_delay -clock clk -max 4.0 [get_ports {imem_data[*] imem_ready}]
set_input_delay -clock clk -max 4.0 [get_ports {dmem_rdata[*] dmem_ready}]

# Drive strength (assume external drivers similar to cell library)
set_driving_cell -lib_cell BUF_X4 [all_inputs]

# Load capacitance (assume external load of 50 fF)
set_load 0.05 [all_outputs]

# Max fanout constraint
set_max_fanout 6 [current_design]

# Max transition time (130nm typical)
set_max_transition 0.5 [current_design]

# Operating conditions
# Typical: 25°C, nominal voltage
# Worst: 125°C, low voltage (-10%)
set_operating_conditions -analysis_type on_chip_variation

# Critical path exceptions
# Multi-cycle paths for DIV operation (8 cycles)
# (This would need specific path identification in actual design)

# Don't optimize certain registers (for debugging)
# set_dont_touch [get_cells {pc_reg* flags_reg*}]

# Area constraint (soft)
# set_max_area 80000
