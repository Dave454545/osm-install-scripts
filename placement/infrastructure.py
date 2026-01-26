from prometheus import Prometheus

def cpu_string_to_cores(cpu_str: str) -> float:
    if cpu_str.endswith('m'):
        return float(cpu_str[:-1]) / 1000.0
    else:
        return float(cpu_str)
    
def ram_string_to_bytes(ram_str: str) -> int:
    units = {"Ki": 1024, "Mi": 1024**2, "Gi": 1024**3, "Ti": 1024**4, "K": 1000, "M": 1000**2, "G": 1000**3, "T": 1000**4}
    for unit, multiplier in units.items():
        if ram_str.endswith(unit):
            return int(float(ram_str[:-len(unit)]) * multiplier)
    return int(ram_str)

class KNF:
    
    def __init__(self, vnfd: dict, vnf_profile: dict):
        self.id = vnfd["id"]
        self.member_vnf_index = vnf_profile["id"]
        metadata = vnfd['modifiable-attributes']['metadata']
        for item in metadata:
            if item.startswith('CPU'):
                self.cpu = cpu_string_to_cores(item.split(':')[1])
            elif item.startswith('RAM'):
                self.ram = ram_string_to_bytes(item.split(':')[1])
                
    def __repr__(self):
        return f"KNF(id={self.id}, CPU={self.cpu}, RAM={self.ram})"
        
class Service:
    
    def __init__(self, id, knfs: list[KNF]):
        self.id = id
        self.knfs = knfs
        
    def __repr__(self):
        s = f"Service(id={self.id}, KNFs=[\n"
        for knf in self.knfs:
            s += f"  {knf}\n"
        s += "])"
        return s
        
class Cluster:
    
    def __init__(self, id, name, vim_id, cluster_ip):
        self.id = id
        self.name = name
        self.vim_id = vim_id
        self.cluster_ip = cluster_ip
        self.cpu_allocatable = Prometheus.get_cluster_cpu_allocatable(cluster_ip)
        self.ram_allocatable = Prometheus.get_cluster_ram_allocatable(cluster_ip)
        self.cpu_requests = Prometheus.get_cluster_cpu_requests(cluster_ip)
        self.ram_requests = Prometheus.get_cluster_ram_requests(cluster_ip)
        
    def __repr__(self):
        return f"Cluster(id={self.id}, VIM ID={self.vim_id}, CA={self.cpu_allocatable}, RA={self.ram_allocatable}, CR={self.cpu_requests}, RR={self.ram_requests})"