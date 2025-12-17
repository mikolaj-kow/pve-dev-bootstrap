## ADDED Requirements
### Requirement: Proxmox SDN Zone Definition
The system SHALL define a VLAN SDN zone using proxmox_virtual_environment_sdn_zone_vlan with vmbrtrunk bridge for network segmentation.

#### Scenario: SDN zone creation
- **WHEN** OpenTofu configuration is applied
- **THEN** VLAN SDN zone is created with vmbrtrunk bridge
- **AND** Zone is configured for all Proxmox nodes
- **AND** MTU is set to 1500 for optimal performance

### Requirement: SDN VNet Creation
The system SHALL create SDN VNets for each network segment using proxmox_virtual_environment_sdn_vnet.

#### Scenario: Management VNet creation
- **WHEN** SDN configuration is applied
- **THEN** Management VNet is created with VLAN tag 30
- **AND** VNet is associated with SDN zone

#### Scenario: Ceph network VNets
- **WHEN** SDN configuration is applied
- **THEN** Ceph private VNet is created with VLAN tag 31
- **AND** Ceph public VNet is created with VLAN tag 32
- **AND** Both VNets are associated with SDN zone

#### Scenario: Corosync network VNets
- **WHEN** SDN configuration is applied
- **THEN** Primary Corosync VNet is created with VLAN tag 33
- **AND** Backup Corosync VNet is created with VLAN tag 34
- **AND** Both VNets are associated with SDN zone

#### Scenario: Additional network VNets
- **WHEN** SDN configuration is applied
- **THEN** Migration VNet is created with VLAN tag 35
- **AND** VM test VNet is created with VLAN tag 36
- **AND** Both VNets are associated with SDN zone

### Requirement: SDN Subnet Configuration
The system SHALL create SDN subnets for IP address management using proxmox_virtual_environment_sdn_subnet.

#### Scenario: Management subnet
- **WHEN** SDN configuration is applied
- **THEN** Management subnet is created with 172.16.30.0/24 CIDR
- **AND** Gateway is set to 172.16.30.1
- **AND** Subnet is associated with management VNet

#### Scenario: Ceph private subnet
- **WHEN** SDN configuration is applied
- **THEN** Ceph private subnet is created with 172.16.31.0/24 CIDR
- **AND** Gateway is set to 172.16.31.1
- **AND** Subnet is associated with Ceph private VNet

#### Scenario: Ceph public subnet
- **WHEN** SDN configuration is applied
- **THEN** Ceph public subnet is created with 172.16.32.0/24 CIDR
- **AND** Gateway is set to 172.16.32.1
- **AND** Subnet is associated with Ceph public VNet

#### Scenario: Corosync subnets
- **WHEN** SDN configuration is applied
- **THEN** Primary Corosync subnet is created with 172.16.33.0/24 CIDR
- **AND** Backup Corosync subnet is created with 172.16.34.0/24 CIDR
- **AND** Both subnets have appropriate gateways and VNets

### Requirement: SDN Configuration Application
The system SHALL trigger SDN configuration application using proxmox_virtual_environment_sdn_applier.

#### Scenario: SDN apply trigger
- **WHEN** All SDN resources are defined
- **THEN** SDN applier is triggered to apply configuration changes
- **AND** Applier runs after all zone, VNet, and subnet creation
- **AND** Finalizer applier ensures configuration is committed

### Requirement: VM Network Interface Integration
The system SHALL reference SDN VNets in VM network device configurations.

#### Scenario: VM network device configuration
- **WHEN** VM network devices are created
- **THEN** Each network device references corresponding SDN VNet
- **AND** VLAN IDs are properly assigned to match VNet tags
- **AND** Bridge references are removed in favor of SDN VNets