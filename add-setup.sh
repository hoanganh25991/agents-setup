#!/usr/bin/env bash
# Create setup/ placeholders for a webloc (matched by filename, e.g. graphify.webloc -> setup/graphify/)
#
# Usage:
#   ./add-setup.sh                 # list weblocs missing setup/
#   ./add-setup.sh graphify        # create setup/graphify/setup.md + setup.sh
#   ./add-setup.sh agent-browser   # same for another webloc name

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WEBLOC_DIR="$SCRIPT_DIR/weblocs"
SETUP_DIR="$SCRIPT_DIR/setup"

list_missing() {
    echo "Weblocs without setup/ folder:"
    local count=0
    for f in "$WEBLOC_DIR"/*.webloc; do
        [[ -f "$f" ]] || continue
        local name
        name=$(basename "$f" .webloc)
        if [[ ! -d "$SETUP_DIR/$name" ]]; then
            echo "  $name"
            count=$((count + 1))
        fi
    done
    [[ $count -eq 0 ]] && echo "  (all weblocs have setup/ folders)"
    echo ""
    echo "Create placeholders: ./add-setup.sh <webloc-name>"
}

if [[ $# -lt 1 ]]; then
    list_missing
    exit 0
fi

NAME="$1"
WEBLOC_FILE="$WEBLOC_DIR/${NAME}.webloc"
TARGET="$SETUP_DIR/$NAME"

if [[ ! -f "$WEBLOC_FILE" ]]; then
    echo "No webloc found: $WEBLOC_FILE"
    echo "Add the link first: add_link <url> $NAME"
    exit 1
fi

mkdir -p "$TARGET"

if [[ ! -f "$TARGET/setup.md" ]]; then
    cat > "$TARGET/setup.md" <<EOF
# ${NAME} setup

TODO: Add setup instructions for **${NAME}**.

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
    cat > "$TARGET/setup.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
NAME="$(basename "$(dirname "${BASH_SOURCE[0]}")")"

echo "==> Setup: ${NAME}"
echo "    Repo root: ${ROOT}"
echo ""
echo "TODO: implement setup steps for ${NAME}"
EOF
    chmod +x "$TARGET/setup.sh"
    echo "Created: $TARGET/setup.sh"
else
    echo "Exists:  $TARGET/setup.sh"
fi

echo ""
echo "Next:"
echo "  1. Edit setup/${NAME}/setup.md and setup/${NAME}/setup.sh"
echo "  2. Run ./build.sh"
echo "  3. Open http://localhost/agents-setup/index.html — setup shows in review detail for ${NAME}"
