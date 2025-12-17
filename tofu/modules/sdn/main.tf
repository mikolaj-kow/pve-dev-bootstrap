terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.88"
    }
  }
}

resource "proxmox_virtual_environment_sdn_zone_vlan" "main_zone" {
  id     = var.zone_id
  bridge = var.bridge_name
  mtu    = var.mtu
}

resource "proxmox_virtual_environment_sdn_vnet" "vnets" {
  for_each = var.networks

  id    = each.value.id
  alias = each.value.alias
  zone  = proxmox_virtual_environment_sdn_zone_vlan.main_zone.id
  tag   = each.value.tag
}

resource "proxmox_virtual_environment_sdn_subnet" "subnets" {
  for_each = var.networks

  cidr    = "${var.network_cidr_base}.${each.value.tag}.0/24"
  vnet    = proxmox_virtual_environment_sdn_vnet.vnets[each.key].id
  gateway = "${var.network_cidr_base}.${each.value.tag}.1"
}

resource "proxmox_virtual_environment_sdn_applier" "apply" {
  depends_on = [
    proxmox_virtual_environment_sdn_zone_vlan.main_zone,
    proxmox_virtual_environment_sdn_vnet.vnets,
    proxmox_virtual_environment_sdn_subnet.subnets
  ]
}

resource "proxmox_virtual_environment_sdn_applier" "finalizer" {
  depends_on = [
    proxmox_virtual_environment_sdn_applier.apply
  ]
}

output "zone_id" {
  description = "SDN zone ID"
  value       = proxmox_virtual_environment_sdn_zone_vlan.main_zone.id
}

output "vnets" {
  description = "SDN VNets information"
  value = {
    for key, vnet in proxmox_virtual_environment_sdn_vnet.vnets :
    key => {
      id          = vnet.id
      alias       = vnet.alias
      tag         = vnet.tag
      mac_prefix  = var.networks[key].mac_prefix
    }
  }
}

output "subnets" {
  description = "SDN Subnets information"
  value = {
    for key, subnet in proxmox_virtual_environment_sdn_subnet.subnets :
    key => {
      cidr    = subnet.cidr
      vnet    = subnet.vnet
      gateway = subnet.gateway
    }
  }
}