import requests

class Prometheus:
    
    address = "http://prometheus:9090"
    KSM_port = 30092
    
    @staticmethod
    def get_cluster_cpu_allocatable(cluster_ip):
        response = requests.get(f"{Prometheus.address}/api/v1/query", params={
            "query": f'kube_node_status_allocatable{{resource="cpu", instance="{cluster_ip}:{Prometheus.KSM_port}"}}'
        })
        if response.status_code == 200:
            result = response.json()
            if result["status"] == "success" and result["data"]["result"]:
                return float(result["data"]["result"][0]["value"][1])
            
    @staticmethod
    def get_cluster_ram_allocatable(cluster_ip):
        response = requests.get(f"{Prometheus.address}/api/v1/query", params={
            "query": f'kube_node_status_allocatable{{resource="memory", instance="{cluster_ip}:{Prometheus.KSM_port}"}}'
        })
        if response.status_code == 200:
            result = response.json()
            if result["status"] == "success" and result["data"]["result"]:
                return int(result["data"]["result"][0]["value"][1])
            
    @staticmethod
    def get_cluster_cpu_requests(cluster_ip):
        response = requests.get(f"{Prometheus.address}/api/v1/query", params={
            "query": f'sum(kube_pod_container_resource_requests{{resource="cpu", instance="{cluster_ip}:{Prometheus.KSM_port}"}})'
        })
        if response.status_code == 200:
            result = response.json()
            if result["status"] == "success" and result["data"]["result"]:
                return float(result["data"]["result"][0]["value"][1])
            
    @staticmethod
    def get_cluster_ram_requests(cluster_ip):
        response = requests.get(f"{Prometheus.address}/api/v1/query", params={
            "query": f'sum(kube_pod_container_resource_requests{{resource="memory", instance="{cluster_ip}:{Prometheus.KSM_port}"}})'
        })
        if response.status_code == 200:
            result = response.json()
            if result["status"] == "success" and result["data"]["result"]:
                return int(result["data"]["result"][0]["value"][1])