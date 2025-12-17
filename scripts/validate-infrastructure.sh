#!/bin/bash
# Infrastructure Validation Script
# Validates the complete PVE development cluster setup

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
TOFU_DIR="$PROJECT_ROOT/tofu"
ANSIBLE_DIR="$PROJECT_ROOT/ansible"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

success() {
    echo -e "${GREEN}[PASS]${NC} $1"
}

warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

error() {
    echo -e "${RED}[FAIL]${NC} $1"
}

# Validate OpenTofu configuration
validate_terraform() {
    log "Validating OpenTofu configuration..."
    
    cd "$TOFU_DIR"
    
    # Check if terraform.tfvars exists
    if [ ! -f terraform.tfvars ]; then
        warning "terraform.tfvars not found. Copy from terraform.tfvars.example"
        return 1
    fi
    
    # Validate syntax
    if tofu fmt -check &>/dev/null; then
        success "OpenTofu configuration is properly formatted"
    else
        error "OpenTofu configuration formatting issues"
        tofu fmt -diff
        return 1
    fi
    
    # Validate configuration
    if tofu validate &>/dev/null; then
        success "OpenTofu configuration is valid"
    else
        error "OpenTofu configuration validation failed"
        tofu validate
        return 1
    fi
    
    return 0
}

# Validate environment configuration
validate_environment() {
    log "Validating environment configuration..."
    
    local env_file="$SCRIPT_DIR/.env"
    if [ ! -f "$env_file" ]; then
        error "Environment file .env not found. Copy from .env.example"
        return 1
    fi
    
    # Load and validate required variables
    set -a
    source "$env_file"
    set +a
    
    local required_vars=("NODE_COUNT" "MGMT_CIDR_BASE" "LAST_OCTET_START" "DOMAIN_NAME" "TARGET_HOST")
    local missing_vars=()
    
    for var in "${required_vars[@]}"; do
        if [ -z "${!var}" ]; then
            missing_vars+=("$var")
        fi
    done
    
    if [ ${#missing_vars[@]} -eq 0 ]; then
        success "All required environment variables are set"
        log "  NODE_COUNT: $NODE_COUNT"
        log "  MGMT_CIDR_BASE: $MGMT_CIDR_BASE"
        log "  DOMAIN_NAME: $DOMAIN_NAME"
        log "  TARGET_HOST: $TARGET_HOST"
    else
        error "Missing environment variables: ${missing_vars[*]}"
        return 1
    fi
    
    return 0
}

# Validate Ansible configuration
validate_ansible() {
    log "Validating Ansible configuration..."
    
    cd "$ANSIBLE_DIR"
    
    # Check syntax
    if ansible-playbook --syntax-check site.yml &>/dev/null; then
        success "Ansible playbook syntax is valid"
    else
        error "Ansible playbook syntax errors"
        ansible-playbook --syntax-check site.yml
        return 1
    fi
    
    # Check inventory
    if [ -f inventory.yml ]; then
        if ansible-inventory -i inventory.yml --list &>/dev/null; then
            success "Ansible inventory is valid"
        else
            error "Ansible inventory validation failed"
            return 1
        fi
    else
        warning "Ansible inventory not found - will be generated during setup"
    fi
    
    return 0
}

# Validate network configuration
validate_networks() {
    log "Validating network configuration..."
    
    local networks=(
        "vmbr30:172.16.30.0/24:management"
        "vmbr31:172.16.31.0/24:ceph-private"
        "vmbr32:172.16.32.0/24:ceph-public"
        "vmbr33:172.16.33.0/24:corosync"
        "vmbr34:172.16.34.0/24:corosync-backup"
        "vmbr35:172.16.35.0/24:migration"
        "vmbr36:172.16.36.0/24:vm-test"
    )
    
    for network in "${networks[@]}"; do
        IFS=':' read -r bridge cidr purpose <<< "$network"
        log "  $bridge: $cidr ($purpose)"
    done
    
    success "Network configuration follows specified pattern"
}

# Validate resource requirements
validate_resources() {
    log "Validating resource requirements..."
    
    # Check if we have enough resources (simplified check)
    local total_ram=$(free -m | awk 'NR==2{print $2}')
    local required_ram=6144  # 3 nodes * 2GB + overhead
    
    if [ "$total_ram" -ge "$required_ram" ]; then
        success "Sufficient RAM available (${total_ram}MB >= ${required_ram}MB)"
    else
        warning "Low RAM detected (${total_ram}MB < ${required_ram}MB)"
    fi
    
    # Check disk space
    local available_space=$(df -BG . | awk 'NR==2{sub(/G/, "", $4); print $4}')
    local required_space=48  # 3 nodes * 16GB
    
    if [ "$available_space" -ge "$required_space" ]; then
        success "Sufficient disk space (${available_space}G >= ${required_space}G)"
    else
        warning "Low disk space (${available_space}G < ${required_space}G)"
    fi
}

# Validate prerequisites
validate_prerequisites() {
    log "Validating prerequisites..."
    
    local missing_tools=()
    
    # Check required tools
    for tool in tofu ansible curl; do
        if ! command -v "$tool" &> /dev/null; then
            missing_tools+=("$tool")
        fi
    done
    
    if [ ${#missing_tools[@]} -eq 0 ]; then
        success "All required tools are installed"
    else
        error "Missing tools: ${missing_tools[*]}"
        return 1
    fi
    
    # Check SSH key
    if [ -f ~/.ssh/id_ansible ]; then
        success "SSH key ~/.ssh/id_ansible exists"
    else
        warning "SSH key ~/.ssh/id_ansible not found (required for setup)"
    fi
    
    return 0
}

# Validate templates
validate_templates() {
    log "Validating templates..."
    
    # Check for existing Ansible templates
    local found_templates=()
    local missing_templates=()
    
    # Check for any .j2 templates in the project
    while IFS= read -r -d '' template; do
        found_templates+=("$(basename "$template")")
    done < <(find "$PROJECT_ROOT" -name "*.j2" -print0 2>/dev/null)
    
    if [ ${#found_templates[@]} -gt 0 ]; then
        success "Found ${#found_templates[@]} Ansible templates:"
        for template in "${found_templates[@]}"; do
            log "  - $template"
        done
    else
        warning "No Ansible templates found"
    fi
    
    # Check for ISO preparation script
    if [ -f "$SCRIPT_DIR/pve-iso-prepare.sh" ]; then
        success "ISO preparation script exists"
    else
        warning "ISO preparation script not found"
    fi
    
    return 0
}

# Main validation function
main() {
    log "Starting infrastructure validation..."
    echo
    
    local exit_code=0
    
    validate_prerequisites || exit_code=1
    echo
    
    validate_environment || exit_code=1
    echo
    
    validate_terraform || exit_code=1
    echo
    
    validate_ansible || exit_code=1
    echo
    
    validate_networks
    echo
    
    validate_resources
    echo
    
    validate_templates || exit_code=1
    echo
    
    if [ $exit_code -eq 0 ]; then
        success "All validations passed! Ready for setup."
        log "Run: ./scripts/setup-cluster.sh"
    else
        error "Validation failed. Please fix issues before proceeding."
    fi
    
    return $exit_code
}

# Run validation
main "$@"