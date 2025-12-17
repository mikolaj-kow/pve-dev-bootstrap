#!/bin/bash

set -euo pipefail
echo "DEBUG: Script starting, NODE_COUNT=${NODE_COUNT:-unset}"

# Configuration
ISO_URL="https://enterprise.proxmox.com/iso/proxmox-ve_9.1-1.iso"
EXPECTED_CHECKSUM="6d8f5afc78c0c66812d7272cde7c8b98be7eb54401ceb045400db05eb5ae6d22"
ISO_PATH="/var/lib/vz/template/iso/proxmox-ve_9.1-1.iso"
ANSWER_FILE_DIR="/tmp"
SSH_USER="root"
SSH_TIMEOUT=10

# These will be loaded from environment file
# TARGET_HOST, MGMT_CIDR_BASE, LAST_OCTET_START, TIMEZONE, WEBHOOK_URL

# Configuration source
CONFIG_SOURCE="${CONFIG_SOURCE:-env}"
ENV_FILE="${ENV_FILE:-$(dirname "${BASH_SOURCE[0]}")/.env}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"
}

warn() {
    echo -e "${YELLOW}[$(date +'%Y-%m-%d %H:%M:%S')] WARNING: $1${NC}"
}

error() {
    echo -e "${RED}[$(date +'%Y-%m-%d %H:%M:%S')] ERROR: $1${NC}"
    exit 1
}

# Load configuration from specified source
load_config() {
    log "Source configuration from : $CONFIG_SOURCE"
    case "$CONFIG_SOURCE" in
        "env")
            if [[ ! -f "$ENV_FILE" ]]; then
                error "Environment file not found: $ENV_FILE. Create it from .env.example or use CONFIG_SOURCE=openbao"
            fi
            log "Loading configuration from: $ENV_FILE"
            # Save original environment variables (if set)
            orig_mgmt_cidr_base="${MGMT_CIDR_BASE:-}"
            orig_last_octet_start="${LAST_OCTET_START:-}"
            orig_target_host="${TARGET_HOST:-}"
            orig_node_count="${NODE_COUNT:-}"
            orig_timezone="${TIMEZONE:-}"
            orig_webhook_url="${WEBHOOK_URL:-}"
            orig_netdev_filter="${NETDEV_FILTER:-}"

            # Set defaults first
            MGMT_CIDR_BASE="172.16.30"
            LAST_OCTET_START="10"
            TARGET_HOST="192.168.30.200"
            NODE_COUNT="3"
            TIMEZONE="UTC"
            WEBHOOK_URL="http://10.0.0.1:8000/webhook"
            NETDEV_FILTER="*112233445566"
            
            # Load .env file (may override defaults)
            # set -a  # Temporarily disabled for debugging
            source "$ENV_FILE"
            # set +a  # Temporarily disabled for debugging
            log "Loaded OK configuration from: $ENV_FILE"
            # Original environment variables override .env file values (only if originally set)
            [[ -n "$orig_mgmt_cidr_base" ]] && MGMT_CIDR_BASE="$orig_mgmt_cidr_base"
            [[ -n "$orig_last_octet_start" ]] && LAST_OCTET_START="$orig_last_octet_start"
            [[ -n "$orig_target_host" ]] && TARGET_HOST="$orig_target_host"
            [[ -n "$orig_node_count" ]] && NODE_COUNT="$orig_node_count"
            [[ -n "$orig_timezone" ]] && TIMEZONE="$orig_timezone"
            [[ -n "$orig_webhook_url" ]] && WEBHOOK_URL="$orig_webhook_url"
            [[ -n "$orig_netdev_filter" ]] && NETDEV_FILTER="$orig_netdev_filter"
            ;;
        "openbao")
            # Future OpenBao integration placeholder
            error "OpenBao integration not yet implemented. Use CONFIG_SOURCE=env"
            ;;
        *)
            error "Invalid CONFIG_SOURCE: '$CONFIG_SOURCE'. Use 'env' or 'openbao'"
            ;;
    esac
    log "Esac"
}

# Validate required configuration variables
validate_config() {
    local required_vars=(
        "GATEWAY_IP"
        "DNS_SERVER" 
        "DOMAIN_NAME"
        "ROOT_PASSWORD"
        "ROOT_SSH_KEYS"
        "TARGET_HOST"
        "MGMT_CIDR_BASE"
        "LAST_OCTET_START"
        "TIMEZONE"
        "WEBHOOK_URL"
        "NODE_COUNT"
    )
    log "Configuration validation starting"

    for var in "${required_vars[@]}"; do
        if [[ -z "${!var}" ]]; then
            error "Required variable $var not set in configuration source"
        fi
    done
    
    log "Configuration validation passed"
}

# Get target hosts from configuration
get_target_hosts() {
    local node_count="${NODE_COUNT:-3}"
    local hosts=()
    
    for ((i=0; i<node_count; i++)); do
        local last_octet=$((LAST_OCTET_START + i))
        hosts+=("${MGMT_CIDR_BASE}.${last_octet}")
    done
    
    printf '%s\n' "${hosts[@]}"
}

# Check if proxmox-auto-install-assistant is installed on target host
check_install_assistant() {
    local host=$1
    log "Checking proxmox-auto-install-assistant on $host..."
    
    # First test connectivity
    if ! ssh -o ConnectTimeout=5 -o StrictHostKeyChecking=no "$SSH_USER@$host" "echo 'connectivity_test'" >/dev/null 2>&1; then
        error "Cannot connect to $host within 5 seconds. Host may be unreachable or SSH service not running."
    fi
    
    if ssh -o ConnectTimeout=$SSH_TIMEOUT -o StrictHostKeyChecking=no "$SSH_USER@$host" \
        "command -v proxmox-auto-install-assistant >/dev/null 2>&1"; then
        log "proxmox-auto-install-assistant is already installed on $host"
        return 0
    else
        warn "proxmox-auto-install-assistant not found on $host, installing..."
        ssh -o ConnectTimeout=$SSH_TIMEOUT -o StrictHostKeyChecking=no "$SSH_USER@$host" \
            "apt update && apt install -y proxmox-auto-install-assistant" || {
            error "Failed to install proxmox-auto-install-assistant on $host"
        }
        log "Successfully installed proxmox-auto-install-assistant on $host"
        return 0
    fi
}

# Download ISO on target host if not exists
download_iso() {
    local host=$1
    log "Checking ISO on $host..."
    
    # Check if ISO exists and has correct checksum
    if ssh -o ConnectTimeout=$SSH_TIMEOUT -o StrictHostKeyChecking=no "$SSH_USER@$host" \
        "test -f '$ISO_PATH'"; then
        
        log "ISO exists on $host, verifying checksum..."
        current_checksum=$(ssh -o ConnectTimeout=$SSH_TIMEOUT -o StrictHostKeyChecking=no "$SSH_USER@$host" \
            "sha256sum '$ISO_PATH' | cut -d' ' -f1")
        
        if [ "$current_checksum" = "$EXPECTED_CHECKSUM" ]; then
            log "ISO checksum verified on $host"
            return 0
        else
            warn "ISO checksum mismatch on $host, re-downloading..."
            ssh -o ConnectTimeout=$SSH_TIMEOUT -o StrictHostKeyChecking=no "$SSH_USER@$host" \
                "rm -f '$ISO_PATH'" || error "Failed to remove invalid ISO on $host"
        fi
    fi
    
    # Download ISO
    log "Downloading ISO on $host..."
    ssh -o ConnectTimeout=$SSH_TIMEOUT -o StrictHostKeyChecking=no "$SSH_USER@$host" \
        "mkdir -p '$(dirname "$ISO_PATH")' && \
        wget --timeout=60 -O '$ISO_PATH' '$ISO_URL'" || {
        error "Failed to download ISO on $host"
    }
    
    # Verify checksum
    log "Verifying ISO checksum on $host..."
    current_checksum=$(ssh -o ConnectTimeout=$SSH_TIMEOUT -o StrictHostKeyChecking=no "$SSH_USER@$host" \
        "sha256sum '$ISO_PATH' | cut -d' ' -f1")
    
    if [ "$current_checksum" = "$EXPECTED_CHECKSUM" ]; then
        log "ISO download and verification successful on $host"
    else
        error "ISO checksum verification failed on $host. Expected: $EXPECTED_CHECKSUM, Got: $current_checksum"
    fi
}

# Create post-install script
create_post_install_script() {
    local host=$1
    local post_install_file="$ANSWER_FILE_DIR/post-install.sh"
    
    log "Creating post-install script on $host..."
    
    # Create post-install script content
    cat > "/tmp/post-install.sh" << 'EOF'
#!/bin/sh


sed -i 's/vmbr0/vmbr30/' /etc/network/interfaces
systemctl restart networking.service 
# ifreload -a

apt install qemu-guest-agent -y > /tmp/post-install.log 2>&1
systemctl enable --now qemu-guest-agent
# systemctl start qemu-guest-agent

EOF
    
    # Copy post-install script to target host
    scp -o ConnectTimeout=10 -o StrictHostKeyChecking=no \
        "/tmp/post-install.sh" "$SSH_USER@$host:$post_install_file" || {
        error "Failed to copy post-install script to $host"
    }
    
    # Make it executable
    ssh -o ConnectTimeout=$SSH_TIMEOUT -o StrictHostKeyChecking=no "$SSH_USER@$host" \
        "chmod +x '$post_install_file'" || {
        error "Failed to make post-install script executable on $host"
    }
    
    log "Post-install script created and copied to $host:$post_install_file"
}

# Generate answer file for specific node
generate_answer_file() {
    local host=$1
    local node_index=$2
    local node_ip=$3
    local answer_file="$ANSWER_FILE_DIR/answer-${node_index}.toml"
    
    log "Generating answer file for node $node_index on $host..."
    
    # Load and validate configuration
    load_config
    validate_config
    
    # Use loaded configuration variables
    gateway_ip="$GATEWAY_IP"
    dns_server="$DNS_SERVER"
    domain_name="$DOMAIN_NAME"
    root_password="$ROOT_PASSWORD"
    root_ssh="$ROOT_SSH_KEYS"
    timezone="$TIMEZONE"
    webhook_url="$WEBHOOK_URL"
    netdev_filter="$NETDEV_FILTER"

    # Generate answer file content
    cat > "/tmp/answer-${node_index}.toml" << EOF
# Proxmox VE Automated Installation Answer File
# Generated for node $node_index

[global]
keyboard = "en-us"
country = "us"
fqdn = "pve-dev-${node_index}.${domain_name}"
mailto = "admin@pve-dev-${node_index}.${domain_name}"
timezone = "$timezone"
root-password = "$root_password"
root-ssh-keys = ["$root_ssh"]

[network]
source = "from-answer"
cidr = "${node_ip}/24"
dns = "$dns_server"
gateway = "$gateway_ip"
filter.ID_NET_NAME_MAC = "enx${netdev_filter//:/}aa300${node_index}"

[network.interface-name-pinning]
enabled = true

[network.interface-name-pinning.mapping]
"$netdev_filter:aa:30:0${node_index}" = "mgmt"
"$netdev_filter:ce:32:0${node_index}" = "cephpub"
"$netdev_filter:ce:31:0${node_index}" = "cephprv"
"$netdev_filter:c5:33:0${node_index}" = "csync"
"$netdev_filter:c5:34:0${node_index}" = "csyncsec"
"$netdev_filter:ee:35:0${node_index}" = "migr"
"$netdev_filter:ff:36:0${node_index}" = "vm"

[disk-setup]
filesystem = "ext4"
disk-list = ["vda"]
lvm.swapsize = 0
lvm.maxvz = 0

[first-boot]
source = "from-iso"
ordering = "fully-up"
# ordering = "network-online"


#  [post-installation-webhook]
#  url = "$webhook_url"
#  cert-fingerprint = ""
EOF
    
    # Copy answer file to target host
    scp -o ConnectTimeout=10 -o StrictHostKeyChecking=no \
        "/tmp/answer-${node_index}.toml" "$SSH_USER@$host:$answer_file" || {
        error "Failed to copy answer file to $host"
    }
    
    log "Answer file generated and copied to $host:$answer_file"
}

# Execute proxmox-auto-install-assistant on target host
execute_auto_install() {
    local host=$1
    local node_index=$2
    local answer_file="$ANSWER_FILE_DIR/answer-${node_index}.toml"
    local post_install_file="$ANSWER_FILE_DIR/post-install.sh"
    local output_file="/tmp/auto-install-${node_index}.log"
    local iso_dir=$(dirname "$ISO_PATH")
    local iso_base=$(basename "$ISO_PATH" .iso)
    local iso_output_file="${iso_dir}/${iso_base}_pve-dev-${node_index}.iso"
    
    log "Executing proxmox-auto-install-assistant on $host for node $node_index..."
    
    ssh -o ConnectTimeout=$SSH_TIMEOUT -o StrictHostKeyChecking=no "$SSH_USER@$host" \
        "proxmox-auto-install-assistant prepare-iso '$ISO_PATH' \
        --fetch-from iso \
        --answer-file '$answer_file' \
        --on-first-boot '$post_install_file' \
        --output '$iso_output_file' > '$output_file' 2>&1" || {
        error "Failed to execute proxmox-auto-install-assistant on $host"
    }
    
    log "Auto-install assistant completed successfully on $host. Output saved to $output_file"
    
    # Show output summary
    ssh -o ConnectTimeout=$SSH_TIMEOUT -o StrictHostKeyChecking=no "$SSH_USER@$host" \
        "tail -20 '$output_file'"
}

# Main execution
main() {
    log "Starting Proxmox auto-install preparation..."
    # log "DEBUG: Initial NODE_COUNT=${NODE_COUNT:-unset}"
    
    # Load configuration first
    load_config
    validate_config
    
    # Check dependencies
    command -v jq >/dev/null 2>&1 || error "jq is required but not installed"
    command -v ssh >/dev/null 2>&1 || error "ssh is required but not installed"
    command -v scp >/dev/null 2>&1 || error "scp is required but not installed"
            
    # Check/install proxmox-auto-install-assistant on TARGET_HOST
    check_install_assistant "$TARGET_HOST"
    
    # Download/verify ISO on TARGET_HOST
    download_iso "$TARGET_HOST"


    # Get target hosts from configuration
    log "Getting target hosts from configuration..."
    mapfile -t hosts < <(get_target_hosts)
    if [ ${#hosts[@]} -eq 0 ]; then
        error "No target hosts found. Check configuration variables."
    fi
    
    log "Found ${#hosts[@]} target hosts: ${hosts[*]}"
    log "Using TARGET_HOST for SSH operations: $TARGET_HOST"
    
    # Process each host
    for i in "${!hosts[@]}"; do
        host="${hosts[$i]}"
        node_index=$((i + 1))
        
        log "Processing host $host (node $node_index)..."

        # Create post-install script
        create_post_install_script "$TARGET_HOST"
        
        # Generate answer file for this host
        generate_answer_file "$TARGET_HOST" "$node_index" "$host"
        
        # Execute auto-install assistant on TARGET_HOST
        execute_auto_install "$TARGET_HOST" "$node_index"
        
        log "Completed processing for host $host (node $node_index)"
    done
    
    log "All ${#hosts[@]} hosts processed successfully!"
    
    # Cleanup local temp files
    # rm -f /tmp/answer-*.toml
    
    log "Proxmox auto-install preparation completed for all nodes."
}

# Script usage
usage() {
    echo "Usage: CONFIG_SOURCE=env ENV_FILE=.env TARGET_HOST=192.168.30.200 NODE_COUNT=3 MGMT_CIDR_BASE=172.16.30 $0 [--help]"
    echo ""
    echo "This script will:"
    echo "1. Download Proxmox VE ISO and verify checksum on target host"
    echo "2. Generate answer.toml files for multiple nodes"
    echo "3. Execute proxmox-auto-install-assistant on target host"
    echo ""
    echo "Configuration sources:"
    echo "  CONFIG_SOURCE=env    Load from .env file (default)"
    echo "  CONFIG_SOURCE=openbao Load from OpenBao vault (future)"
    echo ""
    echo "Environment variables:"
    echo "TARGET_HOST: IP address of target host for SSH operations"
    echo "NODE_COUNT: Number of nodes to process (default: 3)"
    echo "MGMT_CIDR_BASE: Management network base"
    echo "LAST_OCTET_START: Starting last octet for host IPs"
    echo "ENV_FILE: Path to .env file (default: scripts/.env)"
    echo "TIMEZONE: Timezone for Proxmox installation"
    echo "WEBHOOK_URL: Post-installation webhook URL"
    echo ""
    echo "Requirements:"
    echo "- SSH access to target host as root"
    echo "- jq, ssh, scp commands available"
    echo "- Configuration file (.env) or OpenBao vault access"
    echo ""
    echo "Example:"
    echo "  cp scripts/.env.example scripts/.env"
    echo "  # Edit scripts/.env with your values"
    echo "  CONFIG_SOURCE=env ./scripts/proxmox-auto-install.sh"
}

# Only run main if script is executed directly (not sourced)
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # Parse command line arguments
    case "${1:-}" in
        --help|-h)
            usage
            exit 0
            ;;
        "")
            main
            ;;
        *)
            echo "Unknown option: $1"
            usage
            exit 1
            ;;
    esac
fi