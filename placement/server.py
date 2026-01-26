import asyncio
import logging
from config import Config
from osm_common import dbmemory, dbmongo, msglocal, msgkafka
from infrastructure import Cluster, Service, KNF
from algorithm import RandomAlgorithm

logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')

class Server:
    
    def __init__(self, config: Config):
        self._logger = logging.getLogger("server.test")
        self.db = None
        self.msgBus = None
        self.config = config
        
        self.algorithm = RandomAlgorithm()
        
        try:
            if config.get("database", "driver") == "mongo":
                self.db = dbmongo.DbMongo()
                self.db.db_connect(config.get("database"))
            elif config.get("database", "driver") == "memory":
                self.db = dbmemory.DbMemory()
                self.db.db_connect(config.get("database"))
            else:
                raise Exception(
                    "Invalid configuration param '{}' at '[database]':'driver'".format(
                        config.get("database", "driver")
                    )
                )
            self._logger.info("Database connected.")

            if config.get("message", "driver") == "local":
                self.msgBus = msglocal.MsgLocal()
            elif config.get("message", "driver") == "kafka":
                self.msgBus = msgkafka.MsgKafka()
            else:
                raise Exception(
                    "Invalid message bus driver {}".format(
                        config.get("message", "driver")
                    )
                )
            self.msgBus.connect(config.get("message"))
            self._logger.info("MsgBus connected.")

        except Exception as e:
            self._logger.exception("kafka setup error. Exception: {}".format(e))
            
    def _get_nslcmop(self, nsdlcmop_id):
        """
        :param nsdlcmop_id:
        :return: nslcmop from database corresponding to nslcmop_id
        """
        db_filter = {"_id": nsdlcmop_id}
        nslcmop = self.db.get_one("nslcmops", db_filter)
        return nslcmop

    def _get_projects(self):
        """
        :return: project name to project id mapping
        """
        projects = self.db.get_list("projects")
        return {project["_id"]: project["name"] for project in projects}

    def _get_nsd(self, nsd_id):
        """
        :param nsd_id:
        :return: nsd from database corresponding to nsd_id
        """
        db_filter = {"_id": nsd_id}
        return self.db.get_one("nsds", db_filter)
    
    def _get_vnfd(self, vnfd_id):
        """
        :param vnfd_id:
        :return: vnfd from database corresponding to vnfd_id
        """
        db_filter = {"id": vnfd_id}
        return self.db.get_one("vnfds", db_filter)
    
    async def get_placement(self, nslsmop_id):
        try:
            nslcmop = self._get_nslcmop(nslsmop_id)
            self._logger.info(f"NSLCMOP = {nslsmop_id}")
            
            # Get NSD & VNFD info
            nsd = self._get_nsd(nslcmop["operationParams"]["nsdId"])            
            self._logger.info(f"NSD = {nsd['id']}")
            
            vnfd_ids = nsd.get("vnfd-id", [])
            vnfds = [self._get_vnfd(vnfd_id) for vnfd_id in vnfd_ids]
            self._logger.info(f"VNFDs = {[vnfd['id'] for vnfd in vnfds]}")      
            
            dfs = nsd.get("df", [])
            if len(dfs) != 1:
                self._logger.warning(f"NSD {nsd['id']} has {len(dfs)} deployment flavors. Using the first one.")
            df = dfs[0]
            vnf_profiles = df.get("vnf-profile", [])
            knfs = []
            for vnf_profile in vnf_profiles:
                for vnfd in vnfds:
                    if vnfd["id"] == vnf_profile["vnfd-id"]:
                        knfs.append(KNF(vnfd=vnfd, vnf_profile=vnf_profile))
            
            service = Service(nsd["id"], knfs)
            self._logger.info(f"NS: {service}")      
            
            # Get VIMs & clusters
            vim_accounts = self.db.get_list("vim_accounts", {"name.ne": "_system-osm-vim"})
            self._logger.info(f"VIM accounts = {[vim['name'] for vim in vim_accounts]}")
            
            clusters = self.db.get_list("k8sclusters", {"name.ne": "_system-osm-k8s"})
            self._logger.info(f"Clusters = {[cluster['name'] for cluster in clusters]}")
            
            cluster_objs = []
            for cluster in clusters:
                if len(cluster["credentials"]["clusters"]) != 1:
                    self._logger.warning(f"Cluster {cluster['name']} has more than one cluster IP configured. Using the first one.")
                cluster_ip = cluster["credentials"]["clusters"][0]["cluster"]["server"].replace("https://", "").split(":")[0]
                cluster_objs.append(Cluster(id=cluster["_id"], name=cluster["name"], vim_id=cluster["vim_account"], cluster_ip=cluster_ip))
                self._logger.info(f"Cluster: {cluster_objs[-1]}")
                
            knf_placement = self.algorithm.get_placement(service, cluster_objs)
            
        except Exception as e:
            knf_placement = []
            self._logger.exception(f"Get placement error: Exception {e}")
        finally:
            await self.msgBus.aiowrite(
                "pla",
                "placement",
                {"placement": {"vnf": knf_placement, "nslcmopId": nslsmop_id}}
            )

    def handle_kafka_command(self, topic, command, params):
        self._logger.info("Kafka msg arrived: {} {} {}".format(topic, command, params))
        if topic == "pla" and command == "get_placement":
            nslcmop_id = params.get("nslcmopId")
            asyncio.create_task(self.get_placement(nslcmop_id))

    async def kafka_read(self):
        self._logger.info("Task kafka_read start")
        while True:
            try:
                topics = "pla"
                await self.msgBus.aioread(topics, self.handle_kafka_command)
            except Exception as e:
                self._logger.error("kafka read error. Exception: {}".format(e))
                await asyncio.sleep(5)

    def run(self):
        asyncio.run(self.kafka_read())
        if self.msgBus:
            self.msgBus.disconnect()

if __name__ == "__main__":
    cfg = Config("config.yaml")
    print("Starting server...")
    server = Server(cfg)
    server.run()