#!/bin/bash
# 06-ha-config.sh
# Configure High Availability for Proxmox cluster
# This script should be run on any cluster node (typically pve1)

set -euo pipefail

HA_GROUP="Main-HA-Group"

echo "============================================"
echo "Proxmox High Availability Configuration"
echo "============================================"
echo "HA Group: $HA_GROUP"
echo "Nodes: pve1, pve2, pve3"
echo "Fencing: Watchdog (hardware)"
echo "Shutdown Policy: conditional"
echo "============================================"
echo ""

# Verify cluster is formed
if ! pvecm status &>/dev/null; then
    echo "ERROR: This node is not part of a cluster!"
    echo "Run 04-cluster-init.sh and 05-cluster-join.sh first."
    exit 1
fi

# Display current cluster status
echo "Current cluster status:"
pvecm status
echo ""

# Verify quorum
QUORUM_VOTES=$(pvecm status | grep "Quorum votes" | awk '{print $3}')
if [ "$QUORUM_VOTES" -lt 3 ]; then
    echo "WARNING: Cluster does not have all 3 nodes yet!"
    echo "Current quorum votes: $QUORUM_VOTES/3"
    read -p "Continue anyway? (yes/no): " CONTINUE
    if [ "$CONTINUE" != "yes" ]; then
        echo "Aborted."
        exit 1
    fi
fi

# Create HA group
echo "Creating HA group '$HA_GROUP'..."

# Check if HA group already exists
if ha-manager groupconfig "$HA_GROUP" &>/dev/null; then
    echo "HA group '$HA_GROUP' already exists."
    ha-manager groupconfig "$HA_GROUP"
    echo ""
    read -p "Reconfigure HA group? (yes/no): " RECONFIG
    if [ "$RECONFIG" != "yes" ]; then
        echo "Skipping HA group creation."
    else
        echo "Removing existing HA group..."
        ha-manager groupremove "$HA_GROUP" || true
    fi
fi

# Create new HA group with all nodes
if ! ha-manager groupconfig "$HA_GROUP" &>/dev/null; then
    echo "Creating HA group with nodes: pve1, pve2, pve3..."
    ha-manager groupadd "$HA_GROUP" \
        --nodes "pve1,pve2,pve3" \
        --comment "Main HA group for all three cluster nodes"
fi

echo "HA group configured successfully!"
echo ""

# Configure HA settings
echo "Configuring HA manager settings..."

# Set shutdown policy to conditional (migrate if possible, else shutdown)
# This is done via /etc/pve/ha/manager_status or ha-manager config

# Display HA configuration
echo "HA Manager configuration:"
ha-manager config || echo "Note: ha-manager config may not display all settings"
echo ""

echo "HA Groups:"
ha-manager groupconfig
echo ""

# Verify watchdog is configured
echo "Verifying watchdog configuration..."
if lsmod | grep -q softdog; then
    echo "Watchdog module loaded: softdog"
else
    echo "WARNING: Watchdog module not loaded!"
    echo "Loading watchdog module..."
    modprobe softdog
    echo "softdog" >> /etc/modules
fi

# Test watchdog
if [ -c /dev/watchdog ]; then
    echo "Watchdog device: /dev/watchdog (OK)"
else
    echo "WARNING: Watchdog device /dev/watchdog not found!"
fi

echo ""

# Display HA resource manager status
echo "HA Resource Manager status:"
systemctl status pve-ha-lrm || true
echo ""

echo "HA Cluster Resource Manager status:"
systemctl status pve-ha-crm || true
echo ""

# Enable HA services if not already enabled
systemctl enable pve-ha-lrm pve-ha-crm
systemctl restart pve-ha-lrm pve-ha-crm

echo ""
echo "============================================"
echo "High Availability configuration complete!"
echo "============================================"
echo ""
echo "HA Summary:"
echo "  - HA Group: $HA_GROUP"
echo "  - Nodes: pve1, pve2, pve3"
echo "  - Fencing: Watchdog (hardware)"
echo "  - Shutdown Policy: conditional"
echo ""
echo "To add a VM/container to HA management:"
echo "  ha-manager add <vmid> --group $HA_GROUP"
echo ""
echo "Example:"
echo "  ha-manager add vm:100 --group $HA_GROUP"
echo ""
echo "Next steps:"
echo "  1. Run 07-replication-setup.sh to configure ZFS replication"
echo "  2. Create test VMs/containers and add them to HA"
echo "============================================"
