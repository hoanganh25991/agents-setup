#!/usr/bin/env bash
# Graphify bootstrap — installs only into ~/.agents (skill + rule).
# Usage:
#   ./setup/graphify/setup.sh              # CLI + ~/.agents/skills + ~/.agents/rules
#   ./setup/graphify/setup.sh --build      # also: build graph for current repo (offline, code only)
#   ./setup/graphify/setup.sh --hooks      # also: auto-rebuild graph after each commit (current repo)
#   ./setup/graphify/setup.sh --global-graph  # register graph in ~/.graphify/global.json

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
AGENTS="$HOME/.agents"
BUILD=false
HOOKS=false
GLOBAL=false

for arg in "$@"; do
  case "$arg" in
    --build) BUILD=true ;;
    --hooks) HOOKS=true ;;
    --global-graph) GLOBAL=true ;;
    -h|--help)
      sed -n '2,7p' "$0"
      exit 0
      ;;
  esac
done

echo "==> Graphify setup (~/.agents only)"

if ! command -v uv >/dev/null 2>&1; then
  echo "Requires uv: curl -LsSf https://astral.sh/uv/install.sh | sh"
  exit 1
fi

# uv's default macOS tool dir is "~/Library/Application Support/uv/tools" (spaces).
# graphify git hooks reject paths with spaces, so pin tools to a space-free dir.
export UV_TOOL_DIR="${UV_TOOL_DIR:-$HOME/.local/share/uv/tools}"

if ! command -v graphify >/dev/null 2>&1; then
  echo "    Installing graphify CLI..."
  uv tool install graphifyy
else
  echo "    $(graphify --version 2>/dev/null || echo graphify) already installed"
fi

# Skill -> ~/.agents/skills/graphify/ (does not touch ~/.claude or ~/.cursor)
echo "    Skill -> ~/.agents/skills/graphify/"
mkdir -p "$AGENTS/skills"
TMPDIR_SKILL="$(mktemp -d)"
(cd "$TMPDIR_SKILL" && graphify install --project --platform antigravity >/dev/null 2>&1)
rm -rf "$AGENTS/skills/graphify"
cp -R "$TMPDIR_SKILL/.agents/skills/graphify" "$AGENTS/skills/graphify"
rm -rf "$TMPDIR_SKILL"

# Rule -> ~/.agents/rules/graphify.mdc
echo "    Rule  -> ~/.agents/rules/graphify.mdc"
mkdir -p "$AGENTS/rules"
cat > "$AGENTS/rules/graphify.mdc" <<'EOF'
---
description: graphify knowledge graph context
alwaysApply: true
---

When `graphify-out/graph.json` exists in the current project, use the knowledge graph before exploring the codebase.

**MANDATORY: Before using Read, Grep, Glob, or Bash to explore the codebase, you MUST run graphify first:**
- `graphify query "<question>"` — scoped subgraph for any codebase or architecture question
- `graphify path "<A>" "<B>"` — dependency path between two symbols
- `graphify explain "<concept>"` — all nodes related to a concept

This applies to YOU and to every subagent you spawn. Include this rule explicitly in every subagent prompt that involves code exploration. Do not skip graphify because files are "already known" or because you are executing a plan — the graph surfaces cross-file dependencies and INFERRED edges that grep and Read cannot find.

Only use Read/Grep/Glob directly when:
1. graphify has already oriented you and you need to modify or debug specific lines
2. `graphify-out/graph.json` does not exist yet — run `/graphify .` or `graphify update . && graphify cluster-only .` first

- If `graphify-out/wiki/index.md` exists, navigate it instead of reading raw files
- Read `graphify-out/GRAPH_REPORT.md` only for broad architecture review when query/path/explain do not surface enough context
- After modifying code files, run `graphify update .` to keep the graph current (AST-only, no API cost)
EOF

if $BUILD || $HOOKS || $GLOBAL; then
  cd "$ROOT"
fi

if $BUILD; then
  if [[ ! -f "$ROOT/.graphifyignore" ]]; then
    cat > "$ROOT/.graphifyignore" <<'EOF'
node_modules/
dist/
build/
.data/
*.webloc
EOF
  fi
  echo "    Build graph (AST only, offline)..."
  graphify update . --force
  graphify cluster-only .
fi

if $HOOKS; then
  echo "    Git hooks (current repo)..."
  graphify hook install
fi

if $GLOBAL && [[ -f "$ROOT/graphify-out/graph.json" ]]; then
  graphify global add "$ROOT/graphify-out/graph.json" "$(basename "$ROOT")"
  graphify global list
fi

cat <<EOF

Done — ~/.agents only:

  ~/.agents/skills/graphify/SKILL.md   (/graphify)
  ~/.agents/rules/graphify.mdc         (alwaysApply)

Per repo: /graphify . or graphify update . && graphify cluster-only .
Commit graphify-out/ so new sessions boot immediately.
EOF
