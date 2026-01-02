#!/bin/bash
# 98-quick-benchmark.sh
# Quick Proxmox Cluster Performance Benchmark (2-3 minutes)

set -euo pipefail

echo "============================================"
echo "  QUICK CLUSTER BENCHMARK"
echo "============================================"
echo "Node: $(hostname)"
echo "Start: $(date +%H:%M:%S)"
echo "============================================"
echo ""

# System Info
echo "=== SYSTEM INFO ==="
echo "CPU: $(lscpu | grep 'Model name' | cut -d: -f2 | xargs)"
echo "Cores: $(nproc)"
echo "RAM: $(free -h | grep Mem | awk '{print $2}')"
echo "Proxmox: $(pveversion | head -1)"
echo ""

# ZFS Pool
echo "=== ZFS POOL ==="
zpool list rpool-local
echo ""

# Quick Storage Test
echo "=== STORAGE TEST (Quick) ==="
echo "Sequential Write Test..."
dd if=/dev/zero of=/rpool-local/test-write bs=1M count=1024 oflag=direct 2>&1 | grep -E 'copied|MB/s'
echo ""
echo "Sequential Read Test..."
dd if=/rpool-local/test-write of=/dev/null bs=1M iflag=direct 2>&1 | grep -E 'copied|MB/s'
rm -f /rpool-local/test-write
echo ""

# Network Tests
echo "=== NETWORK TESTS ==="
HOSTNAME=$(hostname -s)
case "$HOSTNAME" in
    pve1) TARGET="10.0.10.12";;
    pve2) TARGET="10.0.10.13";;
    pve3) TARGET="10.0.10.11";;
    *) TARGET="";;
esac

if [ -n "$TARGET" ]; then
    echo "Ping to next node ($TARGET):"
    ping -c 5 -i 0.2 "$TARGET" 2>&1 | tail -2
    echo ""
    echo "Ping to Corosync link:"
    TARGET_COROSYNC="${TARGET/10.0.10/10.0.20}"
    ping -c 5 -i 0.2 "$TARGET_COROSYNC" 2>&1 | tail -2
fi
echo ""

# Cluster Status
echo "=== CLUSTER STATUS ==="
pvecm status | grep -E 'Name:|Nodes:|Quorate:|Expected|Total votes'
echo ""
echo "Corosync Latency:"
corosync-cfgtool -s | grep -E 'Link ID|addr|nodeid' | head -8
echo ""

# CPU Quick Test (5 seconds)
echo "=== CPU TEST (5 sec) ==="
sysbench cpu --threads=$(nproc) --time=5 run 2>&1 | grep -E 'events per second'
echo ""

# Storage Summary
echo "=== STORAGE SUMMARY ==="
pvesm status
echo ""

# Results Summary
echo "============================================"
echo "  BENCHMARK COMPLETE"
echo "============================================"
echo "End: $(date +%H:%M:%S)"
echo ""
echo "Key Metrics:"
echo "- ZFS Pool: $(zpool list -H rpool-local | awk '{print $2 " total, " $4 " free"}')"
echo "- Cluster: $(pvecm status | grep 'Nodes:' | awk '{print $2}') nodes, $(pvecm status | grep 'Quorate:' | awk '{print $2}')"
echo "- Corosync: $(corosync-cfgtool -s | grep -c 'connected') links active"
echo "============================================"


