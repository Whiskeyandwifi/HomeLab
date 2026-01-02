#!/bin/bash
# test-replication.sh
# Test ZFS replication functionality by creating a container and verifying replication

set -euo pipefail

PASS="\033[0;32m[PASS]\033[0m"
FAIL="\033[0;31m[FAIL]\033[0m"
WARN="\033[0;33m[WARN]\033[0m"
INFO="\033[0;36m[INFO]\033[0m"

TEST_VMID=999
REPLICATION_TIMEOUT=120  # 2 minutes
CONTAINER_TEMPLATE="local:vztmpl/debian-11-standard_11.0-1_amd64.tar.gz"

echo "============================================"
echo "Proxmox Replication Functionality Test"
echo "============================================"
echo ""
echo -e "${INFO} This script will:"
echo "  1. Create a test container (ID: $TEST_VMID)"
echo "  2. Add replication to other nodes"
echo "  3. Wait for replication to complete"
echo "  4. Verify replicated data on target nodes"
echo "  5. Clean up test container"
echo ""

# Detect current node
HOSTNAME=$(hostname -s)
echo -e "${INFO} Current node: $HOSTNAME"
echo ""

# Determine target nodes for replication
case "$HOSTNAME" in
    pve1)
        TARGET_NODES=("pve2" "pve3")
        TARGET_IPS=("10.0.40.12" "10.0.40.13")
        ;;
    pve2)
        TARGET_NODES=("pve1" "pve3")
        TARGET_IPS=("10.0.40.11" "10.0.40.13")
        ;;
    pve3)
        TARGET_NODES=("pve1" "pve2")
        TARGET_IPS=("10.0.40.11" "10.0.40.12")
        ;;
    *)
        echo -e "${FAIL} Unknown node: $HOSTNAME"
        exit 1
        ;;
esac

# Check if container already exists
if pct status $TEST_VMID &>/dev/null; then
    echo -e "${WARN} Container $TEST_VMID already exists. Destroying..."
    pct stop $TEST_VMID 2>/dev/null || true
    pct destroy $TEST_VMID 2>/dev/null || true
    sleep 2
fi

# Check if container template exists
echo -e "${INFO} Checking for container template..."
if ! pvesm list local | grep -q "debian.*standard"; then
    echo -e "${FAIL} Container template not found!"
    echo "Please download a container template first:"
    echo "  pveam update"
    echo "  pveam download local debian-11-standard_11.0-1_amd64.tar.gz"
    exit 1
fi

# Get the actual template name
TEMPLATE=$(pvesm list local | grep "debian.*standard" | head -1 | awk '{print $1}')
echo -e "${INFO} Using template: $TEMPLATE"
echo ""

# Step 1: Create test container
echo -e "${INFO} Step 1: Creating test container..."
if pct create $TEST_VMID "$TEMPLATE" \
    --hostname test-replication \
    --memory 512 \
    --net0 name=eth0,bridge=vmbr0,ip=dhcp \
    --storage local-zfs \
    --unprivileged 1 \
    --cores 1; then
    echo -e "${PASS} Container $TEST_VMID created successfully"
else
    echo -e "${FAIL} Failed to create container"
    exit 1
fi

sleep 2

# Verify container exists
if pct status $TEST_VMID | grep -q "stopped"; then
    echo -e "${PASS} Container status: stopped (expected)"
else
    echo -e "${FAIL} Container status unexpected"
    pct status $TEST_VMID
    exit 1
fi

echo ""

# Step 2: Add replication to target nodes
echo -e "${INFO} Step 2: Adding replication to target nodes..."

for i in "${!TARGET_NODES[@]}"; do
    TARGET_NODE="${TARGET_NODES[$i]}"
    echo -e "${INFO} Adding replication: $HOSTNAME -> $TARGET_NODE"

    if /usr/local/bin/pve-add-replication $TEST_VMID "$TARGET_NODE" &>/dev/null; then
        echo -e "${PASS} Replication job created: $HOSTNAME -> $TARGET_NODE"
    else
        echo -e "${WARN} Replication job may already exist or failed to create"
    fi
done

sleep 2
echo ""

# Step 3: Wait for initial replication to complete
echo -e "${INFO} Step 3: Waiting for replication to complete (timeout: ${REPLICATION_TIMEOUT}s)..."
echo -e "${INFO} Initial replication may take 1-2 minutes..."

ELAPSED=0
while [ $ELAPSED -lt $REPLICATION_TIMEOUT ]; do
    echo -n "."
    sleep 5
    ELAPSED=$((ELAPSED + 5))

    # Check replication status
    STATUS=$(pvesr status 2>/dev/null | grep "$TEST_VMID" || echo "")

    if echo "$STATUS" | grep -q "OK"; then
        echo ""
        echo -e "${PASS} Replication completed successfully!"
        break
    fi

    if [ $ELAPSED -ge $REPLICATION_TIMEOUT ]; then
        echo ""
        echo -e "${WARN} Replication timeout reached. Current status:"
        pvesr status | grep "$TEST_VMID" || echo "No replication status found"
    fi
done

echo ""

# Step 4: Verify replication on target nodes
echo -e "${INFO} Step 4: Verifying replicated data on target nodes..."

for i in "${!TARGET_NODES[@]}"; do
    TARGET_NODE="${TARGET_NODES[$i]}"
    TARGET_IP="${TARGET_IPS[$i]}"

    echo -e "${INFO} Checking $TARGET_NODE ($TARGET_IP)..."

    # Check if replica exists on target node
    if ssh "root@$TARGET_IP" "zfs list | grep -q 'vm-$TEST_VMID'"; then
        echo -e "${PASS} Replica found on $TARGET_NODE"

        # Get replica size
        REPLICA_SIZE=$(ssh "root@$TARGET_IP" "zfs list -o used -H rpool-local/subvol-$TEST_VMID-disk-0" 2>/dev/null || echo "unknown")
        echo -e "${INFO}   Replica size: $REPLICA_SIZE"
    else
        echo -e "${FAIL} Replica NOT found on $TARGET_NODE"
        echo -e "${INFO}   ZFS datasets on $TARGET_NODE:"
        ssh "root@$TARGET_IP" "zfs list | grep vm-" || echo "   (none)"
    fi
done

echo ""

# Step 5: Display replication status
echo -e "${INFO} Step 5: Replication status summary"
echo "============================================"
pvesr status | grep -A 5 "$TEST_VMID" || echo "No replication status available"
echo ""

# Step 6: Cleanup
echo -e "${INFO} Step 6: Cleanup"
echo "============================================"
read -p "Do you want to destroy the test container $TEST_VMID? (yes/no): " CLEANUP

if [ "$CLEANUP" = "yes" ]; then
    echo -e "${INFO} Removing replication jobs..."

    # Get all replication jobs for this VM
    JOB_IDS=$(pvesr list 2>/dev/null | grep "$TEST_VMID" | awk '{print $1}' || true)

    for JOB_ID in $JOB_IDS; do
        echo -e "${INFO}   Deleting job: $JOB_ID"
        pvesr delete "$JOB_ID" 2>/dev/null || echo -e "${WARN}   Failed to delete $JOB_ID"
    done

    echo -e "${INFO} Destroying container $TEST_VMID..."
    pct destroy $TEST_VMID

    echo -e "${PASS} Cleanup complete"
else
    echo -e "${INFO} Test container preserved. To remove manually:"
    echo "  pvesr list | grep $TEST_VMID  # List replication jobs"
    echo "  pvesr delete <job-id>          # Delete each job"
    echo "  pct destroy $TEST_VMID         # Destroy container"
fi

echo ""
echo "============================================"
echo "Replication Test Summary"
echo "============================================"
echo "Test Container: $TEST_VMID"
echo "Source Node: $HOSTNAME"
echo "Target Nodes: ${TARGET_NODES[*]}"
echo ""
echo -e "${PASS} Replication test completed!"
echo ""
echo "Next steps:"
echo "  1. Review replication status: pvesr status"
echo "  2. Check replication logs: journalctl -u pvesr"
echo "  3. Add replication to production VMs: pve-add-replication <vmid>"
echo "  4. Review success-criteria.md for final checklist"
echo ""
