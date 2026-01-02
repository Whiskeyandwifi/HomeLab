#!/bin/bash

echo "=== Bitwarden MCP Session Token Updater ==="
echo ""
echo "Step 1: Login to Bitwarden"
bw login

if [ $? -ne 0 ]; then
    echo "Login failed. If you're already logged in, that's okay!"
fi

echo ""
echo "Step 2: Getting session token..."
SESSION_TOKEN=$(bw unlock --raw)

if [ -z "$SESSION_TOKEN" ]; then
    echo "Failed to get session token. Please ensure you've entered your master password correctly."
    exit 1
fi

echo "Step 3: Updating MCP configuration..."
MCP_CONFIG="$HOME/.cursor/mcp.json"

if [ ! -f "$MCP_CONFIG" ]; then
    echo "Error: MCP config not found at $MCP_CONFIG"
    exit 1
fi

cp "$MCP_CONFIG" "$MCP_CONFIG.backup.$(date +%Y%m%d_%H%M%S)"

cat "$MCP_CONFIG" | jq --arg token "$SESSION_TOKEN" \
  '.mcpServers.bitwarden.env.BW_SESSION = $token' > "$MCP_CONFIG.tmp"

mv "$MCP_CONFIG.tmp" "$MCP_CONFIG"

echo ""
echo "✅ Session token updated successfully!"
echo ""
echo "Please restart Cursor for the changes to take effect."
echo ""
echo "You can now use Bitwarden MCP server in Cursor!"


