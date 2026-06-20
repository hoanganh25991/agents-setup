#!/bin/bash

# Webloc Visualizer Builder
# Crawls URLs from weblocs/*.webloc files, caches content, builds .data/bookmarks.json + index.html

set -e

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WEBLOC_DIR="$REPO_ROOT/weblocs"
SETUP_DIR="$REPO_ROOT/setup"
CACHE_DIR="$REPO_ROOT/.data"
JSON_FILE="$CACHE_DIR/bookmarks.json"
OUTPUT_FILE="$REPO_ROOT/index.html"
SERVE_URL="http://localhost/"
DO_OPEN=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --open)
            DO_OPEN=true
            shift
            ;;
        -h|--help)
            echo "Usage: ./webloc.sh build [--open]"
            echo ""
            echo "  --open   Open http://localhost/ in the default browser after build"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: ./webloc.sh build [--open]"
            exit 1
            ;;
    esac
done

echo "🔗 Webloc Visualizer Builder"
echo "============================"

mkdir -p "$CACHE_DIR" "$WEBLOC_DIR"

# Per-webloc caches only — not aggregate or review index files
is_webloc_cache() {
    case "$(basename "$1")" in
        bookmarks.json|reviews.json) return 1 ;;
        *.json) return 0 ;;
        *) return 1 ;;
    esac
}

# Fetch GitHub repo metadata via API; echoes JSON object or empty
fetch_github_repo() {
    local owner="$1" repo="$2"
    sleep 0.3
    curl -sL --max-time 10 \
        -H "Accept: application/vnd.github+json" \
        -H "User-Agent: webloc-visualizer" \
        "https://api.github.com/repos/${owner}/${repo}" 2>/dev/null || echo ""
}

# Scrape star count from GitHub repo page (no API quota)
fetch_github_stars_html() {
    local owner="$1" repo="$2"
    local html stars
    html=$(curl -sL --max-time 15 \
        --user-agent "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36" \
        "https://github.com/${owner}/${repo}" 2>/dev/null || echo "")
    stars=$(echo "$html" | grep -oE 'aria-label="[0-9]+ users star' | grep -oE '[0-9]+' | head -1)
    if [[ -z "$stars" ]]; then
        stars=$(echo "$html" | grep -oE '"stargazers_count":[0-9]+' | grep -oE '[0-9]+' | head -1)
    fi
    echo "${stars:-0}"
}

# Extract og:image from HTML
extract_og_image() {
    local html="$1"
    echo "$html" | grep -oi '<meta[^>]*property=["'\''"]\?og:image["'\''"]\?[^>]*>' \
        | grep -o 'content=["'\''"][^"'\''\"]*["'\''"]' \
        | sed 's/content=//;s/^"//;s/"$//;s/^'\''//;s/'\''$//' \
        | head -1 | tr -d '\r\n'
}

# Extract image URLs from crawled HTML
extract_page_images() {
    local html="$1"
    echo "$html" | grep -oE 'https?://[a-zA-Z0-9./_%-]+\.(jpg|jpeg|png|webp|gif)([?#][^"'\''<> ]*)?' \
        | grep -viE '(avatar|icon|logo|badge|emoji|1x1|spacer|sprite|button)' \
        | sort -u | head -8
}

# Fetch reference images via web image search (Bing; Google blocks headless fetch)
fetch_search_images() {
    local query="$1"
    local max="${2:-4}"
    [[ -z "$query" ]] && return
    sleep 0.4
    local enc
    enc=$(python3 -c "import urllib.parse,sys; print(urllib.parse.quote(sys.argv[1]))" "$query" 2>/dev/null || echo "$query")
    curl -sL --max-time 15 \
        -H "User-Agent: Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36" \
        "https://www.bing.com/images/search?q=${enc}&qft=+filterui:photo-photo" 2>/dev/null \
        | grep -oE 'murl&quot;:&quot;(https?://[^&]+)' \
        | sed 's/murl&quot;:&quot;//' \
        | head -n "$max"
}

# Build deduplicated images JSON array from primary, page HTML, and search
collect_images_json() {
    local primary="$1"
    local html="$2"
    local search_query="$3"
    local tmp
    tmp=$(mktemp)
    [[ -n "$primary" ]] && echo "$primary" >> "$tmp"
    extract_page_images "$html" >> "$tmp" 2>/dev/null || true
    fetch_search_images "$search_query" 4 >> "$tmp" 2>/dev/null || true
    sort -u "$tmp" | grep -v '^$' | head -8 > "${tmp}.sorted"
    rm -f "$tmp"
    {
        [[ -n "$primary" ]] && echo "$primary"
        cat "${tmp}.sorted" 2>/dev/null
    } | awk '!seen[$0]++' | head -8 | jq -R . | jq -s .
    rm -f "${tmp}.sorted"
}

google_images_url() {
    local query="$1"
    local enc
    enc=$(python3 -c "import urllib.parse,sys; print(urllib.parse.quote(sys.argv[1]))" "$query" 2>/dev/null || echo "$query")
    echo "https://www.google.com/search?tbm=isch&q=${enc}"
}

# Merge setup/<name>/ into bookmark cache JSON
attach_setup_data() {
    local cache_file="$1"
    local name="$2"
    local dir="$SETUP_DIR/$name"

    if [[ ! -d "$dir" ]] || { [[ ! -f "$dir/setup.md" ]] && [[ ! -f "$dir/setup.sh" ]]; }; then
        jq 'del(.hasSetup, .setupMd, .setupSh, .setupPath) | . + {hasSetup: false}' \
            "$cache_file" > "${cache_file}.tmp" && mv "${cache_file}.tmp" "$cache_file"
        return 1
    fi

    local sh_path="" setup_path="setup/${name}/"
    [[ -f "$dir/setup.sh" ]] && sh_path="setup/${name}/setup.sh"

    if [[ -f "$dir/setup.md" ]]; then
        jq --arg sh "$sh_path" --arg path "$setup_path" --rawfile md "$dir/setup.md" \
            '. + {hasSetup: true, setupMd: $md, setupSh: (if ($sh|length)>0 then $sh else null end), setupPath: $path}' \
            "$cache_file" > "${cache_file}.tmp"
    else
        jq --arg sh "$sh_path" --arg path "$setup_path" \
            '. + {hasSetup: true, setupMd: "", setupSh: $sh, setupPath: $path}' \
            "$cache_file" > "${cache_file}.tmp"
    fi
    mv "${cache_file}.tmp" "$cache_file"
    return 0
}

# Parse GitHub owner/repo from URL; prints "owner repo" or empty
parse_github_repo() {
    local url="$1"
    if [[ "$url" =~ https?://github\.com/([^/]+)/([^/?#]+) ]]; then
        local owner="${BASH_REMATCH[1]}"
        local repo="${BASH_REMATCH[2]}"
        repo="${repo%.git}"
        repo="${repo%%/*}"
        echo "$owner $repo"
    fi
}

echo "📁 Scanning for .webloc files in weblocs/..."
webloc_files=($(find "$WEBLOC_DIR" -maxdepth 1 -name "*.webloc" -type f | sort))

total=${#webloc_files[@]}
echo "📝 Found $total webloc files"

for file in "${webloc_files[@]}"; do
    filename=$(basename "$file" .webloc)
    cache_file="$CACHE_DIR/${filename}.json"

    url=$(grep -o '<string>https*://[^<]*</string>' "$file" 2>/dev/null | sed 's/<string>//;s/<\/string>//' | head -1 | tr -d '\r\n')

    if [[ -z "$url" ]]; then
        echo "  ⚠️  Skipping $filename - no URL found"
        continue
    fi

    gh_info=$(parse_github_repo "$url")
    gh_owner="" gh_repo=""
    if [[ -n "$gh_info" ]]; then
        gh_owner=$(echo "$gh_info" | awk '{print $1}')
        gh_repo=$(echo "$gh_info" | awk '{print $2}')
    fi

    if [[ -f "$cache_file" ]]; then
        cache_age=$(( ($(date +%s) - $(stat -f%m "$cache_file")) / 86400 ))
        if (( cache_age < 7 )); then
            echo "  ✓ Using cache: $filename"
            cached=$(cat "$cache_file")
            # Always refresh GitHub stars + preview image on build
            if [[ -n "$gh_owner" ]]; then
                image="https://opengraph.githubassets.com/1/${gh_owner}/${gh_repo}"
                current_stars=$(echo "$cached" | jq -r '.stars // 0')
                if (( current_stars > 0 )); then
                    search_query="${filename} $(echo "$cached" | jq -r '.description // empty')"
                    images_json=$(echo "$cached" | jq -r '.images // []')
                    if [[ "$images_json" == "[]" || -z "$images_json" ]]; then
                        images_json=$(collect_images_json "$image" "" "$search_query")
                    fi
                    google_url=$(google_images_url "$search_query")
                    cached=$(echo "$cached" | jq \
                        --arg image "$image" \
                        --argjson images "$images_json" \
                        --arg googleImagesUrl "$google_url" \
                        '.image = $image | .images = $images | .googleImagesUrl = $googleImagesUrl')
                else
                    api_response=$(fetch_github_repo "$gh_owner" "$gh_repo")
                    stars=$(echo "$api_response" | jq -r '.stargazers_count // empty' 2>/dev/null)
                    if [[ -z "$stars" || "$stars" == "null" || "$stars" == "0" ]]; then
                        stars=$(fetch_github_stars_html "$gh_owner" "$gh_repo")
                    fi
                    api_desc=$(echo "$api_response" | jq -r '.description // empty' 2>/dev/null)
                    cached=$(echo "$cached" | jq \
                        --argjson stars "$stars" \
                        --arg image "$image" \
                        --arg desc "$api_desc" \
                        '.stars = $stars | .image = $image | if ($desc | length) > 0 then .description = $desc else . end')
                fi
                echo "$cached" > "$cache_file"
                echo "     ↳ Stars: $(echo "$cached" | jq -r '.stars')"
            fi
        else
            echo "  🔄 Cache stale ($cache_age days), re-crawling: $filename"
            cached=""
        fi
    else
        echo "  🌐 Crawling: $url"
        cached=""
    fi

    if [[ -z "$cached" ]]; then
        title=""
        description=""
        domain=""
        favicon=""
        image=""
        stars=0
        html=""

        html=$(curl -sL --max-time 20 --user-agent "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36" "$url" 2>/dev/null || echo "")

        if [[ -n "$html" ]]; then
            domain=$(echo "$url" | awk -F/ '{print $3}' | sed 's/^www\.//')
            favicon="https://www.google.com/s2/favicons?domain=$domain&sz=64"

            title=$(echo "$html" | grep -o '<title>[^<]*</title>' | sed 's/<title>//;s/<\/title>//' | head -1 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | tr -d '\r\n')

            description=$(echo "$html" | grep -oi '<meta[^>]*name=["'\''"]\?description["'\''"]\?[^>]*>' | grep -o 'content=["'\''"][^"'\''\"]*["'\''"]' | sed 's/content=//;s/"//g;s/'\''//g' | head -1 | tr -d '\r\n')

            if [[ -z "$description" ]]; then
                description=$(echo "$html" | grep -oi '<meta[^>]*property=["'\''"]\?og:description["'\''"]\?[^>]*>' | grep -o 'content=["'\''"][^"'\''\"]*["'\''"]' | sed 's/content=//;s/"//g;s/'\''//g' | head -1 | tr -d '\r\n')
            fi

            if [[ -z "$title" ]]; then
                title=$(echo "$html" | grep -oi '<meta[^>]*property=["'\''"]\?og:title["'\''"]\?[^>]*>' | grep -o 'content=["'\''"][^"'\''\"]*["'\''"]' | sed 's/content=//;s/"//g;s/'\''//g' | head -1 | tr -d '\r\n')
            fi

            image=$(extract_og_image "$html")
        fi

        if [[ -z "$title" ]]; then
            title=$(echo "$filename" | sed 's/-/ /g;s/_/ /g' | awk '{for(i=1;i<=NF;i++) $i=toupper(substr($i,1,1)) substr($i,2)}1')
        fi

        if [[ -n "$gh_owner" ]]; then
            image="https://opengraph.githubassets.com/1/${gh_owner}/${gh_repo}"
            api_response=$(fetch_github_repo "$gh_owner" "$gh_repo")
            stars=$(echo "$api_response" | jq -r '.stargazers_count // empty' 2>/dev/null)
            if [[ -z "$stars" || "$stars" == "null" || "$stars" == "0" ]]; then
                stars=$(fetch_github_stars_html "$gh_owner" "$gh_repo")
            fi
            stars=${stars:-0}
            api_desc=$(echo "$api_response" | jq -r '.description // empty' 2>/dev/null)
            if [[ -n "$api_desc" ]]; then
                description="$api_desc"
            fi
        fi

        search_query="${filename} ${description}"
        images_json=$(collect_images_json "$image" "$html" "$search_query")
        google_url=$(google_images_url "$search_query")

        jq -n \
            --arg name "$filename" \
            --arg title "$title" \
            --arg url "$url" \
            --arg domain "$domain" \
            --arg description "$description" \
            --arg favicon "$favicon" \
            --arg image "$image" \
            --argjson images "$images_json" \
            --arg googleImagesUrl "$google_url" \
            --argjson stars "$stars" \
            --arg cached "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
            '{name:$name,title:$title,url:$url,domain:$domain,description:$description,favicon:$favicon,image:$image,images:$images,googleImagesUrl:$googleImagesUrl,stars:$stars,cached:$cached}' \
            > "$cache_file"

        cached=$(cat "$cache_file")
        echo "     ↳ Title: ${title:0:50}"
        [[ -n "$gh_owner" ]] && echo "     ↳ Stars: $stars"
    fi

    if attach_setup_data "$cache_file" "$filename"; then
        echo "     ↳ Setup: attached"
    fi
done

echo ""
echo "🔧 Repairing zero-star GitHub entries..."
repaired=0
for cache_file in "$CACHE_DIR"/*.json; do
    is_webloc_cache "$cache_file" || continue
    stars=$(jq -r '.stars // 0' "$cache_file" 2>/dev/null || echo "0")
    url=$(jq -r '.url // empty' "$cache_file" 2>/dev/null || echo "")
    gh_info=$(parse_github_repo "$url")
    if [[ -n "$gh_info" && "$stars" == "0" ]]; then
        gh_owner=$(echo "$gh_info" | awk '{print $1}')
        gh_repo=$(echo "$gh_info" | awk '{print $2}')
        new_stars=$(fetch_github_stars_html "$gh_owner" "$gh_repo")
        if [[ -z "$new_stars" || "$new_stars" == "0" ]]; then
            api_response=$(fetch_github_repo "$gh_owner" "$gh_repo")
            new_stars=$(echo "$api_response" | jq -r '.stargazers_count // empty' 2>/dev/null)
        fi
        if [[ -n "$new_stars" && "$new_stars" != "null" && "$new_stars" -gt 0 ]]; then
            jq --argjson stars "$new_stars" '.stars = $stars' "$cache_file" > "${cache_file}.tmp" && mv "${cache_file}.tmp" "$cache_file"
            echo "  ✓ $(basename "$cache_file" .json): $new_stars stars"
            repaired=$((repaired + 1))
        fi
    fi
done
[[ $repaired -gt 0 ]] && echo "  Repaired $repaired entries" || echo "  Nothing to repair"

echo ""
echo "🖼  Enriching repo images..."
enriched=0
for cache_file in "$CACHE_DIR"/*.json; do
    is_webloc_cache "$cache_file" || continue
    img_count=$(jq -r '.images // [] | length' "$cache_file" 2>/dev/null || echo "0")
    if [[ "$img_count" -ge 2 ]]; then continue; fi
    name=$(jq -r '.name // empty' "$cache_file")
    desc=$(jq -r '.description // empty' "$cache_file")
    primary=$(jq -r '.image // empty' "$cache_file")
    url=$(jq -r '.url // empty' "$cache_file")
    search_query="${name} ${desc}"
    [[ -z "$primary" && -n "$url" ]] && primary=$(extract_og_image "$(curl -sL --max-time 12 -A "Mozilla/5.0" "$url" 2>/dev/null || echo "")")
    images_json=$(collect_images_json "$primary" "" "$search_query")
    google_url=$(google_images_url "$search_query")
    jq --arg image "$primary" --argjson images "$images_json" --arg googleImagesUrl "$google_url" \
        '.image = (if ($image|length)>0 then $image else .image end) | .images = $images | .googleImagesUrl = $googleImagesUrl' \
        "$cache_file" > "${cache_file}.tmp" && mv "${cache_file}.tmp" "$cache_file"
    echo "  ✓ $name: $(echo "$images_json" | jq 'length') images"
    enriched=$((enriched + 1))
done
[[ $enriched -gt 0 ]] && echo "  Enriched $enriched entries" || echo "  All entries have images"

echo ""
echo "⚙️  Attaching setup guides..."
setup_count=0
for cache_file in "$CACHE_DIR"/*.json; do
    is_webloc_cache "$cache_file" || continue
    name=$(jq -r '.name // empty' "$cache_file" 2>/dev/null || echo "")
    [[ -z "$name" ]] && continue
    if attach_setup_data "$cache_file" "$name"; then
        echo "  ✓ $name"
        setup_count=$((setup_count + 1))
    fi
done
[[ $setup_count -gt 0 ]] && echo "  Attached $setup_count setup guide(s)" || echo "  No setup/ folders found"

echo ""
echo "📋 Merging setup reviews..."
REVIEWS_FILE="$CACHE_DIR/reviews.json"
review_tmp=$(mktemp)
echo "{}" > "$review_tmp"
review_count=0
for review_file in "$SETUP_DIR"/*/review.json; do
    [[ -f "$review_file" ]] || continue
    name=$(basename "$(dirname "$review_file")")
    if jq -e . "$review_file" >/dev/null 2>&1; then
        jq --arg name "$name" --slurpfile r "$review_file" \
            '.[$name] = $r[0]' "$review_tmp" > "${review_tmp}.out" && mv "${review_tmp}.out" "$review_tmp"
        review_count=$((review_count + 1))
        echo "  ✓ $name"
    else
        echo "  ⚠️  Invalid JSON: setup/${name}/review.json"
    fi
done
if [[ -f "$REVIEWS_FILE" ]]; then
    jq -s '
        .[0] as $old | .[1] as $new |
        (($old // {}) | with_entries(select(.value | type == "object" and has("reviewed")))) * $new
    ' "$REVIEWS_FILE" "$review_tmp" > "${review_tmp}.merged" && mv "${review_tmp}.merged" "$review_tmp"
fi
mv "$review_tmp" "$REVIEWS_FILE"
[[ $review_count -gt 0 ]] && echo "  Merged $review_count review(s) → .data/reviews.json" || echo "  No setup/*/review.json files found"

# Rebuild aggregate from individual caches (sorted later)
data_file=$(mktemp)
echo "[" > "$data_file"
first=true
for cache_file in $(find "$CACHE_DIR" -maxdepth 1 -name "*.json" ! -name "bookmarks.json" ! -name "reviews.json" | sort); do
    if [[ "$first" == true ]]; then first=false; else echo "," >> "$data_file"; fi
    cat "$cache_file" >> "$data_file"
done
echo "]" >> "$data_file"

echo ""
echo "📊 Sorting by GitHub stars..."
jq 'sort_by(-(.stars // 0))' "$data_file" > "$JSON_FILE"
bookmark_count=$(jq 'length' "$JSON_FILE")

echo ""
echo "🔨 Building index.html..."

cat > "$OUTPUT_FILE" << 'HTMLHEAD'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Agents Setup — Webloc Visualizer</title>
    <link rel="icon" href="favicon.svg" type="image/svg+xml">
    <link rel="apple-touch-icon" href="favicon.svg">
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        :root {
            --bg: #1a1610;
            --card: #2a2318;
            --card-hover: #352c1f;
            --text: #f2ebe0;
            --text-dim: #a8957a;
            --accent: #d8722e;
            --accent-hover: #e8894a;
            --green: #6a9b5e;
            --green-hover: #7db06f;
            --border: #4a3f30;
            --star: #e8a830;
        }
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            background:
                radial-gradient(ellipse at 85% 0%, rgba(216, 114, 46, 0.1) 0%, transparent 45%),
                radial-gradient(ellipse at 10% 100%, rgba(106, 155, 94, 0.08) 0%, transparent 45%),
                var(--bg);
            color: var(--text);
            min-height: 100vh;
            line-height: 1.6;
            -webkit-user-select: none;
            user-select: none;
            -webkit-touch-callout: none;
            -webkit-tap-highlight-color: transparent;
        }
        .search-input,
        .repo-desc,
        .review-modal-sub,
        .setup-md,
        .setup-md p,
        .setup-md li {
            -webkit-user-select: text;
            user-select: text;
        }
        .card, .card-body, .card-preview, .btn, .view-btn, .review-pill {
            touch-action: manipulation;
        }
        .container { max-width: 1400px; margin: 0 auto; padding: 40px 24px; }
        header {
            padding: 0 0 40px 0;
            border-bottom: 1px solid var(--border);
            margin-bottom: 40px;
        }
        h1 {
            font-size: 2.5rem;
            font-weight: 700;
            background: linear-gradient(135deg, var(--accent) 0%, #e8a830 45%, var(--green) 100%);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
            margin-bottom: 8px;
            letter-spacing: -0.02em;
        }
        .subtitle { color: var(--text-dim); font-size: 1.1rem; }
        .last-built { color: var(--text-dim); font-size: 0.85rem; margin-top: 8px; }
        .controls {
            display: flex;
            gap: 12px;
            margin-top: 24px;
            flex-wrap: wrap;
            align-items: center;
        }
        .view-toggle {
            display: inline-flex;
            border: 1px solid var(--border);
            border-radius: 10px;
            overflow: hidden;
            margin-left: auto;
        }
        .view-btn {
            padding: 10px 18px;
            background: var(--card);
            color: var(--text-dim);
            border: none;
            cursor: pointer;
            font-size: 0.9rem;
            transition: all 0.2s;
        }
        .view-btn.active {
            background: var(--green);
            color: #f2ebe0;
        }
        .view-btn:hover:not(.active) { background: var(--card-hover); color: var(--text); }
        .btn {
            padding: 12px 24px;
            border-radius: 10px;
            border: none;
            font-size: 0.95rem;
            font-weight: 500;
            cursor: pointer;
            transition: all 0.2s ease;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            gap: 8px;
        }
        .btn-icon { line-height: 1; flex-shrink: 0; }
        .btn-label { line-height: 1.2; }
        .btn:hover { transform: translateY(-2px); }
        .btn-primary {
            background: linear-gradient(135deg, var(--accent), #c45a20);
            color: #fff8f0;
            box-shadow: 0 4px 14px rgba(216, 114, 46, 0.35);
        }
        .btn-primary:hover { background: linear-gradient(135deg, var(--accent-hover), #d8722e); }
        .btn-secondary {
            background: var(--card);
            color: var(--text);
            border: 1px solid var(--border);
        }
        .btn-secondary:hover { background: var(--card-hover); }
        .stats {
            display: flex;
            gap: 24px;
            margin-top: 20px;
            flex-wrap: wrap;
        }
        .stat {
            display: flex;
            align-items: center;
            gap: 8px;
            color: var(--text-dim);
            font-size: 0.9rem;
        }
        .stat-value { color: var(--green); font-weight: 600; font-size: 1.1rem; }
        .stat-clickable { cursor: pointer; }
        .stat-clickable:hover .stat-value { color: var(--green-hover); }
        .search-box { position: relative; margin-bottom: 24px; }
        .search-input {
            width: 100%;
            padding: 16px 20px 16px 48px;
            background: var(--card);
            border: 1px solid var(--border);
            border-radius: 12px;
            color: var(--text);
            font-size: 1rem;
        }
        .search-input:focus { outline: none; border-color: var(--green); box-shadow: 0 0 0 3px rgba(106, 155, 94, 0.15); }
        .search-icon { position: absolute; left: 16px; top: 50%; transform: translateY(-50%); }

        /* Grid view */
        .grid {
            display: grid;
            grid-template-columns: repeat(auto-fill, minmax(340px, 1fr));
            gap: 24px;
        }
        .card {
            background: var(--card);
            border: 1px solid var(--border);
            border-radius: 16px;
            overflow: hidden;
            transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
            cursor: pointer;
            position: relative;
        }
        .card:hover {
            transform: translateY(-4px);
            background: var(--card-hover);
            border-color: var(--accent);
            box-shadow: 0 16px 32px rgba(26, 22, 16, 0.5), 0 0 0 1px rgba(216, 114, 46, 0.12);
        }
        .card-preview {
            width: 100%;
            height: 160px;
            background: linear-gradient(135deg, #3d2e1e, #2a3d28);
            overflow: hidden;
            position: relative;
            cursor: pointer;
        }
        .card-preview img {
            width: 100%;
            height: 100%;
            object-fit: cover;
        }
        .card-preview-fallback {
            width: 100%;
            height: 100%;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 2.5rem;
            opacity: 0.4;
        }
        .stars-badge {
            position: absolute;
            top: 10px;
            right: 10px;
            background: rgba(26, 22, 16, 0.82);
            backdrop-filter: blur(8px);
            color: var(--star);
            border: 1px solid rgba(232, 168, 48, 0.25);
            padding: 4px 10px;
            border-radius: 20px;
            font-size: 0.8rem;
            font-weight: 600;
            display: flex;
            align-items: center;
            gap: 4px;
        }
        .card-body { padding: 20px; cursor: pointer; }
        .card-header {
            display: flex;
            gap: 12px;
            margin-bottom: 10px;
            align-items: flex-start;
        }
        .favicon {
            width: 36px; height: 36px;
            border-radius: 8px;
            background: var(--bg);
            display: flex;
            align-items: center;
            justify-content: center;
            flex-shrink: 0;
        }
        .favicon img { width: 20px; height: 20px; object-fit: contain; }
        .card-info { flex: 1; min-width: 0; }
        .card-title {
            font-size: 1rem;
            font-weight: 600;
            line-height: 1.3;
            word-break: break-word;
        }
        .card-domain { font-size: 0.8rem; color: var(--green); font-weight: 500; margin-top: 2px; }
        .card-description {
            font-size: 0.85rem;
            color: var(--text-dim);
            line-height: 1.5;
            display: -webkit-box;
            -webkit-line-clamp: 2;
            -webkit-box-orient: vertical;
            overflow: hidden;
            min-height: 2.5em;
            margin-bottom: 14px;
        }
        .card-meta {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 12px;
        }
        .card-url {
            font-size: 0.75rem;
            color: var(--text-dim);
            overflow: hidden;
            text-overflow: ellipsis;
            white-space: nowrap;
            flex: 1;
        }
        .card-actions { display: flex; gap: 8px; flex-shrink: 0; }
        .card-btn {
            padding: 6px 14px;
            border-radius: 8px;
            font-size: 0.75rem;
            font-weight: 500;
            text-decoration: none;
            transition: all 0.2s;
            border: 1px solid transparent;
            cursor: pointer;
        }
        .card-btn-open { background: var(--accent); color: #fff8f0; }
        .card-btn-open:hover { background: var(--accent-hover); }
        .card-btn-copy {
            background: transparent;
            color: var(--text-dim);
            border-color: var(--border);
        }
        .card-btn-copy:hover { border-color: var(--green); color: var(--green); }
        .card-btn-review {
            background: transparent;
            color: var(--text-dim);
            border: 1px solid var(--border);
        }
        .card-btn-review:hover { border-color: var(--green); color: var(--green); }

        .card-reviewed {
            border-left: 3px solid var(--green);
            background: rgba(106, 155, 94, 0.06);
        }
        .review-pill {
            flex-shrink: 0;
            min-width: 44px;
            padding: 4px 10px;
            border-radius: 999px;
            border: 1px solid var(--border);
            background: rgba(26, 22, 16, 0.5);
            color: var(--text-dim);
            font-size: 0.72rem;
            font-weight: 700;
            letter-spacing: 0.03em;
            cursor: pointer;
            transition: all 0.15s;
        }
        .review-pill:hover { border-color: var(--accent); color: var(--accent); }
        .review-pill-na { opacity: 0.75; }
        .review-pill-done {
            color: var(--green);
            border-color: rgba(106, 155, 94, 0.45);
            background: rgba(106, 155, 94, 0.12);
        }
        .review-pill-done:hover { border-color: var(--green); color: var(--green); }
        .setup-pill {
            flex-shrink: 0;
            font-size: 0.85rem;
            line-height: 1;
            opacity: 0.9;
        }

        /* Review modal / bottom sheet */
        .review-modal {
            position: fixed;
            inset: 0;
            z-index: 1000;
            display: flex;
            align-items: flex-end;
            justify-content: center;
            pointer-events: none;
            opacity: 0;
            transition: opacity 0.25s;
        }
        .review-modal.open {
            pointer-events: auto;
            opacity: 1;
        }
        .review-modal-backdrop {
            position: absolute;
            inset: 0;
            background: rgba(10, 8, 6, 0.65);
            backdrop-filter: blur(4px);
        }
        .review-modal-sheet {
            position: relative;
            width: 100%;
            max-width: 560px;
            max-height: 92vh;
            overflow-y: auto;
            background: var(--card);
            border: 1px solid var(--border);
            border-radius: 20px 20px 0 0;
            padding: 20px;
            transform: translateY(100%);
            transition: transform 0.28s cubic-bezier(0.4, 0, 0.2, 1);
        }
        .review-modal.open .review-modal-sheet { transform: translateY(0); }
        @media (min-width: 640px) {
            .review-modal { align-items: center; padding: 24px; }
            .review-modal-sheet { border-radius: 16px; max-height: 85vh; transform: translateY(24px) scale(0.96); }
            .review-modal.open .review-modal-sheet { transform: translateY(0) scale(1); }
        }
        .review-modal-header {
            display: flex;
            align-items: flex-start;
            justify-content: space-between;
            gap: 12px;
            margin-bottom: 16px;
            padding-bottom: 12px;
            border-bottom: 1px solid var(--border);
        }
        .review-modal-title { font-size: 1rem; font-weight: 600; line-height: 1.3; }
        .review-modal-sub { font-size: 0.78rem; color: var(--text-dim); margin-top: 4px; }
        .review-modal-close {
            background: none;
            border: 1px solid var(--border);
            color: var(--text-dim);
            width: 32px;
            height: 32px;
            border-radius: 8px;
            cursor: pointer;
            font-size: 1rem;
            flex-shrink: 0;
        }
        .review-modal-close:hover { border-color: var(--accent); color: var(--text); }

        .repo-detail { margin-bottom: 16px; }
        .repo-hero {
            width: 100%;
            height: 180px;
            border-radius: 12px;
            overflow: hidden;
            background: linear-gradient(135deg, #3d2e1e, #2a3d28);
            margin-bottom: 12px;
        }
        .repo-hero img { width: 100%; height: 100%; object-fit: cover; }
        .repo-meta-row {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 10px;
            flex-wrap: wrap;
            margin-bottom: 10px;
        }
        .repo-gh-stars { font-size: 0.8rem; font-weight: 600; color: var(--star); }
        .repo-open-link, .repo-google-link {
            font-size: 0.75rem;
            color: var(--green);
            text-decoration: none;
            font-weight: 500;
        }
        .repo-open-link:hover, .repo-google-link:hover { color: var(--accent); }
        .repo-desc {
            font-size: 0.85rem;
            color: var(--text-dim);
            line-height: 1.55;
            margin-bottom: 14px;
        }
        .repo-gallery-section { margin-top: 4px; }
        .repo-gallery-head {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 8px;
            margin-bottom: 8px;
        }
        .repo-gallery-label {
            font-size: 0.72rem;
            font-weight: 600;
            text-transform: uppercase;
            letter-spacing: 0.04em;
            color: var(--text-dim);
        }
        .repo-gallery-grid {
            display: flex;
            gap: 8px;
            overflow-x: auto;
            padding-bottom: 4px;
            scroll-snap-type: x mandatory;
        }
        .repo-gallery-item {
            flex: 0 0 120px;
            height: 80px;
            border-radius: 8px;
            overflow: hidden;
            border: 1px solid var(--border);
            scroll-snap-align: start;
        }
        .repo-gallery-item img { width: 100%; height: 100%; object-fit: cover; }
        .setup-section {
            margin-top: 14px;
            border-radius: 12px;
            border: 1px solid rgba(106, 155, 94, 0.4);
            background: rgba(106, 155, 94, 0.08);
            overflow: hidden;
        }
        .setup-section[open] .setup-summary {
            border-bottom: 1px solid var(--border);
        }
        .setup-summary {
            padding: 12px 14px;
            cursor: pointer;
            list-style: none;
            font-size: 0.78rem;
            font-weight: 700;
            text-transform: uppercase;
            letter-spacing: 0.05em;
            color: var(--green);
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 8px;
        }
        .setup-summary::-webkit-details-marker { display: none; }
        .setup-chevron {
            font-size: 0.7rem;
            opacity: 0.7;
            transition: transform 0.2s;
        }
        .setup-section[open] .setup-chevron { transform: rotate(90deg); }
        .setup-body { padding: 12px 14px 14px; }
        .setup-md {
            font-size: 0.82rem;
            line-height: 1.55;
            color: var(--text-dim);
            max-height: 320px;
            overflow-y: auto;
            margin-bottom: 10px;
        }
        .setup-md h3, .setup-md h4 {
            color: var(--text);
            font-size: 0.9rem;
            margin: 10px 0 6px;
            font-weight: 600;
        }
        .setup-md h3:first-child, .setup-md h4:first-child { margin-top: 0; }
        .setup-md p { margin-bottom: 8px; }
        .setup-md ul {
            margin: 6px 0 10px 18px;
            padding: 0;
        }
        .setup-md li { margin-bottom: 4px; }
        .setup-md a {
            color: var(--green);
            text-decoration: underline;
            text-underline-offset: 2px;
        }
        .setup-md code.setup-inline {
            font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
            font-size: 0.78rem;
            background: rgba(26, 22, 16, 0.55);
            padding: 1px 5px;
            border-radius: 4px;
            color: var(--accent);
        }
        .setup-md pre.setup-code {
            font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
            font-size: 0.72rem;
            line-height: 1.45;
            background: rgba(26, 22, 16, 0.55);
            border: 1px solid var(--border);
            border-radius: 8px;
            padding: 10px;
            overflow-x: auto;
            margin: 8px 0;
            color: var(--text);
        }
        .setup-md strong { color: var(--text); font-weight: 600; }
        .setup-cmd-row {
            display: flex;
            align-items: center;
            gap: 8px;
            flex-wrap: wrap;
            margin-bottom: 8px;
        }
        .setup-cmd {
            font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
            font-size: 0.72rem;
            color: var(--accent);
            background: rgba(26, 22, 16, 0.55);
            padding: 6px 10px;
            border-radius: 8px;
            border: 1px solid var(--border);
            word-break: break-all;
        }
        .setup-copy-btn { font-size: 0.7rem !important; padding: 5px 10px !important; }
        .setup-files-link { font-size: 0.75rem; }
        .review-section-divider {
            display: flex;
            align-items: center;
            gap: 12px;
            margin: 18px 0 14px;
            color: var(--text-dim);
            font-size: 0.72rem;
            font-weight: 600;
            text-transform: uppercase;
            letter-spacing: 0.05em;
        }
        .review-section-divider::before,
        .review-section-divider::after {
            content: '';
            flex: 1;
            height: 1px;
            background: var(--border);
        }
        .my-screenshots-label {
            font-size: 0.72rem;
            font-weight: 600;
            color: var(--text-dim);
            margin-bottom: 8px;
            text-transform: uppercase;
            letter-spacing: 0.04em;
        }
        .review-row {
            display: flex;
            align-items: center;
            gap: 12px;
            flex-wrap: wrap;
            margin-bottom: 14px;
        }
        .review-row:last-child { margin-bottom: 0; }
        .review-toggle {
            display: inline-flex;
            align-items: center;
            gap: 8px;
            font-size: 0.85rem;
            color: var(--text);
            cursor: pointer;
            user-select: none;
        }
        .review-toggle input { width: 18px; height: 18px; accent-color: var(--green); cursor: pointer; }
        .my-rating-label { font-size: 0.8rem; color: var(--text-dim); }
        .star-picker { display: inline-flex; gap: 4px; }
        .star-btn {
            background: none;
            border: none;
            font-size: 1.5rem;
            color: var(--border);
            cursor: pointer;
            padding: 0 2px;
            line-height: 1;
            transition: color 0.15s, transform 0.15s;
        }
        .star-btn:hover { transform: scale(1.12); color: var(--star); }
        .star-btn.active { color: var(--star); }
        .star-btn.hover-preview { color: rgba(232, 168, 48, 0.55); }
        .review-time { font-size: 0.75rem; color: var(--text-dim); width: 100%; }
        .review-images { display: flex; gap: 8px; flex-wrap: wrap; align-items: center; }
        .review-image-thumb {
            position: relative;
            width: 72px;
            height: 72px;
            border-radius: 8px;
            overflow: hidden;
            border: 1px solid var(--border);
        }
        .review-image-thumb img { width: 100%; height: 100%; object-fit: cover; }
        .review-image-remove {
            position: absolute;
            top: 3px; right: 3px;
            width: 20px; height: 20px;
            border: none;
            border-radius: 50%;
            background: rgba(26, 22, 16, 0.9);
            color: #f2ebe0;
            font-size: 0.7rem;
            cursor: pointer;
        }
        .add-image-btn {
            display: inline-flex;
            align-items: center;
            gap: 6px;
            padding: 10px 14px;
            border-radius: 10px;
            border: 1px dashed var(--border);
            font-size: 0.8rem;
            color: var(--text-dim);
            cursor: pointer;
        }
        .add-image-btn:hover { border-color: var(--accent); color: var(--accent); }
        .add-image-btn input { display: none; }
        .save-hint {
            font-size: 0.7rem;
            color: var(--green);
            opacity: 0;
            transition: opacity 0.3s;
        }
        .save-hint.show { opacity: 1; }

        /* List view — compact rows */
        .list-view {
            display: flex;
            flex-direction: column;
            gap: 4px;
        }
        .list-view .card {
            display: flex;
            align-items: center;
            gap: 10px;
            padding: 10px 12px;
            border-radius: 10px;
            cursor: default;
            overflow: visible;
        }
        .list-view .card:hover {
            transform: none;
            background: var(--card-hover);
            box-shadow: none;
        }
        .list-view .card-preview,
        .list-view .card-meta,
        .list-view .card-body .card-header,
        .list-view .card-url { display: none; }
        .list-view .list-favicon {
            width: 32px;
            height: 32px;
            border-radius: 8px;
            background: var(--bg);
            display: flex;
            align-items: center;
            justify-content: center;
            flex-shrink: 0;
        }
        .list-view .list-favicon img { width: 18px; height: 18px; object-fit: contain; }
        .list-view .card-body {
            flex: 1;
            min-width: 0;
            padding: 0;
            cursor: pointer;
        }
        .list-view .list-title {
            font-size: 0.9rem;
            font-weight: 600;
            line-height: 1.25;
            white-space: nowrap;
            overflow: hidden;
            text-overflow: ellipsis;
        }
        .list-view .card-description {
            font-size: 0.75rem;
            color: var(--text-dim);
            -webkit-line-clamp: 1;
            min-height: auto;
            margin: 2px 0 0;
            line-height: 1.35;
        }
        .list-view .list-gh-stars {
            flex-shrink: 0;
            font-size: 0.72rem;
            font-weight: 600;
            color: var(--star);
            min-width: 36px;
            text-align: right;
        }
        .list-view .list-actions {
            display: flex;
            gap: 6px;
            flex-shrink: 0;
        }
        .list-view .card-btn { padding: 5px 10px; font-size: 0.7rem; }
        .list-view .card-btn-review {
            background: transparent;
            color: var(--text-dim);
            border: 1px solid var(--border);
        }
        .list-view .card-btn-review:hover { border-color: var(--green); color: var(--green); }

        /* Focus — reviewed repos only */
        .focus-section {
            margin-bottom: 32px;
            padding: 20px 22px;
            border: 1px solid rgba(106, 155, 94, 0.45);
            border-radius: 14px;
            background: linear-gradient(135deg, rgba(106, 155, 94, 0.12) 0%, rgba(42, 35, 24, 0.6) 100%);
        }
        .focus-header {
            display: flex;
            align-items: baseline;
            justify-content: space-between;
            gap: 12px;
            margin-bottom: 14px;
            flex-wrap: wrap;
        }
        .focus-title {
            font-size: 1.05rem;
            font-weight: 650;
            color: var(--green);
            letter-spacing: -0.01em;
        }
        .focus-subtitle {
            font-size: 0.82rem;
            color: var(--text-dim);
        }
        .focus-list {
            display: flex;
            flex-direction: column;
            gap: 8px;
        }
        .focus-card {
            display: flex;
            align-items: center;
            gap: 12px;
            padding: 10px 12px;
            background: var(--card);
            border: 1px solid var(--border);
            border-radius: 10px;
            cursor: pointer;
            transition: border-color 0.15s, background 0.15s;
        }
        .focus-card:hover {
            border-color: var(--green);
            background: var(--card-hover);
        }
        .focus-rank {
            font-size: 0.75rem;
            color: var(--text-dim);
            min-width: 1.4rem;
            text-align: right;
        }
        .focus-rating {
            font-size: 0.85rem;
            color: var(--star);
            font-weight: 600;
            min-width: 2.2rem;
        }
        .focus-name {
            font-weight: 600;
            font-size: 0.92rem;
            flex: 1;
            min-width: 0;
            white-space: nowrap;
            overflow: hidden;
            text-overflow: ellipsis;
        }
        .focus-desc {
            font-size: 0.78rem;
            color: var(--text-dim);
            flex: 2;
            min-width: 0;
            white-space: nowrap;
            overflow: hidden;
            text-overflow: ellipsis;
            display: none;
        }
        .focus-meta {
            display: flex;
            align-items: center;
            gap: 8px;
            flex-shrink: 0;
        }
        .focus-empty {
            font-size: 0.88rem;
            color: var(--text-dim);
            padding: 8px 0 2px;
        }
        .focus-empty code {
            font-size: 0.82rem;
            background: rgba(0,0,0,0.25);
            padding: 2px 6px;
            border-radius: 4px;
        }
        .section-divider {
            display: flex;
            align-items: center;
            gap: 12px;
            margin: 8px 0 24px;
            color: var(--text-dim);
            font-size: 0.78rem;
            text-transform: uppercase;
            letter-spacing: 0.06em;
        }
        .section-divider::before,
        .section-divider::after {
            content: '';
            flex: 1;
            height: 1px;
            background: var(--border);
        }
        @media (min-width: 900px) {
            .focus-desc { display: block; }
        }

        /* Grid view keeps preview cards */
        .grid:not(.list-view) .list-favicon,
        .grid:not(.list-view) .list-gh-stars,
        .grid:not(.list-view) .list-actions,
        .grid:not(.list-view) .list-title { display: none; }
        .grid:not(.list-view) .review-pill-grid {
            position: absolute;
            top: 10px;
            left: 10px;
            z-index: 2;
        }

        .loading, .empty, .error {
            text-align: center;
            padding: 80px 20px;
            color: var(--text-dim);
        }
        .loading-icon, .empty-icon { font-size: 3rem; margin-bottom: 16px; opacity: 0.4; }
        @keyframes fadeIn { from { opacity: 0; transform: translateY(12px); } to { opacity: 1; transform: translateY(0); } }
        @keyframes spin { to { transform: rotate(360deg); } }
        .spinner {
            width: 40px; height: 40px;
            border: 3px solid var(--border);
            border-top-color: var(--green);
            border-radius: 50%;
            animation: spin 0.8s linear infinite;
            margin: 0 auto 16px;
        }
        @media (max-width: 768px) {
            h1 { font-size: 2rem; }
            .grid { grid-template-columns: 1fr; }
            .container { padding: 16px; }
            .controls { gap: 8px; }
            .btn, .view-btn {
                padding: 10px 12px;
                min-width: 44px;
                min-height: 44px;
            }
            .btn-label { display: none; }
            .btn-icon { font-size: 1.15rem; }
            .view-toggle { margin-left: auto; width: auto; flex-shrink: 0; }
            .view-btn { flex: 0; }
            .list-view .card { padding: 8px 10px; gap: 8px; }
            .list-view .list-gh-stars { display: none; }
            .list-view .card-btn-open { display: none; }
        }
        @media (max-width: 420px) {
            .list-view .card-btn-review { padding: 5px 8px; }
            .review-pill { min-width: 36px; padding: 4px 7px; }
        }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <h1>Agents Setup</h1>
            <p class="subtitle">Curated agent tools &amp; repos — focus on what you reviewed</p>
            <p class="last-built">Data loaded: <span id="buildTime">—</span></p>
            <div class="controls">
                <button class="btn btn-primary" onclick="reloadData()" aria-label="Reload"><span class="btn-icon">🔄</span><span class="btn-label">Reload</span></button>
                <button class="btn btn-secondary" onclick="exportJSON()" aria-label="Export JSON"><span class="btn-icon">📤</span><span class="btn-label">Export JSON</span></button>
                <button class="btn btn-secondary" onclick="exportReviews()" aria-label="Save Reviews"><span class="btn-icon">💾</span><span class="btn-label">Save Reviews</span></button>
                <button class="btn btn-secondary" onclick="document.getElementById('importReviewsInput').click()" aria-label="Import Reviews"><span class="btn-icon">📥</span><span class="btn-label">Import Reviews</span></button>
                <input type="file" id="importReviewsInput" accept="application/json,.json" style="display:none" onchange="importReviews(this)">
                <button class="btn btn-secondary" onclick="copyAll()" aria-label="Copy All URLs"><span class="btn-icon">📋</span><span class="btn-label">Copy All URLs</span></button>
                <div class="view-toggle">
                    <button class="view-btn" id="gridViewBtn" onclick="setView('grid')" aria-label="Grid view"><span class="btn-icon">⊞</span><span class="btn-label">Grid</span></button>
                    <button class="view-btn active" id="listViewBtn" onclick="setView('list')" aria-label="List view"><span class="btn-icon">☰</span><span class="btn-label">List</span></button>
                </div>
            </div>
            <div class="stats">
                <div class="stat"><span class="stat-value" id="totalCount">0</span><span>bookmarks</span></div>
                <div class="stat"><span class="stat-value" id="starTotal">0</span><span>total stars</span></div>
                <div class="stat"><span class="stat-value" id="githubCount">0</span><span>GitHub repos</span></div>
                <div class="stat stat-clickable" onclick="document.getElementById('focusSection')?.scrollIntoView({behavior:'smooth'})" title="Jump to reviewed focus list"><span class="stat-value" id="reviewedCount">0</span><span>reviewed by me</span></div>
                <div class="stat"><span class="stat-value" id="setupCount">0</span><span>with setup</span></div>
            </div>
            <p class="save-hint" id="saveHint">✓ Review saved locally</p>
        </header>
        <div class="search-box">
            <span class="search-icon">🔍</span>
            <input type="text" class="search-input" id="searchInput" placeholder="Search bookmarks..." oninput="filterCards()">
        </div>
        <section id="focusSection" class="focus-section" style="display:none;">
            <div class="focus-header">
                <div class="focus-title">Focus — reviewed by me</div>
                <div class="focus-subtitle" id="focusSubtitle"></div>
            </div>
            <div id="focusList" class="focus-list"></div>
            <p id="focusEmpty" class="focus-empty" style="display:none;">
                No reviewed repos yet. Open any bookmark → Review → mark reviewed and rate.
                Or edit <code>setup/&lt;name&gt;/review.json</code> then run <code>./webloc.sh build</code>.
            </p>
        </section>
        <div id="allSectionDivider" class="section-divider" style="display:none;">All bookmarks</div>
        <div id="loading" class="loading">
            <div class="spinner"></div>
            <p>Loading bookmarks.json…</p>
        </div>
        <div id="error" class="error" style="display:none;">
            <div class="empty-icon">⚠️</div>
            <p>Could not load <code>.data/bookmarks.json</code></p>
            <p style="font-size:0.9rem;margin-top:8px;">Run <code>./webloc.sh build</code>, then open <code>http://localhost/</code> — not <code>file://</code>.</p>
            <p style="font-size:0.9rem;margin-top:6px;">Paths are relative to this repo root (e.g. <code>.data/bookmarks.json</code>, <code>setup/&lt;name&gt;/</code>).</p>
        </div>
        <div id="grid" class="grid" style="display:none;"></div>
        <div id="empty" class="empty" style="display:none;">
            <div class="empty-icon">📂</div>
            <p>No bookmarks found</p>
        </div>
    </div>

    <div id="reviewModal" class="review-modal" aria-hidden="true">
        <div class="review-modal-backdrop" onclick="closeReviewModal()"></div>
        <div class="review-modal-sheet" role="dialog" aria-labelledby="reviewModalTitle">
            <div class="review-modal-header">
                <div>
                    <div class="review-modal-title" id="reviewModalTitle">Review</div>
                    <div class="review-modal-sub" id="reviewModalSub"></div>
                </div>
                <button type="button" class="review-modal-close" onclick="closeReviewModal()" aria-label="Close">✕</button>
            </div>
            <div id="reviewModalBody"></div>
        </div>
    </div>
    <script>
/*__EMBED_START__*/
const EMBEDDED_BOOKMARKS = [];
const EMBEDDED_REVIEWS = {};
/*__EMBED_END__*/
const JSON_URL = './.data/bookmarks.json';
const REVIEWS_URL = './.data/reviews.json';
const REVIEWS_STORAGE_KEY = 'agents-setup-reviews';
let data = [];
let filtered = [];
let reviews = {};
let viewMode = localStorage.getItem('viewMode') || 'list';

function formatStars(n) {
    if (!n) return '';
    if (n >= 1000) return (n / 1000).toFixed(1).replace(/\.0$/, '') + 'k';
    return String(n);
}

function escapeHtml(text) {
    const div = document.createElement('div');
    div.textContent = text || '';
    return div.innerHTML;
}

function getReview(name) {
    return reviews[name] || { reviewed: false, rating: 0, reviewedAt: null, images: [], notes: '' };
}

function isReviewedItem(item) {
    const r = getReview(item.name);
    return r.reviewed === true;
}

function getReviewedItems() {
    return data.filter(isReviewedItem).sort((a, b) => {
        const ra = getReview(a.name);
        const rb = getReview(b.name);
        if ((rb.rating || 0) !== (ra.rating || 0)) return (rb.rating || 0) - (ra.rating || 0);
        return (rb.reviewedAt || '').localeCompare(ra.reviewedAt || '');
    });
}

function createFocusCard(item, rank) {
    const r = getReview(item.name);
    const row = document.createElement('div');
    row.className = 'focus-card';
    row.dataset.name = item.name;
    const ratingLabel = r.rating > 0 ? `${r.rating}★` : '✓';
    const desc = item.description || item.domain || '';
    row.innerHTML = `
        <span class="focus-rank">${rank}</span>
        <span class="focus-rating" title="Your rating">${ratingLabel}</span>
        <span class="focus-name">${escapeHtml(formatDisplayName(item))}</span>
        <span class="focus-desc">${escapeHtml(desc)}</span>
        <div class="focus-meta">
            ${item.hasSetup ? '<span class="setup-pill" title="Setup guide">⚙️</span>' : ''}
            ${item.stars ? `<span class="list-gh-stars" title="GitHub stars">${formatStars(item.stars)}</span>` : ''}
            <a href="${item.url}" target="_blank" rel="noopener" class="card-btn card-btn-open" onclick="event.stopPropagation()">Open</a>
        </div>`;
    row.addEventListener('click', () => openReviewModal(item));
    return row;
}

function renderFocus() {
    const section = document.getElementById('focusSection');
    const list = document.getElementById('focusList');
    const empty = document.getElementById('focusEmpty');
    const divider = document.getElementById('allSectionDivider');
    const subtitle = document.getElementById('focusSubtitle');
    if (!section || !list) return;

    const reviewed = getReviewedItems();
    section.style.display = 'block';

    if (!reviewed.length) {
        list.innerHTML = '';
        empty.style.display = 'block';
        divider.style.display = data.length ? 'flex' : 'none';
        if (subtitle) subtitle.textContent = '0 reviewed';
        return;
    }

    empty.style.display = 'none';
    divider.style.display = 'flex';
    if (subtitle) {
        const rated = reviewed.filter(i => getReview(i.name).rating > 0).length;
        subtitle.textContent = rated
            ? `${reviewed.length} reviewed · ${rated} rated`
            : `${reviewed.length} reviewed`;
    }

    list.innerHTML = '';
    reviewed.forEach((item, i) => list.appendChild(createFocusCard(item, i + 1)));
}

function relPath(path) {
    if (!path || /^https?:\/\//i.test(path) || path.startsWith('data:')) return path;
    return path.startsWith('./') ? path : './' + path.replace(/^\//, '');
}

function mergeReviews(fromFile, fromLocal) {
    const merged = { ...fromFile };
    for (const [key, val] of Object.entries(fromLocal || {})) {
        const existing = merged[key];
        if (!existing || (val.reviewedAt || '') >= (existing.reviewedAt || '')) {
            merged[key] = val;
        }
    }
    return merged;
}

async function loadReviews() {
    let fromFile = {};
    let fromLocal = {};
    try {
        const res = await fetch(REVIEWS_URL + '?t=' + Date.now());
        if (res.ok) fromFile = await res.json();
    } catch (_) {}
    if (!Object.keys(fromFile).length && EMBEDDED_REVIEWS && Object.keys(EMBEDDED_REVIEWS).length) {
        fromFile = EMBEDDED_REVIEWS;
    }
    try {
        fromLocal = JSON.parse(localStorage.getItem(REVIEWS_STORAGE_KEY) || '{}');
    } catch (_) {}
    reviews = mergeReviews(fromFile, fromLocal);
    localStorage.setItem(REVIEWS_STORAGE_KEY, JSON.stringify(reviews));
}

function saveReviews() {
    localStorage.setItem(REVIEWS_STORAGE_KEY, JSON.stringify(reviews));
    const hint = document.getElementById('saveHint');
    if (hint) {
        hint.classList.add('show');
        clearTimeout(saveReviews._timer);
        saveReviews._timer = setTimeout(() => hint.classList.remove('show'), 2000);
    }
    updateStats();
}

function updateReview(name, patch) {
    const current = getReview(name);
    reviews[name] = {
        reviewed: patch.reviewed ?? current.reviewed,
        rating: patch.rating ?? current.rating,
        reviewedAt: patch.reviewedAt !== undefined ? patch.reviewedAt : current.reviewedAt,
        images: patch.images ?? current.images
    };
    saveReviews();
    refreshCard(name);
    renderFocus();
    if (activeReviewItem?.name === name) renderReviewModal(activeReviewItem);
}

function refreshCard(name) {
    const cards = document.querySelectorAll(`.card[data-name="${CSS.escape(name)}"]`);
    const item = data.find(d => d.name === name);
    if (!item || !cards.length) return;
    cards.forEach(card => {
        const idx = parseInt(card.dataset.index, 10);
        card.replaceWith(createCard(item, idx));
    });
}

function formatReviewTime(iso) {
    if (!iso) return '';
    return new Date(iso).toLocaleString();
}

function formatDisplayName(item) {
    return (item.name || '').replace(/[-_]/g, ' ').replace(/\b\w/g, c => c.toUpperCase());
}

function getReviewPillHtml(item, extraClass = '') {
    const r = getReview(item.name);
    const hasRating = r.reviewed && r.rating > 0;
    const label = hasRating ? `${r.rating}★` : 'NA';
    const cls = hasRating ? 'review-pill review-pill-done' : 'review-pill review-pill-na';
    const title = hasRating ? `Your rating: ${r.rating}/5` : 'Not reviewed — tap to review';
    return `<button type="button" class="${cls} ${extraClass}" data-action="review" title="${title}">${label}</button>`;
}

function getSetupPillHtml(item) {
    if (!item.hasSetup) return '';
    return `<span class="setup-pill" title="Setup guide available">⚙️</span>`;
}

function inlineSetupMd(text) {
    let s = escapeHtml(text);
    s = s.replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>');
    s = s.replace(/`([^`]+)`/g, '<code class="setup-inline">$1</code>');
    s = s.replace(/\[([^\]]+)\]\(([^)]+)\)/g, (_, label, url) =>
        `<a href="${escapeHtml(url)}" target="_blank" rel="noopener">${label}</a>`);
    return s;
}

function renderSetupMarkdown(md) {
    if (!md) return '';
    const parts = md.split(/(```[\s\S]*?```)/g);
    return parts.map(part => {
        if (part.startsWith('```')) {
            const code = part.replace(/^```[^\n]*\n?/, '').replace(/```\s*$/, '');
            return `<pre class="setup-code"><code>${escapeHtml(code.trim())}</code></pre>`;
        }
        const lines = part.split('\n');
        let html = '';
        let inList = false;
        const closeList = () => { if (inList) { html += '</ul>'; inList = false; } };
        for (const raw of lines) {
            const line = raw.trimEnd();
            if (!line.trim()) { closeList(); continue; }
            if (/^### (.+)$/.test(line)) {
                closeList();
                html += `<h4>${inlineSetupMd(line.replace(/^### /, ''))}</h4>`;
            } else if (/^## (.+)$/.test(line)) {
                closeList();
                html += `<h3>${inlineSetupMd(line.replace(/^## /, ''))}</h3>`;
            } else if (/^# (.+)$/.test(line)) {
                closeList();
                html += `<h3>${inlineSetupMd(line.replace(/^# /, ''))}</h3>`;
            } else if (/^[-*] (.+)$/.test(line)) {
                if (!inList) { html += '<ul>'; inList = true; }
                html += `<li>${inlineSetupMd(line.replace(/^[-*] /, ''))}</li>`;
            } else {
                closeList();
                html += `<p>${inlineSetupMd(line)}</p>`;
            }
        }
        closeList();
        return html;
    }).join('');
}

function buildSetupDetailHtml(item) {
    if (!item.hasSetup) return '';
    const cmd = item.setupSh ? `./${item.setupSh}` : '';
    const filesLink = item.setupPath
        ? `<a href="./${item.setupPath}setup.md" target="_blank" rel="noopener" class="repo-open-link setup-files-link">Open setup files ↗</a>`
        : '';
    return `
        <details class="setup-section">
            <summary class="setup-summary">
                <span>⚙️ Setup</span>
                <span class="setup-chevron">▸</span>
            </summary>
            <div class="setup-body">
                ${item.setupMd ? `<div class="setup-md">${renderSetupMarkdown(item.setupMd)}</div>` : ''}
                ${cmd ? `
                <div class="setup-cmd-row">
                    <code class="setup-cmd">${escapeHtml(cmd)}</code>
                    <button type="button" class="card-btn setup-copy-btn">Copy cmd</button>
                </div>` : ''}
                ${filesLink}
            </div>
        </details>`;
}

let activeReviewItem = null;

function getRepoImages(item) {
    const imgs = [];
    const seen = new Set();
    const add = (u) => { if (u && !seen.has(u)) { seen.add(u); imgs.push(u); } };
    add(item.image);
    (item.images || []).forEach(add);
    return imgs;
}

function buildRepoDetailHtml(item) {
    const imgs = getRepoImages(item);
    const hero = item.image || imgs[0] || '';
    const gh = item.stars ? `⭐ ${formatStars(item.stars)} on GitHub` : '';
    const googleUrl = item.googleImagesUrl
        || `https://www.google.com/search?tbm=isch&q=${encodeURIComponent(formatDisplayName(item) + ' ' + (item.description || '').slice(0, 50))}`;
    const gallery = imgs.map(src =>
        `<a href="${src}" target="_blank" rel="noopener" class="repo-gallery-item">
            <img src="${src}" alt="" loading="lazy" onerror="this.parentElement.remove()">
        </a>`
    ).join('');

    return `
        <div class="repo-detail">
            ${hero ? `<div class="repo-hero"><img src="${escapeHtml(hero)}" alt="" loading="lazy" onerror="this.parentElement.style.display='none'"></div>` : ''}
            <div class="repo-meta-row">
                ${gh ? `<span class="repo-gh-stars">${gh}</span>` : '<span></span>'}
                <a href="${item.url}" target="_blank" rel="noopener" class="repo-open-link">Open repo ↗</a>
            </div>
            <p class="repo-desc">${escapeHtml(item.description || item.title || item.url)}</p>
            ${imgs.length ? `
            <div class="repo-gallery-section">
                <div class="repo-gallery-head">
                    <span class="repo-gallery-label">Reference images</span>
                    <a href="${googleUrl}" target="_blank" rel="noopener" class="repo-google-link">Google Images ↗</a>
                </div>
                <div class="repo-gallery-grid">${gallery}</div>
            </div>` : `
            <div class="repo-gallery-section">
                <a href="${googleUrl}" target="_blank" rel="noopener" class="repo-google-link">Search Google Images ↗</a>
            </div>`}
            ${buildSetupDetailHtml(item)}
        </div>
        <div class="review-section-divider"><span>My review</span></div>`;
}

function buildReviewModalHtml(item) {
    const r = getReview(item.name);
    const starBtns = [1, 2, 3, 4, 5].map(n =>
        `<button type="button" class="star-btn${r.rating >= n ? ' active' : ''}" data-rating="${n}">★</button>`
    ).join('');
    const imagesHtml = (r.images || []).map((src, i) =>
        `<div class="review-image-thumb">
            <img src="${escapeHtml(relPath(src))}" alt="Screenshot ${i + 1}">
            <button type="button" class="review-image-remove" data-index="${i}">✕</button>
        </div>`
    ).join('');
    const timeHtml = r.reviewedAt
        ? `<div class="review-time">Last updated ${escapeHtml(formatReviewTime(r.reviewedAt))}</div>`
        : '';

    return `
        ${buildRepoDetailHtml(item)}
        <div class="review-row">
            <label class="review-toggle">
                <input type="checkbox" class="review-check" ${r.reviewed ? 'checked' : ''}>
                Mark as reviewed
            </label>
        </div>
        <div class="review-row">
            <span class="my-rating-label">My rating</span>
            <div class="star-picker">${starBtns}</div>
        </div>
        ${timeHtml}
        <div class="my-screenshots-label">My screenshots</div>
        <div class="review-row">
            <div class="review-images">${imagesHtml}</div>
            <label class="add-image-btn">
                📷 Add screenshot
                <input type="file" class="review-image-input" accept="image/*" multiple>
            </label>
        </div>`;
}

function openReviewModal(item) {
    activeReviewItem = item;
    document.getElementById('reviewModalTitle').textContent = formatDisplayName(item);
    document.getElementById('reviewModalSub').textContent = item.domain || item.url;
    renderReviewModal(item);
    const modal = document.getElementById('reviewModal');
    modal.classList.add('open');
    modal.setAttribute('aria-hidden', 'false');
    document.body.style.overflow = 'hidden';
}

function closeReviewModal() {
    activeReviewItem = null;
    const modal = document.getElementById('reviewModal');
    modal.classList.remove('open');
    modal.setAttribute('aria-hidden', 'true');
    document.body.style.overflow = '';
}

function renderReviewModal(item) {
    const body = document.getElementById('reviewModalBody');
    body.innerHTML = buildReviewModalHtml(item);
    bindReviewModal(body, item);
}

async function resizeImage(file, maxWidth = 900) {
    return new Promise((resolve, reject) => {
        const reader = new FileReader();
        reader.onerror = reject;
        reader.onload = (e) => {
            const img = new Image();
            img.onerror = reject;
            img.onload = () => {
                const scale = Math.min(1, maxWidth / img.width);
                const canvas = document.createElement('canvas');
                canvas.width = Math.round(img.width * scale);
                canvas.height = Math.round(img.height * scale);
                canvas.getContext('2d').drawImage(img, 0, 0, canvas.width, canvas.height);
                resolve(canvas.toDataURL('image/jpeg', 0.82));
            };
            img.src = e.target.result;
        };
        reader.readAsDataURL(file);
    });
}

function bindReviewModal(container, item) {
    const checkbox = container.querySelector('.review-check');
    checkbox?.addEventListener('change', () => {
        updateReview(item.name, {
            reviewed: checkbox.checked,
            reviewedAt: new Date().toISOString()
        });
    });

    const starPicker = container.querySelector('.star-picker');
    starPicker?.querySelectorAll('.star-btn').forEach(btn => {
        btn.addEventListener('mouseenter', () => {
            const hover = parseInt(btn.dataset.rating, 10);
            starPicker.querySelectorAll('.star-btn').forEach((b, i) => {
                b.classList.toggle('hover-preview', i < hover && !b.classList.contains('active'));
            });
        });
        btn.addEventListener('mouseleave', () => {
            starPicker.querySelectorAll('.star-btn').forEach(b => b.classList.remove('hover-preview'));
        });
        btn.addEventListener('click', () => {
            updateReview(item.name, {
                reviewed: true,
                rating: parseInt(btn.dataset.rating, 10),
                reviewedAt: new Date().toISOString()
            });
        });
    });

    container.querySelectorAll('.review-image-remove').forEach(btn => {
        btn.addEventListener('click', () => {
            const images = [...getReview(item.name).images];
            images.splice(parseInt(btn.dataset.index, 10), 1);
            updateReview(item.name, { images, reviewedAt: new Date().toISOString() });
        });
    });

    container.querySelector('.review-image-input')?.addEventListener('change', async (e) => {
        const files = [...(e.target.files || [])];
        e.target.value = '';
        if (!files.length) return;
        const images = [...getReview(item.name).images];
        for (const file of files.slice(0, 5 - images.length)) {
            try { images.push(await resizeImage(file)); } catch (_) {}
        }
        updateReview(item.name, { images, reviewed: true, reviewedAt: new Date().toISOString() });
    });

    const cmd = item.setupSh ? `./${item.setupSh}` : '';
    container.querySelector('.setup-copy-btn')?.addEventListener('click', async (e) => {
        e.stopPropagation();
        if (!cmd) return;
        await navigator.clipboard.writeText(cmd);
        const btn = container.querySelector('.setup-copy-btn');
        if (btn) { btn.textContent = 'Copied!'; setTimeout(() => btn.textContent = 'Copy cmd', 1500); }
    });

    container.querySelector('.setup-section')?.addEventListener('click', (e) => {
        if (e.target.closest('a, button')) e.stopPropagation();
    });
}

function bindCardReviewActions(card, item) {
    const openDetail = (e) => {
        if (!e.target.closest('a, button')) openReviewModal(item);
    };
    card.querySelectorAll('[data-action="review"]').forEach(el => {
        el.addEventListener('click', (e) => {
            e.stopPropagation();
            openReviewModal(item);
        });
    });
    card.querySelector('.card-btn-review')?.addEventListener('click', (e) => {
        e.stopPropagation();
        openReviewModal(item);
    });
    card.querySelector('.card-body')?.addEventListener('click', openDetail);
    card.querySelector('.card-preview')?.addEventListener('click', openDetail);
}

function createCard(item, index) {
    const div = document.createElement('div');
    const r = getReview(item.name);
    const isReviewed = r.reviewed && r.rating > 0;
    div.className = 'card' + (isReviewed ? ' card-reviewed' : '');
    div.dataset.name = item.name;
    div.dataset.index = index;
    div.style.animation = `fadeIn 0.35s ease both`;
    div.style.animationDelay = `${Math.min(index * 0.03, 0.5)}s`;
    div.dataset.search = `${item.name} ${item.title || ''} ${item.domain || ''} ${item.description || ''}`.toLowerCase();

    const displayName = formatDisplayName(item);
    const domain = item.domain || (() => { try { return new URL(item.url).hostname.replace(/^www\./, ''); } catch { return ''; } })();
    const favicon = item.favicon || `https://www.google.com/s2/favicons?domain=${domain}&sz=64`;
    const url = item.url || '';
    const shortUrl = url.length > 45 ? url.substring(0, 45) + '…' : url;
    const ghStars = item.stars || 0;
    const ghLabel = ghStars ? formatStars(ghStars) : '—';
    const preview = item.image
        ? `<img src="${escapeHtml(item.image)}" alt="" loading="lazy" onerror="this.parentElement.innerHTML='<div class=\\'card-preview-fallback\\'>🔗</div>'">`
        : `<div class="card-preview-fallback">🔗</div>`;
    const pill = getReviewPillHtml(item, viewMode === 'grid' ? 'review-pill-grid' : '');
    const setupPill = getSetupPillHtml(item);

    if (viewMode === 'list') {
        div.innerHTML = `
            <div class="list-favicon"><img src="${favicon}" alt="" onerror="this.style.opacity='0.3'"></div>
            <div class="card-body">
                <div class="list-title">${escapeHtml(displayName)}</div>
                <div class="card-description">${escapeHtml(item.description || domain)}</div>
            </div>
            <div class="list-gh-stars" title="GitHub stars">${ghLabel}</div>
            ${setupPill}
            ${pill}
            <div class="list-actions">
                <a href="${url}" target="_blank" rel="noopener" class="card-btn card-btn-open">Open</a>
                <button type="button" class="card-btn card-btn-review">Review</button>
            </div>
            <div class="card-preview" hidden></div>
            <div class="card-meta" hidden></div>`;
    } else {
        div.innerHTML = `
            ${pill}
            <div class="card-preview">${preview}${ghStars ? `<div class="stars-badge">⭐ ${ghLabel}</div>` : ''}</div>
            <div class="card-body">
                <div class="card-header">
                    <div class="favicon"><img src="${favicon}" alt="" onerror="this.style.opacity='0.3'"></div>
                    <div class="card-info">
                        <div class="card-title">${escapeHtml(displayName)}</div>
                        <div class="card-domain">${escapeHtml(domain)}</div>
                    </div>
                </div>
                <div class="card-description">${escapeHtml(item.description || '')}</div>
                <div class="card-meta">
                    <div class="card-url" title="${escapeHtml(url)}">${escapeHtml(shortUrl)}</div>
                    <div class="card-actions">
                        <a href="${url}" target="_blank" rel="noopener" class="card-btn card-btn-open">Open</a>
                        <button type="button" class="card-btn card-btn-review">Review</button>
                    </div>
                </div>
            </div>`;
    }

    div.querySelector('.card-btn-copy')?.addEventListener('click', (e) => {
        e.stopPropagation();
        copyUrl(item.url, e.target);
    });

    bindCardReviewActions(div, item);
    return div;
}

function render() {
    const grid = document.getElementById('grid');
    const empty = document.getElementById('empty');

    grid.className = viewMode === 'list' ? 'grid list-view' : 'grid';

    if (!filtered.length) {
        grid.innerHTML = '';
        grid.style.display = 'none';
        empty.style.display = 'block';
        return;
    }
    empty.style.display = 'none';
    grid.style.display = viewMode === 'list' ? 'flex' : 'grid';
    grid.innerHTML = '';
    filtered.forEach((item, i) => grid.appendChild(createCard(item, i)));
    renderFocus();
}

function setView(mode) {
    viewMode = mode;
    localStorage.setItem('viewMode', mode);
    document.getElementById('gridViewBtn').classList.toggle('active', mode === 'grid');
    document.getElementById('listViewBtn').classList.toggle('active', mode === 'list');
    render();
}

function filterCards() {
    const query = document.getElementById('searchInput').value.toLowerCase();
    filtered = query
        ? data.filter(item =>
            (item.name + (item.title || '') + (item.domain || '') + (item.description || '')).toLowerCase().includes(query)
          )
        : [...data];
    render();
}

function updateStats() {
    document.getElementById('totalCount').textContent = data.length;
    document.getElementById('starTotal').textContent = formatStars(data.reduce((s, d) => s + (d.stars || 0), 0)) || '0';
    document.getElementById('githubCount').textContent = data.filter(d => (d.stars || 0) > 0).length;
    document.getElementById('reviewedCount').textContent = getReviewedItems().length;
    document.getElementById('setupCount').textContent = data.filter(d => d.hasSetup).length;
    const latest = data.reduce((max, d) => d.cached > max ? d.cached : max, '');
    document.getElementById('buildTime').textContent = latest ? new Date(latest).toLocaleString() : new Date().toLocaleString();
}

async function loadData() {
    document.getElementById('loading').style.display = 'block';
    document.getElementById('error').style.display = 'none';
    document.getElementById('grid').style.display = 'none';

    try {
        await loadReviews();
        let loaded = false;
        try {
            const res = await fetch(JSON_URL + '?t=' + Date.now());
            if (res.ok) {
                data = await res.json();
                loaded = true;
            }
        } catch (_) {}
        if (!loaded && EMBEDDED_BOOKMARKS && EMBEDDED_BOOKMARKS.length) {
            data = EMBEDDED_BOOKMARKS;
            loaded = true;
        }
        if (!loaded) throw new Error('Could not load bookmarks');
        data = (Array.isArray(data) ? data : []).filter(item => item && item.name && item.url);
        filtered = [...data];
        document.getElementById('loading').style.display = 'none';
        updateStats();
        setView(viewMode);
    } catch (err) {
        document.getElementById('loading').style.display = 'none';
        document.getElementById('error').style.display = 'block';
        console.error('Failed to load bookmarks:', err);
    }
}

function reloadData() { loadData(); }

async function copyUrl(url, btn) {
    await navigator.clipboard.writeText(url);
    const original = btn.textContent;
    btn.textContent = 'Copied!';
    setTimeout(() => btn.textContent = original, 1500);
}

function exportJSON() {
    if (!data.length) return;
    const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'bookmarks.json';
    a.click();
    URL.revokeObjectURL(url);
}

function exportReviews() {
    const blob = new Blob([JSON.stringify(reviews, null, 2)], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'reviews.json';
    a.click();
    URL.revokeObjectURL(url);
    alert('Saved reviews.json — copy to .data/reviews.json to persist across browsers.');
}

function importReviews(input) {
    const file = input.files?.[0];
    input.value = '';
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
        try {
            const imported = JSON.parse(reader.result);
            reviews = mergeReviews(reviews, imported);
            saveReviews();
            render();
            renderFocus();
            alert('Reviews imported successfully.');
        } catch (_) {
            alert('Invalid reviews JSON file.');
        }
    };
    reader.readAsText(file);
}

async function copyAll() {
    if (!data.length) return;
    await navigator.clipboard.writeText(data.map(d => d.url).join('\n'));
    alert(`Copied ${data.length} URLs to clipboard`);
}

loadData();
document.addEventListener('keydown', (e) => { if (e.key === 'Escape') closeReviewModal(); });
    </script>
</body>
</html>
HTMLHEAD

python3 - "$OUTPUT_FILE" "$JSON_FILE" "$REVIEWS_FILE" <<'PY'
import json, re, sys
from pathlib import Path

out = Path(sys.argv[1])
bmk = Path(sys.argv[2])
rev = Path(sys.argv[3])
html = out.read_text()
bookmarks = json.loads(bmk.read_text())
try:
    reviews = json.loads(rev.read_text())
except FileNotFoundError:
    reviews = {}
block = (
    f"const EMBEDDED_BOOKMARKS = {json.dumps(bookmarks, ensure_ascii=False)};\n"
    f"const EMBEDDED_REVIEWS = {json.dumps(reviews, ensure_ascii=False)};"
)
# Use lambda so re.sub does not treat \\n in JSON as newlines in the replacement
html = re.sub(
    r"/\*__EMBED_START__\*/.*?/\*__EMBED_END__\*/",
    lambda _m: block,
    html,
    count=1,
    flags=re.S,
)
out.write_text(html)
PY

rm -f "$data_file"

echo ""
echo "✅ Built $OUTPUT_FILE ($bookmark_count bookmarks)"
echo "   JSON:  $JSON_FILE (sorted by GitHub stars)"
echo "   Cache: $CACHE_DIR"
echo ""
echo "🌐 View: $SERVE_URL"
[[ "$DO_OPEN" == true ]] && open "$SERVE_URL" 2>/dev/null || true
