#!/usr/bin/env bash
# Webloc CLI — manage weblocs, setup guides, and builds
#
# Usage:
#   ./webloc.sh add <url> [name]
#   ./webloc.sh list [--page N]
#   ./webloc.sh search <query>
#   ./webloc.sh setup [name]
#   ./webloc.sh review <name> [--star N] [--image @path] [--notes TEXT] [--build]
#   ./webloc.sh build [--open]
#   ./webloc.sh serve [port]
#
# Shortcut: ./webloc -> ./webloc.sh (symlink)

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="$ROOT/webloc.d/scripts"
LIB="$ROOT/webloc.d/lib/common.sh"

CMD="${1:-}"
shift || true

case "$CMD" in
    add)    exec "$SCRIPTS_DIR/add.sh" "$@" ;;
    list)   exec "$SCRIPTS_DIR/list.sh" "$@" ;;
    search) exec "$SCRIPTS_DIR/search.sh" "$@" ;;
    setup)  exec "$SCRIPTS_DIR/setup.sh" "$@" ;;
    review) exec "$SCRIPTS_DIR/review.sh" "$@" ;;
    build)  exec "$SCRIPTS_DIR/build.sh" "$@" ;;
    serve)  exec "$SCRIPTS_DIR/serve.sh" "$@" ;;
    help|--help|-h|"")
        source "$LIB"
        usage_webloc
        ;;
    *)
        echo "Unknown command: $CMD"
        echo ""
        source "$LIB"
        usage_webloc
        exit 1
        ;;
esac
