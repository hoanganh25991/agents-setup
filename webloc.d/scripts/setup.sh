#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

list_missing() {
    echo "Weblocs without setup/ folder:"
    local count=0
    local name
    for name in $(list_webloc_names_by_mtime); do
        if [[ "$(setup_status "$name")" == "no" ]]; then
            format_webloc_row "$name"
            count=$((count + 1))
        fi
    done
    [[ $count -eq 0 ]] && echo "  (all weblocs have setup/ folders)"
    echo ""
    echo "Create placeholders: ./webloc.sh setup <name>"
}

create_setup() {
    local NAME
    NAME=$(normalize_webloc_name "$1")
    local FILE TARGET URL
    FILE=$(webloc_file "$NAME")
    TARGET="$SETUP_DIR/$NAME"

    if [[ ! -f "$FILE" ]]; then
        echo "No webloc found: $FILE"
        echo "Add the link first: ./webloc.sh add <url> $NAME"
        exit 1
    fi

    URL=$(webloc_url "$NAME")
    mkdir -p "$TARGET"

    if [[ ! -f "$TARGET/setup.md" ]]; then
        cat > "$TARGET/setup.md" <<EOF
# ${NAME} setup

**Repo:** ${URL}

## Review

Edit \`setup/${NAME}/review.md\` and \`review.json\`, then run \`./webloc.sh build\` to sync to the visualizer.

| Reviewed | Rating |
|----------|--------|
| no       | —      |

## Install

\`\`\`bash
./setup/${NAME}/setup.sh
\`\`\`

## Notes

- What to install
- Where it goes (~/.agents, project, etc.)
- How to verify it works
EOF
        echo "Created: $TARGET/setup.md"
    else
        echo "Exists:  $TARGET/setup.md"
    fi

    if [[ ! -f "$TARGET/setup.sh" ]]; then
        cat > "$TARGET/setup.sh" <<EOF
#!/usr/bin/env bash
set -euo pipefail

ROOT="\$(cd "\$(dirname "\${BASH_SOURCE[0]}")/../.." && pwd)"
NAME="\$(basename "\$(dirname "\${BASH_SOURCE[0]}")")"
URL="${URL}"

echo "==> Setup: \${NAME}"
echo "    Repo:  \${URL}"
echo "    Root:  \${ROOT}"
echo ""
echo "TODO: implement setup steps for \${NAME}"
EOF
        chmod +x "$TARGET/setup.sh"
        echo "Created: $TARGET/setup.sh"
    else
        echo "Exists:  $TARGET/setup.sh"
    fi

    if [[ ! -f "$TARGET/review.json" ]]; then
        cat > "$TARGET/review.json" <<EOF
{
  "reviewed": false,
  "rating": 0,
  "reviewedAt": null,
  "notes": "",
  "images": []
}
EOF
        echo "Created: $TARGET/review.json"
    else
        echo "Exists:  $TARGET/review.json"
    fi

    if [[ ! -f "$TARGET/review.md" ]]; then
        cat > "$TARGET/review.md" <<EOF
# Review: ${NAME}

**Repo:** ${URL}

## Verdict

TODO: Is this worth adopting?

## Notes

-

## Rating

Update \`review.json\` (or use the visualizer and export), then \`./webloc.sh build\` to persist.
EOF
        echo "Created: $TARGET/review.md"
    else
        echo "Exists:  $TARGET/review.md"
    fi

    echo ""
    echo "Next:"
    echo "  1. Edit setup/${NAME}/setup.md, setup.sh, review.md, review.json"
    echo "  2. Run ./webloc.sh build"
    echo "  3. Open http://localhost/agents-setup/index.html"
}

if [[ $# -lt 1 ]]; then
    list_missing
    exit 0
fi

create_setup "$1"
