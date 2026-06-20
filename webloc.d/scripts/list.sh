#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

PAGE=1
LIMIT=10

while [[ $# -gt 0 ]]; do
    case "$1" in
        --page|-p)
            PAGE="${2:-1}"
            shift 2
            ;;
        --limit|-n)
            LIMIT="${2:-10}"
            shift 2
            ;;
        --help|-h)
            echo "Usage: ./webloc.sh list [--page N] [--limit N]"
            exit 0
            ;;
        *)
            if [[ "$1" =~ ^[0-9]+$ ]]; then
                PAGE="$1"
            else
                echo "Unknown option: $1"
                exit 1
            fi
            shift
            ;;
    esac
done

ALL=()
while IFS= read -r _name; do
    [[ -n "$_name" ]] && ALL+=("$_name")
done < <(list_webloc_names_by_mtime)
TOTAL=${#ALL[@]}

if [[ $TOTAL -eq 0 ]]; then
    echo "No weblocs in weblocs/"
    echo "Add one: ./webloc.sh add <url>"
    exit 0
fi

if [[ ! "$PAGE" =~ ^[0-9]+$ ]] || [[ "$PAGE" -lt 1 ]]; then
    echo "Invalid page: $PAGE"
    exit 1
fi

START=$(( (PAGE - 1) * LIMIT ))
if [[ $START -ge $TOTAL ]]; then
    echo "No results on page $PAGE ($TOTAL webloc(s) total, $LIMIT per page)"
    exit 0
fi

END=$(( START + LIMIT ))
if [[ $END -gt $TOTAL ]]; then
    END=$TOTAL
fi

PAGES=$(( (TOTAL + LIMIT - 1) / LIMIT ))

echo "Weblocs (newest first) — page $PAGE/$PAGES, $TOTAL total"
echo ""
idx=$START
while [[ $idx -lt $END ]]; do
    format_webloc_row "${ALL[$idx]}" $(( idx - START + 1 ))
    idx=$((idx + 1))
done

echo ""
if [[ $PAGE -lt $PAGES ]]; then
    echo "Next page: ./webloc.sh list --page $((PAGE + 1))"
fi
if [[ $PAGE -gt 1 ]]; then
    echo "Prev page: ./webloc.sh list --page $((PAGE - 1))"
fi
