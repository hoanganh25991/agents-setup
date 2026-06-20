#!/usr/bin/env bash
# AXI bootstrap — install the most common official AXIs.
# Usage:
#   ./setup/axi/setup.sh
#   ./setup/axi/setup.sh --skill

set -euo pipefail

SKILL=false

for arg in "$@"; do
  case "$arg" in
    --skill) SKILL=true ;;
    -h|--help)
      sed -n '2,5p' "$0"
      exit 0
      ;;
  esac
done

echo "==> AXI setup"

if ! command -v npm >/dev/null 2>&1; then
  echo "Requires npm (Node.js)."
  exit 1
fi

echo "    Installing official AXIs..."
npm install -g gh-axi chrome-devtools-axi

if $SKILL; then
  echo "    Installing AXI skill scaffold..."
  npx -y skills add kunchenguid/axi
fi

cat <<'EOF'

Done.

Recommended next steps:

  1. Add this preference to AGENTS.md or CLAUDE.md:
     Use `gh-axi` for GitHub and `chrome-devtools-axi` for browser automation.

  2. If you use GitHub heavily, make sure `gh` itself is authenticated:
     gh auth login

  3. Review related bookmarks in this repo:
     - axi
     - gh-axi
     - chrome-devtools-axi
     - chrome-devtools-mcp

Full notes: setup/axi/setup.md
EOF
