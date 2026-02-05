#!/bin/bash

set -e

NODES_FILE="$1"
MODE="$2"
USERNAME="user"

# Function to prepare VM nodes
prepare_vm() {
    local node=$1
    # Copy SSH key, disable password for sudo, etc.
    ssh-copy-id -o StrictHostKeyChecking=no $USERNAME@$node
    echo "admin" | ssh -tt $USERNAME@$node "echo '$USERNAME ALL=(ALL) NOPASSWD:ALL' | sudo tee /etc/sudoers.d/$USERNAME"
}

# Function to prepare G5K nodes
prepare_g5k() {
    local node=$1
    # Create user, copy SSH key, disable password for sudo
    ssh root@$node "useradd -m -s /bin/bash $USERNAME"
    ssh root@$node "mkdir -p /home/$USERNAME/.ssh"
    ssh root@$node "cp /root/.ssh/authorized_keys /home/$USERNAME/.ssh/"
    ssh root@$node "chown -R $USERNAME:$USERNAME /home/$USERNAME/.ssh"
    ssh root@$node "echo '$USERNAME ALL=(ALL) NOPASSWD:ALL' | tee /etc/sudoers.d/$USERNAME"
}

# Main logic
while IFS= read -r node; do
    if [ "$MODE" == "--vm" ]; then
        prepare_vm "$node"
    elif [ "$MODE" == "--g5k" ]; then
        prepare_g5k "$node"
    fi
done < "$NODES_FILE"
