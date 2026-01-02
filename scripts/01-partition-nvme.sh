#!/bin/bash
# 01-partition-nvme.sh
# Partition NVMe drive: 100GB for OS (ext4), 900GB for ZFS
# WARNING: DESTRUCTIVE OPERATION - Will repartition /dev/nvme0n1

set -euo pipefail

DEVICE="/dev/nvme0n1"
BACKUP_DIR="/root/partition-backups"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

echo "============================================"
echo "Proxmox NVMe Partitioning Script"
echo "============================================"
echo "Device: $DEVICE"
echo "Partition scheme:"
echo "  - nvme0n1p1: 100GB (ext4) - Proxmox OS"
echo "  - nvme0n1p2: 900GB (ZFS)  - VM/Container storage"
echo ""
echo "WARNING: This will DESTROY all data on $DEVICE"
echo "============================================"
echo ""

# Confirm before proceeding
read -p "Are you sure you want to proceed? (yes/no): " CONFIRM
if [ "$CONFIRM" != "yes" ]; then
    echo "Aborted."
    exit 1
fi

# Create backup directory
mkdir -p "$BACKUP_DIR"

# Backup current partition table
echo "Backing up current partition table..."
sgdisk --backup="$BACKUP_DIR/nvme0n1-backup-$TIMESTAMP.sgdisk" "$DEVICE" || true
sfdisk -d "$DEVICE" > "$BACKUP_DIR/nvme0n1-backup-$TIMESTAMP.sfdisk" 2>/dev/null || true
echo "Backup saved to: $BACKUP_DIR/nvme0n1-backup-$TIMESTAMP.*"

# Unmount any mounted partitions (best effort)
echo "Unmounting any mounted partitions..."
umount /dev/nvme0n1p* 2>/dev/null || true

# Wipe existing partition table
echo "Wiping existing partition table..."
sgdisk --zap-all "$DEVICE"

# Create new GPT partition table
echo "Creating new GPT partition table..."
sgdisk --clear "$DEVICE"

# Create partition 1: 100GB for OS (ext4)
echo "Creating partition 1: 100GB for Proxmox OS..."
sgdisk --new=1:0:+100G --typecode=1:8300 --change-name=1:"Proxmox-Root" "$DEVICE"

# Create partition 2: 900GB for ZFS
echo "Creating partition 2: 900GB for ZFS storage..."
sgdisk --new=2:0:+900G --typecode=2:BF01 --change-name=2:"Proxmox-ZFS" "$DEVICE"

# Verify partition table
echo ""
echo "New partition table:"
sgdisk --print "$DEVICE"

# Inform kernel of partition changes
echo ""
echo "Informing kernel of partition table changes..."
partprobe "$DEVICE"
sleep 2

# Format partition 1 as ext4 (only if not already formatted)
if ! blkid /dev/nvme0n1p1 | grep -q ext4; then
    echo "Formatting partition 1 as ext4..."
    mkfs.ext4 -F -L "proxmox-root" /dev/nvme0n1p1
else
    echo "Partition 1 already formatted as ext4. Skipping."
fi

# Verify partitions
echo ""
echo "Partition verification:"
lsblk "$DEVICE"
echo ""
blkid | grep nvme0n1

echo ""
echo "============================================"
echo "Partitioning complete!"
echo "============================================"
echo "Next steps:"
echo "  1. Run 02-network-reconfigure.sh to configure VLANs"
echo "  2. Run 03-zfs-pool-create.sh to create ZFS pool"
echo "============================================"
