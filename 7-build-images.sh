#! /bin/bash

set -e

OSM_NODE=$(cat tmp/osm_node.txt)
USERNAME="user"

COMMON_REFSPEC="refs/changes/78/15578/4"
N2VC_REFSPEC="refs/changes/93/15593/1"
LCM_REFSPEC="refs/changes/89/15589/2"

# Send SPM files to OSM node
rsync -r spm $USERNAME@$OSM_NODE:~

# Build SPM image on OSM node
ssh $USERNAME@$OSM_NODE << EOF
    cd spm
    docker build -t localhost:5000/spm:dev .
    docker push localhost:5000/spm:dev
EOF

# Check if image and tag are present in the local registry
ssh $USERNAME@$OSM_NODE << EOF
    if ! curl -s http://localhost:5000/v2/spm/tags/list | grep -q 'dev'; then
        echo "Error: SPM image with tag 'dev' not found in local registry."
        exit 1
    fi
EOF
if [ $? -ne 0 ]; then
    echo "Error: SPM image build or verification failed on OSM node."
    exit 1
fi

echo "SPM image 'localhost:5000/spm:dev' successfully built on OSM node."

# Build custom LCM image on OSM node
ssh $USERNAME@$OSM_NODE << EOF
    git clone "https://osm.etsi.org/gerrit/osm/common"
    git clone "https://osm.etsi.org/gerrit/osm/N2VC"
    git clone "https://osm.etsi.org/gerrit/osm/LCM"
    git -C common fetch "https://osm.etsi.org/gerrit/osm/common" $COMMON_REFSPEC
    git -C N2VC fetch "https://osm.etsi.org/gerrit/osm/N2VC" $N2VC_REFSPEC
    git -C LCM fetch "https://osm.etsi.org/gerrit/osm/LCM" $LCM_REFSPEC
    git -C common checkout FETCH_HEAD
    git -C N2VC checkout FETCH_HEAD
    git -C LCM checkout FETCH_HEAD

    # Apply modified files for LCM build
    mv osm_files/devops/tools/* devops/tools/
    mv osm_files/common/* common/
    mv osm_files/n2vc/* N2VC/
    mv osm_files/lcm/* LCM/

    # Start local HTTP server for artifacts
    ./devops/tools/local-build.sh --run-httpserver

    # Build LCM and dependencies
    ./devops/tools/local-build.sh --module common,N2VC,LCM stage-2
    ./devops/tools/local-build.sh --module LCM stage-3

    # Tag and push LCM image
    docker tag opensourcemano/lcm:devel localhost:5000/lcm-fix:dev
    docker push localhost:5000/lcm-fix:dev
EOF

echo "LCM image 'localhost:5000/lcm-fix:dev' successfully built on OSM node."