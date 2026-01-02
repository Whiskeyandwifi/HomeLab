#!/bin/bash
# 05-cluster-join.sh
# Join pve2 or pve3 to the Proxmox cluster
# This script should be run on pve2 and pve3 (NOT pve1)

set -euo pipefail

PVE1_LINK0_IP="10.0.20.11"
CLUSTER_NAME="homelab-cluster"

echo "============================================"
echo "Proxmox Cluster Join Script"
echo "============================================"
echo "This script will join this node to cluster: $CLUSTER_NAME"
echo "Primary node (pve1): $PVE1_LINK0_IP"
echo "============================================"
echo ""

# Verify this is NOT pve1
HOSTNAME=$(hostname -s)
if [ "$HOSTNAME" = "pve1" ]; then
    echo "ERROR: This script should NOT be run on pve1!"
    echo "Run 04-cluster-init.sh on pve1 instead."
    exit 1
fi

# Verify this is pve2 or pve3
if [ "$HOSTNAME" != "pve2" ] && [ "$HOSTNAME" != "pve3" ]; then
    echo "ERROR: Unknown hostname '$HOSTNAME'"
    echo "Expected: pve2 or pve3"
    exit 1
fi

echo "Detected hostname: $HOSTNAME"
echo ""

# Check if already in a cluster
if pvecm status &>/dev/null; then
    echo "WARNING: This node is already part of a cluster!"
    pvecm status
    echo ""
    read -p "Continue anyway? (yes/no): " CONTINUE
    if [ "$CONTINUE" != "yes" ]; then
        echo "Aborted."
        exit 1
    fi
fi

# Set link IPs based on hostname
case "$HOSTNAME" in
    pve2)
        LINK0_IP="10.0.20.12"
        LINK1_IP="10.0.30.12"
        ;;
    pve3)
        LINK0_IP="10.0.20.13"
        LINK1_IP="10.0.30.13"
        ;;
esac

# Verify network connectivity
echo "Verifying network connectivity..."
if ! ip addr show | grep -q "$LINK0_IP"; then
    echo "ERROR: Corosync Link 0 IP ($LINK0_IP) not configured!"
    echo "Run 02-network-reconfigure.sh first."
    exit 1
fi

if ! ip addr show | grep -q "$LINK1_IP"; then
    echo "ERROR: Corosync Link 1 IP ($LINK1_IP) not configured!"
    echo "Run 02-network-reconfigure.sh first."
    exit 1
fi

# Test connectivity to pve1
echo "Testing connectivity to pve1 ($PVE1_LINK0_IP)..."
if ! ping -c 3 "$PVE1_LINK0_IP" &>/dev/null; then
    echo "ERROR: Cannot reach pve1 at $PVE1_LINK0_IP"
    echo "Verify network configuration and VLAN setup."
    exit 1
fi

echo "Network verification passed."
echo ""

# Join cluster
echo "Joining cluster '$CLUSTER_NAME'..."
echo "You will be prompted for the root password of pve1."
echo ""

pvecm add "$PVE1_LINK0_IP" \
    --link0 "$LINK0_IP" \
    --link1 "$LINK1_IP"

echo ""
echo "Cluster join initiated!"
echo ""

# Wait for cluster to sync
echo "Waiting for cluster to synchronize (15 seconds)..."
sleep 15

# Display cluster status
echo "Cluster status:"
pvecm status
echo ""

echo "Cluster nodes:"
pvecm nodes
echo ""

# Verify quorum
EXPECTED_NODES=$(pvecm nodes | grep -c "^  " || true)
echo "Expected nodes in cluster: 3"
echo "Current nodes in cluster: $EXPECTED_NODES"

if [ "$EXPECTED_NODES" -lt 3 ]; then
    echo "WARNING: Not all nodes have joined yet."
    echo "Run this script on the remaining node(s)."
else
    echo "SUCCESS: All nodes have joined the cluster!"
fi

echo ""
echo "============================================"
echo "Cluster join complete for $HOSTNAME!"
echo "============================================"
echo ""
echo "Next steps:"
echo "  1. Verify cluster health: pvecm status"
echo "  2. Run 06-ha-config.sh on pve1 to configure HA"
echo "============================================"
