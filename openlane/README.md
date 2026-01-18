# OpenLane Configuration for SeaBird-16

## Directory Structure

This design should be placed in OpenLane's designs directory:

```
/openlane/designs/seabird_cu_core/
├── config.tcl                  # Main configuration (this directory)
├── config.json                 # Alternative JSON config
└── src/                        # RTL sources (symlink to ../rtl/)
    ├── seabird_core_top.v
    ├── seabird_alu.v
    ├── seabird_regfile.v
    ├── seabird_decoder.v
    └── seabird_control.v
```

## Setup for OpenLane

### Option 1: Copy to OpenLane designs directory

```bash
# From the seabird_cu_core directory
cp -r openlane /path/to/openlane/designs/seabird_cu_core
cp -r rtl /path/to/openlane/designs/seabird_cu_core/src
```

### Option 2: Symlink approach

```bash
# Create design directory in OpenLane
mkdir -p /path/to/openlane/designs/seabird_cu_core

# Link config
ln -s $(pwd)/openlane/config.tcl /path/to/openlane/designs/seabird_cu_core/

# Link RTL sources
ln -s $(pwd)/rtl /path/to/openlane/designs/seabird_cu_core/src
```

### Option 3: Docker volume mount

```bash
docker run -it -v $(pwd):/project \
  -v /path/to/openlane/designs/seabird_cu_core:/openlane/designs/seabird_cu_core \
  efabless/openlane:latest
```

## Running OpenLane

### Interactive Mode

```bash
cd /openlane
./flow.tcl -design seabird_cu_core -interactive
```

Then in the OpenLane shell:
```tcl
% prep -design seabird_cu_core -tag run1
% run_synthesis
% run_floorplan
% run_placement
% run_cts
% run_routing
% run_magic
% run_magic_spice_export
% run_magic_drc
% run_lvs
% run_antenna_check
```

### Non-Interactive Mode

```bash
cd /openlane
./flow.tcl -design seabird_cu_core -tag production_v1
```

## Configuration Details

- **Design Name**: seabird_core_top
- **Clock**: 100 MHz (10 ns period)
- **Target**: Sky130 or GF180MCU
- **Die Area**: 1000 x 1000 µm
- **Core Utilization**: 50%
- **Synthesis Strategy**: DELAY 1 (optimize for timing)

## Expected Results

- **Gate Count**: ~32,000 gates
- **Die Area**: ~0.15 mm²
- **Power**: ~20-25 mW @ 100 MHz
- **Timing**: Should meet 100 MHz with margin

## Troubleshooting

### Config not found
Make sure config.tcl is in `/openlane/designs/seabird_cu_core/config.tcl`

### Verilog files not found
Check that RTL sources are accessible from the config.tcl location.
Update `$script_dir` paths if needed.

### Synthesis errors
Check `runs/<tag>/logs/synthesis/` for detailed Yosys output.

### Timing violations
Increase CLOCK_PERIOD or adjust SYNTH_STRATEGY in config.tcl

## Post-Tape-Out

After successful run, results are in:
```
/openlane/designs/seabird_cu_core/runs/<tag>/results/
├── final/
│   ├── gds/               # GDSII for fabrication
│   ├── lef/               # LEF files
│   ├── def/               # DEF files
│   └── verilog/           # Gate-level netlist
└── reports/               # Timing, power, area reports
```
