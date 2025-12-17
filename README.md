# PVE Development Bootstrap

Automated provisioning of a nested Proxmox VE cluster for development and testing.

## Overview

This project creates a complete, isolated development environment for testing Proxmox VE provisioning systems. It uses nested virtualization to run a full PVE cluster with Ceph storage, segmented networking, and automated configuration.

## Quick Start

### Prerequisites

- OpenTofu installed
- Ansible installed
- SSH private key at `~/.ssh/id_ansible`
- Access to Proxmox host for nested virtualization
- Hardware virtualization support enabled

### Environment Configuration

1. **Configure Environment Variables**
   ```bash
   cd scripts
   cp .env.example .env
   # Edit .env with your configuration
   ```

   Required variables in `.env`:
   - `NODE_COUNT`: Number of nodes (default: 3)
   - `MGMT_CIDR_BASE`: Management network base (e.g., 172.16.30)
   - `LAST_OCTET_START`: Starting IP last octet (e.g., 10)
   - `DOMAIN_NAME`: Domain name for nodes
   - `TARGET_HOST`: Proxmox host IP

2. **Run Complete Setup**
   ```bash
   ./scripts/setup-cluster.sh
   ```

## Setup Process

The setup script executes these steps automatically:

1. **Prerequisites Check** - Validates tools and connectivity
2. **ISO Preparation** - Prepares PVE installation media
3. **Infrastructure Provisioning** - Creates VMs with OpenTofu
4. **Installation Monitoring** - Waits for PVE installation with progress tracking
5. **Inventory Generation** - Creates Ansible inventory
6. **Pre-configuration Snapshots** - Creates VM snapshots
7. **Cluster Configuration** - Applies Ansible configuration
8. **Post-configuration Snapshots** - Creates final snapshots

## Step-by-Step Execution

Run specific steps individually:

```bash
./scripts/setup-cluster.sh <step_name>
```

Available steps:
- `prerequisites` - Check prerequisites
- `iso_preparation` - Prepare PVE ISO
- `infrastructure` - Provision VMs
- `wait_installation` - Monitor PVE installation
- `inventory` - Generate Ansible inventory
- `snapshots_pre` - Create pre-config snapshots
- `configure` - Configure cluster
- `snapshots_post` - Create post-config snapshots
- `wipe` - Clean up generated files

Examples:
```bash
./scripts/setup-cluster.sh                    # Full setup
./scripts/setup-cluster.sh infrastructure     # Start from VM provisioning
./scripts/setup-cluster.sh configure          # Start from cluster config
./scripts/setup-cluster.sh wipe               # Clean up
```

## Architecture

### Network Configuration

- **Management (vmbr30)**: 172.16.30.0/24 - Administrative access
- **Ceph Private (vmbr31)**: 172.16.31.0/24 - Ceph cluster communication
- **Ceph Public (vmbr32)**: 172.16.32.0/24 - Ceph client access
- **Corosync (vmbr33)**: 172.16.33.0/24 - Primary cluster communication
- **Corosync Backup (vmbr34)**: 172.16.34.0/24 - Backup cluster communication
- **Migration (vmbr35)**: 172.16.35.0/24 - VM live migration
- **VM Test (vmbr36)**: 172.16.36.0/24 - Test VM traffic

### Node Specifications

- **3 nodes** with 2GB RAM each
- **16GB storage per node** (8GB OS + 8GB Ceph)
- **5 network interfaces** per node
- **Automated PVE installation** using preseed files

## Access

After setup completes:

- **Web Interface**: https://172.16.30.11:8006 (Node 1)
- **SSH Access**: `ssh -i ~/.ssh/id_ansible root@172.16.30.11`
- **API Access**: Use tokens generated during setup

## Project Structure

```
pve-dev-bootstrap/
├── tofu/                    # OpenTofu infrastructure code
│   ├── main.tf             # Main configuration
│   ├── variables.tf         # Variable definitions
│   └── terraform.tfvars.example # Example variables
├── ansible/                 # Configuration management
│   ├── site.yml            # Main playbook
│   ├── roles/              # Ansible roles
│   └── templates/          # Jinja2 templates
├── scripts/                 # Automation scripts
│   ├── setup-cluster.sh     # Main setup script
│   ├── pve-iso-prepare.sh  # ISO preparation
│   ├── validate-infrastructure.sh # Validation script
│   └── .env.example        # Environment template
├── openspec/               # Specifications and proposals
└── README.md               # This documentation
```

## Environment Variables

### Required Variables

```bash
# Network Configuration
NODE_COUNT=3
MGMT_CIDR_BASE=172.16.30
LAST_OCTET_START=10
DOMAIN_NAME=local

# Target Host
TARGET_HOST=192.168.1.100

# Optional
GATEWAY_IP=172.16.30.1
DNS_SERVER=8.8.8.8
TIMEZONE=UTC
ROOT_PASSWORD=temp123456
ROOT_SSH_KEYS="ssh-ed25519 AAAA..."
```

## Features

### Installation Monitoring

- Real-time progress tracking with color-coded status
- Adaptive check intervals (10s → 30s → 60s)
- ETA calculation based on installation progress
- Comprehensive error classification and diagnostics
- Automatic snapshot creation before/after configuration

### Error Handling

- Intelligent error classification (SSH, API, Services)
- Timeout-based error detection
- Diagnostic collection for failed nodes
- Network connectivity testing

### Snapshots

Automatic VM snapshots created at key points:
- **Pre-configuration**: After PVE installation, before cluster setup
- **Post-configuration**: After complete cluster configuration

## Troubleshooting

### Common Issues

**VMs don't boot**: Check nested virtualization support
```bash
# Intel
cat /sys/module/kvm_intel/parameters/nested
# AMD  
cat /sys/module/kvm_amd/parameters/nested
```

**SSH connection fails**: Verify key and connectivity
```bash
ssh -i ~/.ssh/id_ansible root@172.16.30.11
```

**Installation timeout**: Check logs and diagnostics
```bash
tail -f setup.log
```

### Logs

- Setup log: `setup.log`
- Progress reports: Console output with timestamps
- Error diagnostics: Collected automatically

## Validation

Run comprehensive validation:
```bash
./scripts/validate-infrastructure.sh
```

## Development Workflow

1. **Make Changes**: Modify OpenTofu or Ansible code
2. **Test**: Run `./scripts/setup-cluster.sh`
3. **Validate**: Check cluster functionality
4. **Iterate**: Repeat as needed

For step-by-step debugging, run individual steps:
```bash
./scripts/setup-cluster.sh infrastructure
./scripts/setup-cluster.sh wait_installation
./scripts/setup-cluster.sh configure
```

## Security Considerations

- Development environment is isolated from production
- Uses SSH key-based authentication
- Network segmentation prevents traffic leakage
- Environment file contains sensitive data (excluded from git)

## License

This project is for development and testing purposes only.