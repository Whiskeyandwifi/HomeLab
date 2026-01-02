# Deploy Portainer - Copy & Paste Commands

VM 101 is running and network is working. Deploy Portainer now using Proxmox console:

---

## Step 1: Open VM Console

1. Open: **https://10.0.10.11:8006**
2. Login: `root@pam` / `mo$2K23TG&MciB4#`
3. Left sidebar: Click **VM 101 (ubuntu-pve01)**
4. Click **>_ Console** button
5. If you see a login prompt, login:
   - Username: `admin`
   - Password: `password`

---

## Step 2: Deploy Portainer (Copy & Paste This Entire Block)

```bash
# Create Portainer volume
docker volume create portainer_data

# Deploy Portainer CE
docker run -d \
  --name portainer \
  --restart=always \
  -p 9000:9000 \
  -p 9443:9443 \
  -v /var/run/docker.sock:/var/run/docker.sock \
  -v portainer_data:/data \
  portainer/portainer-ce:latest

# Wait for Portainer to start
echo "Waiting for Portainer to start..."
sleep 10

# Check status
docker ps | grep portainer

# Show Portainer logs
docker logs portainer --tail 20
```

---

## Step 3: Access Portainer

After the commands complete successfully:

1. Open in your browser: **https://10.0.10.200:9443**
2. You may see "Your connection is not private" - click **Advanced** → **Proceed**
3. Create your admin account:
   - Choose username (e.g., `admin`)
   - Create strong password (save it!)
   - Click **Create user**
4. Select **Get Started**
5. You should see the Portainer dashboard!

---

## Troubleshooting

### If you see "docker: command not found"

Run this first:
```bash
# Add admin to docker group
sudo usermod -aG docker admin

# Log out and log back in, OR run:
newgrp docker

# Then try deploying Portainer again
```

### If port 9443 still isn't responding after deployment

Check if the container is running:
```bash
docker ps -a | grep portainer
```

If you see "Exited" status, check logs:
```bash
docker logs portainer
```

Restart the container:
```bash
docker restart portainer
```

### If you get "permission denied" errors

All commands need sudo or docker group membership:
```bash
# Use sudo before docker commands
sudo docker volume create portainer_data
sudo docker run -d --name portainer ...
```

---

## After Successful Deployment

Let me know it's working and I'll:
1. Update all documentation with Portainer URLs
2. Create scripts to add VM 102 and VM 103
3. Complete the centralized Docker management setup

---

## Quick Verification

Once deployed, you should be able to:
- Access https://10.0.10.200:9443 ✓
- See Portainer login/setup page ✓
- Create admin account ✓
- See "local" Docker environment ✓
- View running containers (including Portainer itself) ✓

