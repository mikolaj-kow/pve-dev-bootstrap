# Change: Add Proxmox SDN Resources

## Why
The current configuration hardcodes bridge names (vmbr30-34) in VM network interfaces without defining the actual network resources in the infrastructure. This creates a dependency on manually created bridges and prevents automated, reproducible deployments. Using SDN provides better network isolation, management, and scalability.

## What Changes
- Replace Linux bridge resources with Proxmox SDN architecture
- Add `proxmox_virtual_environment_sdn_zone_vlan` with "vmbrtrunk" bridge
- Create `proxmox_virtual_environment_sdn_vnet` for each network segment
- Add `proxmox_virtual_environment_sdn_subnet` for IP management
- Include `proxmox_virtual_environment_sdn_applier` to trigger SDN configuration
- Remove old bridge code and variables
- Update VM network device references to use SDN VNets

## Impact
- Affected specs: infrastructure
- Affected code: tofu/main.tf, tofu/variables.tf
- **BREAKING**: Requires SDN setup before VM deployment
- **BREAKING**: Changes network interface configuration approach