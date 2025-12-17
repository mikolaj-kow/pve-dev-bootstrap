<!-- OPENSPEC:START -->
# OpenSpec Instructions

These instructions are for AI assistants working in this project.

Always open `@/openspec/AGENTS.md` when the request:
- Mentions planning or proposals (words like proposal, spec, change, plan)
- Introduces new capabilities, breaking changes, architecture shifts, or big performance/security work
- Sounds ambiguous and you need the authoritative spec before coding

Use `@/openspec/AGENTS.md` to learn:
- How to create and apply change proposals
- Spec format and conventions
- Project structure and guidelines

Keep this managed block so 'openspec update' can refresh the instructions.

<!-- OPENSPEC:END -->


# Validation Tasks and MCP Tool Integration

This section provides comprehensive validation workflows using available MCP tools for infrastructure as code, configuration management, and general development tasks.

## Quick Validation Checklist

Before implementing any changes:
- [ ] **OpenTofu Validation**: Run syntax, format, and plan validation
- [ ] **Ansible Validation**: Validate playbook syntax and inventory
- [ ] **Code Quality**: Run linting and security checks
- [ ] **File Operations**: Use enhanced file system tools
- [ ] **Documentation**: Ensure all changes are documented

## MCP Tool Integration Guide

### Available MCP Servers
- **opentofu**: OpenTofu registry search, provider documentation, resource validation
- **context7**: Generic code syntax validation and documentation lookup
- **ansible-mcp**: Ansible playbook validation, inventory management, execution
- **fast-filesystem**: Enhanced file operations, batch processing, search capabilities

## Validation Scripts

Enhanced validation functionality is implemented in `scripts/validate-infrastructure.sh`. This script provides:
- Prerequisites validation (OpenTofu, Ansible)
- OpenTofu configuration validation with environment-specific checks
- Ansible playbook syntax validation
- Generated files and templates validation
- Documentation completeness checks
- Network connectivity testing
- Security configuration validation
- Comprehensive validation reporting

Usage:
```bash
./scripts/validate-infrastructure.sh [dev|prod]
```

## MCP Validation Workflows

### OpenTofu Validation
```bash
# Basic validation
tofu fmt -check
tofu validate 
tflint

# MCP-enhanced validation
use_mcp_tool server_name="opentofu" tool_name="get-provider-details" arguments='{"namespace": "telmate", "name": "proxmox"}'
use_mcp_tool server_name="context7" tool_name="resolve-library-id" arguments='{"libraryName": "terraform"}'
```

### Ansible Validation
```bash
# Basic syntax check
ansible-playbook --syntax-check infr-secrets.yml

# MCP-enhanced validation
use_mcp_tool server_name="ansible-mcp" tool_name="validate-playbook" arguments='{"playbook_path": "ansible/infr-secrets.yml"}'
use_mcp_tool server_name="ansible-mcp" tool_name="inventory-parse" arguments='{"project_root": ""}'
```

### Enhanced File Operations
```bash
# Fast file operations
use_mcp_tool server_name="fast-filesystem" tool_name="fast_search_files" arguments='{"path": "tofu", "pattern": "resource.*vm_qemu", "content_search": true}'
use_mcp_tool server_name="fast-filesystem" tool_name="fast_edit_block" arguments='{"path": "tofu/main.tf", "old_text": "# Example", "new_text": "# Enhanced", "backup": true}'
```

### Code Documentation and Examples
```bash
# Library documentation lookup
use_mcp_tool server_name="context7" tool_name="get-library-docs" arguments='{"context7CompatibleLibraryID": "/ansible/ansible", "mode": "code"}'

# Code example search
use_mcp_tool server_name="web-search-prime" tool_name="webSearchPrime" arguments='{"search_query": "proxmox tofu examples"}'
```

## Git Hooks

For automated validation, install git hooks:
```bash
# Pre-commit hook
#!/bin/bash
./scripts/validate-infrastructure.sh
```

## Security and Best Practices

### Secret Management
```bash
# Check for plaintext secrets
use_mcp_tool server_name="fast-filesystem" tool_name="fast_search_files" arguments='{"path": "tofu", "pattern": "password|secret|token", "content_search": true, "case_sensitive": false}'
```

### Common Issues

**OpenTofu**: Use `tofu fmt` for formatting, check provider versions for errors
**Ansible**: Use `ansible-playbook --syntax-check`, validate inventory format
**MCP Tools**: Check server configuration, validate parameter formats

This validation framework ensures infrastructure reliability through MCP tool integration and comprehensive workflows.