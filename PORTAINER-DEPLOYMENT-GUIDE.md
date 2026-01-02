# Portainer Deployment Guide

## Issue Summary

Automated deployment from my environment is blocked by SSH authentication to the Ubuntu VMs. The VMs appear to have password authentication disabled or the cloud-init password didn't apply correctly.

---

## Quick Manual Deployment (5 minutes)

### Step 1: SSH to VM 101

**Option A: Via Proxmox Web Console**
1. Open https://10.0.10.11:8006
2. Login as `root@pam` / `mo$2K23TG&MciB4#`
3. Click VM 101 → Console
4. Login as `admin` / `password`

**Option B: Via Terminal (if SSH works for you)**
```bash
ssh admin@10.0.10.200
# or via Tailscale
ssh admin@ubuntu-pve01
```

### Step 2: Deploy Portainer

Copy and paste these commands:

```bash
# Add admin to docker group (allows docker without sudo)
sudo usermod -aG docker admin

# Create Portainer volume
docker volume create portainer_data

# Deploy Portainer
docker run -d \
  --name portainer \
  --restart=always \
  -p 9000:9000 \
  -p 9443:9443 \
  -v /var/run/docker.sock:/var/run/docker.sock \
  -v portainer_data:/data \
  portainer/portainer-ce:latest

# Wait a moment
sleep 5

# Verify it's running
docker ps | grep portainer
```

### Step 3: Access Portainer

Open in your browser: **https://10.0.10.200:9443**

(Accept the self-signed certificate warning)

### Step 4: Initial Setup

1. **Create Admin Account**
   - Username: Choose your admin username
   - Password: Create strong password (save it!)
   - Click "Create user"

2. **Connect to Local Docker**
   - Select "Get Started"
   - This connects Portainer to VM 101's Docker

3. **Verify**
   - You should see Portainer's dashboard
   - Click "local" environment to see containers

---

## Adding Additional Docker Hosts (VM 102 & 103)

After Portainer is running, add the other two VMs:

### Prepare VMs 102 and 103

On **each VM** (102 and 103), run these commands via Proxmox console or SSH:

```bash
# VM 102: ssh admin@10.0.10.201
# VM 103: ssh admin@10.0.10.202

# Add admin to docker group
sudo usermod -aG docker admin

# Enable Docker API (insecure - for internal network only)
# Create daemon config
sudo mkdir -p /etc/docker
sudo tee /etc/docker/daemon.json << 'DOCKEREOF'
{
  "hosts": ["unix:///var/run/docker.sock", "tcp://0.0.0.0:2375"]
}
DOCKEREOF

# Create systemd override to remove conflicting -H flag
sudo mkdir -p /etc/systemd/system/docker.service.d
sudo tee /etc/systemd/system/docker.service.d/override.conf << 'OVERRIDEEOF'
[Service]
ExecStart=
ExecStart=/usr/bin/dockerd --containerd=/run/containerd/containerd.sock
OVERRIDEEOF

# Reload and restart Docker
sudo systemctl daemon-reload
sudo systemctl restart docker

# Verify Docker API is accessible
curl http://localhost:2375/version
```

### Add Endpoints in Portainer

1. **Login to Portainer**: https://10.0.10.200:9443

2. **Add VM 102**:
   - Click "Environments" → "Add environment"
   - Select "Docker Standalone"
   - Name: `ubuntu-pve02`
   - Environment URL: `10.0.10.201:2375`
   - Click "Add environment"

3. **Add VM 103**:
   - Click "Environments" → "Add environment"
   - Select "Docker Standalone"
   - Name: `ubuntu-pve03`
   - Environment URL: `10.0.10.202:2375`
   - Click "Add environment"

4. **Verify**:
   - Click "Home"
   - You should see all 3 environments (local, ubuntu-pve02, ubuntu-pve03)
   - All should show as "up" with green status

---

## Alternative: Agent-Based Deployment (More Secure)

Instead of exposing Docker API on port 2375, use Portainer agents:

### On VMs 102 and 103:

```bash
docker run -d \
  --name portainer_agent \
  --restart=always \
  -p 9001:9001 \
  -v /var/run/docker.sock:/var/run/docker.sock \
  -v /var/lib/docker/volumes:/var/lib/docker/volumes \
  portainer/agent:latest
```

### In Portainer UI:

- Add environment → Docker Standalone
- Select "Agent" connection type
- Environment URL: `10.0.10.201:9001` (for VM 102)
- Repeat for VM 103 with `10.0.10.202:9001`

---

## Security Note

⚠️ **Docker API on port 2375 is UNENCRYPTED and UNAUTHENTICATED**

For internal homelab use, this is acceptable since:
- Traffic stays on VLAN 10 (Management network)
- Not exposed to internet
- Firewall should block external access

For production environments, use:
- Portainer Agents (recommended)
- Docker TLS authentication
- Firewall rules limiting access

---

## Troubleshooting

### Portainer Container Won't Start

```bash
# Check logs
docker logs portainer

# Remove and redeploy
docker rm -f portainer
docker volume rm portainer_data
# Then redeploy
```

### Can't Connect to VM 102/103 from Portainer

```bash
# On the target VM, verify Docker API is listening
netstat -tlnp | grep 2375

# Test from VM 101
curl http://10.0.10.201:2375/version

# Check firewall
sudo ufw status
# If firewall is active, allow port 2375
sudo ufw allow 2375/tcp
```

### SSH Access Issues

If you can't SSH to the VMs, try:

1. **Reset password via Proxmox console**:
   ```bash
   # In VM console
   sudo passwd admin
   ```

2. **Enable password authentication**:
   ```bash
   # Edit SSH config
   sudo sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config
   sudo systemctl restart sshd
   ```

3. **Use Tailscale hostnames instead of IPs**

---

## After Successful Deployment

Update the authentication guide with:
- Portainer URL: https://10.0.10.200:9443
- Portainer admin username
- Access method (local network / Tailscale)

Run this to update docs:
```bash
# I'll update these automatically once you confirm it's working
```

---

## Quick Commands

```bash
# Check Portainer status
ssh admin@10.0.10.200 "docker ps | grep portainer"

# View Portainer logs
ssh admin@10.0.10.200 "docker logs portainer --tail 50"

# Restart Portainer
ssh admin@10.0.10.200 "docker restart portainer"

# Access Portainer
open https://10.0.10.200:9443
# or
open https://ubuntu-pve01:9443  # via Tailscale
```

---

## What I Need from You

To complete the automated deployment, please:

1. **Verify SSH credentials work for you**:
   ```bash
   ssh admin@10.0.10.200
   # Does this work with password: password?
   ```

2. **Or provide the working SSH method**:
   - Do you use SSH keys?
   - Is password auth enabled?
   - Different username/password?

3. **Or just run the manual steps above**:
   - Takes 5 minutes via Proxmox console
   - Then I can document the final configuration

Once Portainer is deployed, let me know and I'll:
- Update all documentation
- Create management scripts
- Document the complete container platform

