#! /bin/bash

set -e

OSM_NODE=$(cat tmp/osm_node.txt)
CLUSTERS=$(cat tmp/clusters.txt)
USERNAME="user"
ID=1

# Get configs from each cluster and create VIMs and clusters in OSM
for cluster in $CLUSTERS; do
    echo "Registering cluster $cluster in OSM..."

    # SSH into the cluster node to get kubeconfig
    ssh $USERNAME@$cluster "microk8s config > kubeconfig-$ID.yaml"
    rsync $USERNAME@$cluster:kubeconfig-$ID.yaml .
    rsync kubeconfig-$ID.yaml $USERNAME@$OSM_NODE:~

    ssh $USERNAME@$OSM_NODE << EOF
        # OSM hostname
        export OSM_HOSTNAME=\$(kubectl get -n osm -o jsonpath="{.spec.rules[0].host}" ingress nbi-ingress)

        # Create VIM
        osm vim-create --name vim-$ID --user u --password p --tenant p --account_type dummy --auth_url http://localhost/dummy --wait

        # Create cluster
        osm k8scluster-add cluster-$ID --creds ./kubeconfig-$ID.yaml --init-helm3 --skip-jujubundle --vim vim-$ID --k8s-nets '{k8s_net1: null}' --version v1.32.9 --description='Description.' --wait

        # Clean up kubeconfig file
        rm ./kubeconfig-$ID.yaml
EOF

    echo "Cluster $cluster registered successfully in OSM."

    rm kubeconfig-$ID.yaml
    ID=$((ID + 1))
done