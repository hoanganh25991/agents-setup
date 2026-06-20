#!/usr/bin/env bash
# Optional dev server — production use: serve this repo at http://localhost/
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

PORT="${1:-80}"
URL="http://localhost:${PORT}/"

if [[ ! -f "$WEBLOC_ROOT/index.html" ]]; then
    echo "No index.html — run ./webloc.sh build first"
    exit 1
fi

echo "Note: if you already serve this repo at http://localhost/, you do not need this."
echo "Serving: $WEBLOC_ROOT"
echo "Open:    $URL"
echo ""
echo "Press Ctrl+C to stop"
cd "$WEBLOC_ROOT"
exec python3 -m http.server "$PORT"
