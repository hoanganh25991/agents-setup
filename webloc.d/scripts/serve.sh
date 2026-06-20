#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

PORT="${1:-8765}"
PARENT="$(dirname "$WEBLOC_ROOT")"
REPO_NAME="$(basename "$WEBLOC_ROOT")"
URL="http://localhost:${PORT}/${REPO_NAME}/index.html"

if [[ ! -f "$WEBLOC_ROOT/index.html" ]]; then
    echo "No index.html — run ./webloc.sh build first"
    exit 1
fi

echo "Serving: $PARENT"
echo "Open:    $URL"
echo ""
echo "Press Ctrl+C to stop"
cd "$PARENT"
exec python3 -m http.server "$PORT"
