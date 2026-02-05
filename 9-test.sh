#! /bin/bash

set -e

OSM_NODE=$(cat tmp/osm_node.txt)
USERNAME="user"

echo "Starting tests on OSM node $OSM_NODE..."

# Send test descriptors to OSM node
rsync -r ns-test $USERNAME@$OSM_NODE:~

ssh $USERNAME@$OSM_NODE << EOF
    # OSM hostname
    export OSM_HOSTNAME=\$(kubectl get -n osm -o jsonpath="{.spec.rules[0].host}" ingress nbi-ingress)

    # Add Bitnami chart repository in OSM
    # osm repo-add --type helm-chart --description "Bitnami repo" bitnami oci://registry-1.docker.io/bitnamichart

    # Upload VNFD and NSD to OSM
    osm vnfd-create ns-test/vnfd.yaml
    osm nsd-create ns-test/nsd.yaml
EOF