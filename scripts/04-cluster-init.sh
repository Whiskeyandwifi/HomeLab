#!/bin/bash
# 04-cluster-init.sh
# Initialize Proxmox cluster on Node 1 (pve1)
# This script should ONLY be run on pve1

set -euo pipefail

CLUSTER_NAME="homelab-cluster"
LINK0_NETWORK="10.0.20.0"
LINK1_NETWORK="10.0.30.0"

echo "============================================"
echo "Proxmox Cluster Initialization Script"
echo "============================================"
echo "Cluster Name: $CLUSTER_NAME"
echo "Corosync Link 0: $LINK0_NETWORK/24 (VLAN 20)"
echo "Corosync Link 1: $LINK1_NETWORK/24 (VLAN 30)"
echo "============================================"
echo ""

# Verify this is pve1
HOSTNAME=$(hostname -s)
if [ "$HOSTNAME" != "pve1" ]; then
    echo "ERROR: This script should only be run on pve1!"
    echo "Current hostname: $HOSTNAME"
    exit 1
fi

# Check if cluster already exists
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

# Verify network connectivity on both links
echo "Verifying network connectivity on Corosync links..."
LINK0_IP="10.0.20.11"
LINK1_IP="10.0.30.11"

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

echo "Network verification passed."
echo ""

# Create cluster
echo "Initializing Proxmox cluster '$CLUSTER_NAME'..."
pvecm create "$CLUSTER_NAME" \
    --link0 "$LINK0_IP" \
    --link1 "$LINK1_IP"

echo ""
echo "Cluster initialized successfully!"
echo ""

# Wait for cluster to stabilize
echo "Waiting for cluster to stabilize (10 seconds)..."
sleep 10

# Display cluster status
echo "Cluster status:"
pvecm status
echo ""

# Display cluster nodes
echo "Cluster nodes:"
pvecm nodes
echo ""

# Display Corosync configuration
echo "Corosync configuration:"
cat /etc/pve/corosync.conf
echo ""

# Enable watchdog for fencing
echo "Checking watchdog configuration..."
if lsmod | grep -q softdog; then
    echo "Watchdog module (softdog) already loaded."
else
    echo "Loading watchdog module..."
    modprobe softdog
    echo "softdog" >> /etc/modules
fi

# Configure watchdog in Proxmox
if ! grep -q "watchdog-mux" /etc/default/pve-ha-lrm; then
    echo "Enabling watchdog in Proxmox HA..."
    echo 'WATCHDOG_MODULE=softdog' >> /etc/default/pve-ha-lrm
fi

echo "Watchdog configured for hardware fencing."
echo ""

# Generate join information for other nodes
echo "============================================"
echo "Cluster initialization complete!"
echo "============================================"
echo ""
echo "To join nodes pve2 and pve3 to this cluster:"
echo ""
echo "1. On pve2 and pve3, run:"
echo "   pvecm add $LINK0_IP"
echo ""
echo "   Or use the script:"
echo "   ./05-cluster-join.sh"
echo ""
echo "2. When prompted, enter the root password for pve1"
echo ""
echo "Join information:"
pvecm status | grep -A 10 "Cluster information"
echo "============================================"
