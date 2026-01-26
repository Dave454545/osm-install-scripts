import abc
import logging
import random

class AlgorithmBase(abc.ABC):
    
    def __init__(self):
        self.logger = logging.getLogger("placement.algorithm")
    
    @abc.abstractmethod
    def get_placement(self, service, clusters):
        """
        :param service: Service object containing KNFs to be placed
        :param clusters: List of Cluster objects representing available clusters
        :return: Placement result as a list of dicts formatted as {'vimAccountId': '<account id>', 'member-vnf-index': <'index'>, 'K8sClusterId': '<cluster id>'}
        or formatted as [{}] if not possible

        """
        pass
    
class RandomAlgorithm(AlgorithmBase):
    
    def get_placement(self, service, clusters):
        placement = []
        
        self.logger.info(f"Starting Random placement for Service {service.id}")
        self.logger.info(f"Available Clusters: {[str(cluster) for cluster in clusters]}")
        self.logger.info(f"KNFs to place: {[str(knf) for knf in service.knfs]}")
        
        for knf in service.knfs:
            placed = False
            for _try in range(10):  # Try up to 10 times to find a random cluster
                cluster = random.choice(clusters)
                if (cluster.cpu_allocatable - cluster.cpu_requests >= knf.cpu) and \
                    (cluster.ram_allocatable - cluster.ram_requests >= knf.ram):
                    
                    placement.append({
                        'vimAccountId': cluster.vim_id,
                        'member-vnf-index': knf.member_vnf_index,
                        'K8sClusterId': cluster.id
                    })
                    
                    # Update cluster resource requests
                    cluster.cpu_requests += knf.cpu
                    cluster.ram_requests += knf.ram
                    
                    placed = True
                    break
            
            if not placed:
                return [{}]  # Placement failure
            
        self.logger.info(f"Placement result: {placement}")
        
        return placement