# Troubleshooting Guide

## Common Issues and Solutions for Proxmox Cluster

This guide covers common issues encountered during and after Proxmox cluster setup, along with diagnostic steps and solutions.

---

## Table of Contents

1. [Cluster Issues](#cluster-issues)
2. [Network Issues](#network-issues)
3. [Storage Issues](#storage-issues)
4. [Replication Issues](#replication-issues)
5. [High Availability Issues](#high-availability-issues)
6. [Performance Issues](#performance-issues)
7. [Diagnostic Commands](#diagnostic-commands)

---

## Cluster Issues

### Issue: Cannot Create Cluster on pve1

**Symptoms**:
- `pvecm create` command fails
- Error: "cluster already exists" or "node already in a cluster"

**Diagnosis**:
```bash
pvecm status
ls /etc/pve/
```

**Solutions**:

1. **If node is in an old cluster**:
   ```bash
   # Stop cluster services
   systemctl stop pve-cluster corosync

   # Remove old cluster configuration
   rm /etc/pve/corosync.conf
   rm /etc/corosync/corosync.conf
   pmxcfs -l  # Force local mode

   # Restart services
   systemctl start pve-cluster
   ```

2. **If /etc/pve is corrupt**:
   ```bash
   systemctl stop pve-cluster
   pmxcfs -l
   rm -rf /var/lib/pve-cluster/*
   systemctl start pve-cluster
   ```

---

### Issue: Node Cannot Join Cluster

**Symptoms**:
- `pvecm add` hangs or times out
- Error: "Cannot connect to host"

**Diagnosis**:
```bash
# Test connectivity to pve1
ping -c 3 10.0.20.11
ssh root@10.0.20.11

# Check if corosync is running on pve1
ssh root@10.0.20.11 "systemctl status corosync"

# Verify firewall
iptables -L -n | grep 5405  # Corosync port
```

**Solutions**:

1. **Network connectivity issue**:
   - Verify VLAN 20 configuration on both nodes
   - Check switch VLAN settings
   - Test ping: `ping 10.0.20.11`

2. **Firewall blocking Corosync**:
   ```bash
   # Temporarily disable firewall for testing
   iptables -F

   # If that works, add permanent rules
   iptables -A INPUT -p udp --dport 5404:5405 -j ACCEPT
   iptables -A INPUT -p udp --dport 5406 -j ACCEPT
   ```

3. **SSH authentication issue**:
   - Ensure root login is enabled on pve1
   - Test: `ssh root@10.0.20.11`

---

### Issue: Quorum Lost After Node Reboot

**Symptoms**:
- `pvecm status` shows "Expected votes: 3, Total votes: 2"
- Cluster becomes read-only

**Diagnosis**:
```bash
pvecm status
corosync-cfgtool -s
```

**Solutions**:

1. **Wait for node to rejoin** (30-60 seconds after boot):
   ```bash
   # On the rebooted node
   systemctl status corosync pve-cluster

   # If not running, start manually
   systemctl start corosync pve-cluster
   ```

2. **Force quorum (EMERGENCY ONLY)**:
   ```bash
   # On a running node
   pvecm expected 2  # Temporarily lower expected votes

   # After missing node rejoins
   pvecm expected 3  # Restore expected votes
   ```

---

## Network Issues

### Issue: VLAN Interfaces Not Appearing

**Symptoms**:
- `ip addr show` doesn't show vmbr0.10, vmbr0.20, etc.
- Cannot ping other nodes on VLAN IPs

**Diagnosis**:
```bash
# Check interface configuration
cat /etc/network/interfaces

# Check if bridges exist
ip link show vmbr0
ip link show vmbr1

# Check VLAN awareness
bridge vlan show
```

**Solutions**:

1. **Bridge not VLAN-aware**:
   ```bash
   # Edit /etc/network/interfaces
   # Ensure bridge has: bridge-vlan-aware yes

   # Restart networking
   systemctl restart networking
   ```

2. **VLAN module not loaded**:
   ```bash
   # Load 8021q module
   modprobe 8021q
   echo "8021q" >> /etc/modules
   ```

3. **Switch VLAN not configured**:
   - Verify switch port is in trunk mode
   - Verify VLANs 10, 20, 30, 40 are allowed on trunk
   - Check switch VLAN database

---

### Issue: Cannot Reach Gateway

**Symptoms**:
- Nodes can ping each other but not gateway (10.0.10.1)
- No internet connectivity

**Diagnosis**:
```bash
# Check routing table
ip route show

# Test gateway
ping -c 3 10.0.10.1

# Check DNS
nslookup google.com
```

**Solutions**:

1. **Missing default route**:
   ```bash
   # Add default route
   ip route add default via 10.0.10.1

   # Make permanent in /etc/network/interfaces
   # Add under VLAN 10 config:
   # gateway 10.0.10.1
   ```

2. **Wrong VLAN for gateway**:
   - Verify gateway is on VLAN 10 (Management)
   - Check switch configuration

---

### Issue: High Latency on Corosync Links

**Symptoms**:
- Cluster logs show timeout warnings
- Nodes get fenced unnecessarily

**Diagnosis**:
```bash
# Test latency to other nodes
ping -c 100 10.0.20.12 | tail -1
ping -c 100 10.0.30.12 | tail -1

# Check Corosync status
corosync-cfgtool -s

# View Corosync logs
journalctl -u corosync | grep -i timeout
```

**Solutions**:

1. **Network congestion on heartbeat VLAN**:
   ```bash
   # Verify replication traffic is on VLAN 40, not 20/30
   iftop -i vmbr0.20  # Should show minimal traffic

   # Move any bulk traffic to appropriate VLAN
   ```

2. **Increase Corosync token timeout**:
   ```bash
   # Edit /etc/pve/corosync.conf
   # Under totem section:
   # token: 5000  (increase from 3000 to 5000ms)

   # Reload configuration on all nodes
   corosync-cfgtool -R
   ```

---

## Storage Issues

### Issue: ZFS Pool Won't Create

**Symptoms**:
- `zpool create` fails
- Error: "device is busy" or "device not found"

**Diagnosis**:
```bash
# Check if partition exists
lsblk /dev/nvme0n1

# Check if device is in use
lsof | grep nvme0n1
fuser -v /dev/nvme0n1p2

# Check existing ZFS pools
zpool list
```

**Solutions**:

1. **Device is busy**:
   ```bash
   # Unmount any filesystems
   umount /dev/nvme0n1p2

   # Stop any processes using device
   fuser -k /dev/nvme0n1p2

   # Try again
   ./scripts/03-zfs-pool-create.sh
   ```

2. **Old ZFS metadata**:
   ```bash
   # Wipe ZFS labels
   zpool labelclear -f /dev/nvme0n1p2

   # Re-run creation script
   ./scripts/03-zfs-pool-create.sh
   ```

---

### Issue: ZFS Pool Degraded

**Symptoms**:
- `zpool status` shows "DEGRADED" state
- Read/write errors in ZFS logs

**Diagnosis**:
```bash
# Check pool health
zpool status -v

# Check disk health
smartctl -a /dev/nvme0n1

# Check ZFS events
zpool events
```

**Solutions**:

1. **Temporary errors**:
   ```bash
   # Clear errors if disk is healthy
   zpool clear rpool-local
   ```

2. **Permanent disk failure**:
   ```bash
   # Backup data immediately
   zfs snapshot -r rpool-local@emergency-backup

   # Plan disk replacement
   # (Single-disk pool requires rebuilding, not resilver)
   ```

---

### Issue: ZFS Out of Space

**Symptoms**:
- VMs cannot start
- Error: "no space left on device"
- `zpool list` shows 100% capacity

**Diagnosis**:
```bash
# Check pool usage
zpool list
df -h /rpool-local

# Check datasets
zfs list -o space

# Check snapshots
zfs list -t snapshot
```

**Solutions**:

1. **Delete old snapshots**:
   ```bash
   # List snapshots by size
   zfs list -t snapshot -o name,used -s used

   # Delete old snapshots
   zfs destroy rpool-local@auto-20250101-0100
   ```

2. **Delete unused VMs**:
   ```bash
   # List VM disks
   zfs list | grep vm-

   # Remove VM through Proxmox UI or CLI
   qm destroy <vmid>
   ```

3. **Compression not enabled**:
   ```bash
   # Verify compression is on
   zfs get compression rpool-local

   # Enable if off
   zfs set compression=lz4 rpool-local
   ```

---

## Replication Issues

### Issue: Replication Jobs Fail

**Symptoms**:
- `pvesr status` shows failed jobs
- Replication lag increases

**Diagnosis**:
```bash
# Check replication status
pvesr status

# View replication logs
journalctl -u pvesr -n 100

# Test replication network
ping -c 3 10.0.40.12
```

**Solutions**:

1. **Network connectivity issue**:
   ```bash
   # Verify VLAN 40 is reachable
   ping 10.0.40.12
   ping 10.0.40.13

   # Check firewall (ZFS uses SSH on port 22)
   ssh root@10.0.40.12
   ```

2. **Target pool offline**:
   ```bash
   # On target node, check pool status
   zpool status rpool-local

   # If degraded, fix pool first
   ```

3. **Snapshot mismatch**:
   ```bash
   # List snapshots on source
   zfs list -t snapshot | grep <vmid>

   # List snapshots on target
   ssh root@10.0.40.12 "zfs list -t snapshot | grep <vmid>"

   # If out of sync, delete replication job and recreate
   pvesr delete <job-id>
   pve-add-replication <vmid>
   ```

---

### Issue: Replication Lag High

**Symptoms**:
- Replication takes > 5 minutes
- `pvesr status` shows "SYNCING" for extended period

**Diagnosis**:
```bash
# Check replication status
pvesr status

# Check network bandwidth
iftop -i vmbr1.40

# Check disk I/O
iostat -x 5
```

**Solutions**:

1. **Network bandwidth saturated**:
   ```bash
   # Reduce rate limit in replication config
   # Edit /etc/pve/replication.cfg
   # rate: 50  (reduce from 100 to 50 MB/s)

   # Restart pvesr
   systemctl restart pvesr
   ```

2. **Disk I/O bottleneck**:
   ```bash
   # Check if VMs are causing heavy I/O
   iotop

   # Consider staggering replication schedules
   # Edit /etc/pve/replication.cfg
   # Change schedule from */1 to */5 for some VMs
   ```

---

## High Availability Issues

### Issue: VMs Don't Failover

**Symptoms**:
- Node fails but VMs don't start on other nodes
- HA manager shows errors

**Diagnosis**:
```bash
# Check HA status
ha-manager status

# View HA logs
journalctl -u pve-ha-lrm -n 100
journalctl -u pve-ha-crm -n 100

# Check if VM is in HA group
ha-manager config | grep <vmid>
```

**Solutions**:

1. **VM not managed by HA**:
   ```bash
   # Add VM to HA
   ha-manager add vm:<vmid> --group Main-HA-Group
   ```

2. **Replicated storage not available**:
   ```bash
   # Verify replication completed
   pvesr status | grep <vmid>

   # Check ZFS pool on target node
   ssh root@10.0.40.12 "zpool status"
   ```

3. **Fencing failed**:
   ```bash
   # Check watchdog
   lsmod | grep softdog
   ls -l /dev/watchdog

   # Reload watchdog if missing
   modprobe softdog
   ```

---

### Issue: Watchdog Not Working

**Symptoms**:
- Nodes don't reboot when fenced
- Hung nodes remain in cluster

**Diagnosis**:
```bash
# Check watchdog module
lsmod | grep watchdog

# Check watchdog device
ls -l /dev/watchdog

# Test watchdog
wdctl
```

**Solutions**:

1. **Module not loaded**:
   ```bash
   # Load softdog module
   modprobe softdog
   echo "softdog" >> /etc/modules

   # Verify
   lsmod | grep softdog
   ```

2. **Watchdog daemon not configured**:
   ```bash
   # Check HA LRM config
   cat /etc/default/pve-ha-lrm

   # Should contain:
   # WATCHDOG_MODULE=softdog

   # Restart HA services
   systemctl restart pve-ha-lrm pve-ha-crm
   ```

---

## Performance Issues

### Issue: High CPU Usage

**Symptoms**:
- Cluster nodes at 90%+ CPU
- VMs slow or unresponsive

**Diagnosis**:
```bash
# Check overall CPU
top

# Check per-VM CPU
qm list
qm config <vmid>

# Check ZFS ARC usage
arc_summary | grep "ARC size"
```

**Solutions**:

1. **VM using excessive CPU**:
   ```bash
   # Limit VM CPU usage
   qm set <vmid> -cores 2 -cpulimit 0.5  # 50% of 2 cores
   ```

2. **ZFS ARC too large**:
   ```bash
   # Check ARC size
   cat /proc/spl/kstat/zfs/arcstats | grep -E "^size|^c_max"

   # Reduce ARC max if needed
   echo 8589934592 > /sys/module/zfs/parameters/zfs_arc_max  # 8GB
   ```

---

### Issue: High Memory Usage

**Symptoms**:
- OOM (Out of Memory) errors
- Kernel kills processes

**Diagnosis**:
```bash
# Check memory
free -h

# Check ZFS ARC
arc_summary | head -n 20

# Check VM memory allocation
qm list
```

**Solutions**:

1. **ZFS ARC too large**:
   ```bash
   # Set lower ARC max
   echo "options zfs zfs_arc_max=8589934592" > /etc/modprobe.d/zfs.conf

   # Reboot or reload ZFS module
   reboot
   ```

2. **VMs over-allocated**:
   ```bash
   # Reduce VM memory
   qm set <vmid> -memory 2048  # 2GB instead of 4GB
   ```

---

## Diagnostic Commands

### Cluster Health

```bash
# Cluster status
pvecm status

# Cluster nodes
pvecm nodes

# Corosync status
corosync-cfgtool -s

# Corosync membership
corosync-cmapctl | grep members

# Cluster logs
journalctl -u corosync -f
journalctl -u pve-cluster -f
```

### Network Diagnostics

```bash
# Show all interfaces
ip addr show

# Show routing table
ip route show

# Show bridges
brctl show

# Show VLANs
bridge vlan show

# Test connectivity
ping -c 3 <ip>
mtr <ip>  # Continuous ping with route trace

# Monitor bandwidth
iftop -i <interface>
```

### Storage Diagnostics

```bash
# ZFS pool status
zpool status

# ZFS pool I/O stats
zpool iostat -v 5

# ZFS datasets
zfs list

# ZFS snapshots
zfs list -t snapshot

# ZFS ARC stats
arc_summary

# Disk health
smartctl -a /dev/nvme0n1
```

### Replication Diagnostics

```bash
# Replication status
pvesr status

# Replication jobs
pvesr list

# Replication logs
journalctl -u pvesr -f
```

### HA Diagnostics

```bash
# HA status
ha-manager status

# HA configuration
ha-manager config

# HA groups
ha-manager groupconfig

# HA logs
journalctl -u pve-ha-lrm -f
journalctl -u pve-ha-crm -f
```

---

## Emergency Recovery

### Complete Cluster Failure (All Nodes Down)

1. **Power on one node (e.g., pve1)**
2. **Force quorum**:
   ```bash
   pvecm expected 1
   ```
3. **Start VMs manually**:
   ```bash
   qm list
   qm start <vmid>
   ```
4. **Bring up other nodes**
5. **Restore quorum**:
   ```bash
   pvecm expected 3
   ```

### Split-Brain Recovery

1. **Identify majority partition** (2 out of 3 nodes)
2. **Shutdown minority partition** (1 node)
3. **Verify quorum on majority**:
   ```bash
   pvecm status  # Should show quorate: Yes
   ```
4. **Fix network issue** that caused split
5. **Rejoin minority node**:
   ```bash
   systemctl restart corosync pve-cluster
   ```

---

## Getting Help

If issues persist:

1. **Check Proxmox logs**: `/var/log/pve/` and `journalctl`
2. **Proxmox Forum**: https://forum.proxmox.com/
3. **Proxmox Documentation**: https://pve.proxmox.com/pve-docs/
4. **Community Discord/Reddit**: Active homelab communities

Always include:
- Proxmox version: `pveversion`
- Error messages from logs
- Output of diagnostic commands
- What you've already tried
