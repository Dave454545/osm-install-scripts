#! /bin/bash

set -e

OSM_NODE=$(cat tmp/osm_node.txt)
CLUSTERS=$(cat tmp/clusters.txt)
USERNAME="user"

# Start metrics exporters on each cluster
for cluster in $CLUSTERS; do
    echo "Starting metrics exporters on cluster $cluster..."
    rsync monitoring/*.yaml $USERNAME@$cluster:~
    ssh $USERNAME@$cluster << EOF
        # Create namespace for monitoring
        microk8s kubectl create namespace monitoring
        # Start kube-state-metrics
        microk8s kubectl apply -f kube-state-metrics.yaml
        # Start Prometheus Node Exporter
        microk8s kubectl apply -f node-exporter.yaml
EOF
    echo "Metrics exporters started on cluster $cluster."
done

KSM_TARGETS=""
for cluster in $CLUSTERS; do
    KSM_TARGETS+="\"$cluster:30092\","
done
export KSM_TARGETS=${KSM_TARGETS%,}
NODE_EXPORTER_TARGETS=""
for cluster in $CLUSTERS; do
    NODE_EXPORTER_TARGETS+="\"$cluster:30091\","
done
export NODE_EXPORTER_TARGETS=${NODE_EXPORTER_TARGETS%,}

envsubst < osm_files/helm/values-template.yaml > tmp/values.yaml

# Send updated Helm values file to OSM node
rsync tmp/values.yaml $USERNAME@$OSM_NODE:~/devops/installers/helm/osm/values.yaml

echo "Prometheus configured successfully on OSM node."