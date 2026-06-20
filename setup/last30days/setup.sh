#!/usr/bin/env bash
# last30days bootstrap — skill in ~/.agents + terminal wrapper
# Usage:
#   ./setup/last30days/setup.sh
#   ./setup/last30days/setup.sh --diagnose

set -euo pipefail

AGENTS="$HOME/.agents"
SKILL_DIR="$AGENTS/skills/last30days"
REPO="mvanhorn/last30days-skill"
BIN_DIR="${HOME}/.local/bin"
WRAPPER="$BIN_DIR/last30days"
AGENT_WRAPPER="$BIN_DIR/last30days-agent"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUN_DIAG=false

for arg in "$@"; do
  case "$arg" in
    --diagnose) RUN_DIAG=true ;;
    -h|--help)
      sed -n '2,6p' "$0"
      exit 0
      ;;
  esac
done

echo "==> last30days setup (~/.agents + CLI wrapper)"

if ! command -v npx >/dev/null 2>&1; then
  echo "Requires Node.js (npx). Install: brew install node"
  exit 1
fi

LAST30DAYS_PYTHON=""
for py in python3.14 python3.13 python3.12 python3; do
  command -v "$py" >/dev/null 2>&1 || continue
  "$py" -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 12) else 1)' || continue
  LAST30DAYS_PYTHON="$py"
  break
done

if [[ -z "$LAST30DAYS_PYTHON" ]]; then
  echo "Requires Python 3.12+. Install: brew install python@3.12"
  exit 1
fi
echo "    Python -> $LAST30DAYS_PYTHON"

echo "    Skill -> ~/.agents/skills/last30days (Cursor)"
npx -y skills add "$REPO" --skill last30days -g -y -a cursor

mkdir -p "$BIN_DIR"
cat >"$WRAPPER" <<EOF
#!/usr/bin/env bash
# last30days engine CLI — direct search (no Cursor agent)
set -euo pipefail
SKILL_ROOT="\${LAST30DAYS_SKILL_ROOT:-$SKILL_DIR}"
PY="\${LAST30DAYS_PYTHON:-$LAST30DAYS_PYTHON}"
exec "\$PY" "\$SKILL_ROOT/scripts/last30days.py" "\$@"
EOF
chmod +x "$WRAPPER"
echo "    CLI   -> $WRAPPER"

cp "$SCRIPT_DIR/scripts/last30days-agent" "$AGENT_WRAPPER"
chmod +x "$AGENT_WRAPPER"
echo "    Agent -> $AGENT_WRAPPER (live progress)"

mkdir -p "$HOME/.cursor/skills"
if [[ ! -e "$HOME/.cursor/skills/last30days" ]]; then
  ln -sf "$SKILL_DIR" "$HOME/.cursor/skills/last30days"
  echo "    Link  -> ~/.cursor/skills/last30days -> $SKILL_DIR"
fi

ENV_FILE="$HOME/.config/last30days/.env"
mkdir -p "$HOME/.config/last30days"
touch "$ENV_FILE"
# Engine must NOT call OpenAI/Gemini for plan/rerank — Cursor agent does that (LAW 7 / --plan).
if grep -q '^LAST30DAYS_REASONING_PROVIDER=' "$ENV_FILE" 2>/dev/null; then
  sed -i '' 's/^LAST30DAYS_REASONING_PROVIDER=.*/LAST30DAYS_REASONING_PROVIDER=local/' "$ENV_FILE"
else
  printf '\n# Cursor path: agent plans + synthesizes; engine fetches only\nLAST30DAYS_REASONING_PROVIDER=local\n' >>"$ENV_FILE"
fi
echo "    Config -> $ENV_FILE (LAST30DAYS_REASONING_PROVIDER=local)"

if $RUN_DIAG; then
  echo ""
  echo "==> diagnose"
  "$WRAPPER" --diagnose "setup-check" 2>&1 | tail -30
fi

cat <<EOF

Done.

Cursor IDE chat:
  /last30days AI video tools

Cursor agent CLI (no --skill flag; use slash or pipe):
  last30days-agent "top github ai agents"     # live tool progress on stderr
  agent -p -f --trust "/last30days AI video tools"   # silent until done (default -p)
  agent -p -f --trust --output-format stream-json --stream-partial-output "/last30days …"

Terminal engine only (no agent LLM):
  last30days "AI video tools" --quick --emit md
  last30days --diagnose test

First-time keys wizard:
  last30days setup
  # or run /last30days once in Cursor chat

Full guide: $(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/setup.md
EOF
