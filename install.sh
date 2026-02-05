#!/bin/bash

# Check arguments
if [ "$#" -lt 1 ]; then
    echo "Usage: $0 <nodes_file> [--vm|--g5k]"
    exit 1
fi

NODES_FILE="$1"
MODE="$2"
LOG_DIR="logs"

# Grant execute permission to subsidiary scripts
chmod +x 1-prepare-nodes.sh
chmod +x 2-selection.sh
chmod +x 3-1-install-osm.sh
chmod +x 3-2-install-microk8s.sh
chmod +x 4-register-clusters.sh
chmod +x 5-configure-prometheus.sh
chmod +x 6-setup-docker.sh
chmod +x 7-build-images.sh
chmod +x 8-update-helm-chart.sh
chmod +x 9-test.sh

# Create logs directory
mkdir -p "$LOG_DIR"
rm -rf "$LOG_DIR"/*.log

# Create tmp directory
mkdir -p tmp
rm -rf tmp/*

# Log file for main script
MAIN_LOG="$LOG_DIR/install.log"

# Function to log messages
log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $1" | tee -a "$MAIN_LOG"
}

# Validate mode
if [ "$MODE" != "--vm" ] && [ "$MODE" != "--g5k" ]; then
    log "Error: Invalid mode. Use --vm or --g5k."
    exit 1
fi

# Step 1: Prepare nodes
log "Starting node preparation..."
./1-prepare-nodes.sh "$NODES_FILE" "$MODE" > "$LOG_DIR/1-prepare-nodes.log" 2>&1
if [ $? -ne 0 ]; then
    log "Error: Node preparation failed."
    exit 1
fi

# Step 2: Select OSM node
log "Selecting OSM node..."
./2-selection.sh "$NODES_FILE" 2>&1
if [ $? -ne 0 ]; then
    log "Error: OSM node selection failed."
    exit 1
fi

# Step 3: Install OSM and microk8s in parallel
log "Installing OSM..."
./3-1-install-osm.sh > "$LOG_DIR/3-1-install-osm.log" 2>&1 &
OSM_PID=$!

log "Installing microk8s..."
./3-2-install-microk8s.sh > "$LOG_DIR/3-2-install-microk8s.log" 2>&1 &
MK8S_PID=$!

# Wait for both to finish
wait $OSM_PID
OSM_EXIT=$?
wait $MK8S_PID
MK8S_EXIT=$?

EXIT=0

if [ $OSM_EXIT -ne 0 ]; then
    log "Error: OSM installation failed."
    EXIT=1
fi

if [ $MK8S_EXIT -ne 0 ]; then
    log "Error: microk8s installation failed."
    EXIT=1
fi

if [ $EXIT -ne 0 ]; then
    exit 1
fi

# Step 4: Register clusters
log "Registering clusters in OSM..."
./4-register-clusters.sh > "$LOG_DIR/4-register-clusters.log" 2>&1
if [ $? -ne 0 ]; then
    log "Error: Cluster registration failed."
    exit 1
fi

# Step 5: Configure Prometheus
log "Configuring Prometheus..."
./5-configure-prometheus.sh > "$LOG_DIR/5-configure-prometheus.log" 2>&1
if [ $? -ne 0 ]; then
    log "Error: Prometheus configuration failed."
    exit 1
fi

# Step 6: Setup Docker
log "Setting up Docker..."
./6-setup-docker.sh > "$LOG_DIR/6-setup-docker.log" 2>&1
if [ $? -ne 0 ]; then
    log "Error: Docker setup failed."
    exit 1
fi

# Step 7: Build images
log "Building images..."
./7-build-images.sh > "$LOG_DIR/7-build-images.log" 2>&1
if [ $? -ne 0 ]; then
    log "Error: Image build failed."
    exit 1
fi

# Step 8: Update Helm chart
log "Updating Helm chart..."
./8-update-helm-chart.sh > "$LOG_DIR/8-update-helm-chart.log" 2>&1
if [ $? -ne 0 ]; then
    log "Error: Helm chart update failed."
    exit 1
fi

# Step 9: Test
log "Running tests..."
./9-test.sh > "$LOG_DIR/9-test.log" 2>&1
if [ $? -ne 0 ]; then
    log "Error: Tests failed."
    exit 1
fi

# Clean up temporary files
rm -rf tmp

log "Installation completed successfully."