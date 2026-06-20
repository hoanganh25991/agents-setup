#!/usr/bin/env bash
# lavish-axi bootstrap — install lavish skill into ~/.agents/skills/
# Usage:
#   ./setup/lavish-axi/setup.sh           # skill only (CLI via npx on demand)
#   ./setup/lavish-axi/setup.sh --hooks   # + global CLI + SessionStart hooks

set -euo pipefail

AGENTS="$HOME/.agents"
SKILL_DIR="$AGENTS/skills/lavish"
HOOKS=false

for arg in "$@"; do
  case "$arg" in
    --hooks) HOOKS=true ;;
    -h|--help)
      sed -n '2,6p' "$0"
      exit 0
      ;;
  esac
done

echo "==> lavish-axi setup (~/.agents)"

if ! command -v npx >/dev/null 2>&1; then
  echo "Requires Node.js (npx). Install: brew install node"
  exit 1
fi

echo "    Skill -> ~/.agents/skills/lavish/"
npx -y skills add kunchenguid/lavish-axi --skill lavish -g -y -a cursor

if $HOOKS; then
  echo "    Global CLI + SessionStart hooks..."
  npm install -g lavish-axi
  lavish-axi setup hooks
  echo ""
  echo "    Restart Cursor so hooks take effect."
fi

cat <<EOF

Done — ~/.agents:

  $SKILL_DIR/SKILL.md

Daily use (Cursor chat):

  /lavish let's review this plan visually
  "Use lavish-axi to open an HTML artifact for review"

CLI (no global install needed):

  npx -y lavish-axi path/to/artifact.html
  npx -y lavish-axi poll path/to/artifact.html

Optional hooks (ambient context each session):

  ./setup/lavish-axi/setup.sh --hooks

Full guide: $(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/setup.md
EOF
