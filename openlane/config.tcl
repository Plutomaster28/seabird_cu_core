# SeaBird-16 Core - OpenLane Configuration
# Design: seabird_core_top (16-bit Clownfish mode)
# Target: 130nm (Sky130 or GF180MCU)

set script_dir [file dirname [file normalize [info script]]]

set ::env(DESIGN_NAME) "seabird_core_top"

set ::env(VERILOG_FILES) "\
    $script_dir/../rtl/seabird_regfile.v \
    $script_dir/../rtl/seabird_alu.v \
    $script_dir/../rtl/seabird_decoder.v \
    $script_dir/../rtl/seabird_control.v \
    $script_dir/../rtl/seabird_core_top.v"

set ::env(CLOCK_PORT) "clk"
set ::env(CLOCK_PERIOD) "10.0"

# Floorplan
set ::env(FP_SIZING) "absolute"
set ::env(DIE_AREA) "0 0 1000 1000"
set ::env(FP_CORE_UTIL) 50
set ::env(FP_ASPECT_RATIO) 1
set ::env(FP_PDN_VPITCH) 25
set ::env(FP_PDN_HPITCH) 25

# Placement
set ::env(PL_TARGET_DENSITY) 0.55
set ::env(PL_RANDOM_GLB_PLACEMENT) 1
set ::env(PL_RANDOM_INITIAL_PLACEMENT) 1

# Synthesis
set ::env(SYNTH_STRATEGY) "DELAY 1"
set ::env(SYNTH_BUFFERING) 1
set ::env(SYNTH_SIZING) 1
set ::env(SYNTH_MAX_FANOUT) 6

# Routing
set ::env(GRT_REPAIR_ANTENNAS) 1
set ::env(GRT_ALLOW_CONGESTION) 0
set ::env(RT_MIN_LAYER) "met1"
set ::env(RT_MAX_LAYER) "met5"

# CTS
set ::env(RUN_CTS) 1
set ::env(CTS_TARGET_SKEW) 200
set ::env(CTS_TOLERANCE) 100

# Don't quit on violations during initial runs
set ::env(QUIT_ON_TIMING_VIOLATIONS) 0
set ::env(QUIT_ON_MAGIC_DRC) 0
set ::env(QUIT_ON_LVS_ERROR) 0
set ::env(QUIT_ON_SLEW_VIOLATIONS) 0

# Output
set ::env(RUN_KLAYOUT) 1
set ::env(RUN_KLAYOUT_DRC) 1
set ::env(MAGIC_WRITE_FULL_LEF) 1
set ::env(MAGIC_DRC_USE_GDS) 1
set ::env(PRIMARY_SIGNOFF_TOOL) "magic"

# Cell padding
set ::env(CELL_PAD) 4
set ::env(DIODE_INSERTION_STRATEGY) 3

puts "\[INFO\] SeaBird-16 Core configuration loaded successfully"
puts "\[INFO\] Design: $::env(DESIGN_NAME)"
puts "\[INFO\] Clock: $::env(CLOCK_PORT) @ $::env(CLOCK_PERIOD) ns"
