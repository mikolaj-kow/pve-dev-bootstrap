terraform {
  required_version = ">= 1.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.88"
    }
  }
}

provider "proxmox" {
  endpoint = var.proxmox_api_url
  username = var.proxmox_username
  password = var.proxmox_password
  insecure = var.proxmox_tls_insecure
}

module "sdn" {
  source = "./modules/sdn"

  network_cidr_base = var.network_cidr_base
  bridge_name       = var.sdn_bridge_name
  mtu               = var.sdn_mtu
  zone_id           = var.sdn_zone_id
}

module "pve_nodes" {
  source     = "./modules/pve-nodes"
  depends_on = [module.sdn]

  node_count          = var.node_count
  proxmox_target_node = var.proxmox_target_node
  cpu_cores           = var.cpu_cores
  node_memory         = var.node_memory
  node_storage_size   = var.node_storage_size
  ceph_storage_size   = var.ceph_storage_size
  enable_iothreads    = var.enable_iothreads
  qemu_agent_timeout  = var.qemu_agent_timeout
  network_cidr_base   = var.network_cidr_base
  sdn_vnets           = module.sdn.vnets
}

output "pve_nodes" {
  description = "Information about created PVE nodes"
  value       = module.pve_nodes.pve_nodes
}

output "cluster_info" {
  description = "Cluster configuration information"
  value = {
    node_count              = var.node_count
    network_base            = var.network_cidr_base
    management_network      = "${var.network_cidr_base}.30.0/24"
    ceph_private_network    = "${var.network_cidr_base}.31.0/24"
    ceph_public_network     = "${var.network_cidr_base}.32.0/24"
    corosync_network        = "${var.network_cidr_base}.33.0/24"
    corosync_backup_network = "${var.network_cidr_base}.34.0/24"
    migration_network       = "${var.network_cidr_base}.35.0/24"
    vm_test_network         = "${var.network_cidr_base}.36.0/24"
  }
}

output "sdn_info" {
  description = "SDN configuration information"
  value = {
    zone_id = module.sdn.zone_id
    vnets   = module.sdn.vnets
    subnets = module.sdn.subnets
  }
}