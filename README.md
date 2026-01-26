# Open Source MANO (OSM) & Service Placement Module (SPM) installation

## On OSM node

Copy modified OSM repos

```bash
rsync -r . osm@osm:~
```

Installation script

```bash
# In this case, -y: no confirmation, -D: local devops path
# We log the installation output
$osm ./devops/installers/install_osm.sh -y -D devops 2>&1 | tee osm_install.log
```

If OSM is working, all pods in `kubectl -n osm get pods` should be `Running`

Add line in .bashrc:

```bash
export OSM_HOSTNAME=$(kubectl get -n osm -o jsonpath="{.spec.rules[0].host}" ingress nbi-ingress)
```

Might need to logout / relog after this step

## Add docker local repository

Install docker if not already present: [link](https://docs.docker.com/engine/install/ubuntu/)

Then start repository container:

```bash
docker run -d \
  -p 5000:5000 \
  --restart=always \
  --name registry \
  -v /opt/registry/data:/var/lib/registry \
  registry:2
```

## Setup clusters

On cluster node:

```bash
sudo snap install microk8s --classic
sudo usermod -aG microk8s <user>
newgrp microk8s     # Or logout / relog
microk8s enable hostpath-storage
microk8s enable dns
microk8s enable metallb:192.168.0.10-192.168.0.25   # Addresses might need to change, works for now
microk8s config > kubeconfig-<id>.yaml
```

Move all kubeconfigs to OSM node (e.g. using rsync)

On OSM node:

```bash
# Dummy VIM, need to be replaced by OpenStack VIM creation if we want to setup vitual links
osm vim-create --name vim-<id> --user u --password p --tenant p --account_type dummy --auth_url http://localhost/dummy --wait
# Setup K8s cluster
osm k8scluster-add cluster-<id> --creds ./kubeconfig-<id>.yaml --init-helm3 --skip-jujubundle --vim vim-<id> --k8s-nets '{k8s_net1: null}' --version <k8s_version> --description='Description.' --wait
```

## Setup Prometheus monitoring

On cluster node, copy `monitoring/kube-state-metrics.yaml` and `monitoring/node-exporter.yaml`, then:

```bash
microk8s kubectl create namespace monitoring
microk8s kubectl apply -f node-exporter.yaml
microk8s kubectl apply -f kube-state-metrics.yaml
```

On OSM node:

Edit OSM prometheus configmap:

```bash
kubectl -n osm edit cm osm-prom-configmap
```

Add two jobs:

```yaml
- job_name: node-exporter
  static_configs:
  - targets: ['<cluster-1>:30091', '<cluster-2>:30091']
- job_name: kube-state-metrics 
  static_configs:
  - targets: ['<cluster-1>:30092', '<cluster-2>:30092']
```

Then restart pod by deleting it (usually `prometheus-0`)

To test, first you need to create a temporary pod in the namespace:

```bash
kubectl run -n osm tmp --rm -it --image=curlimages/curl -- sh
```

Then, you can run this line to get metrics (you should get one metric per cluster)

```bash
curl "http://prometheus:9090/api/v1/query?query=kube_node_status_allocatable\{resource='cpu'\}"
```

## Add SPM module

Build SPM (can be done on local machine if docker is installed)

```bash
docker build -t <osm_host>:5000/spm:dev .
```

When updating the image, `--no-cache` option might be needed if not updated correctly.

Then, push to local repository:

```bash
docker push <osm_host>:5000/spm:dev
```

If pushing from another device, need to add this to `/etc/docker/daemon.json` (Linux):

```json
{
  "insecure-registries": ["<remote-host-ip>:5000"]
}
```

Then restart docker with `sudo systemctl restart docker`.

To check images on local docker repo:

```bash
curl http://localhost:5000/v2/_catalog
```

And for tags:

```bash
curl http://localhost:5000/v2/<image>/tags/list
```

We also want to build images with our version of the LCM module:

```bash
# Create local HTTP server for artifacts
./devops/tools/local-build.sh --run-httpserver
# Might need to remove already existing artifiacts
rm $HOME/.osm/httpd/*.deb
# Run stage-2 build for LCM and its dependencies (N2VC & common)
./devops/tools/local-build.sh --module common,N2VC,LCM stage-2
# Run stage-3 build for LCM
./devops/tools/local-build.sh --module LCM stage-3
```

Our image of LCM should be available using `docker images` under the name `opensourcemano/lcm:devel`

We tag it to the correct name and push it to our docker repository:

```bash
docker tag opensourcemano/lcm:devel <osm_host>:5000/lcm-fix:dev
docker push <osm_host>:5000/lcm-fix:dev
```

Then, we want to add our module to the OSM helm chart:

```bash
mkdir devops/installers/helm/osm/templates/spm
cp spm-*.yaml devops/installers/helm/osm/templates/spm
```

As well as modifiy the reference of the LCM image in `devops/installers/helm/osm/values.yaml`. Replace lcm: image: {} by:

```yaml
lcm:
    ...
    image:
        repository: localhost:5000/lcm-fix
        tag: "dev"
    ...
```

Then, we can update the helm chart:

```bash
helm -n osm upgrade osm devops/installers/helm/osm
```

## Test placement

Add bitnami repo:

```bash
osm repo-add --type helm-chart --description "Bitnami repo" bitnami oci://registry-1.docker.io/bitnamichart
```

Add descriptors:

```bash
osm vnfd-create vnfd.yaml
osm nsd-create nsd.yaml
```

Then, NS instance:

```bash
osm ns-create --ns_name test --nsd_name nginx_ns --vim_account vim-1 --config '{placement-engine: PLA}'
```

Can check placement in SPM logs:

```bash
kubectl -n osm logs <smp-pod>
```

And on microk8s clusters:

```bash
microk8s kubectl -n <osm_ns> get pods
```

You can use `microk8s kubectl get ns` to find the namespace


