# Phase 1 Success Criteria Checklist

## Overview

This checklist validates that all Phase 1 objectives have been met. Check off each item after verification.

---

## Cluster Health

### Cluster Membership
- [ ] Cluster `homelab-cluster` created successfully
- [ ] All 3 nodes visible in Proxmox Datacenter view (Web UI)
- [ ] Cluster quorum: 3/3 (expected votes = 3)
- [ ] Quorum threshold: 2 (majority)
- [ ] All nodes show as "online" in Web UI
- [ ] No red/yellow status indicators in cluster view

**Verification Command**:
```bash
pvecm status
pvecm nodes
```

**Expected Output**:
```
Cluster information
Name:             homelab-cluster
Config Version:   1
Nodes:            3
Expected votes:   3
Quorum:           2
Quorate:          Yes
```

---

### Corosync Configuration
- [ ] Corosync service running on all nodes
- [ ] Both Corosync links (Link 0 and Link 1) active
- [ ] Link 0 using VLAN 20 (10.0.20.0/24)
- [ ] Link 1 using VLAN 30 (10.0.30.0/24)
- [ ] No fencing events in cluster log (last 24 hours)
- [ ] No timeout errors in Corosync logs

**Verification Command**:
```bash
systemctl status corosync
corosync-cfgtool -s
journalctl -u corosync --since "1 day ago" | grep -i error
```

**Expected Output**:
```
Printing link status.
Link ID 0 udp
    addr            = 10.0.20.11
    status:
        nodeid  1:  localhost
        nodeid  2:  connected
        nodeid  3:  connected
Link ID 1 udp
    addr            = 10.0.30.11
    status:
        nodeid  1:  localhost
        nodeid  2:  connected
        nodeid  3:  connected
```

---

## Network Configuration

### VLAN Segmentation
- [ ] VLAN 10 (Management) configured on all nodes
- [ ] VLAN 20 (Corosync Link 0) configured on all nodes
- [ ] VLAN 30 (Corosync Link 1) configured on all nodes
- [ ] VLAN 40 (Replication) configured on all nodes
- [ ] vmbr0 bridge is VLAN-aware
- [ ] vmbr1 bridge is VLAN-aware

**Verification Command**:
```bash
ip addr show | grep vmbr
bridge vlan show
```

**Expected**: All VLAN interfaces present with correct IPs

---

### Network Connectivity
- [ ] All nodes can ping gateway (10.0.10.1)
- [ ] All nodes can ping each other on VLAN 10 (Management)
- [ ] All nodes can ping each other on VLAN 20 (Corosync Link 0)
- [ ] All nodes can ping each other on VLAN 30 (Corosync Link 1)
- [ ] All nodes can ping each other on VLAN 40 (Replication)
- [ ] DNS resolution working (can resolve google.com)
- [ ] No packet loss on inter-node pings

**Verification Command**:
```bash
# From pve1
ping -c 3 10.0.10.1
ping -c 3 10.0.20.12
ping -c 3 10.0.30.12
ping -c 3 10.0.40.12
nslookup google.com
```

---

## Storage Configuration

### ZFS Pools
- [ ] ZFS pool `rpool-local` created on pve1
- [ ] ZFS pool `rpool-local` created on pve2
- [ ] ZFS pool `rpool-local` created on pve3
- [ ] All pools show status: ONLINE
- [ ] No pool errors or warnings
- [ ] Pool health: 100% (no degraded or faulted devices)

**Verification Command**:
```bash
zpool status rpool-local
zpool list rpool-local
```

**Expected Output**:
```
pool: rpool-local
state: ONLINE
scan: none requested
config:

    NAME          STATE     READ WRITE CKSUM
    rpool-local   ONLINE       0     0     0
      nvme0n1p2   ONLINE       0     0     0
```

---

### ZFS Configuration
- [ ] Compression enabled: lz4
- [ ] Atime: off
- [ ] Recordsize: 128K
- [ ] ARC max: 16GB (17179869184 bytes)
- [ ] ARC min: 8GB (8589934592 bytes)
- [ ] Automatic snapshots configured (hourly)
- [ ] Snapshot retention: 24 hours

**Verification Command**:
```bash
zfs get compression,atime,recordsize rpool-local
cat /proc/spl/kstat/zfs/arcstats | grep -E '^c_max|^c_min'
cat /etc/cron.d/zfs-auto-snapshot
```

---

### Proxmox Storage Integration
- [ ] Storage `local-zfs` registered on pve1
- [ ] Storage `local-zfs` registered on pve2
- [ ] Storage `local-zfs` registered on pve3
- [ ] Content types: images, rootdir
- [ ] Thin provisioning enabled
- [ ] Storage visible in Proxmox Web UI

**Verification Command**:
```bash
pvesm status | grep local-zfs
pvesm list local-zfs
```

---

## High Availability

### HA Group Configuration
- [ ] HA group `Main-HA-Group` created
- [ ] All 3 nodes (pve1, pve2, pve3) in HA group
- [ ] All nodes have equal priority (100)
- [ ] Shutdown policy: conditional

**Verification Command**:
```bash
ha-manager groupconfig Main-HA-Group
```

**Expected Output**:
```
group: Main-HA-Group
    nodes pve1,pve2,pve3
    comment Main HA group for all three cluster nodes
```

---

### HA Services
- [ ] pve-ha-lrm service running on all nodes
- [ ] pve-ha-crm service running on all nodes
- [ ] HA services enabled on boot
- [ ] No HA errors in logs (last 24 hours)

**Verification Command**:
```bash
systemctl status pve-ha-lrm
systemctl status pve-ha-crm
journalctl -u pve-ha-lrm --since "1 day ago" | grep -i error
```

---

### Fencing Configuration
- [ ] Watchdog module loaded (softdog)
- [ ] Watchdog device exists (/dev/watchdog)
- [ ] Watchdog configured in HA LRM
- [ ] Fencing action: reboot

**Verification Command**:
```bash
lsmod | grep softdog
ls -l /dev/watchdog
cat /etc/default/pve-ha-lrm | grep WATCHDOG
```

---

## Replication

### Replication Framework
- [ ] Replication helper script installed: `/usr/local/bin/pve-add-replication`
- [ ] Replication guide created: `/root/replication-guide.txt`
- [ ] pvesr service running (if replication jobs exist)
- [ ] Replication network (VLAN 40) reachable between all nodes

**Verification Command**:
```bash
ls -l /usr/local/bin/pve-add-replication
cat /root/replication-guide.txt
ping -c 3 10.0.40.12
```

---

### Replication Test
- [ ] Test container created successfully
- [ ] Replication job created for test container
- [ ] Replication completes in < 60 seconds
- [ ] Replica verified on target node
- [ ] Test container cleaned up

**Verification Command**:
```bash
./validation/test-replication.sh
```

**Expected**: Test passes, replication completes in < 60 seconds

---

### Production Replication (Optional)
If you've added replication to production VMs:

- [ ] Replication jobs visible: `pvesr list`
- [ ] Replication status: OK or SYNCING
- [ ] No failed replication jobs
- [ ] Replication lag < 2 minutes

**Verification Command**:
```bash
pvesr list
pvesr status
journalctl -u pvesr
```

---

## VM and Container Deployment

### Ubuntu Server VMs ✅ COMPLETE

- [x] Ubuntu Server 24.04 LTS VM created on pve1 (VM 101, 10.0.10.200)
- [x] Ubuntu Server 24.04 LTS VM created on pve2 (VM 102, 10.0.10.201)
- [x] Ubuntu Server 24.04 LTS VM created on pve3 (VM 103, 10.0.10.202)
- [x] All VMs have network connectivity (static IPs, can ping gateway)
- [x] All VMs can reach each other on management network
- [x] VMs are stored on `local-zfs` storage
- [x] VMs have appropriate resource allocation (12GB RAM, 6 vCPUs each)

**Verification Command**:
```bash
# From Proxmox nodes
qm list
ssh admin@10.0.10.200  # ubuntu-pve01
```

**See**: [`DEPLOYMENT-COMPLETE.md`](/DEPLOYMENT-COMPLETE.md) for full details

---

### Docker Installation ✅ COMPLETE

- [x] Docker Engine 29.1.3 installed on all three Ubuntu Server VMs
- [x] Docker service running on all VMs
- [x] Docker Compose Plugin installed
- [x] Docker daemon accessible (can run `docker ps`)
- [x] hello-world test container verified on all VMs

**Verification Command**:
```bash
# From within each Ubuntu Server VM
ssh admin@10.0.10.200 "docker version"
ssh admin@10.0.10.200 "docker ps"
```

**Installation Script**: [`scripts/08-install-docker.sh`](/scripts/08-install-docker.sh)

---

### Tailscale Mesh VPN ✅ COMPLETE

- [x] Tailscale installed on all 3 Proxmox hosts
- [x] Tailscale installed on all 3 Ubuntu VMs
- [x] Mesh network configured (peer-to-peer)
- [x] All devices accessible via Tailscale IPs
- [x] Remote access verified from external devices

**Tailscale IPs**:
- pve1: 100.76.74.15
- pve2: 100.82.138.127
- pve3: 100.75.74.62
- ubuntu-pve01: 100.112.195.118
- ubuntu-pve02: 100.122.206.35
- ubuntu-pve03: 100.92.203.78

**Verification Command**:
```bash
# From any Tailscale device
tailscale status
ssh root@pve1
ssh admin@ubuntu-pve01
```

**See**: [`TAILSCALE-DEPLOYMENT.md`](/TAILSCALE-DEPLOYMENT.md) for full details

---

### Container Management Platform - PENDING

- [ ] Portainer or Rancher deployed and accessible
- [ ] Management platform can connect to all three Docker hosts
- [ ] All Docker hosts visible in management UI
- [ ] Can view containers across all nodes from single interface

**Next Step**: Deploy Portainer on one of the Ubuntu VMs

---

### Test Container Deployment ✅ VERIFIED

- [x] Test container (hello-world) deployed on all VMs
- [x] Container ran successfully
- [x] Container logs accessible
- [x] Docker networking functional

**Verification completed during installation**

---

## System Health

### Resource Usage
- [ ] CPU usage < 50% on all nodes (idle)
- [ ] Memory usage < 80% on all nodes
- [ ] ZFS ARC within configured limits
- [ ] Disk I/O healthy (no slow devices)

**Verification Command**:
```bash
top
free -h
zpool iostat -v
```

---

### Logs and Errors
- [ ] No critical errors in syslog (last 24 hours)
- [ ] No kernel panics
- [ ] No Corosync errors
- [ ] No pve-cluster errors
- [ ] No HA errors
- [ ] No ZFS errors

**Verification Command**:
```bash
journalctl -p err --since "1 day ago"
dmesg | grep -i error
zpool status
```

---

## Web UI Access

### Proxmox Web Interface
- [ ] Can access Web UI on pve1: https://10.0.10.11:8006
- [ ] Can access Web UI on pve2: https://10.0.10.12:8006
- [ ] Can access Web UI on pve3: https://10.0.10.13:8006
- [ ] Datacenter view shows all 3 nodes
- [ ] Cluster view shows quorum green
- [ ] No warning or error indicators

**Verification**: Open browser and check each URL

---

## Documentation and Scripts

### Project Files
- [ ] All scripts executable (`chmod +x scripts/*.sh`)
- [ ] Configuration files present in `config/`
- [ ] Documentation complete in `docs/`
- [ ] MCP task definitions in `mcp-tasks/`
- [ ] Validation scripts in `validation/`

**Verification Command**:
```bash
ls -l scripts/
ls -l config/
ls -l docs/
ls -l mcp-tasks/
ls -l validation/
```

---

## Final Validation

### Automated Tests
- [ ] Run `./validation/test-cluster-health.sh` - All tests pass
- [ ] Run `./validation/test-replication.sh` - Replication works
- [ ] No critical failures in either test

**Verification Command**:
```bash
cd /root/proxmox-cluster/validation
./test-cluster-health.sh
./test-replication.sh
```

---

## Success Declaration

If all items above are checked, Phase 1 is **COMPLETE** and the cluster is ready for production use!

### What You've Accomplished

- ✅ **High Availability**: 3-node cluster with dual-link Corosync
- ✅ **Storage**: ZFS pools with lz4 compression on all nodes
- ✅ **Replication**: Automated ZFS replication for data redundancy
- ✅ **Network**: VLAN segmentation for optimal traffic isolation
- ✅ **Resilience**: Watchdog fencing for automatic node recovery

---

## Next Steps

### Immediate Tasks

1. **Deploy Container Management Platform**
   - Deploy Portainer or Rancher on one Ubuntu VM
   - Connect to all three Docker hosts
   - Verify centralized management is working

2. **Create production containers**
   - Deploy containers to specific VMs based on requirements
   - Use Portainer/Rancher for centralized management
   - Document container placement strategy

3. **Configure VM Protection**
   - Add VMs to HA: `ha-manager add vm:<vmid> --group Main-HA-Group`
   - Enable replication: `pve-add-replication <vmid>`

4. **Set up monitoring**
   - Consider Prometheus + Grafana
   - Monitor cluster quorum, ZFS health, replication lag, Docker metrics

5. **Configure backups**
   - Plan Proxmox Backup Server (PBS) integration
   - Schedule regular ZFS snapshots for VMs
   - Document restore procedures

### Future Phases
- **Phase 2**: Container Management Platform (Portainer/Rancher) - IN PROGRESS
- **Phase 3**: 2.5GbE network upgrade (increase throughput)
- **Phase 4**: Container orchestration (Docker Swarm or Kubernetes) - optional
- **Phase 5**: IoT bridge with Raspberry Pi USB/IP (Zigbee dongle)
- **Phase 6**: Proxmox Backup Server (PBS) for comprehensive backups

---

## Celebrate!

Your Proxmox cluster is production-ready with enterprise-grade high availability, storage, and replication. Well done!

```
  ___                                  _
 / __|_  _ __ __ ___ ______  ___  ___| |
 \__ \ || / _/ _/ -_|_-<_-< (_-< (_-<_|
 |___/\_,_\__\__\___/__/__/ /__/ /__(_)

Phase 1: COMPLETE ✓
```
