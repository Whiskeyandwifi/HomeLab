# Authentication Guide for HomeLab Proxmox Cluster

**Last Updated:** January 1, 2026

This document provides authentication details and access methods for the Proxmox cluster and Ubuntu Server VMs. This guide is intended for AI agents and administrators who need to interact with the infrastructure.

---

## Security Notice

⚠️ **IMPORTANT**: This file contains sensitive authentication information. 
- Store this file securely
- Do not commit to public repositories
- Rotate passwords regularly
- Consider using SSH keys instead of passwords for production use

---

## Network Overview

### VLAN Configuration

| VLAN | Purpose | Subnet | Gateway |
|------|---------|--------|---------|
| VLAN 10 | Management (Web UI, API, SSH) | 10.0.10.0/24 | 10.0.10.1 |
| VLAN 20 | Corosync Link 0 | 10.0.20.0/24 | - |
| VLAN 30 | Corosync Link 1 | 10.0.30.0/24 | - |
| VLAN 40 | ZFS Replication | 10.0.40.0/24 | - |

### DNS Servers
- Primary: 1.1.1.1 (Cloudflare)
- Secondary: 8.8.8.8 (Google)

---

## Proxmox Node Access

### Node IP Addresses (Management VLAN 10)

| Node | Hostname | Management IP | Web UI |
|------|----------|---------------|---------|
| pve1 | pve1 | 10.0.10.11 | https://10.0.10.11:8006 |
| pve2 | pve2 | 10.0.10.12 | https://10.0.10.12:8006 |
| pve3 | pve3 | 10.0.10.13 | https://10.0.10.13:8006 |

### Root SSH Access

**Username:** `root`  
**Password:** `mo$2K23TG&MciB4#`

#### SSH Command Examples

```bash
# Connect to pve1
ssh root@10.0.10.11

# Connect using password non-interactively (requires sshpass)
sshpass -p 'mo$2K23TG&MciB4#' ssh -o StrictHostKeyChecking=no root@10.0.10.11

# Execute remote command
sshpass -p 'mo$2K23TG&MciB4#' ssh -o StrictHostKeyChecking=no root@10.0.10.11 "pvecm status"

# Copy file to node
sshpass -p 'mo$2K23TG&MciB4#' scp -o StrictHostKeyChecking=no local-file.txt root@10.0.10.11:/root/
```

### Proxmox Web UI Access

**URL:** https://10.0.10.11:8006 (or .12, .13)  
**Username:** `root@pam`  
**Password:** `mo$2K23TG&MciB4#`

**Note:** Web UI uses self-signed certificates; browsers will show security warnings (this is normal).

---

## Ubuntu Server VMs

### VM Configuration

| VM ID | Name | Node | Management IP | RAM | vCPUs | Disk | Docker |
|-------|------|------|---------------|-----|-------|------|--------|
| 101 | ubuntu-pve01 | pve1 | 10.0.10.200 | 12GB | 6 | 100GB | ✅ 29.1.3 |
| 102 | ubuntu-pve02 | pve2 | 10.0.10.201 | 12GB | 6 | 100GB | ✅ 29.1.3 |
| 103 | ubuntu-pve03 | pve3 | 10.0.10.202 | 12GB | 6 | 100GB | ✅ 29.1.3 |

### VM Network Configuration

- **Bridge:** vmbr0 (all nodes)
- **VLAN:** 10 (Management)
- **IP Assignment:** Static (10.0.10.200-202)
- **Gateway:** 10.0.10.1
- **DNS:** 1.1.1.1, 8.8.8.8
- **Domain:** local

### Ubuntu VM Access

**Username:** `admin`  
**Password:** `password`  
**SSH Enabled:** Yes (OpenSSH server pre-installed via cloud image)  
**Installation Method:** Ubuntu 24.04 LTS Cloud Image with cloud-init automation

#### SSH Command Examples

```bash
# Connect to Ubuntu VMs
ssh admin@10.0.10.200  # ubuntu-pve01
ssh admin@10.0.10.201  # ubuntu-pve02
ssh admin@10.0.10.202  # ubuntu-pve03

# Execute command with sudo
ssh admin@10.0.10.200 "sudo docker ps"

# Copy file to VM
scp local-file.txt admin@10.0.10.200:/home/admin/

# Test Docker installation
ssh admin@10.0.10.200 "docker run hello-world"
```

### Console Access (Before SSH is Available)

Access VMs through Proxmox noVNC console:
1. Navigate to Proxmox Web UI: https://10.0.10.11:8006
2. Login as `root@pam`
3. Select node → Select VM → Click "Console"
4. Use browser-based console for installation

---

## Storage Locations

### Proxmox Nodes

**ZFS Pool:** `local-zfs` (on all nodes)  
**Path:** `/rpool-local`  
**VM Disks:** `/dev/zvol/rpool-local/vm-<vmid>-disk-<n>`

**ISO Storage:** `local`  
**Path:** `/var/lib/vz/template/iso/`  
**Ubuntu ISO:** `ubuntu-24.04.3-live-server-amd64.iso` (3.1GB)

### Ubuntu VMs (After Installation)

**Docker Images:** `/var/lib/docker/`  
**Docker Volumes:** `/var/lib/docker/volumes/`  
**User Home:** `/home/<username>/`

---

## Common Administrative Tasks

### Check Cluster Status

```bash
# SSH to any Proxmox node
ssh root@10.0.10.11

# Check cluster quorum
pvecm status

# List all nodes
pvecm nodes

# Check Corosync status
corosync-cfgtool -s
```

### Manage VMs

```bash
# List all VMs on current node
qm list

# Check VM status
qm status <vmid>

# Start VM
qm start <vmid>

# Stop VM
qm stop <vmid>

# Restart VM
qm reboot <vmid>

# Get VM configuration
qm config <vmid>

# Access VM console (text-based)
qm terminal <vmid>
```

### Check ZFS Status

```bash
# Check ZFS pool health
zpool status rpool-local

# Check pool capacity
zpool list rpool-local

# List ZFS datasets
zfs list

# Check compression ratio
zfs get compressratio rpool-local
```

### Check Replication

```bash
# List replication jobs
pvesr list

# Check replication status
pvesr status

# View replication logs
journalctl -u pvesr -f
```

---

## Docker Management (After Installation on Ubuntu VMs)

### Docker Commands

```bash
# SSH to Ubuntu VM first
ssh <username>@<vm-ip>

# List running containers
sudo docker ps

# List all containers
sudo docker ps -a

# View container logs
sudo docker logs <container-name>

# Stop container
sudo docker stop <container-name>

# Start container
sudo docker start <container-name>

# Execute command in container
sudo docker exec -it <container-name> bash
```

### Remote Docker Management

```bash
# Use Docker via SSH tunnel
export DOCKER_HOST=ssh://admin@10.0.10.200
docker ps  # Lists containers on remote host

# Or connect via Tailscale
export DOCKER_HOST=ssh://admin@ubuntu-pve01
docker ps
```

### Portainer/Rancher Access (Pending Deployment)

**Status:** Not yet deployed  
**Next Step:** Deploy Portainer or Rancher on one Ubuntu VM for centralized container management

---

## Network Troubleshooting

### Test Network Connectivity

```bash
# From any Proxmox node

# Test gateway connectivity
ping -c 3 10.0.10.1

# Test other nodes (Management VLAN)
ping -c 3 10.0.10.12
ping -c 3 10.0.10.13

# Test Corosync Link 0
ping -c 3 10.0.20.12
ping -c 3 10.0.20.13

# Test Corosync Link 1
ping -c 3 10.0.30.12
ping -c 3 10.0.30.13

# Test Replication Network
ping -c 3 10.0.40.12
ping -c 3 10.0.40.13

# Test DNS resolution
nslookup google.com
```

### Check Network Interfaces

```bash
# Show all interfaces
ip addr show

# Show bridge status
bridge link show

# Show VLAN configuration
bridge vlan show

# Check routing table
ip route show
```

---

## Security Best Practices

### Recommended Actions

1. **Change default root password** after initial setup
2. **Set up SSH key-based authentication** instead of passwords
3. **Enable firewall rules** on Proxmox nodes
4. **Configure fail2ban** to prevent brute-force attacks
5. **Regular security updates** on both Proxmox and Ubuntu VMs
6. **Use strong passwords** for all accounts
7. **Limit SSH access** to management network only
8. **Enable 2FA** for Proxmox web UI (optional)

### SSH Key Setup (Recommended)

```bash
# Generate SSH key on your local machine
ssh-keygen -t ed25519 -C "homelab-access"

# Copy public key to Proxmox nodes
ssh-copy-id root@10.0.10.11
ssh-copy-id root@10.0.10.12
ssh-copy-id root@10.0.10.13

# Copy public key to Ubuntu VMs (after installation)
ssh-copy-id <username>@<vm-ip>

# Test key-based authentication
ssh root@10.0.10.11
```

---

## Backup and Recovery

### Proxmox Configuration Backup

```bash
# Backup cluster configuration
tar -czf /root/pve-cluster-backup-$(date +%Y%m%d).tar.gz /etc/pve/

# Copy backup off-site
scp /root/pve-cluster-backup-*.tar.gz user@backup-server:/backups/
```

### VM Backup

- **Method 1:** Proxmox Backup Server (PBS) → Synology NAS
- **Method 2:** ZFS snapshots and replication
- **Method 3:** vzdump (Proxmox built-in backup)

```bash
# Manual VM backup
vzdump <vmid> --storage local --compress zstd
```

---

## Quick Reference Commands

### AI Agent Quick Start

```bash
# Connect to primary Proxmox node
sshpass -p 'mo$2K23TG&MciB4#' ssh -o StrictHostKeyChecking=no root@10.0.10.11

# Check cluster health
pvecm status && corosync-cfgtool -s && zpool status rpool-local

# List all VMs across cluster
for node in 10.0.10.11 10.0.10.12 10.0.10.13; do
  echo "=== Node $node ==="
  sshpass -p 'mo$2K23TG&MciB4#' ssh -o StrictHostKeyChecking=no root@$node "qm list"
done

# Check VM status
sshpass -p 'mo$2K23TG&MciB4#' ssh -o StrictHostKeyChecking=no root@10.0.10.11 "qm status 100"
```

---

## Tailscale Mesh VPN

### Tailscale IPs

**Proxmox Hosts:**
- pve1: `100.76.74.15`
- pve2: `100.82.138.127`
- pve3: `100.75.74.62`

**Ubuntu VMs:**
- ubuntu-pve01: `100.112.195.118`
- ubuntu-pve02: `100.122.206.35`
- ubuntu-pve03: `100.92.203.78`

### Remote Access via Tailscale

```bash
# SSH to Proxmox hosts from anywhere
ssh root@pve1  # or 100.76.74.15
ssh root@pve2

# SSH to Ubuntu VMs from anywhere
ssh admin@ubuntu-pve01  # or 100.112.195.118
ssh admin@ubuntu-pve02

# Access Proxmox Web UI via Tailscale
https://100.76.74.15:8006

# Use Docker remotely via Tailscale
export DOCKER_HOST=ssh://admin@ubuntu-pve01
docker ps
```

**See**: [`TAILSCALE-DEPLOYMENT.md`](../TAILSCALE-DEPLOYMENT.md) for full setup details and troubleshooting

---

## Deployment Status

### Current Status (as of 2026-01-01)

- ✅ Proxmox cluster fully deployed (3 nodes)
- ✅ ZFS storage configured on all nodes
- ✅ Network VLANs configured
- ✅ Cluster quorum and HA configured
- ✅ ZFS replication framework set up
- ✅ Ubuntu Server VMs deployed (101, 102, 103) - IPs: 10.0.10.200-202
- ✅ VMs running Ubuntu 24.04 LTS with static IPs
- ✅ Docker 29.1.3 installed on all VMs
- ✅ Tailscale mesh VPN configured on all hosts and VMs
- ⏳ Portainer/Rancher deployment pending

### Next Steps

1. Deploy Portainer or Rancher for centralized container management
2. Configure VM replication jobs
3. Add VMs to HA group (optional)
4. Deploy production containers

---

## Changelog

| Date | Change | Author |
|------|--------|--------|
| 2026-01-01 | Initial document creation | AI Agent |
| 2026-01-01 | VM deployment and Docker installation complete | AI Agent |
| 2026-01-01 | Tailscale mesh VPN added | AI Agent |
| 2026-01-01 | Documentation cleanup and consolidation | AI Agent |

---

## Support and Troubleshooting

For issues or questions, refer to:
- [`docs/architecture.md`](architecture.md) - Architecture details
- [`docs/troubleshooting.md`](troubleshooting.md) - Common issues
- [`docs/phase1-implementation.md`](phase1-implementation.md) - Implementation guide
- Proxmox documentation: https://pve.proxmox.com/pve-docs/
- Ubuntu Server documentation: https://ubuntu.com/server/docs


