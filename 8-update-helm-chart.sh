#!/bin/bash

set -e

OSM_NODE=$(cat tmp/osm_node.txt)
USERNAME="user"

echo "Starting Helm chart update on OSM node $OSM_NODE..."

# On OSM node
ssh $USERNAME@$OSM_NODE << EOF
    # Add SPM files to OSM Helm chart
    mkdir -p devops/installers/helm/osm/templates/spm
    cp spm/spm-*.yaml devops/installers/helm/osm/templates/spm/ 

    # OSM values.yaml is already updated with targets in 5-configure-prometheus.sh

    # Restart OSM chart to apply changes
    helm -n osm upgrade osm devops/installers/helm/osm
EOF