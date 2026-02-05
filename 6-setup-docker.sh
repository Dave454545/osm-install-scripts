#! /bin/bash

set -e

OSM_NODE=$(cat tmp/osm_node.txt)
USERNAME="user"

echo "Setting up Docker on OSM node $OSM_NODE..."

# Install Docker on OSM node
ssh $USERNAME@$OSM_NODE << EOF
    curl -fsSL https://get.docker.com -o get-docker.sh
    sudo sh ./get-docker.sh
    sudo usermod -aG docker \$USER
EOF

# Install local Docker registry on OSM node
ssh $USERNAME@$OSM_NODE "docker run -d -p 5000:5000 --restart=always --name registry -v /opt/registry/data:/var/lib/registry registry:2"

echo "Docker setup completed successfully on OSM node $OSM_NODE."