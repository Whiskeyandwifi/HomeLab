#!/bin/bash
# test-cluster-health.sh
# Comprehensive cluster health validation script

set -euo pipefail

PASS="\033[0;32m[PASS]\033[0m"
FAIL="\033[0;31m[FAIL]\033[0m"
WARN="\033[0;33m[WARN]\033[0m"
INFO="\033[0;36m[INFO]\033[0m"

TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0
WARNED_TESTS=0

echo "============================================"
echo "Proxmox Cluster Health Validation"
echo "============================================"
echo ""

# Helper function to run test
run_test() {
    local test_name="$1"
    local test_command="$2"
    local expected="$3"

    TOTAL_TESTS=$((TOTAL_TESTS + 1))

    echo -n "Testing: $test_name ... "

    if eval "$test_command" &>/dev/null; then
        echo -e "$PASS"
        PASSED_TESTS=$((PASSED_TESTS + 1))
        return 0
    else
        echo -e "$FAIL"
        FAILED_TESTS=$((FAILED_TESTS + 1))
        return 1
    fi
}

# Helper function for warning tests (non-critical)
run_warn_test() {
    local test_name="$1"
    local test_command="$2"

    TOTAL_TESTS=$((TOTAL_TESTS + 1))

    echo -n "Testing: $test_name ... "

    if eval "$test_command" &>/dev/null; then
        echo -e "$PASS"
        PASSED_TESTS=$((PASSED_TESTS + 1))
        return 0
    else
        echo -e "$WARN"
        WARNED_TESTS=$((WARNED_TESTS + 1))
        return 1
    fi
}

echo -e "${INFO} Testing Cluster Membership"
echo "============================================"

run_test "Cluster exists" "pvecm status" "Cluster should exist"
run_test "Cluster name is 'homelab-cluster'" "pvecm status | grep -q 'Cluster name:.*homelab-cluster'" "Expected cluster name"
run_test "Expected votes: 3" "pvecm status | grep -q 'Expected votes:.*3'" "Should have 3 votes"
run_test "Cluster is quorate" "pvecm status | grep -q 'Quorate:.*Yes'" "Cluster must be quorate"

echo ""
echo -e "${INFO} Testing Cluster Nodes"
echo "============================================"

run_test "pve1 in cluster" "pvecm nodes | grep -q pve1" "pve1 should be visible"
run_test "pve2 in cluster" "pvecm nodes | grep -q pve2" "pve2 should be visible"
run_test "pve3 in cluster" "pvecm nodes | grep -q pve3" "pve3 should be visible"
run_test "Total nodes: 3" "pvecm status | grep -q 'Nodes:.*3'" "Should have 3 nodes"

echo ""
echo -e "${INFO} Testing Corosync Configuration"
echo "============================================"

run_test "Corosync is running" "systemctl is-active corosync" "Corosync service must be active"
run_test "pve-cluster is running" "systemctl is-active pve-cluster" "pve-cluster service must be active"
run_test "Corosync Link 0 active" "corosync-cfgtool -s | grep -q 'Link ID 0'" "Link 0 should be active"
run_test "Corosync Link 1 active" "corosync-cfgtool -s | grep -q 'Link ID 1'" "Link 1 should be active"

echo ""
echo -e "${INFO} Testing Network Connectivity"
echo "============================================"

# Detect current node
HOSTNAME=$(hostname -s)

case "$HOSTNAME" in
    pve1)
        run_test "pve1 -> pve2 (VLAN 20)" "ping -c 2 -W 2 10.0.20.12" "Corosync Link 0 to pve2"
        run_test "pve1 -> pve3 (VLAN 20)" "ping -c 2 -W 2 10.0.20.13" "Corosync Link 0 to pve3"
        run_test "pve1 -> pve2 (VLAN 30)" "ping -c 2 -W 2 10.0.30.12" "Corosync Link 1 to pve2"
        run_test "pve1 -> pve3 (VLAN 30)" "ping -c 2 -W 2 10.0.30.13" "Corosync Link 1 to pve3"
        run_test "pve1 -> pve2 (VLAN 40)" "ping -c 2 -W 2 10.0.40.12" "Replication to pve2"
        run_test "pve1 -> pve3 (VLAN 40)" "ping -c 2 -W 2 10.0.40.13" "Replication to pve3"
        ;;
    pve2)
        run_test "pve2 -> pve1 (VLAN 20)" "ping -c 2 -W 2 10.0.20.11" "Corosync Link 0 to pve1"
        run_test "pve2 -> pve3 (VLAN 20)" "ping -c 2 -W 2 10.0.20.13" "Corosync Link 0 to pve3"
        run_test "pve2 -> pve1 (VLAN 30)" "ping -c 2 -W 2 10.0.30.11" "Corosync Link 1 to pve1"
        run_test "pve2 -> pve3 (VLAN 30)" "ping -c 2 -W 2 10.0.30.13" "Corosync Link 1 to pve3"
        run_test "pve2 -> pve1 (VLAN 40)" "ping -c 2 -W 2 10.0.40.11" "Replication to pve1"
        run_test "pve2 -> pve3 (VLAN 40)" "ping -c 2 -W 2 10.0.40.13" "Replication to pve3"
        ;;
    pve3)
        run_test "pve3 -> pve1 (VLAN 20)" "ping -c 2 -W 2 10.0.20.11" "Corosync Link 0 to pve1"
        run_test "pve3 -> pve2 (VLAN 20)" "ping -c 2 -W 2 10.0.20.12" "Corosync Link 0 to pve2"
        run_test "pve3 -> pve1 (VLAN 30)" "ping -c 2 -W 2 10.0.30.11" "Corosync Link 1 to pve1"
        run_test "pve3 -> pve2 (VLAN 30)" "ping -c 2 -W 2 10.0.30.12" "Corosync Link 1 to pve2"
        run_test "pve3 -> pve1 (VLAN 40)" "ping -c 2 -W 2 10.0.40.11" "Replication to pve1"
        run_test "pve3 -> pve2 (VLAN 40)" "ping -c 2 -W 2 10.0.40.12" "Replication to pve2"
        ;;
esac

run_test "Gateway reachable" "ping -c 2 -W 2 10.0.10.1" "Should reach gateway"
run_test "DNS resolution working" "ping -c 2 -W 2 google.com" "Should resolve and reach google.com"

echo ""
echo -e "${INFO} Testing ZFS Storage"
echo "============================================"

run_test "ZFS pool 'rpool-local' exists" "zpool list rpool-local" "Pool should exist"
run_test "ZFS pool is ONLINE" "zpool status rpool-local | grep -q 'state: ONLINE'" "Pool must be healthy"
run_test "ZFS compression enabled (lz4)" "zfs get compression rpool-local | grep -q lz4" "Compression should be lz4"
run_test "ZFS atime is off" "zfs get atime rpool-local | grep -q off" "Atime should be off"
run_test "ZFS recordsize is 128K" "zfs get recordsize rpool-local | grep -q 128K" "Recordsize should be 128K"
run_test "Proxmox storage 'local-zfs' registered" "pvesm status | grep -q local-zfs" "Storage should be in Proxmox"

echo ""
echo -e "${INFO} Testing High Availability"
echo "============================================"

run_test "HA group 'Main-HA-Group' exists" "ha-manager groupconfig Main-HA-Group" "HA group should exist"
run_test "pve-ha-lrm service running" "systemctl is-active pve-ha-lrm" "HA LRM must be active"
run_test "pve-ha-crm service running" "systemctl is-active pve-ha-crm" "HA CRM must be active"
run_warn_test "Watchdog module loaded" "lsmod | grep -q softdog" "Watchdog for fencing"
run_warn_test "Watchdog device exists" "ls /dev/watchdog" "Watchdog device present"

echo ""
echo -e "${INFO} Testing Replication Framework"
echo "============================================"

run_warn_test "Replication helper script installed" "ls /usr/local/bin/pve-add-replication" "Helper script present"
run_warn_test "Replication guide exists" "ls /root/replication-guide.txt" "Guide documentation"

# Check if any replication jobs exist (won't fail if none exist yet)
if pvesr list &>/dev/null && [ "$(pvesr list | wc -l)" -gt 1 ]; then
    run_test "Replication jobs configured" "pvesr list | grep -q pve" "At least one replication job"
    run_test "Replication service running" "systemctl is-active pvesr" "pvesr service active"
else
    echo -e "${INFO} No replication jobs configured yet (this is OK for initial setup)"
fi

echo ""
echo -e "${INFO} Checking for Errors in Logs"
echo "============================================"

# Check recent logs for errors (non-critical)
run_warn_test "No recent Corosync errors" "! journalctl -u corosync --since '10 minutes ago' | grep -i error" "Corosync logs clean"
run_warn_test "No recent cluster errors" "! journalctl -u pve-cluster --since '10 minutes ago' | grep -i error" "Cluster logs clean"
run_warn_test "No recent HA errors" "! journalctl -u pve-ha-lrm --since '10 minutes ago' | grep -i error" "HA logs clean"

echo ""
echo "============================================"
echo "Validation Summary"
echo "============================================"
echo "Total Tests: $TOTAL_TESTS"
echo -e "Passed:      ${PASS} $PASSED_TESTS"
echo -e "Failed:      ${FAIL} $FAILED_TESTS"
echo -e "Warnings:    ${WARN} $WARNED_TESTS"
echo ""

if [ "$FAILED_TESTS" -eq 0 ]; then
    echo -e "${PASS} All critical tests passed!"
    echo ""
    echo "Your Proxmox cluster is healthy and ready for production use."
    echo ""
    echo "Next steps:"
    echo "  1. Run ./test-replication.sh to verify replication"
    echo "  2. Review success-criteria.md checklist"
    echo "  3. Create your first VMs/containers"
    echo "  4. Add VMs to HA: ha-manager add vm:<vmid> --group Main-HA-Group"
    echo ""
    exit 0
else
    echo -e "${FAIL} Some critical tests failed. Please review the output above."
    echo ""
    echo "Troubleshooting:"
    echo "  1. Check cluster status: pvecm status"
    echo "  2. Check Corosync logs: journalctl -u corosync"
    echo "  3. Check cluster logs: journalctl -u pve-cluster"
    echo "  4. Refer to docs/troubleshooting.md"
    echo ""
    exit 1
fi
