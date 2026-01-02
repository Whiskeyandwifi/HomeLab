# Phase 1 Implementation Guide

## Detailed Step-by-Step Instructions for Proxmox Cluster Setup

This guide provides comprehensive instructions for implementing Phase 1 of the Proxmox VE cluster, transforming three standalone nodes into a highly available cluster with ZFS storage and automated replication.

---

## Prerequisites

Before beginning, ensure you have:

- [ ] 3x Reatan S8 Mini PCs with Proxmox VE 8.x installed
- [ ] 1GbE network switch with VLAN support
- [ ] SSH access to all nodes as root
- [ ] Static IP addresses configured (or DHCP with reservations)
- [ ] Network cables connected to both eno1 and eno2 on each node
- [ ] Backup of any existing data (partitioning will destroy data!)

---

## Implementation Overview

The implementation consists of 7 sequential steps:

1. **Partition NVMe Drives** (All nodes)
2. **Configure Network VLANs** (All nodes)
3. **Create ZFS Storage Pools** (All nodes)
4. **Initialize Cluster** (pve1 only)
5. **Join Cluster** (pve2, pve3)
6. **Configure High Availability** (Any node)
7. **Set Up Replication** (Any node)

---

## Step 1: Partition NVMe Drives

**Objective**: Create a 100GB partition for the OS and a 900GB partition for ZFS storage.

**CRITICAL**: This step is DESTRUCTIVE. All existing data on `/dev/nvme0n1` will be lost.

### On Each Node (pve1, pve2, pve3):

1. **Copy project files** to the node:
   ```bash
   mkdir -p /root/proxmox-cluster
   cd /root/proxmox-cluster
   # Upload scripts and config directories here
   ```

2. **Run the partitioning script**:
   ```bash
   chmod +x scripts/01-partition-nvme.sh
   ./scripts/01-partition-nvme.sh
   ```

3. **Review the confirmation prompt**:
   ```
   WARNING: This will DESTROY all data on /dev/nvme0n1
   Are you sure you want to proceed? (yes/no):
   ```

   Type `yes` and press Enter.

4. **Verify partitioning**:
   ```bash
   lsblk /dev/nvme0n1
   ```

   Expected output:
   ```
   NAME        SIZE TYPE MOUNTPOINT
   nvme0n1     1TB  disk
   ├─nvme0n1p1 100G part /
   └─nvme0n1p2 900G part
   ```

5. **Reboot if necessary**:
   If the OS partition was modified, reboot to ensure kernel recognizes new layout:
   ```bash
   reboot
   ```

### Troubleshooting

- **Error: Device is busy**
  - Unmount all partitions: `umount /dev/nvme0n1p*`
  - Stop any VMs/containers using the disk

- **Error: Partition table not recognized**
  - Run `partprobe /dev/nvme0n1` to force kernel to re-read partition table

---

## Step 2: Configure Network VLANs

**Objective**: Set up VLAN-aware bridges and configure IP addresses for management, Corosync, and replication networks.

### On Each Node (pve1, pve2, pve3):

1. **Run the network configuration script**:
   ```bash
   ./scripts/02-network-reconfigure.sh
   ```

2. **Review the IP configuration**:
   The script will detect the hostname and assign the appropriate IPs:

   **For pve1**:
   ```
   Management (VLAN 10): 10.0.10.11/24
   Corosync Link 0 (VLAN 20): 10.0.20.11/24
   Corosync Link 1 (VLAN 30): 10.0.30.11/24
   Replication (VLAN 40): 10.0.40.11/24
   ```

   **For pve2**:
   ```
   Management (VLAN 10): 10.0.10.12/24
   Corosync Link 0 (VLAN 20): 10.0.20.12/24
   Corosync Link 1 (VLAN 30): 10.0.30.12/24
   Replication (VLAN 40): 10.0.40.12/24
   ```

   **For pve3**:
   ```
   Management (VLAN 10): 10.0.10.13/24
   Corosync Link 0 (VLAN 20): 10.0.20.13/24
   Corosync Link 1 (VLAN 30): 10.0.30.13/24
   Replication (VLAN 40): 10.0.40.13/24
   ```

3. **Apply network configuration**:
   When prompted "Apply network configuration now? (yes/no):", type `yes`.

   **WARNING**: This will restart networking and may temporarily disconnect your SSH session.

4. **Wait for network to stabilize** (30 seconds).

5. **Reconnect via SSH** using the new management IP if necessary.

6. **Verify network connectivity**:
   ```bash
   # Check all interfaces are up
   ip addr show

   # Verify VLAN interfaces exist
   ip addr show | grep vmbr0
   ip addr show | grep vmbr1

   # Test gateway
   ping -c 3 10.0.10.1
   ```

7. **Test inter-node connectivity** (after all nodes are configured):
   ```bash
   # From pve1, test connectivity to pve2 and pve3 on all VLANs
   ping -c 2 10.0.10.12  # Management
   ping -c 2 10.0.20.12  # Link 0
   ping -c 2 10.0.30.12  # Link 1
   ping -c 2 10.0.40.12  # Replication

   ping -c 2 10.0.10.13
   ping -c 2 10.0.20.13
   ping -c 2 10.0.30.13
   ping -c 2 10.0.40.13
   ```

### Troubleshooting

- **Cannot reach gateway after reconfiguration**:
  - Check `/etc/network/interfaces` for syntax errors
  - Restart networking: `systemctl restart networking`
  - Check interface status: `ip link show`

- **VLAN interfaces not appearing**:
  - Verify switch supports VLANs and has them configured
  - Check bridge VLAN awareness: `bridge vlan show`

- **Cannot ping other nodes**:
  - Verify physical connectivity (cables)
  - Check switch VLAN configuration
  - Verify firewall rules: `iptables -L -n`

---

## Step 3: Create ZFS Storage Pools

**Objective**: Create a ZFS pool on the 900GB partition with optimal settings for VM storage.

### On Each Node (pve1, pve2, pve3):

1. **Run the ZFS pool creation script**:
   ```bash
   ./scripts/03-zfs-pool-create.sh
   ```

2. **Verify pool creation**:
   ```bash
   zpool status rpool-local
   ```

   Expected output:
   ```
   pool: rpool-local
   state: ONLINE
   scan: none requested
   config:

       NAME          STATE     READ WRITE CKSUM
       rpool-local   ONLINE       0     0     0
         nvme0n1p2   ONLINE       0     0     0
   ```

3. **Check pool properties**:
   ```bash
   zfs get compression,atime,recordsize rpool-local
   ```

   Expected output:
   ```
   NAME         PROPERTY    VALUE
   rpool-local  compression lz4
   rpool-local  atime       off
   rpool-local  recordsize  128K
   ```

4. **Verify Proxmox storage registration**:
   ```bash
   pvesm status | grep local-zfs
   ```

   Expected output:
   ```
   local-zfs  zfspool  1        838860800  0   838860800  0.00%
   ```

### Troubleshooting

- **Error: Pool already exists**:
  - Destroy old pool: `zpool destroy rpool-local`
  - Re-run script

- **Error: Cannot open /dev/nvme0n1p2**:
  - Verify partition exists: `ls -l /dev/nvme0n1p2`
  - Run partitioning script again

- **ZFS ARC not configured**:
  - Check `/etc/modprobe.d/zfs.conf` for ARC limits
  - Reboot or reload ZFS module: `modprobe -r zfs && modprobe zfs`

---

## Step 4: Initialize Cluster (pve1 Only)

**Objective**: Create the Proxmox cluster on pve1 with dual-link Corosync configuration.

### On pve1:

1. **Run the cluster initialization script**:
   ```bash
   ./scripts/04-cluster-init.sh
   ```

2. **Verify cluster creation**:
   ```bash
   pvecm status
   ```

   Expected output:
   ```
   Cluster information
   ───────────────────
   Name:             homelab-cluster
   Config Version:   1
   Cluster ID:       ...
   Quorum information
   ──────────────────
   Date:             ...
   Quorum provider:  corosync_votequorum
   Nodes:            1
   Node ID:          0x00000001
   Ring ID:          1.1
   Quorate:          Yes

   Votequorum information
   ──────────────────────
   Expected votes:   1
   Highest expected: 1
   Total votes:      1
   Quorum:           1
   ```

3. **Verify Corosync links**:
   ```bash
   corosync-cfgtool -s
   ```

   Expected output:
   ```
   Printing link status.
   Link ID 0 udp
       addr            = 10.0.20.11
       status:
           nodeid  1:  localhost
   Link ID 1 udp
       addr            = 10.0.30.11
       status:
           nodeid  1:  localhost
   ```

4. **View Corosync configuration**:
   ```bash
   cat /etc/pve/corosync.conf
   ```

5. **Save join information**:
   The script will display join instructions for pve2 and pve3. Keep this terminal open or save the output.

### Troubleshooting

- **Error: Cluster already exists**:
  - Check if node is already in a cluster: `pvecm status`
  - Remove from old cluster if necessary (requires careful steps)

- **Corosync link not active**:
  - Verify IP addresses: `ip addr show | grep 10.0.20`
  - Check firewall: `iptables -L -n | grep 5405` (Corosync port)

---

## Step 5: Join Cluster (pve2 and pve3)

**Objective**: Add pve2 and pve3 to the cluster created on pve1.

### On pve2:

1. **Run the cluster join script**:
   ```bash
   ./scripts/05-cluster-join.sh
   ```

2. **Enter root password** when prompted:
   ```
   Please enter superuser (root) password for '10.0.20.11':
   ```

3. **Wait for cluster synchronization** (15-30 seconds).

4. **Verify cluster membership**:
   ```bash
   pvecm status
   ```

   Expected nodes: 2 (pve1, pve2)
   Expected votes: 2
   Quorum: 2

5. **Check cluster nodes**:
   ```bash
   pvecm nodes
   ```

   Expected output:
   ```
   Membership information
   ─────────────────────────
   Nodeid   Votes  Name
   0x00000001   1   pve1
   0x00000002   1   pve2 (local)
   ```

### On pve3:

Repeat the same steps as pve2.

After pve3 joins, verify all three nodes:

```bash
pvecm status
```

Expected:
- Nodes: 3
- Expected votes: 3
- Quorum: 2
- Quorate: Yes

```bash
pvecm nodes
```

Expected output:
```
Membership information
─────────────────────────
Nodeid   Votes  Name
0x00000001   1   pve1
0x00000002   1   pve2
0x00000003   1   pve3 (local)
```

### Troubleshooting

- **Cannot connect to pve1**:
  - Verify network connectivity: `ping 10.0.20.11`
  - Check firewall on pve1
  - Verify Corosync is running on pve1: `systemctl status corosync`

- **Cluster join hangs**:
  - Check SSH connectivity: `ssh root@10.0.20.11`
  - Verify pve1 cluster is healthy: `pvecm status` on pve1

- **Quorum not achieved after join**:
  - Wait 30 seconds for cluster sync
  - Restart corosync on all nodes: `systemctl restart corosync pve-cluster`

---

## Step 6: Configure High Availability

**Objective**: Set up the HA group and configure fencing for automatic failover.

### On Any Node (typically pve1):

1. **Run the HA configuration script**:
   ```bash
   ./scripts/06-ha-config.sh
   ```

2. **Verify HA group creation**:
   ```bash
   ha-manager groupconfig Main-HA-Group
   ```

   Expected output:
   ```
   group: Main-HA-Group
      nodes pve1,pve2,pve3
      comment Main HA group for all three cluster nodes
   ```

3. **Check HA manager status**:
   ```bash
   systemctl status pve-ha-lrm
   systemctl status pve-ha-crm
   ```

   Both should be active (running).

4. **Verify watchdog**:
   ```bash
   lsmod | grep softdog
   ls -l /dev/watchdog
   ```

   Expected: softdog module loaded and /dev/watchdog device exists.

### Troubleshooting

- **HA services not running**:
  - Start services: `systemctl start pve-ha-lrm pve-ha-crm`
  - Enable on boot: `systemctl enable pve-ha-lrm pve-ha-crm`

- **Watchdog device missing**:
  - Load module: `modprobe softdog`
  - Add to modules: `echo "softdog" >> /etc/modules`

---

## Step 7: Set Up Replication

**Objective**: Configure ZFS replication framework and create helper tools.

### On Any Node (typically pve1):

1. **Run the replication setup script**:
   ```bash
   ./scripts/07-replication-setup.sh
   ```

2. **Test replication network connectivity**:
   The script will automatically test ping to other nodes on VLAN 40.

   Verify all nodes are reachable:
   ```bash
   # From pve1
   ping -c 2 10.0.40.12
   ping -c 2 10.0.40.13
   ```

3. **Read the replication guide**:
   ```bash
   cat /root/replication-guide.txt
   ```

4. **Create a test container** (optional):
   ```bash
   pct create 100 local:vztmpl/debian-11-standard_11.0-1_amd64.tar.gz \
     --hostname test-replication \
     --memory 512 \
     --net0 name=eth0,bridge=vmbr0,ip=dhcp \
     --storage local-zfs
   ```

5. **Add replication to test container**:
   ```bash
   pve-add-replication 100
   ```

6. **Verify replication status**:
   ```bash
   pvesr list
   pvesr status
   ```

7. **Monitor replication logs**:
   ```bash
   journalctl -u pvesr -f
   ```

### Troubleshooting

- **Replication network unreachable**:
  - Verify VLAN 40 interfaces: `ip addr show | grep 10.0.40`
  - Check switch VLAN configuration

- **Replication job fails**:
  - Check ZFS pool status: `zpool status`
  - Verify storage configuration: `pvesm status`
  - Review logs: `journalctl -u pvesr`

---

## Post-Implementation Validation

After completing all steps, run the validation scripts:

1. **Test cluster health**:
   ```bash
   cd /root/proxmox-cluster/validation
   ./test-cluster-health.sh
   ```

2. **Test replication**:
   ```bash
   ./test-replication.sh
   ```

3. **Review success criteria**:
   ```bash
   cat success-criteria.md
   ```

Check off each item in the success criteria checklist.

---

## Success Criteria Checklist

- [ ] All 3 nodes visible in Proxmox Datacenter view (Web UI)
- [ ] Cluster quorum: 3/3 votes
- [ ] Both Corosync links active (Link 0 and Link 1)
- [ ] No fencing events in cluster log
- [ ] ZFS pool "rpool-local" online on all nodes
- [ ] ZFS compression enabled (lz4)
- [ ] Test container replication completes in < 60 seconds
- [ ] Automatic snapshots created
- [ ] HA group "Main-HA-Group" configured with all nodes
- [ ] Watchdog fencing operational
- [ ] All VLANs reachable from all nodes

---

## Next Steps

Once Phase 1 is complete:

1. **Create production VMs/containers**
2. **Add VMs to HA management**: `ha-manager add vm:<vmid> --group Main-HA-Group`
3. **Set up monitoring** (Prometheus, Grafana)
4. **Plan Phase 2**: 2.5GbE network upgrade
5. **Plan Phase 3**: Twingate/Tailscale secure remote access

---

## Support

If you encounter issues not covered in this guide, refer to:
- `docs/troubleshooting.md`
- Proxmox official documentation: https://pve.proxmox.com/pve-docs/
- Proxmox community forum: https://forum.proxmox.com/
