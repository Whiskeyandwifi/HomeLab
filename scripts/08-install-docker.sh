#!/bin/bash

# Docker Installation Script for Ubuntu VMs
# Run this script on each Ubuntu VM (101, 102, 103) after cloud-init completes

set -e

echo "=== Docker Installation Script ==="
echo "This script will install Docker Engine on Ubuntu 24.04 LTS"
echo ""

# Update package database
echo "[1/5] Updating package database..."
sudo apt-get update -qq

# Install prerequisites
echo "[2/5] Installing prerequisites..."
sudo apt-get install -y -qq ca-certificates curl gnupg lsb-release

# Add Docker's official GPG key
echo "[3/5] Adding Docker GPG key..."
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

# Set up Docker repository
echo "[4/5] Setting up Docker repository..."
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# Install Docker Engine
echo "[5/5] Installing Docker Engine..."
sudo apt-get update -qq
sudo apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Add current user to docker group
echo "Adding user '$USER' to docker group..."
sudo usermod -aG docker $USER

# Enable and start Docker
echo "Enabling Docker service..."
sudo systemctl enable docker
sudo systemctl start docker

# Verify installation
echo ""
echo "=== Docker Installation Complete ===" 
docker --version
echo ""
echo "Docker Compose:"
docker compose version
echo ""
echo "✅ Docker installed successfully!"
echo ""
echo "NOTE: You may need to log out and back in for group changes to take effect."
echo "      Or run: newgrp docker"
echo ""

