# UniFi Dream Machine Configuration Guide

This guide walks you through configuring your UniFi Dream Machine (UDM) to support the Proxmox 3-node cluster network topology.

## Network Requirements Summary

Your Proxmox cluster requires the following network configuration:

| VLAN | Purpose | Subnet | Gateway | Notes |
|------|---------|--------|--------|-------|
| 10 | Management | 10.0.10.0/24 | 10.0.10.1 | Web UI, API, SSH |
| 20 | Corosync Link 0 | 10.0.20.0/24 | None | Primary heartbeat (no gateway) |
| 30 | Corosync Link 1 | 10.0.30.0/24 | None | Secondary heartbeat (no gateway) |
| 40 | Replication | 10.0.40.0/24 | None | ZFS replication (no gateway) |

**DNS Servers**: 1.1.1.1, 8.8.8.8

---

## Step 1: Access UniFi Network Application

1. Open a web browser and navigate to your UDM's IP address (typically `https://192.168.1.1` or `https://unifi.ui.com`)
2. Log in with your UniFi account credentials
3. Navigate to the **Network** application (or Settings → Networks if using the new interface)

---

## Step 2: Create VLAN 10 - Management Network

1. Click **Create New Network** (or **Add Network**)
2. Configure as follows:
   - **Name**: `Proxmox-Management`
   - **Purpose**: `Corporate` (or `VLAN Only` if you want to use a different gateway)
   - **VLAN ID**: `10`
   - **Subnet**: `10.0.10.0/24`
   - **Gateway IP/Subnet**: `10.0.10.1/24`
   - **DHCP**: `Enabled`
   - **DHCP Range**: `10.0.10.50 - 10.0.10.200` (reserve .11-.13 for Proxmox nodes)
   - **DHCP DNS 1**: `1.1.1.1`
   - **DHCP DNS 2**: `8.8.8.8`
   - **DHCP DNS 3**: (leave blank)
   - **DHCP Lease Time**: `86400` (24 hours)
   - **IGMP Snooping**: `Enabled` (recommended)
   - **Multicast DNS**: `Enabled` (optional, for mDNS services)
3. Click **Apply** or **Save**

**Note**: If your UDM is not the gateway for this network (e.g., you have a separate router), set **Purpose** to `VLAN Only` and configure the gateway on your router instead.

---

## Step 3: Create VLAN 20 - Corosync Link 0

1. Click **Create New Network**
2. Configure as follows:
   - **Name**: `HomeLab-PRX-Corosync0` (or `Proxmox-Corosync-Link0`)
   - **Router**: `UDM-Pro` (or your router)
   - **Zone**: `Internal`
   - **IPv4 Address**: `10.0.20.1/24`
   - **IP Address Configuration**: `Manual`
   - **VLAN ID**: `20` (set to Manual mode)
   - **Subnet**: `10.0.20.0/24`
   - **DHCP Mode**: `None` (disabled - Proxmox nodes use static IPs)
   - **Feature Toggles**:
     - **Additional IPs**: Unchecked
     - **Isolate Network**: Unchecked (needed for cluster communication)
     - **Allow Internet Access**: Unchecked (not needed for cluster-only network)
     - **IGMP Snooping**: Checked (enable for multicast optimization)
     - **mDNS**: Unchecked (not needed for cluster heartbeat)
   - **IPv6**: 
     - **Interface Type**: `None` (disable IPv6)
   - **All DHCP Options**: Leave unchecked/disabled
   - **Domain Name**: Leave empty
3. Click **Apply** or **Save**

**Important Notes**:
- This VLAN does NOT need a gateway or DHCP - it's isolated for cluster heartbeat traffic only
- No DNS servers needed
- No domain name needed
- All DHCP options should be left unchecked/disabled
- IGMP Snooping helps optimize multicast traffic for Corosync

---

## Step 4: Create VLAN 30 - Corosync Link 1

1. Click **Create New Network**
2. Configure as follows:
   - **Name**: `Proxmox-Corosync-Link1`
   - **Purpose**: `VLAN Only`
   - **VLAN ID**: `30`
   - **Subnet**: `10.0.30.0/24`
   - **Gateway IP/Subnet**: (leave blank)
   - **DHCP**: `Disabled`
   - **IGMP Snooping**: `Enabled`
3. Click **Apply** or **Save**

---

## Step 5: Create VLAN 40 - Replication Network

1. Click **Create New Network**
2. Configure as follows:
   - **Name**: `Proxmox-Replication`
   - **Purpose**: `VLAN Only`
   - **VLAN ID**: `40`
   - **Subnet**: `10.0.40.0/24`
   - **Gateway IP/Subnet**: (leave blank)
   - **DHCP**: `Disabled`
   - **IGMP Snooping**: `Enabled`
3. Click **Apply** or **Save**

---

## Step 6: Configure Switch Ports (If Using UniFi Switches)

If your Proxmox nodes are connected to UniFi switches, configure the switch ports:

### For Each Proxmox Node Port (3 nodes × 2 ports = 6 ports total)

1. Navigate to **Devices** → Select your switch
2. Click on the port connected to the Proxmox node
3. Configure **Port Profile**:
   - **Port Profile**: `All` (or create a custom profile with VLANs 10, 20, 30, 40 tagged)
   - **Native Network**: (leave as default or set to VLAN 10 if you want untagged management)
   - **Tagged Networks**: Select all four VLANs (10, 20, 30, 40)
   - **Port Isolation**: `Disabled`
   - **STP**: `Enabled` (recommended)
4. Click **Apply**

**Alternative**: If you prefer untagged management traffic:
   - **Native Network**: `Proxmox-Management` (VLAN 10)
   - **Tagged Networks**: VLANs 20, 30, 40 only

### Creating a Custom Port Profile (Recommended)

1. Navigate to **Settings** → **Profiles** → **Port Profiles**
2. Click **Create New Port Profile**
3. Configure:
   - **Name**: `Proxmox-Node-Profile`
   - **Native Network**: `Proxmox-Management` (VLAN 10)
   - **Tagged Networks**: 
     - `Proxmox-Corosync-Link0` (VLAN 20)
     - `Proxmox-Corosync-Link1` (VLAN 30)
     - `Proxmox-Replication` (VLAN 40)
4. Click **Apply**
5. Apply this profile to all 6 Proxmox node ports

---

## Step 7: Configure Firewall Rules (Optional but Recommended)

### Allow Inter-VLAN Communication for Cluster Traffic

1. Navigate to **Settings** → **Firewall & Security** → **Firewall Rules**
2. Create rules to allow cluster communication:

#### Rule 1: Allow Corosync Traffic (VLAN 20 ↔ VLAN 20)
   - **Name**: `Allow-Corosync-Link0`
   - **Action**: `Accept`
   - **Protocol**: `All`
   - **Source Type**: `Network`
   - **Source**: `Proxmox-Corosync-Link0`
   - **Destination Type**: `Network`
   - **Destination**: `Proxmox-Corosync-Link0`
   - **State**: `New, Established, Related`

#### Rule 2: Allow Corosync Traffic (VLAN 30 ↔ VLAN 30)
   - **Name**: `Allow-Corosync-Link1`
   - **Action**: `Accept`
   - **Protocol**: `All`
   - **Source Type**: `Network`
   - **Source**: `Proxmox-Corosync-Link1`
   - **Destination Type**: `Network`
   - **Destination**: `Proxmox-Corosync-Link1`
   - **State**: `New, Established, Related`

#### Rule 3: Allow Replication Traffic (VLAN 40 ↔ VLAN 40)
   - **Name**: `Allow-Replication`
   - **Action**: `Accept`
   - **Protocol**: `All`
   - **Source Type**: `Network`
   - **Source**: `Proxmox-Replication`
   - **Destination Type**: `Network`
   - **Destination**: `Proxmox-Replication`
   - **State**: `New, Established, Related`

#### Rule 4: Allow Management Access (VLAN 10 → All Proxmox VLANs)
   - **Name**: `Allow-Management-to-Proxmox`
   - **Action**: `Accept`
   - **Protocol**: `All`
   - **Source Type**: `Network`
   - **Source**: `Proxmox-Management`
   - **Destination Type**: `Network`
   - **Destination**: `Proxmox-Management`, `Proxmox-Corosync-Link0`, `Proxmox-Corosync-Link1`, `Proxmox-Replication`
   - **State**: `New, Established, Related`

**Note**: By default, UniFi allows inter-VLAN communication. These rules are for explicit control and security. Adjust based on your security requirements.

---

## Step 8: Reserve Static IPs (Optional but Recommended)

To prevent IP conflicts, reserve the Proxmox node IPs in DHCP:

1. Navigate to **Clients** (or **Devices** → **Clients**)
2. For each Proxmox node (once they're connected):
   - Find the device (may show as "Unknown" initially)
   - Click on the device
   - Set **Use Fixed IP Address**: `Enabled`
   - **Fixed IP**: Assign the appropriate IP:
     - pve1: `10.0.10.11`
     - pve2: `10.0.10.12`
     - pve3: `10.0.10.13`
   - Click **Apply**

**Note**: The Proxmox nodes will use static IPs configured on the nodes themselves, but reserving them in UniFi prevents accidental DHCP assignment.

---

## Step 9: Verify Configuration

### Check Network Configuration

1. Navigate to **Settings** → **Networks**
2. Verify all four networks are listed:
   - ✅ Proxmox-Management (VLAN 10)
   - ✅ Proxmox-Corosync-Link0 (VLAN 20)
   - ✅ Proxmox-Corosync-Link1 (VLAN 30)
   - ✅ Proxmox-Replication (VLAN 40)

### Check Switch Port Configuration

1. Navigate to **Devices** → Select your switch
2. Verify all Proxmox node ports have:
   - ✅ Correct port profile (all VLANs tagged)
   - ✅ STP enabled
   - ✅ No port isolation

### Test Connectivity (After Proxmox Configuration)

Once you've configured the Proxmox nodes, test from a management device:

```bash
# Test gateway connectivity
ping 10.0.10.1

# Test Proxmox node management IPs
ping 10.0.10.11  # pve1
ping 10.0.10.12  # pve2
ping 10.0.10.13  # pve3

# Test Corosync Link 0 (from a Proxmox node)
ping 10.0.20.11  # pve1 on Link 0
ping 10.0.20.12  # pve2 on Link 0

# Test Corosync Link 1 (from a Proxmox node)
ping 10.0.30.11  # pve1 on Link 1
ping 10.0.30.12  # pve2 on Link 1

# Test Replication network (from a Proxmox node)
ping 10.0.40.11  # pve1 on Replication
ping 10.0.40.12  # pve2 on Replication
```

---

## Step 10: Advanced Configuration (Optional)

### Enable mDNS Across VLANs (If Needed)

If you need mDNS services (like Chromecast, AirPlay) to work across VLANs:

1. Navigate to **Settings** → **Services** → **mDNS**
2. Enable **mDNS** and configure reflector rules if needed

### Configure Traffic Shaping (Optional)

If you want to prioritize Corosync traffic:

1. Navigate to **Settings** → **Traffic Management** → **Smart Queues**
2. Create rules to prioritize VLAN 20 and 30 traffic
3. Set lower priority for VLAN 40 (replication) during peak hours

### Enable Flow Control (Recommended for 1GbE)

1. Navigate to **Devices** → Select switch
2. For each Proxmox port, enable **Flow Control** if available
3. This helps prevent packet drops during replication bursts

---

## Troubleshooting

### Issue: Proxmox nodes can't reach gateway

**Solution**:
- Verify VLAN 10 is configured with gateway `10.0.10.1`
- Check that the UDM's IP is set to `10.0.10.1` on VLAN 10
- Verify switch ports have VLAN 10 in the port profile

### Issue: Nodes can't ping each other on Corosync VLANs

**Solution**:
- Verify VLANs 20, 30, 40 are created and enabled
- Check switch port profiles include all VLANs as tagged
- Verify firewall rules allow inter-VLAN communication (or disable firewall for testing)
- Ensure Proxmox nodes have static IPs configured correctly

### Issue: Replication is slow

**Solution**:
- Check switch port speed/duplex settings (should be 1GbE full duplex)
- Verify VLAN 40 is properly configured
- Check for network congestion on the switch
- Consider enabling flow control on switch ports

### Issue: VLANs not passing through switch

**Solution**:
- Ensure switch firmware is up to date
- Verify port profile includes all required VLANs
- Check that VLANs are enabled (not disabled) in network settings
- Try recreating the port profile

---

## Configuration Summary Checklist

- [ ] VLAN 10 (Management) created with gateway 10.0.10.1
- [ ] VLAN 20 (Corosync Link 0) created (no gateway)
- [ ] VLAN 30 (Corosync Link 1) created (no gateway)
- [ ] VLAN 40 (Replication) created (no gateway)
- [ ] Switch ports configured with all VLANs tagged
- [ ] Firewall rules configured (optional)
- [ ] Static IPs reserved in DHCP (optional)
- [ ] Connectivity tested from management device
- [ ] Proxmox nodes can ping gateway
- [ ] Proxmox nodes can ping each other on all VLANs

---

## Next Steps

After completing UniFi configuration:

1. **Configure Proxmox nodes** using the network reconfiguration script:
   ```bash
   ./scripts/02-network-reconfigure.sh
   ```

2. **Verify connectivity** from each Proxmox node:
   ```bash
   ping 10.0.10.1  # Gateway
   ping 10.0.20.12  # pve2 on Link 0
   ping 10.0.30.12  # pve2 on Link 1
   ping 10.0.40.12  # pve2 on Replication
   ```

3. **Proceed with cluster setup** as outlined in the main README.md

---

## Additional Resources

- [UniFi Network Documentation](https://help.ui.com/hc/en-us/categories/360000308333-UniFi-Network)
- [VLAN Configuration Guide](https://help.ui.com/hc/en-us/articles/360044513671-UniFi-Network-VLANs)
- [Port Profile Configuration](https://help.ui.com/hc/en-us/articles/360012282453-UniFi-Network-Port-Profiles)

---

**Last Updated**: Based on Proxmox cluster network-config.yaml
**UDM Version**: Compatible with UDM, UDM-Pro, and UDM-SE

