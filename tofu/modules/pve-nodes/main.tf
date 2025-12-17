terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.88"
    }
  }
}

resource "proxmox_virtual_environment_vm" "pve_node" {
  count = var.node_count

  name            = "pve-dev-${count.index + 1}"
  description     = "Nested PVE Node ${count.index + 1}"
  stop_on_destroy = true
  node_name       = var.proxmox_target_node
  vm_id           = 10000 + count.index + 1
  boot_order      = ["virtio0", "ide3", "ide0"]

  cpu {
    cores = var.cpu_cores
    type  = "host"
  }
  machine = "q35"
  bios    = "ovmf"
  efi_disk {
    datastore_id = "local-lvm"
    type         = "4m"
  }
  vga {
    type = "virtio"
  }
  memory {
    dedicated = var.node_memory
    floating  = 2048
  }
  scsi_hardware = "virtio-scsi-single"
  serial_device {

  }

  # First disk for install
  disk {
    datastore_id = "local-lvm"
    interface    = "virtio0"
    size         = var.node_storage_size
    file_format  = "raw"
    cache        = "none"
    iothread     = var.enable_iothreads
  }

  # Second disk for Ceph storage
  disk {
    datastore_id = "local-lvm"
    interface    = "virtio1"
    size         = var.ceph_storage_size
    file_format  = "raw"
    cache        = "none"
    iothread     = var.enable_iothreads
  }

  operating_system {
    type = "l26"
  }

  cdrom {
    # create this using scripts/pve-iso-prepare.sh
    file_id = "local:iso/proxmox-ve_9.1-1_pve-dev-${count.index + 1}.iso"
  }

  agent {
    enabled = true
    timeout = var.qemu_agent_timeout
  }

  started = true
  dynamic "network_device" {
    for_each = var.sdn_vnets
    content {
      bridge      = network_device.value.id
      mac_address = network_device.value.mac_prefix != null ? "${network_device.value.mac_prefix}:${format("%02x", count.index + 1)}" : null
    }
  }
}

output "pve_nodes" {
  description = "Information about created PVE nodes"
  value = {
    for i, vm in proxmox_virtual_environment_vm.pve_node :
    vm.name => {
      id              = vm.vm_id
      ip_mgmt         = "${var.network_cidr_base}.30.${10 + i}"
      ip_ceph_priv    = "${var.network_cidr_base}.31.${10 + i}"
      ip_ceph_pub     = "${var.network_cidr_base}.32.${10 + i}"
      ip_corosync     = "${var.network_cidr_base}.33.${10 + i}"
      ip_corosync_bak = "${var.network_cidr_base}.34.${10 + i}"
      ip_migration    = "${var.network_cidr_base}.35.${10 + i}"
      ip_vmtest       = "${var.network_cidr_base}.36.${10 + i}"
    }
  }
}

output "node_count" {
  description = "Number of created nodes"
  value       = var.node_count
}
