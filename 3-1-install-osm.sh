#!/bin/bash

set -e

OSM_NODE=$(cat tmp/osm_node.txt)
USERNAME="user"
REFSPEC="refs/changes/03/15603/1"

# Install OSM
echo "Starting OSM installation on $OSM_NODE..."

# Send the modified OSM files to the OSM node
rsync -r osm_files $USERNAME@$OSM_NODE:~

# SSH into the OSM node and install OSM
ssh $USERNAME@$OSM_NODE << EOF
    # Clone the devops repository
    git clone "https://osm.etsi.org/gerrit/osm/devops"

    # Checkout to the given refspec
    git -C devops fetch "https://osm.etsi.org/gerrit/osm/devops" $REFSPEC
    git -C devops checkout FETCH_HEAD

    # Replace modified devops files with the ones sent from local
    mv osm_files/devops/installers/* devops/installers/

    # Install OSM using the installer script
    ./devops/installers/install_osm.sh -y -D devops

    # Error handling
    if [ \$? -ne 0 ]; then
        exit 1
    fi

    echo "OSM installation completed successfully."

    # Add OSM_HOSTNAME to .bashrc
    echo "export OSM_HOSTNAME=\$(kubectl get -n osm -o jsonpath=\\"{.spec.rules[0].host}\\" ingress nbi-ingress)" >> ~/.bashrc
EOF
