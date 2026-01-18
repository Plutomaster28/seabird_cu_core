#!/bin/bash
# Setup script for SeaBird-16 in OpenLane
# This script helps prepare the design for OpenLane flow

set -e

echo "=== SeaBird-16 OpenLane Setup ==="
echo ""

# Check if OPENLANE_ROOT is set
if [ -z "$OPENLANE_ROOT" ]; then
    echo "Error: OPENLANE_ROOT environment variable not set"
    echo "Please set it to your OpenLane installation directory:"
    echo "  export OPENLANE_ROOT=/path/to/openlane"
    exit 1
fi

# Check if OpenLane exists
if [ ! -d "$OPENLANE_ROOT" ]; then
    echo "Error: OpenLane directory not found at $OPENLANE_ROOT"
    exit 1
fi

DESIGN_NAME="seabird_cu_core"
DESIGN_DIR="$OPENLANE_ROOT/designs/$DESIGN_NAME"

echo "OpenLane root: $OPENLANE_ROOT"
echo "Design directory: $DESIGN_DIR"
echo ""

# Create design directory
echo "Creating design directory..."
mkdir -p "$DESIGN_DIR"

# Copy config file
echo "Copying configuration..."
cp config.tcl "$DESIGN_DIR/"
cp config.json "$DESIGN_DIR/" 2>/dev/null || true

# Create src directory and copy RTL
echo "Copying RTL sources..."
mkdir -p "$DESIGN_DIR/src"
cp rtl/*.v "$DESIGN_DIR/src/"

echo ""
echo "Setup complete!"
echo ""
echo "To run OpenLane:"
echo "  cd $OPENLANE_ROOT"
echo "  ./flow.tcl -design $DESIGN_NAME -tag run1"
echo ""
echo "For interactive mode:"
echo "  ./flow.tcl -design $DESIGN_NAME -interactive"
echo ""
