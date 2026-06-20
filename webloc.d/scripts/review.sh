#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

usage_review() {
    cat <<EOF
Usage: ./webloc.sh review <name> [options]

Options:
  --star N, --stars N   Rating 1–5 (marks reviewed)
  --image @path        Attach image (@ optional; copies to setup/<name>/images/)
  --notes TEXT         Verdict / notes (updates review.md)
  --build              Run ./webloc.sh build after updating

Examples:
  ./webloc.sh review deep-plan --star 5 --image @deep-plan-20260331-183841.jpg
  ./webloc.sh review graphify --star 4 --notes "Great for codebase queries" --build
EOF
}

resolve_image_src() {
    local raw="$1"
    raw="${raw#@}"
    if [[ -f "$raw" ]]; then
        echo "$(cd "$(dirname "$raw")" && pwd)/$(basename "$raw")"
        return 0
    fi
    if [[ -f "$WEBLOC_ROOT/$raw" ]]; then
        echo "$WEBLOC_ROOT/$raw"
        return 0
    fi
    return 1
}

update_review_md() {
    local md_file="$1"
    local name="$2"
    local url="$3"
    local rating="$4"
    local notes="$5"
    local reviewed_at="$6"
    shift 6
    local -a rel_images=("$@")

    python3 - "$md_file" "$name" "$url" "$rating" "$notes" "$reviewed_at" "${rel_images[@]}" <<'PY'
import re
import sys
from pathlib import Path

md_path = Path(sys.argv[1])
name, url, rating_s, notes, reviewed_at = sys.argv[2:7]
rel_images = sys.argv[7:]

rating = int(rating_s) if rating_s.isdigit() and int(rating_s) > 0 else 0

if md_path.exists():
    text = md_path.read_text()
else:
    text = f"# Review: {name}\n\n**Repo:** {url}\n"

if "**Repo:**" not in text:
    text = text.rstrip() + f"\n\n**Repo:** {url}\n"

def replace_section(body: str, heading: str, content: str) -> str:
    block = f"## {heading}\n\n{content.rstrip()}\n"
    pattern = rf"## {re.escape(heading)}\n\n.*?(?=\n## |\Z)"
    if re.search(pattern, body, flags=re.S):
        return re.sub(pattern, block.rstrip() + "\n", body, count=1, flags=re.S)
    return body.rstrip() + "\n\n" + block

if notes.strip():
    text = replace_section(text, "Verdict", notes.strip())
    text = re.sub(r"## Notes\n\n-\n\n?", "", text)

if rel_images:
    shots = "\n".join(f"![]({img})" for img in rel_images)
    text = replace_section(text, "Screenshots", shots)

if rating > 0:
    rating_line = f"**{rating}/5** — reviewed {reviewed_at[:10]}"
else:
    rating_line = "Not rated yet."
text = replace_section(text, "Rating", rating_line)

md_path.write_text(text)
PY
}

update_setup_md_review_table() {
    local setup_md="$1"
    local rating="$2"
    [[ -f "$setup_md" ]] || return 0
    local reviewed="yes"
    local rating_display="—"
    if [[ -n "$rating" && "$rating" -gt 0 ]]; then
        rating_display="${rating}/5"
    else
        reviewed="no"
    fi
    python3 - "$setup_md" "$reviewed" "$rating_display" <<'PY'
import re
import sys
from pathlib import Path

path = Path(sys.argv[1])
reviewed, rating = sys.argv[2:4]
text = path.read_text()
row = f"| {reviewed:<8} | {rating:<6} |"
pattern = r"\| Reviewed \| Rating \|\n\|[-| ]+\|\n\|[^\n]+\|"
if re.search(pattern, text):
    text = re.sub(
        pattern,
        "| Reviewed | Rating |\n|----------|--------|\n" + row,
        text,
        count=1,
    )
path.write_text(text)
PY
}

NAME=""
STAR=""
NOTES=""
DO_BUILD=false
IMAGES=()

if [[ $# -lt 1 ]]; then
    usage_review
    exit 1
fi

NAME=$(normalize_webloc_name "$1")
shift

while [[ $# -gt 0 ]]; do
    case "$1" in
        --star|--stars)
            STAR="${2:-}"
            shift 2
            ;;
        --image)
            IMAGES+=("${2:-}")
            shift 2
            ;;
        --notes|--note)
            NOTES="${2:-}"
            shift 2
            ;;
        --build)
            DO_BUILD=true
            shift
            ;;
        -h|--help)
            usage_review
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            usage_review
            exit 1
            ;;
    esac
done

if [[ ! -f "$(webloc_file "$NAME")" ]]; then
    echo "No webloc found: $(webloc_file "$NAME")"
    exit 1
fi

TARGET="$SETUP_DIR/$NAME"
if [[ ! -d "$TARGET" ]]; then
    echo "No setup/ folder for $NAME"
    echo "Run: ./webloc.sh setup $NAME"
    exit 1
fi

if [[ -z "$STAR" && ${#IMAGES[@]} -eq 0 && -z "$NOTES" ]]; then
    echo "Nothing to update. Pass --star, --image, and/or --notes."
    usage_review
    exit 1
fi

if [[ -n "$STAR" ]]; then
    if ! [[ "$STAR" =~ ^[0-9]+$ ]] || [[ "$STAR" -lt 1 || "$STAR" -gt 5 ]]; then
        echo "Rating must be 1–5 (got: $STAR)"
        exit 1
    fi
fi

URL=$(webloc_url "$NAME" || echo "")
REVIEW_JSON="$TARGET/review.json"
REVIEW_MD="$TARGET/review.md"
SETUP_MD="$TARGET/setup.md"
IMG_DIR="$TARGET/images"
mkdir -p "$IMG_DIR"

if [[ ! -f "$REVIEW_JSON" ]]; then
    cat > "$REVIEW_JSON" <<EOF
{
  "reviewed": false,
  "rating": 0,
  "reviewedAt": null,
  "notes": "",
  "images": []
}
EOF
fi

STORED_JSON_IMAGES=()
REL_MD_IMAGES=()

for raw in "${IMAGES[@]}"; do
    src=$(resolve_image_src "$raw") || {
        echo "Image not found: $raw"
        exit 1
    }
    base=$(basename "$src")
    dest="$IMG_DIR/$base"
    cp "$src" "$dest"
    STORED_JSON_IMAGES+=("./setup/${NAME}/images/${base}")
    REL_MD_IMAGES+=("images/${base}")
    echo "Attached: setup/${NAME}/images/${base}"
done

REVIEWED_AT=$(date -u +%Y-%m-%dT%H:%M:%SZ)
NEW_IMAGES_JSON="[]"
if [[ ${#STORED_JSON_IMAGES[@]} -gt 0 ]]; then
    NEW_IMAGES_JSON=$(printf '%s\n' "${STORED_JSON_IMAGES[@]}" | jq -R . | jq -s .)
fi

RATING_ARG="${STAR:-0}"
NOTES_ARG="${NOTES}"

jq \
    --argjson rating "$RATING_ARG" \
    --arg reviewedAt "$REVIEWED_AT" \
    --arg notes "$NOTES_ARG" \
    --argjson newImages "$NEW_IMAGES_JSON" \
    '
    (if ($rating > 0) then .rating = $rating else . end) |
    (if ($rating > 0) then .reviewed = true else . end) |
    .reviewedAt = $reviewedAt |
    (if ($notes | length) > 0 then .notes = $notes else . end) |
    .images = ((.images // []) + $newImages | unique)
    ' "$REVIEW_JSON" > "${REVIEW_JSON}.tmp" && mv "${REVIEW_JSON}.tmp" "$REVIEW_JSON"

FINAL_RATING=$(jq -r '.rating // 0' "$REVIEW_JSON")
FINAL_NOTES=$(jq -r '.notes // ""' "$REVIEW_JSON")

update_review_md "$REVIEW_MD" "$NAME" "$URL" "$FINAL_RATING" "$FINAL_NOTES" "$REVIEWED_AT" "${REL_MD_IMAGES[@]}"
update_setup_md_review_table "$SETUP_MD" "$FINAL_RATING"

echo ""
echo "Updated: setup/${NAME}/review.json"
echo "Updated: setup/${NAME}/review.md"
[[ -f "$SETUP_MD" ]] && echo "Updated: setup/${NAME}/setup.md (review table)"
echo ""
echo "Review: ${FINAL_RATING}/5 · reviewed=$(jq -r '.reviewed' "$REVIEW_JSON") · images=$(jq '.images | length' "$REVIEW_JSON")"

if [[ "$DO_BUILD" == true ]]; then
    echo ""
    exec "$(dirname "${BASH_SOURCE[0]}")/build.sh"
else
    echo ""
    echo "Next: ./webloc.sh build   # sync to visualizer focus list"
fi
