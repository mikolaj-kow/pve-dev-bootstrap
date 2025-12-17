# Project Context

## Purpose
Automated provisioning of a 3-node nested Proxmox VE cluster for development and testing of main provisioning systems. This project provides a complete, isolated development environment that mirrors production PVE setups while maintaining safe testing boundaries.

## Tech Stack
- **Infrastructure as Code**: OpenTofu with bpg/proxmox provider
- **Configuration Management**: Ansible for post-install configuration
- **Operating System**: Proxmox VE with automated installation
- **Virtualization**: Nested virtualization for development environment
- **Storage**: Ceph cluster integration
- **Networking**: Multi-bridge network architecture

## Project Conventions

### Code Style
- Use HCL for OpenTofu configuration with consistent formatting
- YAML for Ansible playbooks and inventory
- TOML for Proxmox automated installation answer files
- Markdown for documentation with clear section headers

### Architecture Patterns
- Infrastructure as Code approach with declarative configuration
- Automated installation using preseed/answer files
- Token-based authentication for API access
- Network segmentation by traffic type
- Modular design with clear separation of concerns

### Testing Strategy
- Validate OpenTofu configuration before apply
- Test automated installation process
- Verify network connectivity between nodes
- Validate Ceph cluster functionality
- Test Ansible playbook execution

### Git Workflow
- Feature branches for new capabilities
- Main branch reflects stable, working state
- Use conventional commit messages
- Validate infrastructure before commits

## Domain Context

### Proxmox VE Environment
- Nested virtualization requires hardware support
- Each node runs full PVE stack
- Cluster communication via Corosync
- Storage management through Ceph
- Web interface and API access

### Network Architecture
- Management network for administrative access
- Separate networks for Ceph private/public traffic
- Dedicated Corosync networks for cluster communication
- Migration network for VM live migration
- Test network for VM traffic isolation

### Development Use Cases
- Testing provisioning playbooks
- Developing automation scripts
- Validating cluster configurations
- Performance testing in isolated environment
- Training and demonstration

## Important Constraints

### Resource Constraints
- Each node limited to 2GB RAM for development efficiency
- Storage limited to 16GB total per node (8GB OS + 8GB Ceph)
- Network interfaces limited to 5 per node

### Security Constraints
- Development environment must be isolated from production
- Use token-based authentication instead of passwords
- Network segmentation prevents traffic leakage
- All management traffic through dedicated network

### Technical Constraints
- Requires nested virtualization support
- Dependent on bpg/proxmox provider capabilities
- Must work with Proxmox automated installation format
- Ansible compatibility with PVE API

## External Dependencies

### Infrastructure Dependencies
- OpenTofu binary
- bpg/proxmox provider
- Proxmox VE ISO images
- Hardware virtualization support

### Configuration Dependencies
- Ansible core
- Proxmoxer Python library
- HTTP server for answer file distribution
- DHCP server for network configuration

### Documentation Dependencies
- Proxmox VE documentation
- OpenTofu provider documentation
- Ansible collection documentation