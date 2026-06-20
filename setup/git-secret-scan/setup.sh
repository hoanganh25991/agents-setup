#!/usr/bin/env bash
# git-secret-scan bootstrap — installs skill into ~/.agents and optional pre-push hook.
# Usage:
#   ./setup/git-secret-scan/setup.sh              # ensure skill in ~/.agents
#   ./setup/git-secret-scan/setup.sh --hooks      # also install pre-push hook (current repo)

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
AGENTS="$HOME/.agents"
SKILL_SRC="$AGENTS/skills/git-secret-scan"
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

echo "==> git-secret-scan setup (~/.agents)"

if [ ! -f "$SKILL_SRC/SKILL.md" ]; then
  echo "error: skill not found at $SKILL_SRC" >&2
  echo "       Run from agents-setup after skill files are present in ~/.agents/skills/git-secret-scan/" >&2
  exit 1
fi

chmod +x "$SKILL_SRC/scripts/"*.sh "$SKILL_SRC/scripts/"*.py 2>/dev/null || true

echo "    Skill -> $SKILL_SRC/SKILL.md"

if $HOOKS; then
  cd "$ROOT"
  echo "    Pre-push hook (current repo)..."
  "$SKILL_SRC/scripts/install-pre-push-hook.sh"
fi

cat <<EOF

Done — ~/.agents:

  $SKILL_SRC/SKILL.md
  $SKILL_SRC/scripts/scan-secrets.sh
  $SKILL_SRC/scripts/install-pre-push-hook.sh

Audit history:  scan-secrets.sh --history
Before push:    scan-secrets.sh --range origin/main..HEAD
Install hook:   ./setup/git-secret-scan/setup.sh --hooks
EOF
