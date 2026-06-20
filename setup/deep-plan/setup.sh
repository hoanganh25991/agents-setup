#!/usr/bin/env bash
# deep-plan bootstrap — installs only into ~/.agents (plugin root, skill, agents, rule).
# Does not install Claude marketplace plugins or Cursor rules.
# Usage:
#   ./setup/deep-plan/setup.sh              # install / update
#   ./setup/deep-plan/setup.sh --validate   # install + run validate-env.sh

set -euo pipefail

AGENTS="$HOME/.agents"
DEEP_ROOT="$AGENTS/deep-plan"
REPO="https://github.com/piercelamb/deep-plan.git"
VALIDATE=false

for arg in "$@"; do
  case "$arg" in
    --validate) VALIDATE=true ;;
    -h|--help)
      sed -n '2,6p' "$0"
      exit 0
      ;;
  esac
done

echo "==> deep-plan setup (~/.agents only)"

if ! command -v uv >/dev/null 2>&1; then
  echo "Requires uv: curl -LsSf https://astral.sh/uv/install.sh | sh"
  exit 1
fi

mkdir -p "$AGENTS/skills" "$AGENTS/rules" "$AGENTS/agents"

if [[ -d "$DEEP_ROOT/.git" ]]; then
  echo "    Updating $DEEP_ROOT"
  git -C "$DEEP_ROOT" pull --ff-only
else
  echo "    Cloning -> $DEEP_ROOT"
  git clone --depth 1 "$REPO" "$DEEP_ROOT"
fi

echo "    Python deps (uv sync)..."
(cd "$DEEP_ROOT" && uv sync)

echo "    Skill -> ~/.agents/skills/deep-plan/"
ln -sfn "$DEEP_ROOT/skills/deep-plan" "$AGENTS/skills/deep-plan"

echo "    Agents -> ~/.agents/agents/"
for agent in section-writer opus-plan-reviewer; do
  ln -sfn "$DEEP_ROOT/agents/${agent}.md" "$AGENTS/agents/${agent}.md"
done

echo "    Rule  -> ~/.agents/rules/deep-plan.mdc"
cat > "$AGENTS/rules/deep-plan.mdc" <<EOF
---
description: deep-plan plugin root and workflow context
alwaysApply: false
---

When using **/deep-plan** (deep planning skill):

\`DEEP_PLUGIN_ROOT=$DEEP_ROOT\`

Use this path for all script and reference file paths. On skill start, run:

\`\`\`bash
bash $DEEP_ROOT/scripts/checks/validate-env.sh
\`\`\`

Parse \`plugin_root\` from the JSON output and use it for every \`uv run\` script in the workflow.

Subagent definitions live in \`~/.agents/agents/\` (\`section-writer\`, \`opus-plan-reviewer\`).

Without Claude/Cursor plugin hooks, \`DEEP_SESSION_ID\` may be absent — omit \`--session-id\` when scripts allow it. After section-writer subagents finish, verify \`sections/section-*.md\` exist; write any missing files from subagent output.
EOF

if $VALIDATE; then
  echo "    Validating environment..."
  bash "$DEEP_ROOT/scripts/checks/validate-env.sh"
fi

cat <<EOF

Done — ~/.agents only:

  $DEEP_ROOT/                          (plugin root: scripts, config, uv venv)
  ~/.agents/skills/deep-plan/SKILL.md  (/deep-plan)
  ~/.agents/agents/section-writer.md
  ~/.agents/agents/opus-plan-reviewer.md
  ~/.agents/rules/deep-plan.mdc

Daily use: /deep-plan @path/to/spec.md

Optional API keys (external LLM review):
  export GEMINI_API_KEY=...   # or OPENAI_API_KEY=...
EOF
