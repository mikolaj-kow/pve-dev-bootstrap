variable "network_cidr_base" {
  description = "Base CIDR for network configuration"
  type        = string
}

variable "bridge_name" {
  description = "Bridge name for SDN zone"
  type        = string
}

variable "mtu" {
  description = "MTU for SDN zone"
  type        = number
}

variable "zone_id" {
  description = "SDN zone ID"
  type        = string
}

variable "networks" {
  description = "Network configuration"
  type = map(object({
    id         = string
    alias      = string
    tag        = number
    mac_prefix = optional(string)
  }))
  default = {
    management = {
      id         = "vnet0030"
      alias      = "Mgmt Net"
      tag        = 30
      mac_prefix = "bc:24:11:aa:30"
    }
    ceph_private = {
      id    = "vnet0031"
      alias = "Ceph Priv"
      tag   = 31
      mac_prefix = "bc:24:11:ce:31"
    }
    ceph_public = {
      id    = "vnet0032"
      alias = "Ceph Pub"
      tag   = 32
      mac_prefix = "bc:24:11:ce:32"
    }
    corosync = {
      id    = "vnet0033"
      alias = "Corosync"
      tag   = 33
      mac_prefix = "bc:24:11:c5:33"
    }
    corosync_backup = {
      id    = "vnet0034"
      alias = "Coro Bkup"
      tag   = 34
      mac_prefix = "bc:24:11:c5:34"
    }
    migration = {
      id    = "vnet0035"
      alias = "Migrate"
      tag   = 35
      mac_prefix = "bc:24:11:ee:35"
    }
    vm_test = {
      id    = "vnet0036"
      alias = "VM Test"
      tag   = 36
      mac_prefix = "bc:24:11:ff:36"
    }
  }
}