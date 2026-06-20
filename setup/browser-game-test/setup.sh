#!/usr/bin/env bash
# Browser game test stack — Playwright MCP + Chrome DevTools MCP
# Usage:
#   ./setup/browser-game-test/setup.sh              # MCP config + skill
#   ./setup/browser-game-test/setup.sh --playwright # also install Playwright Chromium
#   ./setup/browser-game-test/setup.sh --no-mcp     # skill only, skip ~/.cursor/mcp.json

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENTS="$HOME/.agents"
CURSOR_MCP="$HOME/.cursor/mcp.json"
FRAGMENT="$DIR/mcp.servers.json"
INSTALL_PLAYWRIGHT=false
MERGE_MCP=true

for arg in "$@"; do
  case "$arg" in
    --playwright) INSTALL_PLAYWRIGHT=true ;;
    --no-mcp) MERGE_MCP=false ;;
    -h|--help)
      sed -n '2,7p' "$0"
      exit 0
      ;;
  esac
done

echo "==> Browser game test setup"

if ! command -v npx >/dev/null 2>&1; then
  echo "Requires Node.js (npx). Install: brew install node"
  exit 1
fi

# Skill -> ~/.agents/skills/browser-game-test/
echo "    Skill -> ~/.agents/skills/browser-game-test/"
mkdir -p "$AGENTS/skills/browser-game-test"
cp "$DIR/SKILL.md" "$AGENTS/skills/browser-game-test/SKILL.md"

if $MERGE_MCP; then
  echo "    MCP   -> $CURSOR_MCP"
  mkdir -p "$(dirname "$CURSOR_MCP")"
  python3 - "$CURSOR_MCP" "$FRAGMENT" <<'PY'
import json
import sys
from pathlib import Path

target = Path(sys.argv[1])
fragment = Path(sys.argv[2])

with fragment.open() as f:
    servers = json.load(f)

if target.exists():
    with target.open() as f:
        config = json.load(f)
else:
    config = {}

config.setdefault("mcpServers", {})
# Drop retired browser-tools entry if present
config["mcpServers"].pop("browser-tools", None)
for name, entry in servers.items():
    config["mcpServers"][name] = entry

target.write_text(json.dumps(config, indent=2) + "\n")
print(f"    Merged {len(servers)} server(s): {', '.join(servers)}")
PY
fi

if $INSTALL_PLAYWRIGHT; then
  echo "    Installing Playwright Chromium (one-time)..."
  npx -y playwright install chromium
fi

cat <<EOF

Done.

~/.agents/skills/browser-game-test/SKILL.md

MCP servers (Cursor → Settings → Tools & MCP → refresh):
  playwright        — auto open localhost, QA, keyboard play
  chrome-devtools   — debug your real Chrome tab (--autoConnect)

One-time Chrome setup:
  chrome://inspect/#remote-debugging → Enable remote debugging

Daily use (Cursor chat):
  "Use playwright: open http://localhost/my-game/ and list console errors"
  "Use chrome-devtools: read console on my open game tab"

Prompt templates: $DIR/prompts/

Full guide: $DIR/setup.md
EOF
