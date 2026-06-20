#!/usr/bin/env bash
# Blender MCP bootstrap — skill + rule + MCP config under ~/.agents
# Usage:
#   ./setup/blender-mcp/setup.sh              # official Blender Lab MCP (Blender 5.1+)
#   ./setup/blender-mcp/setup.sh --community    # community ahujasid/blender-mcp via uvx

set -euo pipefail

SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SETUP_DIR/../.." && pwd)"
AGENTS="$HOME/.agents"
OFFICIAL=true
UVX="$(command -v uvx || true)"
UV="$(command -v uv || true)"
ADDON_ZIP="$SETUP_DIR/mcp-1.0.0.zip"

for arg in "$@"; do
  case "$arg" in
    --community) OFFICIAL=false ;;
    --official) OFFICIAL=true ;;
    -h|--help)
      sed -n '2,6p' "$0"
      exit 0
      ;;
  esac
done

echo "==> Blender MCP setup (~/.agents)"

if [[ -z "$UV" ]]; then
  echo "Requires uv: brew install uv"
  exit 1
fi

# Bundled Blender Lab add-on zip (drag into Blender twice)
if $OFFICIAL; then
  if [[ ! -f "$ADDON_ZIP" ]]; then
    echo "Error: add-on zip not found: $ADDON_ZIP"
    echo "Download from https://www.blender.org/lab/mcp-server/ and place it in setup/blender-mcp/"
    exit 1
  fi
  echo "    Add-on zip: $ADDON_ZIP"
fi

mkdir -p "$AGENTS/skills/blender-mcp" "$AGENTS/rules" "$AGENTS/config"

if $OFFICIAL; then
  echo "    Stack: official Blender Lab"
  REPO_DIR="$AGENTS/blender_mcp"
  if [[ ! -d "$REPO_DIR/.git" ]]; then
    echo "    Clone -> $REPO_DIR"
    git clone --depth 1 https://projects.blender.org/lab/blender_mcp.git "$REPO_DIR"
  else
    echo "    Pull  -> $REPO_DIR"
    git -C "$REPO_DIR" pull --ff-only
  fi
  echo "    Sync MCP Python env..."
  (cd "$REPO_DIR/mcp" && uv sync --quiet)
  MCP_COMMAND="$UV"
  FLAVOR="official"
else
  echo "    Stack: community (ahujasid/blender-mcp)"
  REPO_DIR=""
  echo "    Warm uvx cache..."
  uvx --python 3.11 --refresh blender-mcp --help >/dev/null 2>&1 || true
  MCP_COMMAND="${UVX:-$UV}"
  FLAVOR="community"
fi

# --- Skill ---
cat > "$AGENTS/skills/blender-mcp/SKILL.md" <<'SKILL_EOF'
---
name: blender-mcp
description: >-
  Control Blender via MCP when the user asks to model, inspect scenes, run bpy
  Python, render, rename data-blocks, debug geometry nodes, or optimize meshes.
  Requires Blender open with the MCP add-on enabled and the blender MCP server
  configured in the client (Cursor Settings → MCP).
---

# Blender MCP

Connect an LLM to a **running Blender session** through MCP. The agent can inspect scenes, execute `bpy` Python, render, and query Blender docs (official server).

## Prerequisites (user must do once)

1. **Blender** 5.1+ (official) or 3.0+ (community) running
2. **MCP add-on** installed and bridge server **running** (see setup.md)
3. **Allow Online Access** enabled: Edit → Preferences → System → Network
4. **MCP server** in Cursor: global MCP config from `~/.agents/config/cursor-blender-mcp.json`
5. Only one MCP client attached at a time (Cursor *or* Claude Desktop)

## Before using MCP tools

- Confirm Blender is open and **Start MCP Bridge Server** was clicked (status: running)
- If tools fail with connection errors: check add-on preferences; restart Cursor after MCP config changes
- Default socket: `localhost:9876`

## When to use

- Scene inspection: object lists, materials, modifiers, poly counts
- Execute controlled `bpy` snippets for modeling, batch fixes, environment setup
- Viewport screenshot / render for visual feedback
- Geometry Nodes explanation and inline documentation
- **Prefer MCP over** `blender --background --python` when the user's scene is already open

## Workflow

1. Ask what .blend file or goal the user has open
2. Prefer MCP **read/inspect** tools before generating large Python blocks
3. For destructive edits (delete, merge, apply modifiers): confirm with user
4. After changes, suggest user save a new .blend version

## Official vs community

| | Official (Blender Lab) | Community |
|---|---|---|
| Docs | https://www.blender.org/lab/mcp-server/ | https://blendermcp.org/ |
| Source | https://projects.blender.org/lab/blender_mcp | https://github.com/ahujasid/blender-mcp |
| Strength | API manual in MCP, Blender Foundation | Asset APIs (Poly Haven, Sketchfab, Hyper3D) |

Flavor installed: see `~/.agents/config/cursor-blender-mcp.json` → `_meta.flavor`.

## Security

LLM-generated code runs **inside Blender without sandbox**. Warn before operations that delete data or touch network paths. Prefer working copies of .blend files.

## Example prompts

- "List objects in my Blender scene"
- "Add a beach environment and first-person camera"
- "Which objects use material `pebbles`?"
- "Fix typos in all data-block names and report changes"
SKILL_EOF

if $OFFICIAL; then
  sed -i '' 's/Flavor installed:.*/Flavor installed: **official** (Blender Lab)./' "$AGENTS/skills/blender-mcp/SKILL.md" 2>/dev/null || \
    sed -i 's/Flavor installed:.*/Flavor installed: **official** (Blender Lab)./' "$AGENTS/skills/blender-mcp/SKILL.md"
else
  sed -i '' 's/Flavor installed:.*/Flavor installed: **community** (ahujasid)./' "$AGENTS/skills/blender-mcp/SKILL.md" 2>/dev/null || \
    sed -i 's/Flavor installed:.*/Flavor installed: **community** (ahujasid)./' "$AGENTS/skills/blender-mcp/SKILL.md"
fi

# --- Rule ---
cat > "$AGENTS/rules/blender-mcp.mdc" <<'RULE_EOF'
---
description: Blender MCP — 3D scene tasks via running Blender instance
alwaysApply: false
---

When the user works on Blender (.blend), 3D modeling, bpy scripts, Geometry Nodes, or scene optimization:

1. Use the **blender** MCP server if configured (inspect before writing large bpy blocks).
2. Require Blender open with MCP bridge **running**; if connection fails, tell user to enable **Allow Online Access** and **Start MCP Bridge Server** in add-on prefs.
3. Treat LLM-executed bpy as **destructive** — confirm before delete/apply-modifier/batch renames on production files.
4. Prefer official Blender Lab docs at https://www.blender.org/lab/mcp-server/ when flavor is official.
RULE_EOF

# --- Cursor MCP snippet ---
if $OFFICIAL; then
  cat > "$AGENTS/config/cursor-blender-mcp.json" <<EOF
{
  "_meta": {
    "flavor": "official",
    "docs": "https://www.blender.org/lab/mcp-server/",
    "source": "https://projects.blender.org/lab/blender_mcp",
    "addon_zip": "$ADDON_ZIP",
    "note": "Paste mcpServers into Cursor Settings → MCP. Blender 5.1+ with Lab add-on required."
  },
  "mcpServers": {
    "blender": {
      "command": "$MCP_COMMAND",
      "args": [
        "run",
        "--directory",
        "$AGENTS/blender_mcp/mcp",
        "blender-mcp"
      ],
      "env": {
        "UV_PYTHON_PREFERENCE": "only-managed"
      }
    }
  }
}
EOF
else
  cat > "$AGENTS/config/cursor-blender-mcp.json" <<EOF
{
  "_meta": {
    "flavor": "community",
    "docs": "https://blendermcp.org/",
    "source": "https://github.com/ahujasid/blender-mcp",
    "note": "Paste mcpServers into Cursor Settings → MCP. Install addon.py in Blender first."
  },
  "mcpServers": {
    "blender": {
      "command": "$MCP_COMMAND",
      "args": [
        "--python",
        "3.11",
        "blender-mcp"
      ],
      "env": {
        "UV_PYTHON_PREFERENCE": "only-managed",
        "BLENDER_HOST": "localhost",
        "BLENDER_PORT": "9876"
      }
    }
  }
}
EOF
fi

cat <<EOF

Done — ~/.agents:

  ~/.agents/skills/blender-mcp/SKILL.md
  ~/.agents/rules/blender-mcp.mdc
  ~/.agents/config/cursor-blender-mcp.json
$( $OFFICIAL && echo "  ~/.agents/blender_mcp/              (official MCP server)" )

Blender add-on (manual, one-time):

  1. Drag $ADDON_ZIP into Blender TWICE (repo, then add-on)
     Docs: https://www.blender.org/lab/mcp-server/
  2. Edit → Preferences → System → Network → Allow Online Access
  3. Extensions → MCP → Preferences → Start MCP Bridge Server
  4. Verify: lsof -i :9876

Cursor:

  1. Settings → MCP → paste "mcpServers" from:
     ~/.agents/config/cursor-blender-mcp.json
  2. Restart Cursor; keep Blender running with bridge started

Full guide: $SETUP_DIR/setup.md
EOF
