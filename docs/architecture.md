# Proxmox Cluster Architecture Documentation

## System Overview

This document describes the architecture of a three-node Proxmox VE cluster designed for high availability, performance, and data redundancy in a homelab environment.

## Design Philosophy

### Core Principles

1. **Zero Single Point of Failure**: Every critical component has redundancy
2. **Network Segmentation**: Isolate traffic types to prevent interference
3. **Automated Failover**: HA mechanisms handle node failures automatically
4. **Data Redundancy**: ZFS replication ensures data availability
5. **Operational Simplicity**: Automated scripts minimize manual configuration

## Hardware Architecture

### Node Specifications

Each of the three nodes (pve1, pve2, pve3) consists of:

| Component | Specification | Notes |
|-----------|---------------|-------|
| Model | Reatan S8 Mini PC | Compact form factor |
| CPU | Intel i9-12900H | 16-core (14P + 2E), 24-thread, 5.0GHz boost |
| RAM | 32GB DDR4 | Sufficient for ZFS ARC + VM workloads |
| Storage | 1TB NVMe SSD | Partitioned for OS + ZFS |
| Network | Dual 1GbE NICs | eno1, eno2 (2.5GbE capable) |
| Power | Individual PSUs | No shared power infrastructure |

### Storage Layout (Per Node)

```
/dev/nvme0n1 (1TB)
├── nvme0n1p1: 100GB (ext4)  → Proxmox OS, /boot, system files
└── nvme0n1p2: 900GB (ZFS)   → rpool-local, VM/Container storage
```

**Rationale**:
- 100GB OS partition: Adequate for Proxmox base system, logs, and updates
- 900GB ZFS partition: Maximum storage for VMs/containers with compression

## Network Architecture

### Physical Topology

```
                    ┌──────────────┐
                    │  1GbE Switch │
                    │  (VLAN-aware)│
                    └──────┬───────┘
                           │
        ┌──────────────────┼──────────────────┐
        │                  │                  │
    ┌───▼────┐        ┌───▼────┐        ┌───▼────┐
    │  pve1  │        │  pve2  │        │  pve3  │
    │ eno1   │        │ eno1   │        │ eno1   │
    │ eno2   │        │ eno2   │        │ eno2   │
    └────────┘        └────────┘        └────────┘
```

### VLAN Segmentation

Traffic is isolated into four VLANs to prevent interference and optimize performance:

#### VLAN 10: Management Network
- **Purpose**: Web UI access, API calls, SSH, general management
- **Subnet**: 10.0.10.0/24
- **Gateway**: 10.0.10.1
- **Interface**: vmbr0 (eno1)
- **Bandwidth Requirements**: Low (< 10 Mbps typical)

#### VLAN 20: Corosync Link 0 (Primary Heartbeat)
- **Purpose**: Primary cluster heartbeat and membership
- **Subnet**: 10.0.20.0/24
- **Interface**: vmbr0 (eno1)
- **Bandwidth Requirements**: Very Low (< 1 Mbps)
- **Latency Sensitivity**: CRITICAL (< 10ms required)

#### VLAN 30: Corosync Link 1 (Secondary Heartbeat)
- **Purpose**: Secondary cluster heartbeat (redundancy)
- **Subnet**: 10.0.30.0/24
- **Interface**: vmbr1 (eno2)
- **Bandwidth Requirements**: Very Low (< 1 Mbps)
- **Latency Sensitivity**: CRITICAL (< 10ms required)

#### VLAN 40: Replication Network
- **Purpose**: ZFS replication traffic
- **Subnet**: 10.0.40.0/24
- **Interface**: vmbr1 (eno2)
- **Bandwidth Requirements**: High (up to 100 MB/s)
- **Latency Sensitivity**: Low (< 100ms acceptable)

### IP Address Allocation

| Node | Management | Link 0 | Link 1 | Replication |
|------|------------|--------|--------|-------------|
| **pve1** | 10.0.10.11/24 | 10.0.20.11/24 | 10.0.30.11/24 | 10.0.40.11/24 |
| **pve2** | 10.0.10.12/24 | 10.0.20.12/24 | 10.0.30.12/24 | 10.0.40.12/24 |
| **pve3** | 10.0.10.13/24 | 10.0.20.13/24 | 10.0.30.13/24 | 10.0.40.13/24 |

**Gateway**: 10.0.10.1 (Management VLAN only)
**DNS**: 1.1.1.1, 8.8.8.8

### Bridge Configuration

#### vmbr0 (eno1)
- **VLANs**: 10 (Management), 20 (Corosync Link 0)
- **VLAN-aware**: Yes
- **Purpose**: User-facing services + primary heartbeat

#### vmbr1 (eno2)
- **VLANs**: 30 (Corosync Link 1), 40 (Replication)
- **VLAN-aware**: Yes
- **Purpose**: Redundant heartbeat + high-bandwidth replication

**Design Rationale**:
- Separating Corosync links across two physical interfaces prevents single NIC failure from breaking quorum
- Isolating replication traffic to a dedicated VLAN/interface prevents bulk data transfer from causing heartbeat latency spikes

## Cluster Architecture

### Cluster Membership

```
┌─────────────────────────────────────┐
│      homelab-cluster                │
│                                     │
│  ┌────────┐  ┌────────┐  ┌────────┐│
│  │  pve1  │  │  pve2  │  │  pve3  ││
│  │ Vote:1 │  │ Vote:1 │  │ Vote:1 ││
│  └────────┘  └────────┘  └────────┘│
│                                     │
│  Expected Votes: 3                  │
│  Quorum: 2                          │
└─────────────────────────────────────┘
```

### Quorum Logic

- **Expected Votes**: 3 (one per node)
- **Quorum Threshold**: 2 (majority)
- **Quorum Provider**: Corosync (built-in)

**Failure Scenarios**:
- 1 node fails: Quorum maintained (2/3 votes)
- 2 nodes fail: Quorum lost, cluster enters read-only mode
- 3 nodes fail: Total cluster failure

### Corosync Configuration

**Transport**: knet (modern, multilink-capable)
**Version**: 3.x

#### Link Configuration

| Parameter | Link 0 | Link 1 |
|-----------|--------|--------|
| Network | 10.0.20.0/24 | 10.0.30.0/24 |
| Priority | 1 (primary) | 0 (fallback) |
| Mode | Active | Active (passive fallback) |

**Token Timeout**: 3000ms (3 seconds)
- Suitable for 1GbE networks
- Will be reduced to 1500ms when upgrading to 2.5GbE

**Link Mode**: Passive
- Both links are active simultaneously
- Automatic failover if one link fails
- No manual intervention required

### High Availability (HA)

#### HA Group: Main-HA-Group

**Members**: pve1, pve2, pve3
**Priority**: Equal (100 for all nodes)
**Shutdown Policy**: Conditional (migrate if possible, else shutdown)

#### Fencing Configuration

**Type**: Hardware Watchdog
**Device**: /dev/watchdog (softdog kernel module)
**Action**: Reboot

**How Fencing Works**:
1. Node becomes unresponsive (network failure, kernel panic, etc.)
2. Watchdog timer expires (not being updated by HA manager)
3. Hardware triggers automatic reboot
4. Node rejoins cluster or remains offline if issue persists

**Split-Brain Prevention**:
- Dual-link Corosync ensures reliable heartbeat
- Quorum prevents minority partitions from operating
- Watchdog fencing ensures "fenced" nodes cannot operate independently

## Storage Architecture

### ZFS Configuration (Per Node)

#### Pool: rpool-local

```
Pool Name: rpool-local
Type: Single-disk ZFS pool
Device: /dev/nvme0n1p2 (900GB)
Mount: /rpool-local
```

#### ZFS Properties

| Property | Value | Rationale |
|----------|-------|-----------|
| compression | lz4 | Fast compression, typically 1.5-2x ratio for VMs |
| atime | off | Reduce write amplification |
| relatime | on | Update access time on modify only |
| recordsize | 128K | Optimal for VM workloads (not databases) |
| sync | standard | Balance between safety and performance |
| xattr | sa | Store extended attributes in system attributes |
| dnodesize | auto | Let ZFS choose optimal dnode size |

#### ZFS ARC Tuning

With 32GB RAM per node:
- **ARC Max**: 16GB (50% of total RAM)
- **ARC Min**: 8GB (25% of total RAM)

**Rationale**:
- Leaves 16GB for VMs/containers and kernel
- ARC caching dramatically improves read performance
- Min ensures ZFS always has working set cached

### Proxmox Storage Configuration

**Storage ID**: `local-zfs`
**Content Types**: images (VM disks), rootdir (container filesystems)
**Thin Provisioning**: Enabled

### Snapshot Strategy

**Frequency**: Hourly
**Retention**: 24 hours (24 snapshots)
**Prefix**: `auto-`

**Purpose**:
- Quick rollback for VM/container issues
- Replication source (deltas computed from snapshots)

## Application Layer Architecture

This section describes how application workloads are deployed on the Proxmox cluster, focusing on the VM and container deployment strategy.

### Design Philosophy

The application layer follows a **distributed but non-orchestrated** design philosophy. This means:

- **Clear visibility**: You always know which containers run on which physical hardware
- **Intentional placement**: Container placement is manual and deliberate, not automatic
- **Operational simplicity**: Avoids the complexity overhead of container orchestration platforms like Kubernetes or Docker Swarm
- **Learning-first approach**: Prioritizes understanding fundamentals and actual availability requirements before adding orchestration complexity

This design decision allows you to learn Docker and container management without fighting against orchestration constraints, while still providing centralized management through Portainer or Rancher.

### VM Architecture

#### One Ubuntu Server VM Per Node

Each of the three Proxmox nodes hosts exactly one Ubuntu Server virtual machine:

```
┌─────────────────────────────────────────┐
│         Proxmox Cluster                  │
│                                         │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐│
│  │   pve1   │  │   pve2   │  │   pve3   ││
│  │          │  │          │  │          ││
│  │ ┌──────┐ │  │ ┌──────┐ │  │ ┌──────┐ ││
│  │ │Ubuntu│ │  │ │Ubuntu│ │  │ │Ubuntu│ ││
│  │ │Server│ │  │ │Server│ │  │ │Server│ ││
│  │ │  VM  │ │  │ │  VM  │ │  │ │  VM  │ ││
│  │ └──────┘ │  │ └──────┘ │  │ └──────┘ ││
│  └──────────┘  └──────────┘  └──────────┘│
└─────────────────────────────────────────┘
```

**VM Specifications** (recommended):
- **OS**: Ubuntu Server 24.04 LTS
- **CPU**: 4-8 vCPUs (depending on workload)
- **RAM**: 8-16GB (leaving headroom for Proxmox host)
- **Storage**: 50-100GB on `local-zfs` (thin-provisioned)
- **Network**: Bridge to vmbr0 (VLAN 10 - Management)

**Why One VM Per Node?**
- **Isolation**: Each Docker host is independent, preventing cascading failures
- **Resource allocation**: Clear CPU/RAM boundaries per physical node
- **Simplicity**: No need to manage multiple VMs per node
- **Replication**: Each VM can be replicated to other nodes via ZFS replication

#### Operating System Choice: Ubuntu Server 24.04 LTS

**Why Ubuntu Server?**
- **Stability**: LTS releases provide 5 years of security updates
- **Documentation**: Extensive community documentation and tutorials
- **Flexibility**: Standard Debian-based system allows easy tool installation
- **Docker support**: Excellent Docker compatibility and performance

**Why Not Ubuntu Desktop?**
- **Resource waste**: Desktop environments consume hundreds of megabytes of RAM on graphical interfaces that will never be used
- **Attack surface**: Unnecessary GUI components increase security exposure
- **Performance**: Desktop services consume CPU cycles that could be used for containers

**Why Not Ubuntu Core?**
- **Immutability friction**: Immutable design creates friction when installing tools and troubleshooting issues
- **Snap constraints**: Snap-based packaging can be limiting for development and customization
- **Learning curve**: Immutable systems require different operational knowledge
- **Flexibility**: Ubuntu Server provides the flexibility needed for learning and experimentation

### Container Management

#### Docker Host Configuration

Each Ubuntu Server VM is configured as an independent Docker host:

**Docker Installation**:
- Docker Engine installed via official Docker repository
- Docker Compose for multi-container applications
- Docker CLI for container management

**Network Configuration**:
- Containers use Docker bridge networks
- Port mapping to host for external access
- Optional: Custom Docker networks for container-to-container communication

**Storage Configuration**:
- Docker volumes stored on VM's filesystem (backed by ZFS)
- Volume data benefits from ZFS compression and snapshots
- Consider bind mounts for persistent data that needs direct access

#### Centralized Management: Portainer or Rancher

All three Docker hosts are managed through a single web-based interface:

**Portainer** (recommended for simplicity):
- Lightweight, easy to deploy
- Single container deployment
- Excellent for small to medium deployments
- Provides container management, logs, stats, and console access

**Rancher** (alternative):
- More feature-rich, enterprise-focused
- Supports Kubernetes if you later decide to add orchestration
- More complex setup and resource requirements

**Management Benefits**:
- **Single pane of glass**: View all containers across all three nodes from one interface
- **Operational efficiency**: No need to SSH into each VM individually
- **Monitoring**: Centralized logs, stats, and health monitoring
- **Deployment**: Deploy containers to specific nodes from the web UI

**Deployment Architecture**:
```
                    ┌─────────────────┐
                    │  Portainer/Rancher│
                    │  (Web UI)         │
                    └────────┬──────────┘
                             │
        ┌────────────────────┼────────────────────┐
        │                    │                    │
   ┌────▼────┐          ┌────▼────┐          ┌────▼────┐
   │ Ubuntu  │          │ Ubuntu  │          │ Ubuntu  │
   │ Server  │          │ Server  │          │ Server  │
   │ VM (pve1)│          │ VM (pve2)│          │ VM (pve3)│
   │         │          │         │          │         │
   │ Docker  │          │ Docker  │          │ Docker  │
   │ Host    │          │ Host    │          │ Host    │
   └─────────┘          └─────────┘          └─────────┘
```

#### Container Placement Strategy

Containers are **manually placed** on specific VMs based on:

- **Resource requirements**: CPU/RAM intensive containers distributed across nodes
- **Availability needs**: Critical containers replicated across multiple nodes (manual)
- **Network requirements**: Containers needing specific network access placed accordingly
- **Data locality**: Containers accessing shared data placed on nodes with faster access

**No Automatic Failover**:
- Containers do not automatically migrate between nodes if a VM fails
- This is intentional: you maintain control over where containers run
- Recovery is manual: restart containers on surviving nodes using replicated VM data

**Benefits of Manual Placement**:
- **Predictability**: You always know where containers are running
- **Resource planning**: Easier to plan resource allocation
- **Troubleshooting**: Simpler to debug issues when you know exact placement
- **Learning**: Better understanding of container behavior without orchestration abstraction

### Protection and Recovery Strategy

Data protection operates at three distinct layers, each serving different purposes and operating at different timescales:

#### Layer 1: Proxmox Backup Server → Synology NAS

**Purpose**: Disaster recovery capability

**What It Protects Against**:
- **Hardware destruction**: Complete node failure or physical damage
- **Ransomware**: Malicious encryption of VM filesystems
- **Cascading configuration errors**: Mistakes that affect multiple nodes
- **Accidental deletion**: Human error causing data loss

**How It Works**:
- Proxmox Backup Server (PBS) runs on Synology NAS
- Scheduled backups of all VMs (typically nightly)
- Backups stored on NAS with retention policies
- Full VM backups including disk images and configuration

**Recovery Characteristics**:
- **Recovery Time Objective (RTO)**: 30 minutes to several hours (depending on VM size)
- **Recovery Point Objective (RPO)**: 24 hours (last backup)
- **Recovery Process**: Restore VM from backup to any node in cluster
- **Use Case**: "I broke something today, restore to last night's known-good state"

**When to Use**:
- Restoring entire VMs after catastrophic failure
- Recovering from configuration mistakes
- Rebuilding infrastructure from scratch
- Long-term archival of VM states

#### Layer 2: ZFS Replication Between Nodes

**Purpose**: Fast recovery from individual node failures with minimal data loss

**What It Protects Against**:
- **Node hardware failure**: Single node goes offline
- **VM corruption**: Filesystem errors on one node
- **Accidental VM deletion**: Quick recovery from replicated copy

**How It Works**:
- ZFS replication configured between all node pairs (bidirectional)
- Automatic snapshots created every 15 minutes (configurable)
- Delta replication sends only changed blocks
- Replicated snapshots stored on target nodes

**Recovery Characteristics**:
- **Recovery Time Objective (RTO)**: Minutes (manual VM restart on surviving node)
- **Recovery Point Objective (RPO)**: ~15 minutes (last replication cycle)
- **Recovery Process**: 
  1. Identify failed node
  2. Locate replicated VM snapshots on surviving nodes
  3. Manually start VM from replicated snapshot
  4. Verify VM functionality
- **Use Case**: "pve2's hardware failed, start the VM on pve1 using replicated data"

**When to Use**:
- Fast recovery from single node failures
- Minimizing downtime for critical services
- Reducing data loss compared to nightly backups
- Testing disaster recovery procedures

**Comparison to Layer 1**:
- **Faster**: Minutes vs hours
- **Less data loss**: 15 minutes vs 24 hours
- **More granular**: Per-VM recovery vs full infrastructure restore
- **More manual**: Requires manual intervention vs automated restore

#### Layer 3: Container Orchestration (Future)

**Purpose**: Automatic failover and high availability at the container level

**What It Would Provide**:
- **Automatic failover**: Containers automatically restart on healthy nodes
- **Service discovery**: Containers find each other automatically
- **Load balancing**: Traffic distributed across multiple container instances
- **Self-healing**: Automatic restart of failed containers

**Technologies** (not implemented):
- **Docker Swarm**: Simpler, Docker-native orchestration
- **Kubernetes**: More complex, industry-standard orchestration

**Why Not Implemented Initially**:
- **Learning priority**: Focus on understanding Docker fundamentals first
- **Complexity overhead**: Orchestration adds significant operational complexity
- **Unclear requirements**: Better to understand actual availability needs before adding automation
- **Can be added later**: Once comfortable with base infrastructure, orchestration can be added if needed

**When to Consider Adding**:
- You have clear requirements for automatic failover
- You're comfortable managing the base infrastructure
- You need service discovery and load balancing
- You want to scale beyond manual container placement

**Trade-offs**:
- **Pros**: Automatic recovery, service discovery, scaling
- **Cons**: Increased complexity, resource overhead, learning curve
- **Decision**: Add only if benefits justify the operational overhead

### Resource Allocation Recommendations

#### Per-Node Resource Planning

With 32GB RAM per Proxmox node:

**Proxmox Host**:
- **Reserved**: 8GB (OS, ZFS ARC, Proxmox services)
- **Available for VMs**: 24GB

**Ubuntu Server VM** (per node):
- **RAM**: 8-12GB (leaving headroom for other VMs if needed)
- **CPU**: 4-8 vCPUs (depending on container workload)
- **Storage**: 50-100GB (thin-provisioned on ZFS)

**Docker Containers** (per VM):
- **Typical container**: 512MB - 2GB RAM
- **Heavy container**: 2-4GB RAM
- **Total containers per VM**: 4-10 containers (depending on size)

**Example Allocation**:
```
pve1 (32GB total):
  ├─ Proxmox host: 8GB
  ├─ Ubuntu Server VM: 12GB
  │   ├─ Container 1: 1GB
  │   ├─ Container 2: 2GB
  │   ├─ Container 3: 512MB
  │   └─ Container 4: 1GB
  └─ Headroom: 4GB
```

#### Storage Planning

**VM Storage** (on `local-zfs`):
- **Base Ubuntu Server**: ~10GB
- **Docker images**: 5-20GB (depending on images used)
- **Container volumes**: 10-50GB (depending on data)
- **Total per VM**: 50-100GB recommended

**ZFS Benefits**:
- **Thin provisioning**: VMs only use actual space consumed
- **Compression**: lz4 compression reduces storage usage
- **Snapshots**: Automatic snapshots for quick rollback
- **Replication**: VM data replicated to other nodes

### Operational Workflows

#### Deploying a New Container

1. **Choose target VM**: Select which Ubuntu Server VM (on which Proxmox node) will host the container
2. **SSH to VM** (or use Portainer/Rancher): Access the Docker host
3. **Pull image**: `docker pull <image:tag>`
4. **Create container**: `docker run` or `docker-compose up`
5. **Verify**: Check container logs and connectivity
6. **Add to management**: If using Portainer/Rancher, ensure it's visible in the UI

#### Recovering from Node Failure

1. **Identify failure**: Node is unreachable or VM won't start
2. **Check replication**: Verify replicated snapshots exist on other nodes
3. **Start VM on surviving node**: Use Proxmox UI to start VM from replicated snapshot
4. **Verify VM health**: SSH into VM, check Docker containers
5. **Restart containers**: Containers may need manual restart if they didn't survive VM restart
6. **Update DNS/routing**: If IP addresses changed, update network configuration

#### Updating Containers

1. **Stop container**: `docker stop <container>`
2. **Pull new image**: `docker pull <image:new-tag>`
3. **Start container**: `docker start <container>` or recreate with new image
4. **Verify**: Check logs and functionality
5. **Rollback if needed**: Use Docker image tags to rollback to previous version

### Monitoring and Observability

#### Key Metrics to Monitor

**Per VM**:
- CPU usage (should be < 80% average)
- RAM usage (alert if > 90%)
- Disk usage (alert if > 80%)
- Docker container count and status

**Per Container**:
- Container health status
- Resource usage (CPU, RAM, network)
- Log errors and warnings
- Network connectivity

**Tools**:
- **Portainer/Rancher**: Built-in monitoring and stats
- **Docker stats**: `docker stats` for real-time metrics
- **Prometheus + Grafana**: Future enhancement for detailed metrics

## Replication Architecture

### Replication Topology

```
        pve1 ←────→ pve2
          ↖       ↗
            ↘   ↙
             pve3
```

**Bidirectional replication between all node pairs**:
- pve1 → pve2, pve1 → pve3
- pve2 → pve1, pve2 → pve3
- pve3 → pve1, pve3 → pve2

### Replication Schedule

**Schedule**: `*/1` (every 1 minute)
**Rate Limit**: 100 MB/s per job
**Network**: VLAN 40 (10.0.40.0/24)

### How Replication Works

1. **Snapshot Creation**: ZFS creates snapshot of VM/container at T0
2. **Delta Calculation**: Compare T0 snapshot to last replicated snapshot (T-1)
3. **Transfer**: Send delta (changed blocks only) to target node
4. **Apply**: Target node receives and applies delta
5. **Cleanup**: Old snapshots removed per retention policy

**Data Flow Example**:
```
pve1 (source) → VLAN 40 → pve2 (target)
  ZFS send      10.0.40.0/24    ZFS receive
  (delta only)                  (apply blocks)
```

### Replication Benefits

1. **Near Real-Time Sync**: 60-second RPO (Recovery Point Objective)
2. **Efficient**: Only deltas transmitted, not full disks
3. **HA-Ready**: Replicated VMs can start on any node immediately
4. **Isolated Traffic**: Replication doesn't interfere with cluster heartbeat

## Failure Scenarios and Recovery

### Scenario 1: Single Node Hardware Failure

**What Happens**:
1. Node (e.g., pve2) loses power or hardware fails
2. Corosync detects lost heartbeat on both links
3. Quorum recalculates: 2/3 votes (quorate)
4. HA manager initiates fencing (watchdog) for pve2
5. HA VMs on pve2 are started on pve1 or pve3 (using replicated data)

**Recovery**:
- Cluster remains operational with 2 nodes
- Manual intervention required to repair/replace pve2

### Scenario 2: Network Partition (Split-Brain)

**What Happens**:
1. Network partition isolates one node from the other two
2. Majority partition (2 nodes) maintains quorum
3. Minority partition (1 node) loses quorum, enters read-only
4. HA VMs continue running on majority partition only

**Prevention**:
- Dual-link Corosync reduces network partition risk
- VLAN segmentation ensures diverse paths
- Quorum prevents minority partitions from operating

### Scenario 3: Corosync Link Failure

**What Happens**:
1. Primary link (Link 0, VLAN 20) fails
2. Corosync automatically fails over to Link 1 (VLAN 30)
3. Cluster continues operating normally

**Graceful Degradation**:
- Cluster remains healthy on single link
- Repair primary link at leisure

### Scenario 4: ZFS Pool Failure

**What Happens**:
1. NVMe drive on pve1 fails
2. ZFS pool `rpool-local` on pve1 goes offline
3. VMs on pve1 cannot start
4. Replicated copies exist on pve2 and pve3

**Recovery**:
1. Replace failed NVMe drive
2. Repartition and recreate ZFS pool
3. Migrate VMs back to pve1 from replicated copies

## Performance Considerations

### Network Bandwidth Allocation

With 1GbE (125 MB/s theoretical max per interface):

| VLAN | Traffic Type | Bandwidth Usage | Interface |
|------|--------------|-----------------|-----------|
| 10 | Management | 5-10 MB/s | eno1 (vmbr0) |
| 20 | Corosync Link 0 | < 1 MB/s | eno1 (vmbr0) |
| 30 | Corosync Link 1 | < 1 MB/s | eno2 (vmbr1) |
| 40 | Replication | 50-100 MB/s | eno2 (vmbr1) |

**Bottlenecks**:
- eno1: Management + Corosync Link 0 share 1GbE (low contention)
- eno2: Replication + Corosync Link 1 share 1GbE (moderate contention)

**Mitigation**:
- Replication traffic isolated from primary heartbeat (eno1)
- Rate limiting (100 MB/s) prevents replication from saturating eno2
- Future upgrade to 2.5GbE eliminates bottleneck

### ZFS Performance

**Read Performance**:
- Cached reads (ARC hit): Memory speed (~10-20 GB/s)
- Uncached reads: NVMe speed (~3-5 GB/s)

**Write Performance**:
- Sequential writes: ~1-2 GB/s (NVMe, with compression)
- Random writes: ~500-800 MB/s (VM workloads)

**Compression Overhead**:
- lz4 compression: Minimal CPU overhead (<5%)
- Typical compression ratio: 1.5-2x for VM images

## Security Considerations

### Network Isolation

- **Management VLAN (10)**: Exposed to LAN, no internet routing
- **Corosync VLANs (20, 30)**: Cluster-only, no external access
- **Replication VLAN (40)**: Cluster-only, no external access

### Access Control

- **Proxmox API**: HTTPS only, token-based authentication
- **SSH**: Root access restricted, key-based auth recommended
- **Firewall**: Per-node iptables rules (managed by Proxmox)

### Future Enhancements (Phase 3)

- **Twingate/Tailscale**: Secure remote access without VPN
- **Zero-Trust**: MFA for Proxmox UI access
- **Wireguard**: Encrypted replication traffic (if crossing untrusted networks)

## Monitoring and Observability

### Key Metrics to Monitor

1. **Cluster Health**:
   - Quorum status (`pvecm status`)
   - Node membership
   - Corosync link status

2. **Storage Health**:
   - ZFS pool status (`zpool status`)
   - Pool capacity (alert at 80%)
   - Scrub status (monthly scrubs recommended)

3. **Replication Health**:
   - Replication job status (`pvesr status`)
   - Replication lag (should be < 60 seconds)
   - Failed replication jobs

4. **System Resources**:
   - CPU usage per node
   - Memory usage (esp. ZFS ARC)
   - Network throughput per VLAN

### Recommended Tools

- **Built-in**: Proxmox metrics (web UI)
- **External**: Prometheus + Grafana (future phase)
- **Logs**: Journalctl for Corosync, ZFS, and HA logs

## Conclusion

This architecture provides a robust, highly available Proxmox cluster suitable for homelab and small business use. The design emphasizes:

- **Reliability**: Redundant heartbeat paths, quorum-based decisions
- **Performance**: VLAN segmentation, ZFS compression, ARC caching
- **Simplicity**: Automated scripts, clear documentation

Future phases will add 2.5GbE networking, secure remote access, and IoT integration.
