# Add Environment Configuration Support with OpenBao Preparation

## Problem
The proxmox-auto-install.sh script currently relies on tofu output for configuration variables, which fails when terraform is uninitialized. Additionally, sensitive values like passwords and SSH keys are hardcoded or stored in tofu tfvars, which is not ideal for security.

## Solution
Add support for loading configuration from dotenv files with preparation for future OpenBao vault integration. This separates sensitive configuration from infrastructure code while maintaining backward compatibility.

## Changes Required

### 1. New Configuration Files

#### A. Create `.env.example` (scripts/.env.example)
Sample configuration file with all required variables for answer file generation.

#### B. Update `.gitignore`
Add `.env` and OpenBau-related files to prevent committing sensitive configuration.

### 2. Script Modifications

#### A. Add Runtime Options
- `CONFIG_SOURCE`: Choose between 'env' (dotenv) or 'openbao' (future)
- `ENV_FILE`: Path to .env file (default: scripts/.env)

#### B. Create `load_config()` Function
Handle both dotenv and OpenBao configuration sources with proper error handling.

#### C. Modify `generate_answer_file()` Function
Replace tofu output parsing with environment variable loading and validation.

#### D. Update Usage Documentation
Document new configuration options and usage patterns.

### 3. Security Improvements

#### A. Variable Validation
Validate all required variables are present before proceeding with operations.

#### B. File Permissions
Set appropriate permissions on sensitive configuration files.

#### C. OpenBao Preparation
Structure code for future vault integration without implementing full functionality.

## Implementation Details

### Configuration Variables Required
- `GATEWAY_IP`: Network gateway for Proxmox nodes
- `DNS_SERVER`: Primary DNS server (single value)
- `DOMAIN_NAME`: Domain for Proxmox cluster
- `ROOT_PASSWORD`: Root password for Proxmox installation
- `ROOT_SSH_KEYS`: SSH public key for root access (single key)

### File Structure
```
scripts/
├── .env.example     # Sample configuration
├── .env            # Actual configuration (gitignored)
└── proxmox-auto-install.sh  # Updated script
```

### Usage Examples
```bash
# Using dotenv file (default)
CONFIG_SOURCE=env TARGET_HOST=192.168.30.200 ./scripts/proxmox-auto-install.sh

# Using custom env file
CONFIG_SOURCE=env ENV_FILE=/custom/path/.env ./scripts/proxmox-auto-install.sh

# Future OpenBao usage
CONFIG_SOURCE=openbao TARGET_HOST=192.168.30.200 ./scripts/proxmox-auto-install.sh
```

## Benefits

1. **Security**: Sensitive values separated from code repository
2. **Flexibility**: Support for multiple configuration sources
3. **Future-Proof**: Ready for OpenBau vault integration
4. **Validation**: Proper error handling for missing configuration
5. **Backward Compatibility**: Existing functionality preserved

## Testing

1. Verify dotenv loading with valid .env file
2. Test error handling with missing .env file
3. Validate variable parsing and answer file generation
4. Confirm OpenBao placeholder functionality
5. Test with various configuration combinations

## Future OpenBao Integration

The structure will support fetching secrets from OpenBau vault using paths like:
- `secret/pve-config/network` (gateway_ip, dns_server)
- `secret/pve-config/auth` (root_password, root_ssh_keys)

This change provides immediate dotenv functionality while establishing the foundation for secure vault-based configuration management.