# Bitwarden MCP Integration

## Overview
Bitwarden MCP server is now integrated with Cursor, allowing you to interact with your Bitwarden vault through AI.

## Installation Status
✅ Bitwarden CLI installed
✅ MCP configuration file updated
⏳ Session token needs to be configured

## Quick Start

### Option 1: Using the Helper Script (Recommended)
```bash
./scripts/update-bitwarden-session.sh
```

This script will:
1. Login to Bitwarden (if needed)
2. Get your session token
3. Automatically update the MCP configuration
4. Create a backup of your config

### Option 2: Manual Setup
1. Login to Bitwarden:
```bash
bw login
```

2. Get your session token:
```bash
bw unlock --raw
```

3. Edit `~/.cursor/mcp.json` and replace `YOUR_SESSION_TOKEN_HERE` with your actual token

4. Restart Cursor

## Available Features

### Vault Management
- "List all my login items"
- "Get my credentials for github"
- "Create a new secure note for my home WiFi information"
- "Generate a 32-character password and save it for apple.com"
- "Create a Send link for this file"

### Organization Administration (if configured)
- "List all members in my organization"
- "Invite user@example.com as an organization admin"
- "Create a 'Development Team' collection"
- "Show me the last 100 audit log events"

## Security Notes
- Session tokens expire after inactivity
- Run `update-bitwarden-session.sh` to refresh your token
- Never commit your session token to version control
- The token is stored in `~/.cursor/mcp.json`

## Troubleshooting

### "Vault is locked"
Run the update script or manually get a new session token:
```bash
bw unlock --raw
```

### "Session key is invalid"
Session tokens expire. Get a fresh token:
```bash
./scripts/update-bitwarden-session.sh
```

### Cursor not recognizing the MCP server
1. Verify the configuration is correct: `cat ~/.cursor/mcp.json`
2. Restart Cursor completely
3. Check Cursor's logs for MCP connection errors

## Configuration Location
- MCP Config: `~/.cursor/mcp.json`
- Backup: `~/.cursor/mcp.json.backup`
- Helper Script: `./scripts/update-bitwarden-session.sh`

## Additional Configuration

### For Organization Administration
If you need organization admin features, add API credentials to the env section:

```json
"bitwarden": {
  "command": "npx",
  "args": ["-y", "@bitwarden/mcp-server"],
  "env": {
    "BW_SESSION": "your-session-token",
    "BW_CLIENT_ID": "organization.your-client-id",
    "BW_CLIENT_SECRET": "your-client-secret"
  }
}
```

Get organization API credentials:
1. Go to Bitwarden Web Vault
2. Navigate to your organization → Settings → My Organization
3. Scroll to "API Key" section
4. Click "View API Key" and authenticate

### For Self-Hosted Bitwarden
Add these environment variables:
```json
"BW_API_BASE_URL": "https://your-server.com",
"BW_IDENTITY_URL": "https://your-server.com/identity"
```

## Documentation
- [Official Bitwarden MCP Server](https://github.com/bitwarden/mcp-server)
- [Bitwarden CLI Documentation](https://bitwarden.com/help/cli/)


