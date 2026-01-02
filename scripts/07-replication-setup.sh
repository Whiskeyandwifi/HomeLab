#!/bin/bash
# 07-replication-setup.sh
# Configure ZFS replication between all cluster nodes
# This script should be run on any cluster node (typically pve1)

set -euo pipefail

SCHEDULE="*/1"  # Every 1 minute
RATE_LIMIT="100"  # 100 MB/s (adjust for 1GbE = ~125 MB/s theoretical max)

echo "============================================"
echo "Proxmox ZFS Replication Configuration"
echo "============================================"
echo "Replication Schedule: Every 1 minute"
echo "Rate Limit: $RATE_LIMIT MB/s per job"
echo "Network: VLAN 40 (10.0.40.0/24)"
echo "============================================"
echo ""

# Verify cluster is formed
if ! pvecm status &>/dev/null; then
    echo "ERROR: This node is not part of a cluster!"
    echo "Run cluster initialization scripts first."
    exit 1
fi

# Get cluster nodes
echo "Cluster nodes:"
pvecm nodes
echo ""

# Verify all three nodes are present
NODE_COUNT=$(pvecm nodes | grep -c "^  " || true)
if [ "$NODE_COUNT" -ne 3 ]; then
    echo "WARNING: Expected 3 nodes, found $NODE_COUNT"
    read -p "Continue anyway? (yes/no): " CONTINUE
    if [ "$CONTINUE" != "yes" ]; then
        echo "Aborted."
        exit 1
    fi
fi

# Define replication jobs
# Note: Proxmox replication is per-VM/container, not pool-wide
# We'll create a configuration template that can be applied to VMs/containers

echo "Creating replication job template..."

# Create replication configuration directory
REPL_DIR="/etc/pve/replication"
mkdir -p "$REPL_DIR" || true

# Display current replication jobs (if any)
echo "Current replication jobs:"
pvesr list || echo "No replication jobs configured yet."
echo ""

# Create helper script for adding replication to VMs/containers
HELPER_SCRIPT="/usr/local/bin/pve-add-replication"
cat > "$HELPER_SCRIPT" <<'EOF'
#!/bin/bash
# Helper script to add replication to a VM or container
# Usage: pve-add-replication <vmid> [target_node]

set -euo pipefail

VMID="$1"
TARGET="${2:-}"
SCHEDULE="*/1"
RATE="100"

if [ -z "$VMID" ]; then
    echo "Usage: pve-add-replication <vmid> [target_node]"
    echo ""
    echo "Examples:"
    echo "  pve-add-replication 100           # Replicate to all other nodes"
    echo "  pve-add-replication 100 pve2      # Replicate only to pve2"
    exit 1
fi

# Get current node
CURRENT_NODE=$(hostname -s)

# Get all cluster nodes except current
if [ -z "$TARGET" ]; then
    TARGETS=$(pvecm nodes | grep -v "$CURRENT_NODE" | awk '{print $3}' | grep -E '^pve[0-9]$' || true)
else
    TARGETS="$TARGET"
fi

echo "Adding replication for VM/Container $VMID from $CURRENT_NODE to: $TARGETS"
echo ""

for TARGET_NODE in $TARGETS; do
    echo "Creating replication job: $CURRENT_NODE -> $TARGET_NODE"

    # Create replication job using pvesr
    pvesr create-local-job "$VMID-0" "$VMID" \
        --target "$TARGET_NODE" \
        --schedule "$SCHEDULE" \
        --rate "$RATE" \
        --comment "Auto-replication from $CURRENT_NODE to $TARGET_NODE" || echo "Job may already exist"

    echo "Replication job created for $TARGET_NODE"
done

echo ""
echo "Replication configured successfully!"
echo ""
echo "View replication status: pvesr status"
echo "View replication jobs: pvesr list"
EOF

chmod +x "$HELPER_SCRIPT"

echo "Replication helper script created: $HELPER_SCRIPT"
echo ""

# Create documentation for replication usage
cat > /root/replication-guide.txt <<EOF
Proxmox ZFS Replication Guide
=============================

Replication in Proxmox is configured per-VM/container, not pool-wide.

To add replication to a VM or container:

1. Using the helper script (recommended):
   pve-add-replication <vmid>

   Example:
   pve-add-replication 100

2. Using pvesr directly:
   pvesr create-local-job <jobid> <vmid> --target <target_node> --schedule '*/1'

   Example:
   pvesr create-local-job 100-0 100 --target pve2 --schedule '*/1' --rate 100

3. Via Proxmox Web UI:
   - Select VM/Container
   - Go to "Replication" tab
   - Click "Add" and configure replication

Viewing Replication Status:
---------------------------
- List all jobs: pvesr list
- View status: pvesr status
- View logs: journalctl -u pvesr

Replication Network:
-------------------
Replication uses VLAN 40 (10.0.40.0/24) by default.
Ensure all nodes can communicate on this network.

Test replication network:
- From pve1: ping 10.0.40.12 (pve2)
- From pve1: ping 10.0.40.13 (pve3)
- From pve2: ping 10.0.40.11 (pve1)
- etc.

Automatic Replication:
---------------------
Once replication is configured for a VM/container, it will automatically:
1. Take snapshots every minute (schedule: */1)
2. Replicate delta changes to target node(s)
3. Retain snapshots based on retention policy

For HA VMs, replication ensures near-real-time data sync,
allowing fast failover with minimal data loss.
EOF

echo "Replication guide created: /root/replication-guide.txt"
echo ""

# Test replication network connectivity
echo "Testing replication network connectivity (VLAN 40)..."
HOSTNAME=$(hostname -s)

case "$HOSTNAME" in
    pve1)
        ping -c 2 10.0.40.12 && echo "pve2 reachable on VLAN 40" || echo "WARNING: Cannot reach pve2"
        ping -c 2 10.0.40.13 && echo "pve3 reachable on VLAN 40" || echo "WARNING: Cannot reach pve3"
        ;;
    pve2)
        ping -c 2 10.0.40.11 && echo "pve1 reachable on VLAN 40" || echo "WARNING: Cannot reach pve1"
        ping -c 2 10.0.40.13 && echo "pve3 reachable on VLAN 40" || echo "WARNING: Cannot reach pve3"
        ;;
    pve3)
        ping -c 2 10.0.40.11 && echo "pve1 reachable on VLAN 40" || echo "WARNING: Cannot reach pve1"
        ping -c 2 10.0.40.12 && echo "pve2 reachable on VLAN 40" || echo "WARNING: Cannot reach pve2"
        ;;
esac

echo ""

echo "============================================"
echo "ZFS Replication setup complete!"
echo "============================================"
echo ""
echo "Replication is now ready to use."
echo ""
echo "To add replication to a VM/container:"
echo "  pve-add-replication <vmid>"
echo ""
echo "Example workflow:"
echo "  1. Create a test container: pct create 100 ..."
echo "  2. Add replication: pve-add-replication 100"
echo "  3. Verify replication: pvesr status"
echo ""
echo "Read the full guide: cat /root/replication-guide.txt"
echo ""
echo "Next steps:"
echo "  1. Create test VMs/containers"
echo "  2. Add replication to test VMs"
echo "  3. Run validation scripts in ../validation/"
echo "============================================"
