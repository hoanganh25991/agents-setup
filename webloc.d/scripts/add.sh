#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

if [[ $# -lt 1 ]]; then
    echo "Usage: ./webloc.sh add <url> [name]"
    exit 1
fi

URL="$1"
NAME="${2:-}"

if [[ -z "$NAME" ]]; then
    NAME=$(derive_name_from_url "$URL") || true
fi

if [[ -z "$NAME" ]]; then
    echo "Could not derive name from URL. Pass an explicit name:"
    echo "  ./webloc.sh add \"$URL\" my-name"
    exit 1
fi

NAME=$(normalize_webloc_name "$NAME")
FILE=$(webloc_file "$NAME")

if [[ -f "$FILE" ]]; then
    existing=$(webloc_url "$NAME" || echo "")
    if [[ "$existing" == "$URL" ]]; then
        echo "Already exists: $NAME ($URL)"
        exit 0
    fi
    echo "Webloc exists with different URL:"
    echo "  $NAME -> $existing"
    echo "Use a different name or remove weblocs/${NAME}.webloc first."
    exit 1
fi

create_webloc "$NAME" "$URL"
echo "Added: weblocs/${NAME}.webloc"
echo "  URL:  $URL"
echo ""
echo "Next:"
echo "  ./webloc.sh setup $NAME"
echo "  ./webloc.sh build"
