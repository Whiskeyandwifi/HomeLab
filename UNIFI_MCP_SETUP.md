# UniFi Network MCP Server Installation Guide

## ✅ Installation Complete

The `unifi-network-mcp` package has been successfully installed.

## 📝 Configuration Steps

### 1. Edit Cursor MCP Configuration

Open the Cursor MCP configuration file:
```bash
open ~/.cursor/mcp.json
```

Or manually edit:
```
~/Library/Application Support/Cursor/User/.cursor/mcp.json
```

### 2. Add UniFi MCP Server Configuration

Add the following configuration to the `mcpServers` object in your `mcp.json` file:

```json
"unifi-network": {
  "command": "/Library/Frameworks/Python.framework/Versions/3.13/bin/python3",
  "args": [
    "-m",
    "src.main"
  ],
  "env": {
    "PYTHONPATH": "/Users/Coleman/Library/Python/3.13/lib/python/site-packages",
    "UNIFI_HOST": "your-controller-ip",
    "UNIFI_USERNAME": "your-username",
    "UNIFI_PASSWORD": "your-password",
    "UNIFI_PORT": "443",
    "UNIFI_SITE": "default",
    "UNIFI_VERIFY_SSL": "false"
  }
}
```

### 3. Update Your UniFi Credentials

Replace the following placeholders with your actual UniFi controller details:

- `your-controller-ip`: Your UniFi controller IP address (e.g., `192.168.1.1` or `unifi.ui.com`)
- `your-username`: Your UniFi controller username
- `your-password`: Your UniFi controller password
- `UNIFI_PORT`: Usually `443` for HTTPS (or `8443` for self-hosted controllers)
- `UNIFI_SITE`: Your site name (usually `default` for single-site setups)
- `UNIFI_VERIFY_SSL`: Set to `"true"` if you have valid SSL certificates, `"false"` for self-signed certificates

### 4. Restart Cursor

After saving the configuration file, restart Cursor completely to load the new MCP server.

## 🧪 Testing

Once configured, you can test the MCP server by asking Cursor:

- "What UniFi tools are available?"
- "List all my UniFi devices"
- "Show me my top 10 wireless clients"

## 📚 Available Features

The UniFi Network MCP server provides 80+ tools for managing:

- **Devices**: List, reboot, rename, adopt, upgrade devices
- **Clients**: View, block/unblock, rename, force reconnect
- **Networks & WLANs**: Create and manage networks and wireless networks
- **Firewall Rules**: Manage firewall rules and port forwarding
- **QoS/Traffic Shaping**: Configure quality of service rules
- **VPN**: Manage VPN clients and servers
- **Statistics**: View network, client, and device statistics
- **Events & Alarms**: Monitor events and alarms
- **And much more!**

## 🔗 Reference

- GitHub: https://github.com/sirkirby/unifi-network-mcp
- PyPI: https://pypi.org/project/unifi-network-mcp/











