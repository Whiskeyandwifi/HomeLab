# Proxmox VE 3-Node Cluster - HomeLab

A production-ready Proxmox VE cluster implementation for homelab use, featuring high availability, ZFS storage, and automated replication across three Reatan S8 Mini PCs.

## Overview

This project provides a complete infrastructure-as-code setup for a resilient Proxmox VE cluster with zero-single-point-of-failure architecture.

### Hardware

- **3x Reatan S8 Mini PCs**
  - CPU: Intel i9-12900H (16-core, 24-thread)
  - RAM: 32GB DDR4
  - Storage: 1TB NVMe SSD (partitioned: 100GB OS, 900GB ZFS)
  - Network: Dual 1GbE (eno1, eno2)

### Features

- **High Availability**: Dual-link Corosync with automatic failover
- **ZFS Storage**: Local ZFS pools with lz4 compression on each node
- **Automated Replication**: 60-second delta sync between all node pairs
- **Network Segmentation**: VLAN-based traffic isolation (Management, Corosync, Replication)
- **Hardware Fencing**: Watchdog-based node fencing for split-brain prevention

## Network Architecture

### VLAN Segmentation

| VLAN | Purpose | Subnet | Interface |
|------|---------|--------|-----------|
| 10 | Management (Web UI, API, SSH) | 10.0.10.0/24 | vmbr0 (eno1) |
| 20 | Corosync Link 0 (Primary Heartbeat) | 10.0.20.0/24 | vmbr0 (eno1) |
| 30 | Corosync Link 1 (Secondary Heartbeat) | 10.0.30.0/24 | vmbr1 (eno2) |
| 40 | ZFS Replication Traffic | 10.0.40.0/24 | vmbr1 (eno2) |

### Node IP Addresses

| Node | Management | Link 0 | Link 1 | Replication |
|------|------------|--------|--------|-------------|
| pve1 | 10.0.10.11 | 10.0.20.11 | 10.0.30.11 | 10.0.40.11 |
| pve2 | 10.0.10.12 | 10.0.20.12 | 10.0.30.12 | 10.0.40.12 |
| pve3 | 10.0.10.13 | 10.0.20.13 | 10.0.30.13 | 10.0.40.13 |

**Gateway**: 10.0.10.1
**DNS**: 1.1.1.1, 8.8.8.8

## Application Layer Architecture

The cluster hosts application workloads through a distributed Docker container platform. Each Proxmox node runs one Ubuntu Server 24.04 LTS virtual machine that serves as an independent Docker host. Containers run directly on these VMs without orchestration or automatic failover, providing clear visibility and control over container placement.

### Container Platform Design

- **One Ubuntu Server VM per Proxmox node**: Each VM (pve1, pve2, pve3) runs Ubuntu Server 24.04 LTS as a Docker host
- **Distributed but non-orchestrated**: Containers are manually placed on specific VMs; no automatic migration between nodes
- **Centralized management**: All three Docker hosts are managed through Portainer or Rancher, providing a single web interface to view and manage containers across all nodes
- **Operational simplicity**: This design prioritizes learning fundamentals and understanding actual availability requirements before adding orchestration complexity

### Protection and Recovery Strategy

Data protection operates at three distinct layers:

1. **Layer 1: Proxmox Backup Server → Synology NAS**
   - Disaster recovery capability protecting against catastrophic failures (hardware destruction, ransomware, cascading configuration errors)
   - Recovery time: 30 minutes to several hours depending on VM size
   - Use case: Restore VMs to a known-good state from previous night's backup

2. **Layer 2: ZFS Replication Between Nodes**
   - Fast recovery from individual node failures with minimal data loss
   - Recovery time: Minutes (manual VM restart on surviving nodes)
   - Recovery Point Objective (RPO): ~15 minutes (last replication cycle)
   - Use case: Node hardware failure recovery with minimal downtime

3. **Layer 3: Container Orchestration (Future)**
   - Docker Swarm or Kubernetes for automatic failover (not implemented initially)
   - Rationale: Learn fundamentals first, then add orchestration if needed
   - Can be added later once base infrastructure is understood and requirements are clear

### Operating System Choice

Ubuntu Server 24.04 LTS is used rather than Ubuntu Desktop or Ubuntu Core:
- **Ubuntu Server**: Provides exactly what's needed without unnecessary components
- **vs Ubuntu Desktop**: Avoids wasting hundreds of megabytes of RAM on unused graphical interfaces
- **vs Ubuntu Core**: Avoids immutable design and snap-based packaging friction when installing tools and troubleshooting

For detailed architecture information, see [`docs/architecture.md`](docs/architecture.md).

## Quick Start

### Prerequisites

- Proxmox VE 8.x installed on all three nodes
- SSH access to all nodes as root
- Nodes networked via 1GbE switch (2.5GbE recommended for production)

### Installation Steps

1. **Clone this repository** to your local machine:
   ```bash
   git clone <repository-url>
   cd HomeLab_ProxMox
   ```

2. **Copy scripts to each node**:
   ```bash
   scp -r scripts config root@pve1:/root/proxmox-cluster/
   scp -r scripts config root@pve2:/root/proxmox-cluster/
   scp -r scripts config root@pve3:/root/proxmox-cluster/
   ```

3. **Run installation scripts in order** (on each node):

   **On all nodes (pve1, pve2, pve3):**
   ```bash
   cd /root/proxmox-cluster

   # Step 1: Partition NVMe drives (DESTRUCTIVE - backup first!)
   ./scripts/01-partition-nvme.sh

   # Step 2: Configure network with VLANs
   ./scripts/02-network-reconfigure.sh

   # Step 3: Create ZFS storage pool
   ./scripts/03-zfs-pool-create.sh
   ```

   **On pve1 only:**
   ```bash
   # Step 4: Initialize cluster
   ./scripts/04-cluster-init.sh
   ```

   **On pve2 and pve3:**
   ```bash
   # Step 5: Join cluster
   ./scripts/05-cluster-join.sh
   ```

   **On pve1 (or any node):**
   ```bash
   # Step 6: Configure High Availability
   ./scripts/06-ha-config.sh

   # Step 7: Set up replication
   ./scripts/07-replication-setup.sh
   ```

4. **Validate the installation**:
   ```bash
   cd validation
   ./test-cluster-health.sh
   ./test-replication.sh
   ```

## Project Structure

```
HomeLab_ProxMox/
├── README.md                       # This file
├── DEPLOYMENT-COMPLETE.md          # VM and Docker deployment summary
├── TAILSCALE-DEPLOYMENT.md         # Tailscale VPN setup and access
├── docs/
│   ├── architecture.md             # Detailed architecture documentation
│   ├── authentication-guide.md     # Credentials and access methods
│   ├── phase1-implementation.md    # Step-by-step implementation guide
│   ├── network-diagram.md          # Network topology visualization
│   └── troubleshooting.md          # Common issues and solutions
├── config/
│   ├── network-config.yaml         # Network configuration for all nodes
│   ├── storage-config.yaml         # ZFS pool parameters
│   ├── cluster-config.yaml         # Cluster and Corosync settings
│   └── replication-config.yaml     # Replication job definitions
├── scripts/
│   ├── 01-partition-nvme.sh        # NVMe disk partitioning
│   ├── 02-network-reconfigure.sh   # Network and VLAN setup
│   ├── 03-zfs-pool-create.sh       # ZFS pool creation
│   ├── 04-cluster-init.sh          # Cluster initialization (pve1)
│   ├── 05-cluster-join.sh          # Cluster join (pve2, pve3)
│   ├── 06-ha-config.sh             # High availability configuration
│   ├── 07-replication-setup.sh     # ZFS replication setup
│   ├── 08-install-docker.sh        # Docker installation script
│   ├── 98-quick-benchmark.sh       # Quick storage benchmark
│   └── 99-cluster-benchmark.sh     # Full cluster benchmark
├── mcp-tasks/
│   ├── README.md                   # MCP execution guide
│   ├── task-01-network.json        # Network configuration task
│   ├── task-02-storage.json        # Storage setup task
│   ├── task-03-cluster.json        # Cluster creation task
│   └── task-04-replication.json    # Replication configuration task
└── validation/
    ├── test-cluster-health.sh      # Cluster health validation
    ├── test-replication.sh         # Replication test
    └── success-criteria.md         # Phase 1 completion checklist
```

## Using Proxmox MCP

This project is designed to work with the Proxmox MCP (Model Context Protocol) server, allowing Claude agents to automate cluster configuration.

See `mcp-tasks/README.md` for detailed instructions on using Claude agents to execute the implementation.

## Success Criteria

After completing the installation, verify the following:

### Cluster Health
- [ ] All 3 nodes visible in Proxmox Datacenter view
- [ ] Cluster quorum: 3/3
- [ ] Both Corosync links active and healthy
- [ ] No fencing events in cluster log

### Storage
- [ ] ZFS pool "rpool-local" created on all 3 nodes
- [ ] Pool health: ONLINE
- [ ] Compression enabled (lz4)

### Replication
- [ ] Test container replication completes in < 60 seconds
- [ ] Automatic snapshots working

### High Availability
- [ ] HA group "Main-HA-Group" exists with all 3 nodes
- [ ] Watchdog fencing configured

## Maintenance

### Daily Checks
```bash
# Cluster status
pvecm status

# ZFS pool health
zpool status

# Replication status
pvesr status
```

### Backup Configuration
```bash
# Backup cluster configuration
tar -czf /root/pve-cluster-backup-$(date +%Y%m%d).tar.gz /etc/pve/

# Backup ZFS snapshots
zfs snapshot -r rpool-local@manual-$(date +%Y%m%d)
```

## Troubleshooting

See `docs/troubleshooting.md` for common issues and solutions.

Quick commands:
```bash
# Check Corosync status
corosync-cfgtool -s

# Check cluster communication
pvecm status

# View cluster logs
journalctl -u corosync
journalctl -u pve-cluster

# Test network connectivity
ping -c 3 10.0.20.12  # Test Link 0 to pve2
ping -c 3 10.0.30.12  # Test Link 1 to pve2
```

## Deployment Status

✅ **Phase 1 Complete**: Proxmox cluster, ZFS storage, replication, HA  
✅ **Ubuntu VMs Deployed**: Docker hosts on all 3 nodes (IPs: 10.0.10.200-202)  
✅ **Tailscale Mesh VPN**: Remote access to all hosts and VMs

See [`docs/authentication-guide.md`](docs/authentication-guide.md) for access credentials and [`TAILSCALE-DEPLOYMENT.md`](TAILSCALE-DEPLOYMENT.md) for VPN details.

## Future Phases

- **Phase 2**: Container Management Platform (Portainer/Rancher)
- **Phase 3**: 2.5GbE network upgrade (increase throughput for replication and migrations)
- **Phase 4**: Container orchestration (Docker Swarm or Kubernetes) - optional, if automatic failover is needed
- **Phase 5**: IoT bridge with Raspberry Pi USB/IP (Zigbee dongle)
- **Phase 6**: Proxmox Backup Server (PBS) integration for comprehensive backup strategy

## License

This project is provided as-is for homelab and educational use.

## Contributing

Contributions welcome! Please submit issues or pull requests for improvements.

## Authors

Homelab infrastructure automation project for Proxmox VE clustering.
