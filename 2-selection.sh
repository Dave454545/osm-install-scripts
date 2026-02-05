#!/bin/bash

set -e

NODES_FILE="$1"

# Read nodes into an array
mapfile -t NODES < "$NODES_FILE"

# Simple CLI selection
echo "Select the OSM node:"
select node in "${NODES[@]}"; do
    if [[ -n "$node" ]]; then
        echo "$node" > tmp/osm_node.txt
        break
    fi
done
# Add other nodes to a separate file
grep -v -F -f tmp/osm_node.txt "$NODES_FILE" > tmp/clusters.txt
