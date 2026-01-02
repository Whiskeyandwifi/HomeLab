# Network Topology Diagrams

## Physical Network Topology

```
                          ┌─────────────────────┐
                          │   Gateway Router    │
                          │    10.0.10.1        │
                          └──────────┬──────────┘
                                     │
                          ┌──────────┴──────────┐
                          │   1GbE Switch       │
                          │   (VLAN-Aware)      │
                          │                     │
                          │  VLANs: 10,20,30,40 │
                          └──┬────────┬────────┬┘
                             │        │        │
                ┌────────────┴───┐    │    ┌───┴────────────┐
                │                │    │    │                │
           ┌────▼─────┐    ┌────▼────▼┐   ┌▼────────┐
           │   pve1   │    │   pve2   │   │  pve3   │
           │          │    │          │   │         │
           │  eno1 ───┼────┤  eno1    │   │ eno1 ───┤
           │  eno2 ───┼────┤  eno2    │   │ eno2 ───┤
           └──────────┘    └──────────┘   └─────────┘
             Node 1          Node 2         Node 3
```

---

## VLAN Segmentation

```
╔═══════════════════════════════════════════════════════════════╗
║                         Switch VLANs                          ║
╠═══════════════════════════════════════════════════════════════╣
║                                                               ║
║  ┌───────────────────────────────────────────────────────┐   ║
║  │ VLAN 10: Management                                   │   ║
║  │ Subnet: 10.0.10.0/24                                  │   ║
║  │ Gateway: 10.0.10.1                                    │   ║
║  │ Purpose: Web UI, API, SSH, General Management         │   ║
║  │ Nodes:   pve1 (.11), pve2 (.12), pve3 (.13)           │   ║
║  └───────────────────────────────────────────────────────┘   ║
║                                                               ║
║  ┌───────────────────────────────────────────────────────┐   ║
║  │ VLAN 20: Corosync Link 0                              │   ║
║  │ Subnet: 10.0.20.0/24                                  │   ║
║  │ Purpose: Primary cluster heartbeat                    │   ║
║  │ Nodes:   pve1 (.11), pve2 (.12), pve3 (.13)           │   ║
║  │ Critical: Low latency required (< 10ms)               │   ║
║  └───────────────────────────────────────────────────────┘   ║
║                                                               ║
║  ┌───────────────────────────────────────────────────────┐   ║
║  │ VLAN 30: Corosync Link 1                              │   ║
║  │ Subnet: 10.0.30.0/24                                  │   ║
║  │ Purpose: Secondary cluster heartbeat (redundancy)     │   ║
║  │ Nodes:   pve1 (.11), pve2 (.12), pve3 (.13)           │   ║
║  │ Critical: Low latency required (< 10ms)               │   ║
║  └───────────────────────────────────────────────────────┘   ║
║                                                               ║
║  ┌───────────────────────────────────────────────────────┐   ║
║  │ VLAN 40: Replication                                  │   ║
║  │ Subnet: 10.0.40.0/24                                  │   ║
║  │ Purpose: ZFS replication traffic (bulk data)          │   ║
║  │ Nodes:   pve1 (.11), pve2 (.12), pve3 (.13)           │   ║
║  │ Bandwidth: High (up to 100 MB/s per job)              │   ║
║  └───────────────────────────────────────────────────────┘   ║
║                                                               ║
╚═══════════════════════════════════════════════════════════════╝
```

---

## Node Interface Configuration

### pve1 Interface Layout

```
┌─────────────────────────────────────────────────┐
│                    pve1                         │
│  Hostname: pve1                                 │
│  Node ID: 1                                     │
├─────────────────────────────────────────────────┤
│                                                 │
│  ┌──────────────┐         ┌──────────────┐     │
│  │ eno1         │         │ eno2         │     │
│  │ (1GbE)       │         │ (1GbE)       │     │
│  └──────┬───────┘         └──────┬───────┘     │
│         │                        │             │
│    ┌────▼─────┐            ┌─────▼────┐        │
│    │  vmbr0   │            │  vmbr1   │        │
│    │ (bridge) │            │ (bridge) │        │
│    │VLAN-aware│            │VLAN-aware│        │
│    └────┬─────┘            └─────┬────┘        │
│         │                        │             │
│    ┌────┴─────┬──────┐     ┌─────┴────┬─────┐ │
│    │          │      │     │          │     │ │
│ VLAN 10   VLAN 20  ...  VLAN 30   VLAN 40 ... │
│ .10.11    .20.11        .30.11    .40.11     │
│ Mgmt      Link0         Link1     Repl       │
└─────────────────────────────────────────────────┘
```

### pve2 Interface Layout

```
┌─────────────────────────────────────────────────┐
│                    pve2                         │
│  Hostname: pve2                                 │
│  Node ID: 2                                     │
├─────────────────────────────────────────────────┤
│                                                 │
│  ┌──────────────┐         ┌──────────────┐     │
│  │ eno1         │         │ eno2         │     │
│  │ (1GbE)       │         │ (1GbE)       │     │
│  └──────┬───────┘         └──────┬───────┘     │
│         │                        │             │
│    ┌────▼─────┐            ┌─────▼────┐        │
│    │  vmbr0   │            │  vmbr1   │        │
│    │ (bridge) │            │ (bridge) │        │
│    │VLAN-aware│            │VLAN-aware│        │
│    └────┬─────┘            └─────┬────┘        │
│         │                        │             │
│    ┌────┴─────┬──────┐     ┌─────┴────┬─────┐ │
│    │          │      │     │          │     │ │
│ VLAN 10   VLAN 20  ...  VLAN 30   VLAN 40 ... │
│ .10.12    .20.12        .30.12    .40.12     │
│ Mgmt      Link0         Link1     Repl       │
└─────────────────────────────────────────────────┘
```

### pve3 Interface Layout

```
┌─────────────────────────────────────────────────┐
│                    pve3                         │
│  Hostname: pve3                                 │
│  Node ID: 3                                     │
├─────────────────────────────────────────────────┤
│                                                 │
│  ┌──────────────┐         ┌──────────────┐     │
│  │ eno1         │         │ eno2         │     │
│  │ (1GbE)       │         │ (1GbE)       │     │
│  └──────┬───────┘         └──────┬───────┘     │
│         │                        │             │
│    ┌────▼─────┐            ┌─────▼────┐        │
│    │  vmbr0   │            │  vmbr1   │        │
│    │ (bridge) │            │ (bridge) │        │
│    │VLAN-aware│            │VLAN-aware│        │
│    └────┬─────┘            └─────┬────┘        │
│         │                        │             │
│    ┌────┴─────┬──────┐     ┌─────┴────┬─────┐ │
│    │          │      │     │          │     │ │
│ VLAN 10   VLAN 20  ...  VLAN 30   VLAN 40 ... │
│ .10.13    .20.13        .30.13    .40.13     │
│ Mgmt      Link0         Link1     Repl       │
└─────────────────────────────────────────────────┘
```

---

## Corosync Dual-Link Topology

```
                  ┌──────────────────┐
                  │  Cluster Quorum  │
                  │  (Corosync)      │
                  └────────┬─────────┘
                           │
          ┌────────────────┼────────────────┐
          │                │                │
     ┌────▼────┐      ┌────▼────┐      ┌────▼────┐
     │  pve1   │      │  pve2   │      │  pve3   │
     │ Vote: 1 │      │ Vote: 1 │      │ Vote: 1 │
     └────┬────┘      └────┬────┘      └────┬────┘
          │                │                │
          │                │                │
    ┌─────┴────────────────┴────────────────┴─────┐
    │                                              │
    │          Corosync Link 0 (VLAN 20)           │
    │          Primary Heartbeat Network           │
    │          10.0.20.11 ↔ 10.0.20.12 ↔ 10.0.20.13│
    │                                              │
    └──────────────────────────────────────────────┘

    ┌──────────────────────────────────────────────┐
    │                                              │
    │          Corosync Link 1 (VLAN 30)           │
    │          Secondary Heartbeat Network         │
    │          10.0.30.11 ↔ 10.0.30.12 ↔ 10.0.30.13│
    │          (Automatic Failover)                │
    │                                              │
    └──────────────────────────────────────────────┘

  Quorum: 2 out of 3 nodes required
  Mode: Passive (both links active, auto-failover)
```

---

## ZFS Replication Topology

```
┌─────────────────────────────────────────────────────────────┐
│               ZFS Replication (VLAN 40)                     │
│               10.0.40.0/24 Network                          │
└─────────────────────────────────────────────────────────────┘

    ┌──────────┐           ┌──────────┐           ┌──────────┐
    │   pve1   │           │   pve2   │           │   pve3   │
    │ 10.0.40  │           │ 10.0.40  │           │ 10.0.40  │
    │   .11    │           │   .12    │           │   .13    │
    └────┬─────┘           └─────┬────┘           └────┬─────┘
         │                       │                     │
         │   ┌───────────────────┼─────────────────────┤
         │   │                   │                     │
         │   │  Replication Jobs (Bidirectional):     │
         │   │                   │                     │
         └───┼──► pve1 → pve2 ◄──┼─────────────────────┤
             │                   │                     │
         ┌───┼──► pve1 → pve3 ◄──┼─────────────────────┘
         │   │                   │
         │   └───► pve2 → pve3 ◄─┘
         │
         └─────► Schedule: */1 (every 1 minute)
                 Rate Limit: 100 MB/s per job
                 Snapshots: Automatic (hourly)
                 Retention: 24 hours

Result: Each VM/Container replicated to all other nodes
```

---

## Storage Architecture (Per Node)

```
┌────────────────────────────────────────────────────┐
│              Physical Storage Layout               │
│                  (Each Node)                       │
└────────────────────────────────────────────────────┘

    /dev/nvme0n1 (1TB NVMe SSD)
    │
    ├─ nvme0n1p1 (100GB) ──► ext4 filesystem
    │                         Mounted: /
    │                         Purpose: Proxmox OS, /boot, system
    │
    └─ nvme0n1p2 (900GB) ──► ZFS Pool: rpool-local
                              Mounted: /rpool-local
                              Purpose: VM disks, container rootfs

┌────────────────────────────────────────────────────┐
│          ZFS Pool Configuration                    │
└────────────────────────────────────────────────────┘

    rpool-local (zfspool)
    │
    ├─ Compression: lz4 (1.5-2x ratio typical)
    ├─ Atime: off (performance)
    ├─ Recordsize: 128K (optimal for VMs)
    ├─ ARC Max: 16GB (50% of 32GB RAM)
    ├─ ARC Min: 8GB (25% of 32GB RAM)
    │
    └─ Contents:
       ├─ VM Disks (qcow2, raw images)
       ├─ Container Filesystems
       └─ Snapshots (automatic hourly, 24h retention)

┌────────────────────────────────────────────────────┐
│          Proxmox Storage View                      │
└────────────────────────────────────────────────────┘

    Storage ID: local-zfs
    Type: ZFS
    Content: images, rootdir
    Nodes: pve1, pve2, pve3
    Thin Provisioning: Enabled
    Shared: No (local to each node, replicated via ZFS)
```

---

## Data Flow Diagram

### VM Replication Flow

```
┌─────────────────────────────────────────────────────────────┐
│  Step 1: VM Running on pve1                                 │
└─────────────────────────────────────────────────────────────┘

    pve1: rpool-local/vm-100-disk-0
           │
           ▼
    ZFS creates snapshot: auto-20250101-0100
           │
           ▼
    Calculate delta since last snapshot
           │
           ▼
    Send delta over VLAN 40 (10.0.40.11 → 10.0.40.12)
           │
           ▼
    pve2: Receive and apply delta
           │
           ▼
    pve2: rpool-local/vm-100-disk-0 (replica)

    Time: < 60 seconds for typical VM changes

┌─────────────────────────────────────────────────────────────┐
│  Step 2: HA Failover (pve1 fails)                           │
└─────────────────────────────────────────────────────────────┘

    pve1: Hardware failure / power loss
           │
           ▼
    Corosync detects lost heartbeat (both links)
           │
           ▼
    Quorum recalculates: 2/3 (pve2, pve3)
           │
           ▼
    HA Manager triggers fencing (watchdog)
           │
           ▼
    HA Manager selects pve2 to run VM-100
           │
           ▼
    pve2: Start VM-100 from replica dataset
           │
           ▼
    VM-100 now running on pve2 (< 60s data loss max)

    Total failover time: ~30-60 seconds
```

---

## Network Traffic Flow

```
┌────────────────────────────────────────────────────┐
│          eno1 (vmbr0)                              │
│          Bandwidth: 1GbE (125 MB/s max)            │
└────────────────────────────────────────────────────┘
    │
    ├─ VLAN 10 (Management)
    │    └─ Web UI access: 5-10 MB/s
    │    └─ API calls: < 1 MB/s
    │    └─ SSH: < 1 MB/s
    │
    └─ VLAN 20 (Corosync Link 0)
         └─ Heartbeat: < 1 MB/s
         └─ Latency-critical: < 10ms required

    Total eno1 usage: 10-20 MB/s typical

┌────────────────────────────────────────────────────┐
│          eno2 (vmbr1)                              │
│          Bandwidth: 1GbE (125 MB/s max)            │
└────────────────────────────────────────────────────┘
    │
    ├─ VLAN 30 (Corosync Link 1)
    │    └─ Heartbeat: < 1 MB/s
    │    └─ Redundant path (active)
    │
    └─ VLAN 40 (Replication)
         └─ ZFS replication: 50-100 MB/s
         └─ Rate-limited to prevent saturation

    Total eno2 usage: 50-100 MB/s during replication
```

---

## Summary Table

| Network | VLAN | Subnet | Interface | Purpose | Bandwidth | Latency Req |
|---------|------|--------|-----------|---------|-----------|-------------|
| Management | 10 | 10.0.10.0/24 | vmbr0 (eno1) | Web UI, API, SSH | Low | Medium |
| Corosync Link 0 | 20 | 10.0.20.0/24 | vmbr0 (eno1) | Primary heartbeat | Very Low | CRITICAL |
| Corosync Link 1 | 30 | 10.0.30.0/24 | vmbr1 (eno2) | Secondary heartbeat | Very Low | CRITICAL |
| Replication | 40 | 10.0.40.0/24 | vmbr1 (eno2) | ZFS replication | High | Low |

---

This network topology ensures:
- Redundant heartbeat paths (Link 0 + Link 1)
- Isolated replication traffic (no interference with cluster communication)
- Scalability for future 2.5GbE upgrade
- Clear separation of concerns (management, cluster, data)
