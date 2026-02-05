#!/bin/bash

CLUSTERS=$(cat tmp/clusters.txt)
USERNAME="user"

for cluster in $CLUSTERS; do
    echo "Starting microk8s installation on $cluster..."

    # SSH into the cluster node and install microk8s
    ssh $USERNAME@$cluster << EOF
        # Install dependencies
        sudo snap install microk8s --classic

        # Add user to microk8s group
        sudo usermod -a -G microk8s $USERNAME
        sudo chown -f -R $USERNAME ~/.kube
EOF
    ssh $USERNAME@$cluster << EOF
        # Enable necessary microk8s addons
        microk8s enable hostpath-storage
        microk8s enable dns
        microk8s enable metallb:192.168.0.10-192.168.0.25
EOF
    
    echo "microk8s installation completed successfully on $cluster."

done