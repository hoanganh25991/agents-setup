#!/usr/bin/env bash
# effective-html bootstrap — installs skills into ~/.agents/skills/
# Usage:
#   ./setup/effective-html/setup.sh                    # all 3 skills
#   ./setup/effective-html/setup.sh --skill html       # one skill only

set -euo pipefail

AGENTS="$HOME/.agents"
REPO="plannotator/effective-html"
ALL_SKILLS=(html html-diagram html-plan)
SELECTED=()
NEXT_IS_SKILL=false

for arg in "$@"; do
  if $NEXT_IS_SKILL; then
    SELECTED+=("$arg")
    NEXT_IS_SKILL=false
    continue
  fi
  case "$arg" in
    --skill) NEXT_IS_SKILL=true ;;
    --skill=*) SELECTED+=("${arg#--skill=}") ;;
    -h|--help)
      sed -n '2,7p' "$0"
      exit 0
      ;;
  esac
done

if [[ ${#SELECTED[@]} -eq 0 ]]; then
  SELECTED=("${ALL_SKILLS[@]}")
fi

echo "==> effective-html setup (~/.agents only)"

if ! command -v npx >/dev/null 2>&1; then
  echo "Requires Node.js (npx). Install: brew install node"
  exit 1
fi

mkdir -p "$AGENTS/skills"

for skill in "${SELECTED[@]}"; do
  case "$skill" in
    html|html-diagram|html-plan)
      echo "    Installing skill: $skill"
      npx -y skills add "$REPO" --skill "$skill" -g -y -a cursor
      ;;
    *)
      echo "Unknown skill: $skill (choose: html, html-diagram, html-plan)"
      exit 1
      ;;
  esac
done

cat <<EOF

Done — ~/.agents/skills/:

$(for skill in "${SELECTED[@]}"; do echo "  $AGENTS/skills/$skill/SKILL.md"; done)

Daily use: ask the agent to use html, html-diagram, or html-plan.

Optional review: ./setup/lavish-axi/setup.sh

Full guide: $(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/setup.md
EOF
