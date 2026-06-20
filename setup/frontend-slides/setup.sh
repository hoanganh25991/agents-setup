#!/usr/bin/env bash
# frontend-slides bootstrap — installs skill into ~/.agents/skills/
# Usage:
#   ./setup/frontend-slides/setup.sh           # clone/update skill
#   ./setup/frontend-slides/setup.sh --ppt     # also install python-pptx for .pptx conversion

set -euo pipefail

AGENTS="$HOME/.agents"
SKILL_DIR="$AGENTS/skills/frontend-slides"
REPO="https://github.com/zarazhangrui/frontend-slides.git"
INSTALL_PPT=false

for arg in "$@"; do
  case "$arg" in
    --ppt) INSTALL_PPT=true ;;
    -h|--help)
      sed -n '2,6p' "$0"
      exit 0
      ;;
  esac
done

echo "==> frontend-slides setup (~/.agents only)"

mkdir -p "$AGENTS/skills"

if [[ -d "$SKILL_DIR/.git" ]]; then
  echo "    Updating $SKILL_DIR"
  git -C "$SKILL_DIR" pull --ff-only
else
  echo "    Cloning -> $SKILL_DIR"
  git clone --depth 1 "$REPO" "$SKILL_DIR"
fi

chmod +x "$SKILL_DIR/scripts/"*.sh 2>/dev/null || true

if $INSTALL_PPT; then
  if command -v uv >/dev/null 2>&1; then
    echo "    Installing python-pptx (uv pip)..."
    uv pip install --system python-pptx 2>/dev/null || uv pip install python-pptx
  elif command -v pip3 >/dev/null 2>&1; then
    echo "    Installing python-pptx (pip3)..."
    pip3 install --user python-pptx
  else
    echo "    Warning: no uv or pip3 — skip --ppt or install python-pptx manually"
  fi
fi

cat <<EOF

Done — ~/.agents only:

  $SKILL_DIR/SKILL.md

Daily use: ask the agent to use the frontend-slides skill to create or convert slides.

Optional:
  ./setup/frontend-slides/setup.sh --ppt   # .pptx conversion support
  bash $SKILL_DIR/scripts/deploy.sh ./deck.html
  bash $SKILL_DIR/scripts/export-pdf.sh ./deck.html

Full guide: $(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/setup.md
EOF
