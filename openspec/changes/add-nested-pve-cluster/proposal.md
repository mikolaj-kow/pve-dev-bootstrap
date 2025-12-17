# Change: Add Nested PVE Cluster Infrastructure

## Why
Create a complete, automated development environment for testing Proxmox VE provisioning systems. This enables safe testing of automation scripts, cluster configurations, and deployment procedures without impacting production infrastructure.

## What Changes
- Add OpenTofu configuration for 3-node nested PVE cluster
- Implement automated PVE installation using preseed/answer files
- Create network bridge infrastructure with 6 segmented networks
- Add Ceph cluster configuration with dedicated storage
- Implement Ansible inventory generation and post-install configuration
- Add token-based authentication setup

## Impact
- **New capabilities**: Complete nested virtualization environment
- **Affected specs**: infrastructure-provisioning, network-config, storage-config
- **Affected code**: tofu/, ansible/, scripts/
- **Resource requirements**: 6GB RAM, 48GB storage total for cluster
- **Network requirements**: 7 distinct network segments (6 bridges + management)