#!/bin/bash

# Portainer Deployment Script
# Deploys Portainer CE on VM 101 (ubuntu-pve01)

echo "╔═══════════════════════════════════════════════════════════╗"
echo "║                                                           ║"
echo "║         🐳 PORTAINER DEPLOYMENT SCRIPT 🐳                ║"
echo "║                                                           ║"
echo "╚═══════════════════════════════════════════════════════════╝"
echo ""

# VM connection details
VM_IP="10.0.10.200"
VM_USER="admin"

echo "Target: VM 101 (ubuntu-pve01) @ $VM_IP"
echo ""

# Check if we can reach the VM
echo "🔍 Testing connectivity to VM..."
if ! ping -c 1 -W 2 $VM_IP > /dev/null 2>&1; then
    echo "❌ Cannot reach VM at $VM_IP"
    echo "   Make sure you're on the same network or connected via Tailscale"
    exit 1
fi
echo "✅ VM is reachable"
echo ""

# Deploy Portainer
echo "📦 Deploying Portainer on VM 101..."
ssh ${VM_USER}@${VM_IP} << 'EOF'
# Add user to docker group if not already
sudo usermod -aG docker admin

# Create Portainer data volume
echo "Creating Portainer volume..."
sudo docker volume create portainer_data

# Deploy Portainer CE
echo "Deploying Portainer container..."
sudo docker run -d \
  --name portainer \
  --restart=always \
  -p 9000:9000 \
  -p 9443:9443 \
  -v /var/run/docker.sock:/var/run/docker.sock \
  -v portainer_data:/data \
  portainer/portainer-ce:latest

echo ""
echo "⏳ Waiting for Portainer to start..."
sleep 5

# Verify deployment
echo ""
echo "✅ Portainer container status:"
sudo docker ps --filter name=portainer --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'

echo ""
echo "📊 Portainer logs (last 10 lines):"
sudo docker logs portainer --tail 10
EOF

if [ $? -eq 0 ]; then
    echo ""
    echo "╔═══════════════════════════════════════════════════════════╗"
    echo "║                                                           ║"
    echo "║         ✅ PORTAINER DEPLOYED SUCCESSFULLY! ✅           ║"
    echo "║                                                           ║"
    echo "╚═══════════════════════════════════════════════════════════╝"
    echo ""
    echo "📍 ACCESS PORTAINER:"
    echo ""
    echo "   🌐 Local Network:"
    echo "      https://10.0.10.200:9443"
    echo "      http://10.0.10.200:9000"
    echo ""
    echo "   🔒 Via Tailscale:"
    echo "      https://ubuntu-pve01:9443"
    echo "      https://100.112.195.118:9443"
    echo ""
    echo "⚠️  FIRST-TIME SETUP:"
    echo "   1. Open https://10.0.10.200:9443 in your browser"
    echo "   2. Accept the self-signed certificate warning"
    echo "   3. Create admin username and password (save securely!)"
    echo "   4. Select 'Get Started' to connect to local Docker"
    echo ""
    echo "📝 NEXT STEPS:"
    echo "   After initial setup, add the other Docker hosts:"
    echo "   - VM 102: 10.0.10.201"
    echo "   - VM 103: 10.0.10.202"
    echo ""
    echo "   Run: ./scripts/10-add-docker-endpoints.sh"
    echo ""
else
    echo ""
    echo "❌ Deployment failed. Check errors above."
    exit 1
fi

