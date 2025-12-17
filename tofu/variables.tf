
# Additional VM configuration options
variable "cpu_cores" {
  description = "Number of CPU cores per VM"
  type        = number
  default     = 2
}

variable "enable_iothreads" {
  description = "Enable I/O threads for disks"
  type        = bool
  default     = true
}

variable "qemu_agent_timeout" {
  description = "QEMU agent timeout"
  type        = string
  default     = "15m"
}

# Variables for PVE cluster configuration
variable "proxmox_api_url" {
  description = "Proxmox API URL"
  type        = string
  default     = "https://localhost:8006/api2/json"
}

variable "proxmox_username" {
  description = "Proxmox username"
  type        = string
  default     = "root@pam"
}

variable "proxmox_password" {
  description = "Proxmox password"
  type        = string
  sensitive   = true
}

variable "proxmox_tls_insecure" {
  description = "Skip TLS verification for Proxmox API"
  type        = bool
  default     = true
}

variable "proxmox_target_node" {
  description = "Proxmox target node"
  type        = string
  default     = ""
}

variable "node_count" {
  description = "Number of PVE nodes to create"
  type        = number
  default     = 3
}

variable "node_memory" {
  description = "Memory per node in MB"
  type        = number
  default     = 2048
}

variable "node_storage_size" {
  description = "Storage size per node in GB"
  type        = number
  default     = 16
}

variable "ceph_storage_size" {
  description = "Ceph storage size per node in GB"
  type        = number
  default     = 8
}

variable "network_cidr_base" {
  description = "Base CIDR for network configuration"
  type        = string
  default     = "172.16"
}

variable "sdn_bridge_name" {
  description = "SDN bridge name"
  type        = string
  default     = "vmbr0"
}

variable "sdn_zone_id" {
  description = "SDN zone name"
  type        = string
  default     = "zone"
}

variable "sdn_mtu" {
  description = "SDN MTU"
  type        = number
  default     = 1500
}