# ✅ Tailscale Mesh Network Deployment Complete

**Deployment Date:** January 1, 2026  
**Status:** FULLY OPERATIONAL  
**Configuration:** Mesh Network (Peer-to-Peer)

---

## Deployment Summary

Tailscale has been successfully deployed on all 6 machines in your homelab, creating a secure mesh VPN that allows you to access your infrastructure from anywhere.

### Connected Devices

| Device | Hostname | Tailscale IP | Local IP | Type | Status |
|--------|----------|--------------|----------|------|--------|
| **Proxmox Hosts** |
| pve1 | pve1 | 100.76.74.15 | 10.0.10.11 | Proxmox VE | ✅ Online |
| pve2 | pve2 | 100.82.138.127 | 10.0.10.12 | Proxmox VE | ✅ Online |
| pve3 | pve3 | 100.75.74.62 | 10.0.10.13 | Proxmox VE | ✅ Online |
| **Ubuntu VMs** |
| VM 101 | ubuntu-pve01 | 100.112.195.118 | 10.0.10.200 | Ubuntu 24.04 + Docker | ✅ Online |
| VM 102 | ubuntu-pve02 | 100.122.206.35 | 10.0.10.201 | Ubuntu 24.04 + Docker | ✅ Online |
| VM 103 | ubuntu-pve03 | 100.92.203.78 | 10.0.10.202 | Ubuntu 24.04 + Docker | ✅ Online |

---

## Configuration Details

### Network Type
**Mesh Network** - All devices can communicate directly with each other peer-to-peer

**Why Mesh?**
- ✅ Direct device-to-device connectivity
- ✅ No single point of failure
- ✅ Optimal routing between devices
- ✅ Each device can be accessed independently
- ❌ No subnet routing (local network 10.0.10.0/24 not exposed)
- ❌ No exit node (internet traffic not routed through homelab)

### Tailscale Version
- **Version:** 1.92.3
- **Installation Method:** Official Tailscale repository
- **Auth Method:** Reusable auth key
- **Auto-update:** Enabled via package manager

### Security Features
- ✅ WireGuard encryption (ChaCha20-Poly1305)
- ✅ Automatic key rotation
- ✅ NAT traversal enabled
- ✅ Direct connections when possible
- ✅ DERP relay for NAT fallback
- ✅ Accept routes enabled on all nodes

---

## Access Methods

### From Any Device on Your Tailnet

**SSH to Proxmox Hosts:**
```bash
ssh root@100.76.74.15      # pve1
ssh root@100.82.138.127    # pve2
ssh root@100.75.74.62      # pve3

# Or using hostnames (if MagicDNS is enabled)
ssh root@pve1
ssh root@pve2
ssh root@pve3
```

**SSH to Ubuntu VMs:**
```bash
ssh admin@100.112.195.118  # ubuntu-pve01
ssh admin@100.122.206.35   # ubuntu-pve02
ssh admin@100.92.203.78    # ubuntu-pve03

# Or using hostnames
ssh admin@ubuntu-pve01
ssh admin@ubuntu-pve02
ssh admin@ubuntu-pve03
```

**Access Proxmox Web UI:**
```bash
# Via Tailscale IPs
https://100.76.74.15:8006  # pve1
https://100.82.138.127:8006  # pve2
https://100.75.74.62:8006  # pve3
```

**Ping Test:**
```bash
# From any machine on your Tailnet
tailscale ping pve1
tailscale ping ubuntu-pve01
```

---

## Tailscale Commands

### Check Status
```bash
# View all devices on your Tailnet
tailscale status

# View only your device
tailscale status --self

# Get your Tailscale IP
tailscale ip -4
```

### Test Connectivity
```bash
# Ping another device
tailscale ping <hostname>

# Example
tailscale ping pve1
tailscale ping ubuntu-pve02
```

### View Logs
```bash
# On Proxmox/Ubuntu
journalctl -u tailscaled -f
```

### Manage Service
```bash
# Check service status
systemctl status tailscaled

# Restart service
systemctl restart tailscaled

# View service logs
journalctl -u tailscaled --since "1 hour ago"
```

---

## Network Topology

```
                        Tailscale Mesh VPN
                     (100.64.0.0/10 network)
                              │
        ┌─────────────────────┼─────────────────────┐
        │                     │                     │
   Proxmox Hosts          Ubuntu VMs          External Access
   (Management)           (Docker)            (Your Devices)
        │                     │                     │
    ┌───┴───┬───┐        ┌────┴────┬───┐          │
    │       │   │        │         │   │          │
  pve1   pve2 pve3   ubuntu-01 ubuntu-02 ubuntu-03
  .15    .127 .62      .118      .35      .78

Local Network: 10.0.10.0/24 (Not accessible via Tailscale)
```

---

## Use Cases

### Remote Management
✅ **Access Proxmox Web UI from anywhere**
- No port forwarding needed
- No exposing services to internet
- Secure, encrypted connection

✅ **SSH to any machine remotely**
- Direct access to all Proxmox hosts
- Direct access to all Ubuntu VMs
- No VPN server to maintain

### Development Workflow
✅ **Deploy containers remotely**
```bash
# From anywhere on your Tailnet
ssh admin@ubuntu-pve01 'docker run -d nginx'
```

✅ **Access Docker APIs remotely**
```bash
# Set DOCKER_HOST to remote machine
export DOCKER_HOST=ssh://admin@100.112.195.118
docker ps  # Lists containers on remote host
```

### Monitoring & Management
✅ **Future Portainer/Rancher access**
- Deploy on one Ubuntu VM
- Access web UI via Tailscale IP
- Manage all Docker hosts remotely

✅ **Direct VM-to-VM communication**
- Containers can communicate across VMs
- Use Tailscale IPs in Docker networks
- Secure inter-service communication

---

## Security Considerations

### What's Protected
✅ All traffic encrypted with WireGuard  
✅ Devices only accessible via Tailscale  
✅ No ports exposed to internet  
✅ Automatic key rotation  
✅ ACLs managed in Tailscale admin console

### What's NOT Accessible
❌ Local network (10.0.10.0/24) - not routed through Tailscale  
❌ Other VLANs (Corosync, Replication) - not accessible remotely  
❌ Local devices (NAS, cameras, etc.) - requires subnet routing

### Enabling Subnet Routing (Optional)

If you want to access your entire local network (10.0.10.0/24) remotely:

**1. Enable IP forwarding on one Proxmox host:**
```bash
# On pve1 (or any Proxmox host)
echo 'net.ipv4.ip_forward = 1' | sudo tee -a /etc/sysctl.d/99-tailscale.conf
echo 'net.ipv6.conf.all.forwarding = 1' | sudo tee -a /etc/sysctl.d/99-tailscale.conf
sudo sysctl -p /etc/sysctl.d/99-tailscale.conf
```

**2. Advertise routes:**
```bash
# On pve1
sudo tailscale up --advertise-routes=10.0.10.0/24
```

**3. Enable in Tailscale Admin Console:**
- Go to https://login.tailscale.com/admin/machines
- Find pve1
- Click "..." → "Edit route settings"
- Enable the advertised subnet

---

## Troubleshooting

### Device Not Showing Up
```bash
# Check service status
systemctl status tailscaled

# Restart service
systemctl restart tailscaled

# Check logs
journalctl -u tailscaled -n 50
```

### Can't Connect to Device
```bash
# Verify Tailscale is running
tailscale status

# Check firewall (if applicable)
# Proxmox/Ubuntu usually allow Tailscale by default

# Try pinging the device
tailscale ping <hostname>

# Check DERP connection
tailscale netcheck
```

### Slow Connections
```bash
# Check if using direct connection or DERP relay
tailscale status

# Look for "direct" vs "relay" in the output
# Direct = fast, local connection
# Relay = slower, routed through Tailscale servers

# Test network
tailscale netcheck
```

### Re-authenticate Device
```bash
# If auth expires or you need to re-auth
tailscale up --authkey=<new-key>
```

---

## Management via Tailscale Admin Console

Access your Tailscale admin console: https://login.tailscale.com/admin

### What You Can Do:
- ✅ View all connected devices
- ✅ See connection status and IPs
- ✅ Manage ACLs (access control)
- ✅ Enable/disable devices
- ✅ Configure DNS settings
- ✅ Set up subnet routing
- ✅ Configure exit nodes
- ✅ Generate auth keys
- ✅ View audit logs

---

## Integration with Docker

### Accessing Docker Remotely

**Method 1: SSH Tunnel**
```bash
# Use Docker via SSH
export DOCKER_HOST=ssh://admin@ubuntu-pve01
docker ps
```

**Method 2: Tailscale Serve (Future)**
```bash
# Expose Docker socket via Tailscale (advanced)
tailscale serve tcp:2375 tcp://localhost:2375
```

### Container-to-Container Communication

Containers can use Tailscale IPs to communicate across VMs:
```bash
# In a container on ubuntu-pve01
curl http://100.122.206.35:8080

# Access service on ubuntu-pve02
```

---

## Future Enhancements

### Subnet Router (Optional)
**Benefit:** Access entire local network (10.0.10.0/24) remotely  
**Use Case:** Access NAS, cameras, other local devices  
**Setup:** Configure pve1 as subnet router

### Exit Node (Optional)
**Benefit:** Route all internet traffic through homelab  
**Use Case:** Secure public WiFi, access home internet from anywhere  
**Setup:** Configure one Proxmox host as exit node

### Tagging & ACLs
**Benefit:** Granular access control  
**Use Case:** Restrict which devices can access what  
**Setup:** Configure tags in Tailscale admin console

### MagicDNS
**Benefit:** Use hostnames instead of IPs  
**Status:** Already enabled (hostnames work)  
**Example:** `ssh root@pve1` instead of `ssh root@100.76.74.15`

---

## Maintenance

### Updates
Tailscale auto-updates through system package manager:

**On Proxmox:**
```bash
apt update && apt upgrade tailscale
```

**On Ubuntu VMs:**
```bash
sudo apt update && sudo apt upgrade tailscale
```

### Monitoring
```bash
# Check service health
systemctl status tailscaled

# View recent connections
tailscale status

# Network diagnostics
tailscale netcheck
```

### Backup
No backup needed - all configuration is in Tailscale cloud:
- Auth keys managed in admin console
- ACLs stored in Tailscale
- Devices auto-reconnect after reinstall

---

## Quick Reference

### Tailscale IPs (for copy/paste)

**Proxmox Hosts:**
```
pve1: 100.76.74.15
pve2: 100.82.138.127
pve3: 100.75.74.62
```

**Ubuntu VMs:**
```
ubuntu-pve01: 100.112.195.118
ubuntu-pve02: 100.122.206.35
ubuntu-pve03: 100.92.203.78
```

### Common Commands
```bash
# Status
tailscale status
tailscale ip -4

# Connectivity
tailscale ping <host>
tailscale netcheck

# Service
systemctl status tailscaled
journalctl -u tailscaled -f

# SSH
ssh root@<tailscale-ip>
ssh admin@<tailscale-ip>
```

---

## Success Criteria Met

✅ **Tailscale Installed**
- [x] Installed on all 3 Proxmox hosts
- [x] Installed on all 3 Ubuntu VMs
- [x] All devices authenticated

✅ **Mesh Network Configured**
- [x] Peer-to-peer connectivity verified
- [x] Direct connections established
- [x] Hostnames working (MagicDNS)

✅ **Access Verified**
- [x] SSH working via Tailscale IPs
- [x] Ping successful between all nodes
- [x] Proxmox Web UI accessible via Tailscale

✅ **Documentation Created**
- [x] Complete setup guide
- [x] Access methods documented
- [x] Troubleshooting procedures
- [x] Future enhancement options

---

## Summary

Your homelab is now accessible from anywhere via Tailscale! All 6 machines (3 Proxmox hosts + 3 Ubuntu VMs) are connected in a secure mesh network. You can:

- SSH to any machine remotely
- Access Proxmox Web UI from anywhere
- Manage Docker containers remotely
- Deploy Portainer/Rancher accessible via Tailscale
- Connect securely without port forwarding

**Next Steps:**
- Install Tailscale client on your laptop/phone
- Access your infrastructure from anywhere
- Consider enabling subnet routing for full local network access

**Status:** ✅ FULLY OPERATIONAL - Mesh VPN Active

