#!/usr/bin/env bash
# Shared helpers for webloc CLI

WEBLOC_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WEBLOC_DIR="$WEBLOC_ROOT/weblocs"
SETUP_DIR="$WEBLOC_ROOT/setup"
DATA_DIR="$WEBLOC_ROOT/.data"

# Strip path/extension: weblocs/foo.webloc -> foo
normalize_webloc_name() {
    local raw="$1"
    raw="${raw##*/}"
    raw="${raw%.webloc}"
    echo "$raw"
}

webloc_file() {
    echo "$WEBLOC_DIR/$(normalize_webloc_name "$1").webloc"
}

webloc_url() {
    local name
    name=$(normalize_webloc_name "$1")
    local file
    file=$(webloc_file "$name")
    [[ -f "$file" ]] || return 1
    grep -o '<string>https*://[^<]*</string>' "$file" 2>/dev/null \
        | sed 's/<string>//;s/<\/string>//' | head -1 | tr -d '\r\n'
}

derive_name_from_url() {
    local url="$1"
    if [[ "$url" =~ github\.com/[^/]+/([^/?#]+) ]]; then
        local repo="${BASH_REMATCH[1]}"
        repo="${repo%.git}"
        repo="${repo%%/*}"
        echo "$repo"
        return 0
    fi
    local host
    host=$(python3 -c "
import sys, urllib.parse
u = urllib.parse.urlparse(sys.argv[1])
print(u.hostname or '')
" "$url" 2>/dev/null || echo "")
    [[ -n "$host" ]] || return 1
    echo "$host"
}

create_webloc() {
    local name="$1"
    local url="$2"
    local file
    file=$(webloc_file "$name")
    mkdir -p "$WEBLOC_DIR"
    cat > "$file" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>URL</key>
    <string>${url}</string>
</dict>
</plist>
EOF
}

# Newest first; prints one name per line
list_webloc_names_by_mtime() {
    local f name
    for f in "$WEBLOC_DIR"/*.webloc; do
        [[ -f "$f" ]] || continue
        name=$(basename "$f" .webloc)
        printf '%s\t%s\n' "$(stat -f '%m' "$f" 2>/dev/null || stat -c '%Y' "$f" 2>/dev/null || echo 0)" "$name"
    done | sort -rn | cut -f2-
}

setup_status() {
    local name
    name=$(normalize_webloc_name "$1")
    if [[ -d "$SETUP_DIR/$name" ]] && { [[ -f "$SETUP_DIR/$name/setup.md" ]] || [[ -f "$SETUP_DIR/$name/setup.sh" ]]; }; then
        echo "yes"
    else
        echo "no"
    fi
}

review_status() {
    local name file
    name=$(normalize_webloc_name "$1")
    file="$SETUP_DIR/$name/review.json"
    if [[ ! -f "$file" ]]; then
        echo "NA"
        return
    fi
    if command -v jq >/dev/null 2>&1; then
        local reviewed rating
        reviewed=$(jq -r '.reviewed // false' "$file" 2>/dev/null)
        rating=$(jq -r '.rating // 0' "$file" 2>/dev/null)
        if [[ "$reviewed" == "true" && "$rating" -gt 0 ]]; then
            echo "${rating}★"
        elif [[ "$reviewed" == "true" ]]; then
            echo "done"
        else
            echo "NA"
        fi
    else
        echo "?"
    fi
}

format_webloc_row() {
    local name="$1"
    local idx="${2:-}"
    local url setup review mtime mtime_fmt
    url=$(webloc_url "$name" 2>/dev/null || echo "?")
    setup=$(setup_status "$name")
    review=$(review_status "$name")
    mtime=$(stat -f '%Sm' -t '%Y-%m-%d' "$(webloc_file "$name")" 2>/dev/null \
        || stat -c '%y' "$(webloc_file "$name")" 2>/dev/null | cut -d' ' -f1 || echo "")
    if [[ -n "$idx" ]]; then
        printf '  %2s. %-28s  setup:%-3s  review:%-4s  %s\n' "$idx" "$name" "$setup" "$review" "$mtime"
    else
        printf '  %-28s  setup:%-3s  review:%-4s  %s\n' "$name" "$setup" "$review" "$mtime"
    fi
    printf '      %s\n' "$url"
}

usage_webloc() {
    cat <<EOF
Usage: ./webloc.sh <command> [options]

Commands:
  add <url> [name]     Add a webloc (name derived from URL if omitted)
  list [--page N]      List latest weblocs (10 per page, newest first)
  search <query>       Search weblocs by name or URL (top 5)
  setup [name]         Create setup/ + review templates (no args: list missing)
  review <name>        Update review.json + review.md (--star, --image, --notes)
  build [--open]       Build index.html (use --open to launch browser)
  serve [port]         Optional dev server (you likely use http://localhost/ already)

Shortcut: ./webloc symlinks to ./webloc.sh

Examples:
  ./webloc.sh add https://github.com/piercelamb/deep-plan
  ./webloc.sh list --page 2
  ./webloc.sh search graphify
  ./webloc.sh setup deep-plan
  ./webloc.sh review deep-plan --star 5 --image @screenshot.jpg --build
  ./webloc.sh build
  ./webloc.sh build --open   # optional: open browser after build
EOF
}
