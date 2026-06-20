#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

LIMIT=5
QUERY=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --limit|-n)
            LIMIT="${2:-5}"
            shift 2
            ;;
        --help|-h)
            echo "Usage: ./webloc.sh search <query> [--limit N]"
            exit 0
            ;;
        *)
            QUERY="${QUERY:+$QUERY }$1"
            shift
            ;;
    esac
done

if [[ -z "$QUERY" ]]; then
    echo "Usage: ./webloc.sh search <query> [--limit N]"
    exit 1
fi

QUERY_LC=$(echo "$QUERY" | tr '[:upper:]' '[:lower:]')
MATCHES=()
while IFS= read -r _name; do
    [[ -n "$_name" ]] && MATCHES+=("$_name")
done < <(
    for name in $(list_webloc_names_by_mtime); do
        url=$(webloc_url "$name" 2>/dev/null || echo "")
        haystack=$(echo "$name $url" | tr '[:upper:]' '[:lower:]')
        if [[ "$haystack" == *"$QUERY_LC"* ]]; then
            echo "$name"
        fi
    done
)

COUNT=${#MATCHES[@]}
if [[ $COUNT -eq 0 ]]; then
    echo "No matches for: $QUERY"
    exit 0
fi

SHOW=$COUNT
[[ $SHOW -gt $LIMIT ]] && SHOW=$LIMIT

echo "Search: \"$QUERY\" — showing $SHOW of $COUNT match(es)"
echo ""

idx=0
while [[ $idx -lt $SHOW ]]; do
    format_webloc_row "${MATCHES[$idx]}" $((idx + 1))
    idx=$((idx + 1))
done

if [[ $COUNT -gt $LIMIT ]]; then
    echo ""
    echo "Refine search or increase limit: ./webloc.sh search \"$QUERY\" --limit $COUNT"
fi
