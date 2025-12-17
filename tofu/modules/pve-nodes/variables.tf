variable "node_count" {
  description = "Number of PVE nodes to create"
  type        = number
}

variable "proxmox_target_node" {
  description = "Proxmox target node"
  type        = string
}

variable "cpu_cores" {
  description = "Number of CPU cores per VM"
  type        = number
}

variable "node_memory" {
  description = "Memory per node in MB"
  type        = number
}

variable "node_storage_size" {
  description = "Storage size per node in GB"
  type        = number
}

variable "ceph_storage_size" {
  description = "Ceph storage size per node in GB"
  type        = number
}

variable "enable_iothreads" {
  description = "Enable I/O threads for disks"
  type        = bool
}

variable "qemu_agent_timeout" {
  description = "QEMU agent timeout"
  type        = string
}

variable "network_cidr_base" {
  description = "Base CIDR for network configuration"
  type        = string
}

variable "sdn_vnets" {
  description = "SDN virtual networks from SDN module"
  type = map(object({
    id         = string
    alias      = string
    tag        = number
    mac_prefix = optional(string)
  }))
}
