# Open Source MANO (OSM) and Service Placement Module (SPM)

## Installation

Automatic script `install.sh` or manual installation `INSTALL.md`

For the script, run:

```bash
chmod +x install.sh
./install.sh <nodes_file> [--vm | --g5k]
```

- VMs must be set up (including installation and user configuration) before running the script. The script uses the account `user`.

- Grid'5000 nodes must be reserved in advance. The reservation should allow root access to the nodes.

- <nodes_file> should be a text file with a node name per line (or address)

## Useful tips

- VMs mapping address -> name can be done in `/etc/hosts`

- OSM autocompletion: [link](https://osm.etsi.org/docs/user-guide/latest/11-osm-client-commands-reference.html#enable-autocompletion)

- For `kubectl` autocompletion, add this line to `.bashrc`:

```bash
source <(kubectl completion bash)
```