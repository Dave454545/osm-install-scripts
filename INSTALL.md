# Open Source MANO (OSM) & Service Placement Module (SPM) Installation Guide

## Table of Contents
1. [Prerequisites](#prerequisites)
2. [OSM Node Setup](#osm-node-setup)
3. [Local Docker Registry](#local-docker-registry)
4. [Cluster Setup](#cluster-setup)
5. [Prometheus Monitoring](#prometheus-monitoring)
6. [SPM Module Integration](#spm-module-integration)
7. [Testing Service Placement](#testing-service-placement)

---

## Prerequisites
- **OSM Node**:
  - Ubuntu 22.04
  - 4 CPU cores
  - 16 GB RAM
  - 80 GB Disk
  - Internet access
- **Cluster Nodes**: Machines to host Kubernetes clusters (i.e., MicroK8s).

---

## OSM Node Setup

### 1. Get OSM devops repo and checkout to the correct version
```bash
git clone "https://osm.etsi.org/gerrit/osm/devops"
git -C devops fetch "https://osm.etsi.org/gerrit/osm/devops" refs/changes/03/15603/1
git -C devops checkout FETCH_HEAD
```

### 2. Increase Helm timeout parameter in `devops/installers/00-default-install-options.rc` (e.g. 10m)
```bash
OSM_HELM_TIMEOUT=10m
```

### 3. Change `devops/installers/install_osm.sh` to use provided devops path instead of cloning to tmp

Replace

```bash
DEVOPS_PATH=$(mktemp -d /tmp/osm-devops-XXXXXX)
git clone https://osm.etsi.org/gerrit/osm/devops.git $DEVOPS_PATH
git -C $DEVOPS_PATH fetch "https://osm.etsi.org/gerrit/osm/devops" $DEVOPS_GERRIT_REFSPEC
git -C $DEVOPS_PATH checkout FETCH_HEAD
```

by

```bash
if [ -n "$DEVOPS_PATH" ]; then
    TMP_PATH=$(mktemp -d /tmp/osm-devops-XXXXXX)
    cp -r $DEVOPS_PATH/* $TMP_PATH/
    DEVOPS_PATH=$TMP_PATH
    echo "Using provided devops path: $DEVOPS_PATH"
else
    DEVOPS_PATH=$(mktemp -d /tmp/osm-devops-XXXXXX)
    git clone https://osm.etsi.org/gerrit/osm/devops.git $DEVOPS_PATH
    git -C $DEVOPS_PATH fetch "https://osm.etsi.org/gerrit/osm/devops" $DEVOPS_GERRIT_REFSPEC
    git -C $DEVOPS_PATH checkout FETCH_HEAD
fi 
```

and add to the getopts

```bash
D)
  DEVOPS_PATH="${OPTARG}"
  ;;
```

### 4. Run Installation Script
```bash
# -y: No confirmation, -D: Local devops path
# Log the installation output
$osm ./devops/installers/install_osm.sh -y -D devops 2>&1 | tee osm_install.log
```

### 5. Verify OSM Installation
Check if all OSM pods are running:
```bash
kubectl -n osm get pods
```
All pods should be in the `Running` state.

### 6. Configure `.bashrc`
Add the following line to your `.bashrc`:
```bash
export OSM_HOSTNAME=$(kubectl get -n osm -o jsonpath="{.spec.rules[0].host}" ingress nbi-ingress)
```
**Note:** Log out and log back in for changes to take effect.

---

## Local Docker Registry (OSM node)

### 1. Install Docker (if not already installed)
Follow the [official Docker installation guide](https://docs.docker.com/engine/install/ubuntu/).

### 2. Start Local Docker Registry
```bash
docker run -d \
  -p 5000:5000 \
  --restart=always \
  --name registry \
  -v /opt/registry/data:/var/lib/registry \
  registry:2
```

---

## Cluster Setup

### 1. Install MicroK8s on Cluster Nodes
```bash
sudo snap install microk8s --classic
sudo usermod -aG microk8s <user>
newgrp microk8s  # Or log out and log back in
```

### 2. Enable MicroK8s Addons
```bash
microk8s enable hostpath-storage
microk8s enable dns
microk8s enable metallb:192.168.0.10-192.168.0.25  # Adjust IP range as needed
```

### 3. Generate Kubeconfig
```bash
microk8s config > kubeconfig-<id>.yaml
```

### 4. Transfer Kubeconfig to OSM Node
Use `rsync` or `scp` to move `kubeconfig-<id>.yaml` to the OSM node.

### 5. Register VIM and Cluster in OSM
```bash
# Create a dummy VIM (replace with OpenStack VIM if needed)
osm vim-create --name vim-<id> --user u --password p --tenant p --account_type dummy --auth_url http://localhost/dummy --wait

# Add Kubernetes cluster to OSM
osm k8scluster-add cluster-<id> \
  --creds ./kubeconfig-<id>.yaml \
  --init-helm3 \
  --skip-jujubundle \
  --vim vim-<id> \
  --k8s-nets '{k8s_net1: null}' \
  --version <k8s_version> \
  --description='Description.' \
  --wait
```

---

## Prometheus Monitoring

### 1. Deploy Monitoring Tools on Cluster Nodes
```bash
microk8s kubectl create namespace monitoring
microk8s kubectl apply -f monitoring/node-exporter.yaml
microk8s kubectl apply -f monitoring/kube-state-metrics.yaml
```

### 2. Configure OSM Prometheus
Edit the OSM Prometheus configmap:
```bash
kubectl -n osm edit cm osm-prom-configmap
```
Add the following jobs:
```yaml
- job_name: node-exporter
  static_configs:
  - targets: ['<cluster-1>:30091', '<cluster-2>:30091']
- job_name: kube-state-metrics
  static_configs:
  - targets: ['<cluster-1>:30092', '<cluster-2>:30092']
```

### 3. Restart Prometheus Pod
Delete the Prometheus pod (usually `prometheus-0`) to apply changes.

### 4. Test Prometheus Metrics
Create a temporary pod:
```bash
kubectl run -n osm tmp --rm -it --image=curlimages/curl -- sh
```
Query metrics:
```bash
curl "http://prometheus:9090/api/v1/query?query=kube_node_status_allocatable\{resource='cpu'\}"
```

---

## SPM Module Integration

### 1. Build SPM Image
```bash
docker build -t <osm_host>:5000/spm:dev .
```
Use `--no-cache` if the image is not updating correctly.

### 2. Push SPM Image to Local Registry
```bash
docker push <osm_host>:5000/spm:dev
```

### 3. Configure Docker for Remote Hosts
If pushing from another device, add the following to `/etc/docker/daemon.json` (Linux):
```json
{
  "insecure-registries": ["<remote-host-ip>:5000"]
}
```
Restart Docker:
```bash
sudo systemctl restart docker
```

### 4. Verify Local Docker Registry
List images:
```bash
curl http://localhost:5000/v2/_catalog
```
List tags:
```bash
curl http://localhost:5000/v2/<image>/tags/list
```

### 5. Build and Push Custom LCM Image
```bash
# Start local HTTP server for artifacts
./devops/tools/local-build.sh --run-httpserver

# Clean existing artifacts
rm $HOME/.osm/httpd/*.deb

# Build LCM and dependencies
./devops/tools/local-build.sh --module common,N2VC,LCM stage-2
./devops/tools/local-build.sh --module LCM stage-3

# Tag and push LCM image
docker tag opensourcemano/lcm:devel <osm_host>:5000/lcm-fix:dev
docker push <osm_host>:5000/lcm-fix:dev
```

### 6. Update OSM Helm Chart
```bash
# Copy SPM YAML files
mkdir devops/installers/helm/osm/templates/spm
cp spm-*.yaml devops/installers/helm/osm/templates/spm

# Update LCM image reference in `devops/installers/helm/osm/values.yaml`
```
Replace the LCM image section with:
```yaml
lcm:
  image:
    repository: localhost:5000/lcm-fix
    tag: "dev"
```

### 7. Upgrade OSM Helm Chart
```bash
helm -n osm upgrade osm devops/installers/helm/osm
```

---

## Testing Service Placement

### 1. Add Bitnami Helm Repository
```bash
osm repo-add --type helm-chart --description "Bitnami repo" bitnami oci://registry-1.docker.io/bitnamichart
```

### 2. Create VNFD and NSD
```bash
osm vnfd-create vnfd.yaml
osm nsd-create nsd.yaml
```

### 3. Deploy Network Service
```bash
osm ns-create --ns_name test --nsd_name nginx_ns --vim_account vim-1 --config '{placement-engine: PLA}'
```

### 4. Check SPM Logs
```bash
kubectl -n osm logs <spm-pod>
```

### 5. Verify Deployment on MicroK8s
```bash
microk8s kubectl -n <osm_ns> get pods
```
Use `microk8s kubectl get ns` to find the namespace.

---