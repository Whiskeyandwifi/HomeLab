#!/bin/bash
# 99-cluster-benchmark.sh
# Comprehensive Proxmox Cluster Performance Benchmark
# Run this on any node in the cluster

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RESULTS_FILE="/tmp/cluster-benchmark-$(date +%Y%m%d-%H%M%S).txt"

echo "============================================"
echo "  PROXMOX CLUSTER BENCHMARK SUITE"
echo "============================================"
echo "Start Time: $(date)"
echo "Node: $(hostname)"
echo "Results will be saved to: $RESULTS_FILE"
echo "============================================"
echo ""

# Function to log results
log_result() {
    echo "$1" | tee -a "$RESULTS_FILE"
}

# Function to run benchmark section
benchmark_section() {
    local title="$1"
    echo ""
    echo "=========================================="
    echo "  $title"
    echo "=========================================="
    log_result ""
    log_result "=========================================="
    log_result "  $title"
    log_result "=========================================="
}

# 1. SYSTEM INFORMATION
benchmark_section "SYSTEM INFORMATION"
log_result "Hostname: $(hostname)"
log_result "Proxmox Version: $(pveversion | head -1)"
log_result "Kernel: $(uname -r)"
log_result "CPU: $(lscpu | grep 'Model name' | cut -d: -f2 | xargs)"
log_result "CPU Cores: $(nproc)"
log_result "Total RAM: $(free -h | grep Mem | awk '{print $2}')"
log_result "Uptime: $(uptime -p)"

# 2. STORAGE PERFORMANCE (ZFS)
benchmark_section "STORAGE PERFORMANCE (ZFS)"

if command -v fio &> /dev/null; then
    log_result "Running fio benchmarks..."
    
    # Sequential Write
    log_result "Sequential Write (1GB, bs=1M):"
    fio --name=seq-write --ioengine=libaio --iodepth=4 --rw=write \
        --bs=1M --direct=1 --size=1G --numjobs=1 --runtime=30 \
        --group_reporting --filename=/rpool-local/benchmark-seq-write 2>&1 | \
        grep -E 'write:.*bw=' | tee -a "$RESULTS_FILE"
    
    # Sequential Read
    log_result "Sequential Read (1GB, bs=1M):"
    fio --name=seq-read --ioengine=libaio --iodepth=4 --rw=read \
        --bs=1M --direct=1 --size=1G --numjobs=1 --runtime=30 \
        --group_reporting --filename=/rpool-local/benchmark-seq-write 2>&1 | \
        grep -E 'read:.*bw=' | tee -a "$RESULTS_FILE"
    
    # Random 4K Write
    log_result "Random 4K Write:"
    fio --name=rand-write --ioengine=libaio --iodepth=16 --rw=randwrite \
        --bs=4k --direct=1 --size=512M --numjobs=4 --runtime=30 \
        --group_reporting --filename=/rpool-local/benchmark-rand-write 2>&1 | \
        grep -E 'write:.*IOPS=' | tee -a "$RESULTS_FILE"
    
    # Random 4K Read
    log_result "Random 4K Read:"
    fio --name=rand-read --ioengine=libaio --iodepth=16 --rw=randread \
        --bs=4k --direct=1 --size=512M --numjobs=4 --runtime=30 \
        --group_reporting --filename=/rpool-local/benchmark-rand-write 2>&1 | \
        grep -E 'read:.*IOPS=' | tee -a "$RESULTS_FILE"
    
    # Cleanup
    rm -f /rpool-local/benchmark-*
else
    log_result "fio not installed. Installing..."
    apt-get update -qq && apt-get install -y fio > /dev/null 2>&1
    log_result "fio installed. Please re-run benchmark."
fi

# ZFS Pool Status
log_result ""
log_result "ZFS Pool Status:"
zpool status rpool-local | grep -E 'state:|NAME|rpool-local|nvme' | tee -a "$RESULTS_FILE"

log_result ""
log_result "ZFS Pool Usage:"
zpool list rpool-local | tee -a "$RESULTS_FILE"

# 3. NETWORK PERFORMANCE
benchmark_section "NETWORK PERFORMANCE"

HOSTNAME=$(hostname -s)
case "$HOSTNAME" in
    pve1)
        TARGET_MGMT="10.0.10.12"
        TARGET_COROSYNC="10.0.20.12"
        TARGET_NODE="pve2"
        ;;
    pve2)
        TARGET_MGMT="10.0.10.13"
        TARGET_COROSYNC="10.0.20.13"
        TARGET_NODE="pve3"
        ;;
    pve3)
        TARGET_MGMT="10.0.10.11"
        TARGET_COROSYNC="10.0.20.11"
        TARGET_NODE="pve1"
        ;;
    *)
        log_result "Unknown hostname, skipping network tests"
        TARGET_MGMT=""
        ;;
esac

if [ -n "$TARGET_MGMT" ]; then
    log_result "Testing connectivity to $TARGET_NODE..."
    
    # Ping tests
    log_result ""
    log_result "Ping Test (VLAN 10 Management):"
    ping -c 10 -i 0.2 "$TARGET_MGMT" 2>&1 | tail -2 | tee -a "$RESULTS_FILE"
    
    log_result ""
    log_result "Ping Test (VLAN 20 Corosync):"
    ping -c 10 -i 0.2 "$TARGET_COROSYNC" 2>&1 | tail -2 | tee -a "$RESULTS_FILE"
    
    # iperf3 tests (if server is running on target)
    if command -v iperf3 &> /dev/null; then
        log_result ""
        log_result "Note: For iperf3 tests, run 'iperf3 -s' on $TARGET_NODE first"
        log_result "Then re-run this benchmark to get throughput results"
    else
        log_result ""
        log_result "iperf3 not installed. Install with: apt install -y iperf3"
    fi
fi

# 4. CLUSTER STATUS
benchmark_section "CLUSTER STATUS"

log_result "Cluster Information:"
pvecm status | grep -E 'Name:|Nodes:|Quorate:|Expected votes:' | tee -a "$RESULTS_FILE"

log_result ""
log_result "Cluster Nodes:"
pvecm nodes | tee -a "$RESULTS_FILE"

log_result ""
log_result "Corosync Status:"
corosync-cfgtool -s 2>&1 | head -20 | tee -a "$RESULTS_FILE"

# 5. CPU BENCHMARK
benchmark_section "CPU PERFORMANCE"

if command -v sysbench &> /dev/null; then
    log_result "Running sysbench CPU test (10 seconds)..."
    sysbench cpu --threads=$(nproc) --time=10 run 2>&1 | \
        grep -E 'events per second:|total time:|min:|avg:|max:' | tee -a "$RESULTS_FILE"
else
    log_result "sysbench not installed. Installing..."
    apt-get update -qq && apt-get install -y sysbench > /dev/null 2>&1
    log_result "sysbench installed. Please re-run benchmark."
fi

# 6. MEMORY BANDWIDTH
benchmark_section "MEMORY PERFORMANCE"

if command -v sysbench &> /dev/null; then
    log_result "Running sysbench memory test..."
    sysbench memory --threads=$(nproc) --memory-total-size=10G run 2>&1 | \
        grep -E 'Total operations:|transferred|total time:' | tee -a "$RESULTS_FILE"
fi

# 7. STORAGE SUMMARY
benchmark_section "STORAGE SUMMARY"

log_result "Available Storage:"
pvesm status | tee -a "$RESULTS_FILE"

# 8. FINAL SUMMARY
benchmark_section "BENCHMARK COMPLETE"

log_result "End Time: $(date)"
log_result "Results saved to: $RESULTS_FILE"
log_result ""
log_result "To view results: cat $RESULTS_FILE"
log_result ""
log_result "For network throughput testing:"
log_result "  On target node: iperf3 -s"
log_result "  On this node: iperf3 -c <target-ip> -t 30"

echo ""
echo "============================================"
echo "Benchmark complete! Results: $RESULTS_FILE"
echo "============================================"


