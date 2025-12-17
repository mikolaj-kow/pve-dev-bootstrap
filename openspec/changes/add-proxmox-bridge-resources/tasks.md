## 1. Implementation
- [x] 1.1 Remove bridge_ports variable from variables.tf
- [x] 1.2 Remove Linux bridge resources from main.tf
- [x] 1.3 Create proxmox_virtual_environment_sdn_zone_vlan with vmbrtrunk
- [x] 1.4 Create proxmox_virtual_environment_sdn_vnet for each network segment
- [x] 1.5 Create proxmox_virtual_environment_sdn_subnet for IP management
- [x] 1.6 Add proxmox_virtual_environment_sdn_applier resources
- [x] 1.7 Update VM network device references to use SDN VNets
- [x] 1.8 Validate OpenTofu configuration
- [x] 1.9 Test SDN resource creation