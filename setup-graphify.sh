#!/usr/bin/env bash
# Graphify bootstrap — hiểu source nhanh, đổi session chat không cần đọc lại repo.
# Usage:
#   ./setup-graphify.sh              # global CLI + skill (~/.agents) + Cursor rule (repo hiện tại)
#   ./setup-graphify.sh --build      # thêm: build graph offline (chỉ code, không tốn API)
#   ./setup-graphify.sh --hooks      # thêm: auto-rebuild graph sau mỗi commit
#   ./setup-graphify.sh --global-graph  # đăng ký graph vào ~/.graphify/global.json (cross-repo)

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD=false
HOOKS=false
GLOBAL=false

for arg in "$@"; do
  case "$arg" in
    --build) BUILD=true ;;
    --hooks) HOOKS=true ;;
    --global-graph) GLOBAL=true ;;
    -h|--help)
      sed -n '2,8p' "$0"
      exit 0
      ;;
  esac
done

echo "==> Graphify setup"

if ! command -v uv >/dev/null 2>&1; then
  echo "Cần uv: curl -LsSf https://astral.sh/uv/install.sh | sh"
  exit 1
fi

if ! command -v graphify >/dev/null 2>&1; then
  echo "    Cài graphifyy CLI..."
  uv tool install graphifyy
else
  echo "    graphify $(graphify --version 2>/dev/null || true) đã có"
fi

echo "    Đăng ký skill (Claude + ~/.agents)..."
graphify install >/dev/null
mkdir -p "$HOME/.agents/skills"
if [[ ! -d "$HOME/.agents/skills/graphify" ]]; then
  cp -R "$HOME/.claude/skills/graphify" "$HOME/.agents/skills/graphify"
  echo "    Skill -> ~/.agents/skills/graphify/"
else
  echo "    Skill ~/.agents/skills/graphify/ đã có"
fi

cd "$ROOT"
echo "    Cursor rule -> .cursor/rules/graphify.mdc"
graphify cursor install

if [[ ! -f "$ROOT/.graphifyignore" ]]; then
  cat > "$ROOT/.graphifyignore" <<'EOF'
# Chỉ index code cho graph offline nhanh; bỏ docs/assets nặng
node_modules/
dist/
build/
.data/
*.webloc
EOF
  echo "    Tạo .graphifyignore mặc định"
fi

if $BUILD; then
  echo "    Build graph (AST only, offline)..."
  graphify update . --force
  graphify cluster-only .
  echo "    graphify-out/ sẵn sàng — commit để session mới boot ngay"
fi

if $HOOKS; then
  echo "    Git hooks (auto-rebuild sau commit)..."
  graphify hook install
fi

if $GLOBAL && [[ -f "$ROOT/graphify-out/graph.json" ]]; then
  REPO_NAME="$(basename "$ROOT")"
  graphify global add "$ROOT/graphify-out/graph.json" "$REPO_NAME"
  graphify global list
fi

cat <<EOF

Done.

Trong Cursor chat mới (session mới):
  1. Rule graphify.mdc tự load (alwaysApply) — agent query graph trước khi grep/read
  2. graphify query "<câu hỏi>" — tra graph nhanh từ terminal
  3. Mở graphify-out/graph.html — xem map trực quan

Lần đầu repo mới: gõ /graphify . trong chat (cần model cho docs/PDF).
Chỉ code: graphify update . && graphify cluster-only .

Commit graphify-out/ + .cursor/rules/graphify.mdc để team/session mới không rebuild.
EOF
