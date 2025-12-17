#!/bin/bash
# PVE Development Cluster Setup Script
# Automates the complete setup of nested PVE cluster

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
ANSIBLE_DIR="$PROJECT_ROOT/ansible"
TOFU_DIR="$PROJECT_ROOT/tofu"
TEMPLATES_DIR="$ANSIBLE_DIR/templates"
LOG_FILE="$PROJECT_ROOT/setup.log"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging
log() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1" | tee -a "$LOG_FILE"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
    exit 1
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" | tee -a "$LOG_FILE"
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$LOG_FILE"
}

# Load and validate environment variables
load_environment() {
    log "Loading environment variables..."
    
    local env_file="$SCRIPT_DIR/.env"
    if [ ! -f "$env_file" ]; then
        error "Environment file $env_file is required but not found"
    fi
    
    set -a
    source "$env_file"
    set +a
    
    # Validate required variables
    required_vars=("NODE_COUNT" "MGMT_CIDR_BASE" "LAST_OCTET_START" "DOMAIN_NAME" "TARGET_HOST")
    for var in "${required_vars[@]}"; do
        if [ -z "${!var}" ]; then
            error "Required environment variable $var is not set"
        fi
    done
    
    # Derive network base from management CIDR
    NETWORK_BASE=$(echo "$MGMT_CIDR_BASE" | sed 's/\.[0-9]*$//')
    
    success "Environment variables loaded and validated"
}

# Check prerequisites
check_prerequisites() {
    log "Checking prerequisites..."
    
    # Check required tools
    for tool in tofu ansible curl; do
        if ! command -v "$tool" &> /dev/null; then
            error "$tool is required but not installed"
        fi
    done
    
    # Check for SSH private key
    if [ ! -f ~/.ssh/id_ansible ]; then
        error "SSH private key ~/.ssh/id_ansible not found. Please create or copy this key."
    fi
    
    # Check target Proxmox host connectivity
    if ! ping -c 3 -W 5 "$TARGET_HOST" >/dev/null 2>&1; then
        error "Cannot connect to target Proxmox host: $TARGET_HOST"
    else
        success "Target Proxmox host is reachable via ping"
    fi
    
    success "Prerequisites check passed"
}

# Check PVE service readiness
check_pve_ready() {
    local mgmt_ip=$1
    local node_name=$2
    
    # SSH options to avoid known_hosts issues and use correct key
    local ssh_opts="-o ConnectTimeout=5 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i ~/.ssh/id_ansible"
    
    # Check SSH connectivity
    if ! timeout 5 bash -c "</dev/tcp/$mgmt_ip/22" 2>/dev/null; then
        return 1
    fi
    
    # Check PVE web API availability
    if ! timeout 10 curl -k -s --connect-timeout 5 --max-time 10 \
         "https://$mgmt_ip:8006/api2/json/version" >/dev/null 2>&1; then
        return 2
    fi
    
    # Check critical PVE services via SSH
    local services=("pveproxy" "pvedaemon" "pvestatd")
    for service in "${services[@]}"; do
        if ! ssh $ssh_opts root@$mgmt_ip "systemctl is-active $service" >/dev/null 2>&1; then
            return 3
        fi
    done
    
    return 0
}

# Report installation progress
report_progress() {
    local elapsed=$1
    local total_nodes=$2
    
    echo -e "\n${BLUE}=== PVE Installation Progress (${elapsed}s elapsed) ===${NC}"
    
    local ready_count=0
    local ssh_ready=0
    local api_ready=0
    local services_ready=0
    
    for i in $(seq 0 $((total_nodes-1))); do
        local node_num=$((i + 1))
        local mgmt_ip="${MGMT_CIDR_BASE}.$((LAST_OCTET_START + i))"
        local status=${NODE_STATUS[$mgmt_ip]:-1}
        
        case $status in
            0) message="✅ Fully Ready"; ready_count=$((ready_count + 1)); ssh_ready=$((ssh_ready + 1)); api_ready=$((api_ready + 1)); services_ready=$((services_ready + 1)) ;;
            1) message="🔌 SSH Not Available" ;;
            2) message="🌐 API Not Ready"; ssh_ready=$((ssh_ready + 1)) ;;
            3) message="⚙️  Services Starting"; ssh_ready=$((ssh_ready + 1)); api_ready=$((api_ready + 1)) ;;
            *) message="❓ Unknown" ;;
        esac
        
        printf "  Node %d (%s): %s\n" "$node_num" "$mgmt_ip" "$message"
    done
    
    printf "  Summary: %d/%d SSH ready | %d/%d API ready | %d/%d Services ready\n" \
           "$ssh_ready" "$total_nodes" "$api_ready" "$total_nodes" "$services_ready" "$total_nodes"
    
    # Simple ETA calculation
    if [ $ready_count -gt 0 ] && [ $elapsed -gt 120 ]; then
        local avg_time=$((elapsed / ready_count))
        local remaining=$((total_nodes - ready_count))
        local eta_minutes=$((avg_time * remaining / 60))
        printf "  ETA: ~%d minutes\n" "$eta_minutes"
    fi
}

# Classify errors and determine if critical
classify_error() {
    local exit_code=$1
    local mgmt_ip=$2
    local elapsed=$3
    
    case $exit_code in
        1) # SSH connectivity
            if [ $elapsed -lt 600 ]; then
                echo "SSH not yet available on $mgmt_ip"
                return 0
            else
                echo "SSH failed to start on $mgmt_ip after 10 minutes"
                return 1
            fi
            ;;
        2) # API connectivity
            if [ $elapsed -lt 900 ]; then
                echo "PVE API not yet ready on $mgmt_ip"
                return 0
            else
                echo "PVE API failed to start on $mgmt_ip after 15 minutes"
                return 1
            fi
            ;;
        3) # Service status
            if [ $elapsed -lt 1200 ]; then
                echo "PVE services still starting on $mgmt_ip"
                return 0
            else
                echo "PVE services failed to start on $mgmt_ip after 20 minutes"
                return 1
            fi
            ;;
        *)
            echo "Unknown error checking $mgmt_ip (exit code: $exit_code)"
            return 1
            ;;
    esac
}

# Collect diagnostic information for failed nodes
collect_diagnostics() {
    local mgmt_ip=$1
    local node_name=$2
    
    log "Collecting diagnostics for $node_name ($mgmt_ip)..."
    
    # Network diagnostics
    log "  Network connectivity:"
    log "    Ping: $(ping -c 3 -W 5 $mgmt_ip 2>/dev/null | tail -1 || echo "Failed")"
    
    # Port scan
    log "    Port 22: $(timeout 3 bash -c "</dev/tcp/$mgmt_ip/22" 2>/dev/null && echo "Open" || echo "Closed")"
    log "    Port 8006: $(timeout 3 bash -c "</dev/tcp/$mgmt_ip/8006" 2>/dev/null && echo "Open" || echo "Closed")"
    
    # If SSH is available, collect system info
    if timeout 5 bash -c "</dev/tcp/$mgmt_ip/22" 2>/dev/null; then
        log "  System information:"
        ssh -o ConnectTimeout=5 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i ~/.ssh/id_ansible root@$mgmt_ip \
            "systemctl list-units --state=failed --no-legend | head -5" 2>/dev/null | \
            sed 's/^/    /' || log "    Could not retrieve failed services"
    fi
}

# Create VM snapshots before configuration
create_vm_snapshots() {
    local snapshot_description="$1"
    
    log "Creating VM snapshots: $snapshot_description"
    
    # Get VM IDs from inventory
    for i in $(seq 0 $((NODE_COUNT-1))); do
        local node_num=$((i + 1))
        local mgmt_ip="${MGMT_CIDR_BASE}.$((LAST_OCTET_START + i))"
        local vmid=$((10000 + node_num))  # VM IDs start from 10001
        
        log "  Creating snapshot for node $node_num (VM ID: $vmid)..."
        
        # Create snapshot via SSH to Proxmox host (not using ansible key)
        timeout 30 ssh -o ConnectTimeout=10 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null root@$TARGET_HOST \
            "qm snapshot $vmid ${snapshot_description} --description '${snapshot_description}' --vmstate true" 2>/dev/null
        
        if [ $? -eq 0 ]; then
            success "    Snapshot created for node $node_num"
        else
            warning "    Failed to create snapshot for node $node_num"
        fi
    done
    
    success "VM snapshots completed"
}

# Wait for VMs to boot and request answer files
wait_for_installation() {
    log "Waiting for PVE installation to complete..."
    
    local max_wait=${INSTALLATION_TIMEOUT:-1800}
    local elapsed=0
    local report_interval=120  # Report every 2 minutes
    local last_report=0
    
    # Initialize node status tracking
    declare -A NODE_STATUS
    for i in $(seq 0 $((NODE_COUNT-1))); do
        local mgmt_ip="${MGMT_CIDR_BASE}.$((LAST_OCTET_START + i))"
        NODE_STATUS[$mgmt_ip]=-1
    done
    
    while [ $elapsed -lt $max_wait ]; do
        local interval=$(get_check_interval $elapsed)
        local all_ready=true
        local critical_errors=()
        
        # Check each node
        for i in $(seq 0 $((NODE_COUNT-1))); do
            local node_num=$((i + 1))
            local mgmt_ip="${MGMT_CIDR_BASE}.$((LAST_OCTET_START + i))"
            
            check_pve_ready "$mgmt_ip" "pve-dev-$node_num"
            local status=$?
            NODE_STATUS[$mgmt_ip]=$status
            
            if [ $status -ne 0 ]; then
                all_ready=false
                
                # Classify error and determine if critical
                local error_msg
                error_msg=$(classify_error $status "$mgmt_ip" $elapsed)
                
                if [ $? -ne 0 ]; then
                    critical_errors+=("$error_msg")
                    collect_diagnostics "$mgmt_ip" "pve-dev-$node_num"
                fi
            fi
        done
        
        # Report progress at intervals or when all ready
        if [ $((elapsed - last_report)) -ge $report_interval ] || [ "$all_ready" = true ]; then
            report_progress $elapsed $NODE_COUNT
            last_report=$elapsed
        fi
        
        # Check for critical errors
        if [ ${#critical_errors[@]} -gt 0 ]; then
            for error in "${critical_errors[@]}"; do
                error "$error"
            done
        fi
        
        if [ "$all_ready" = true ]; then
            success "All nodes are fully ready with PVE services running"
            return 0
        fi
        
        sleep $interval
        elapsed=$((elapsed + interval))
    done
    
    # Timeout reached - collect final diagnostics
    log "Installation timeout reached. Collecting final diagnostics..."
    for i in $(seq 0 $((NODE_COUNT-1))); do
        local node_num=$((i + 1))
        local mgmt_ip="${MGMT_CIDR_BASE}.$((LAST_OCTET_START + i))"
        if [ ${NODE_STATUS[$mgmt_ip]} -ne 0 ]; then
            collect_diagnostics "$mgmt_ip" "pve-dev-$node_num"
        fi
    done
    
    error "Installation did not complete within ${max_wait} seconds"
}

# Get adaptive check interval based on elapsed time
get_check_interval() {
    local elapsed=$1
    
    if [ $elapsed -lt 300 ]; then        # First 5 minutes
        echo ${INSTALLATION_FAST_INTERVAL:-10}
    elif [ $elapsed -lt 600 ]; then     # 5-10 minutes
        echo ${INSTALLATION_CHECK_INTERVAL:-30}
    else                                # After 10 minutes
        echo ${INSTALLATION_SLOW_INTERVAL:-60}
    fi
}

# Generate Ansible inventory
generate_inventory() {
    log "Generating Ansible inventory..."
    
    cd "$ANSIBLE_DIR"
    
    # Create inventory with actual VM information
    cat > inventory.yml << EOF
---
all:
  children:
    pve_nodes:
      hosts:
EOF
    
    # Add each node
    for i in $(seq 0 $((NODE_COUNT-1))); do
        local node_num=$((i + 1))  # Convert to 1-based for naming
        local mgmt_ip="${MGMT_CIDR_BASE}.$((LAST_OCTET_START + i))"
        cat >> inventory.yml << EOF
        pve-dev-$node_num:
          ansible_host: $mgmt_ip
          ansible_user: root
          ansible_ssh_private_key_file: ~/.ssh/id_ansible
          node_id: $node_num
EOF
    done
    
    cat >> inventory.yml << EOF

    ceph_nodes:
      children:
        pve_nodes

    corosync_nodes:
      children:
        pve_nodes
EOF
    
    success "Ansible inventory generated"
    
    # Create host_vars files for each node
    log "Creating host variable files..."
    mkdir -p host_vars
    
    for i in $(seq 0 $((NODE_COUNT-1))); do
        local node_num=$((i + 1))
        local mgmt_ip="${MGMT_CIDR_BASE}.$((LAST_OCTET_START + i))"
        cat > "host_vars/pve-node-$node_num.yml" << EOF
---
# PVE Node $node_num specific configuration
ansible_host: $mgmt_ip
ansible_user: root
ansible_ssh_private_key_file: ~/.ssh/id_ansible
node_id: $node_num
EOF
    done
    
    success "Host variable files created"

    mkdir -p group_vars
    cat > "group_vars/all.yml" << EOF
domain_name: $DOMAIN_NAME
cluster_name: pve-dev
network_base: $NETWORK_BASE
last_octet_start: $LAST_OCTET_START

pve_proxy: $APT_PROXY
EOF
}

# Configure cluster with Ansible
configure_cluster() {
    log "Configuring PVE cluster with Ansible..."
    
    cd "$ANSIBLE_DIR"
    
    # Test connectivity first
    ansible -i inventory.yml pve_nodes -m ping
    
    # Run main playbook
    ansible-playbook -i inventory.yml site.yml
    
    success "Cluster configuration completed"
}

# Cleanup function
cleanup() {
    log "Cleaning up..."
}

# Set up signal handlers
trap cleanup EXIT INT TERM

# Step functions
step_prerequisites() {
    log "Step 1: Checking prerequisites..."
    check_prerequisites
    success "Prerequisites check completed"
}

step_iso_preparation() {
    log "Step 2: Preparing PVE ISO..."
    local iso_script="$SCRIPT_DIR/pve-iso-prepare.sh"
    if [ ! -f "$iso_script" ]; then
        error "ISO preparation script not found: $iso_script"
    fi
    
    log "Executing ISO preparation script: $iso_script"
    bash "$iso_script"
    local exit_code=$?
    log "ISO preparation script completed with exit code: $exit_code"
    if [ $exit_code -ne 0 ]; then
        error "ISO preparation failed with exit code: $exit_code"
    fi
    success "PVE ISO preparation completed"
}

step_infrastructure() {
    log "Step 3: Provisioning infrastructure with OpenTofu..."
    cd "$TOFU_DIR"
    
    # Initialize OpenTofu if needed
    if [ ! -d ".tofu" ]; then
        log "Initializing OpenTofu..."
        tofu init
    fi
    
    # Plan and apply infrastructure
    log "Planning infrastructure changes..."
    tofu plan -out=tfplan
    
    log "Applying infrastructure..."
    tofu apply -auto-approve tfplan
    
    success "Infrastructure provisioning completed"
}

step_wait_installation() {
    log "Step 4: Waiting for PVE installation to complete..."
    wait_for_installation
    success "All nodes are ready with PVE services running"
}

step_inventory() {
    log "Step 5: Generating Ansible inventory..."
    generate_inventory
    success "Ansible inventory generated"
}

step_snapshots_pre() {
    log "Step 6: Creating pre-configuration snapshots..."
    create_vm_snapshots "pre-configuration"
    success "Pre-configuration snapshots created"
}

step_configure() {
    log "Step 7: Configuring cluster with Ansible..."
    configure_cluster
    success "Cluster configuration completed"
}

step_snapshots_post() {
    log "Step 8: Creating post-configuration snapshots..."
    create_vm_snapshots "post-configuration"
    success "Post-configuration snapshots created"
}

# Cleanup generated files
wipe_generated() {
    log "Wiping script-generated files..."
    
    local files_to_remove=(
        "$PROJECT_ROOT/setup.log"
        "$ANSIBLE_DIR/inventory.yml"
        "$ANSIBLE_DIR/host_vars"
        "$ANSIBLE_DIR/group_vars"
        "$TOFU_DIR/.tofu"
        "$TOFU_DIR/terraform.tfstate"
        "$TOFU_DIR/terraform.tfstate.backup"
        "$TOFU_DIR/tfplan"
    )
    
    for item in "${files_to_remove[@]}"; do
        if [ -e "$item" ]; then
            log "Removing: $item"
            rm -rf "$item"
        fi
    done
    
    success "Generated files cleaned up"
}

# Find step index by name
find_step_index() {
    local step_name="$1"
    local steps=("prerequisites" "iso_preparation" "infrastructure" "wait_installation" "inventory" "snapshots_pre" "configure" "snapshots_post")
    
    for i in "${!steps[@]}"; do
        if [ "${steps[i]}" = "$step_name" ]; then
            echo $i
            return 0
        fi
    done
    
    echo "Available steps: ${steps[*]}"
    error "Unknown step: $step_name"
}

# Main execution
main() {
    local action="${1:-full}"
    
    case "$action" in
        "wipe")
            wipe_generated
            exit 0
            ;;
        "full")
            log "Starting PVE development cluster setup..."
            ;;
        *)
            log "Starting PVE development cluster setup from step: $action"
            ;;
    esac
    
    # Define execution steps
    local steps=("prerequisites" "iso_preparation" "infrastructure" "wait_installation" "inventory" "snapshots_pre" "configure" "snapshots_post")
    
    # Validate step name before loading environment
    if [ "$action" != "full" ] && [ "$action" != "wipe" ]; then
        # Check if step exists
        local step_exists=false
        for step in "${steps[@]}"; do
            if [ "$step" = "$action" ]; then
                step_exists=true
                break
            fi
        done
        
        if [ "$step_exists" = false ]; then
            echo "Available steps: ${steps[*]}"
            error "Unknown step: $action"
        fi
    fi
    
    load_environment
    
    # Determine starting step
    local start_idx=0
    if [ "$action" != "full" ]; then
        start_idx=$(find_step_index "$action")
    fi
    
    # Execute steps
    if [ "$action" = "full" ]; then
        # Execute all steps
        for ((i=0; i<${#steps[@]}; i++)); do
            local step_name="${steps[i]}"
            "step_${step_name}"
        done
    else
        # Execute only the specified step
        local step_name="${steps[start_idx]}"
        "step_${step_name}"
    fi
    
    success "PVE development cluster setup completed!"
    log "Management URLs:"
    for i in $(seq 0 $((NODE_COUNT-1))); do
        local node_num=$((i + 1))
        local mgmt_ip="${MGMT_CIDR_BASE}.$((LAST_OCTET_START + i))"
        log "  Node $node_num: https://$mgmt_ip:8006"
    done
}

# Script usage
usage() {
    echo "Usage: $0 [step|wipe]"
    echo ""
    echo "Steps:"
    echo "  full                Run complete setup (default)"
    echo "  prerequisites        Start from prerequisites check"
    echo "  iso_preparation     Start from PVE ISO preparation"
    echo "  infrastructure       Start from infrastructure provisioning"
    echo "  wait_installation   Start from waiting for PVE installation"
    echo "  inventory           Start from Ansible inventory generation"
    echo "  snapshots_pre       Start from pre-configuration snapshots"
    echo "  configure           Start from cluster configuration"
    echo "  snapshots_post      Start from post-configuration snapshots"
    echo "  wipe               Clean up all generated files"
    echo ""
    echo "Examples:"
    echo "  $0                      # Run full setup from beginning"
    echo "  $0 iso_preparation       # Start from ISO preparation"
    echo "  $0 infrastructure        # Start from infrastructure provisioning"
    echo "  $0 inventory             # Start from inventory generation"
    echo "  $0 configure             # Start from cluster configuration"
    echo "  $0 wipe                  # Clean up generated files"
    echo ""
    echo "Note: Environment file (.env) is always required"
}

# Parse command line arguments
case "${1:-}" in
    --help|-h)
        usage
        exit 0
        ;;
    *)
        main "$@"
        ;;
esac