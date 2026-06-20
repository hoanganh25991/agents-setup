#!/usr/bin/env bash
# Start the BrowserTools middleware server (required for browser-tools MCP).
# Run in a dedicated terminal while testing HTML/JS games in Chrome.
#
# Usage:
#   ./setup/browser-game-test/scripts/start-browser-tools.sh

set -euo pipefail

echo "==> BrowserTools server"
echo "    Keep this terminal open while using the browser-tools MCP."
echo "    Install the Chrome extension: https://browsertools.agentdesk.ai/installation"
echo ""

exec npx -y @agentdeskai/browser-tools-server@latest
