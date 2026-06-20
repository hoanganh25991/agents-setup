#!/bin/bash

# Webloc Visualizer Builder
# Crawls URLs from .webloc files, caches content, builds .data/bookmarks.json + index.html

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CACHE_DIR="$SCRIPT_DIR/.data"
JSON_FILE="$CACHE_DIR/bookmarks.json"
OUTPUT_FILE="$SCRIPT_DIR/index.html"
SERVE_URL="http://localhost/agents-setup/index.html"

echo "🔗 Webloc Visualizer Builder"
echo "============================"

mkdir -p "$CACHE_DIR"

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

echo "📁 Scanning for .webloc files..."
webloc_files=($(find "$SCRIPT_DIR" -maxdepth 1 -name "*.webloc" -type f | sort))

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
                    cached=$(echo "$cached" | jq --arg image "$image" '.image = $image')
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

        jq -n \
            --arg name "$filename" \
            --arg title "$title" \
            --arg url "$url" \
            --arg domain "$domain" \
            --arg description "$description" \
            --arg favicon "$favicon" \
            --arg image "$image" \
            --argjson stars "$stars" \
            --arg cached "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
            '{name:$name,title:$title,url:$url,domain:$domain,description:$description,favicon:$favicon,image:$image,stars:$stars,cached:$cached}' \
            > "$cache_file"

        cached=$(cat "$cache_file")
        echo "     ↳ Title: ${title:0:50}"
        [[ -n "$gh_owner" ]] && echo "     ↳ Stars: $stars"
    fi
done

echo ""
echo "🔧 Repairing zero-star GitHub entries..."
repaired=0
for cache_file in "$CACHE_DIR"/*.json; do
    [[ "$(basename "$cache_file")" == "bookmarks.json" ]] && continue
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

# Rebuild aggregate from individual caches (sorted later)
data_file=$(mktemp)
echo "[" > "$data_file"
first=true
for cache_file in $(find "$CACHE_DIR" -maxdepth 1 -name "*.json" ! -name "bookmarks.json" | sort); do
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
            gap: 8px;
        }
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
        .card-body { padding: 20px; }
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

        .card-reviewed { border-color: var(--green) !important; }
        .card-reviewed .review-badge {
            display: inline-flex;
        }
        .review-badge {
            display: none;
            align-items: center;
            gap: 4px;
            font-size: 0.7rem;
            font-weight: 600;
            color: var(--green);
            background: rgba(106, 155, 94, 0.15);
            border: 1px solid rgba(106, 155, 94, 0.35);
            padding: 2px 8px;
            border-radius: 999px;
            margin-left: 8px;
            vertical-align: middle;
        }
        .review-panel {
            border-top: 1px solid var(--border);
            padding: 12px 16px;
            background: rgba(26, 22, 16, 0.45);
            cursor: default;
        }
        .review-panel:hover { background: rgba(26, 22, 16, 0.55); }
        .review-row {
            display: flex;
            align-items: center;
            gap: 12px;
            flex-wrap: wrap;
            margin-bottom: 8px;
        }
        .review-row:last-child { margin-bottom: 0; }
        .review-toggle {
            display: inline-flex;
            align-items: center;
            gap: 8px;
            font-size: 0.8rem;
            color: var(--text);
            cursor: pointer;
            user-select: none;
        }
        .review-toggle input {
            width: 16px;
            height: 16px;
            accent-color: var(--green);
            cursor: pointer;
        }
        .my-rating-label {
            font-size: 0.75rem;
            color: var(--text-dim);
            margin-right: 4px;
        }
        .star-picker {
            display: inline-flex;
            gap: 2px;
        }
        .star-btn {
            background: none;
            border: none;
            font-size: 1.1rem;
            color: var(--border);
            cursor: pointer;
            padding: 0 2px;
            line-height: 1;
            transition: color 0.15s, transform 0.15s;
        }
        .star-btn:hover { transform: scale(1.15); color: var(--star); }
        .star-btn.active { color: var(--star); }
        .star-btn.hover-preview { color: rgba(232, 168, 48, 0.55); }
        .review-time {
            font-size: 0.72rem;
            color: var(--text-dim);
            font-style: italic;
        }
        .review-images {
            display: flex;
            gap: 8px;
            flex-wrap: wrap;
            align-items: center;
        }
        .review-image-thumb {
            position: relative;
            width: 64px;
            height: 64px;
            border-radius: 8px;
            overflow: hidden;
            border: 1px solid var(--border);
        }
        .review-image-thumb img {
            width: 100%;
            height: 100%;
            object-fit: cover;
        }
        .review-image-remove {
            position: absolute;
            top: 2px;
            right: 2px;
            width: 18px;
            height: 18px;
            border: none;
            border-radius: 50%;
            background: rgba(26, 22, 16, 0.85);
            color: #f2ebe0;
            font-size: 0.65rem;
            cursor: pointer;
            line-height: 1;
            display: flex;
            align-items: center;
            justify-content: center;
        }
        .add-image-btn {
            display: inline-flex;
            align-items: center;
            gap: 4px;
            padding: 6px 12px;
            border-radius: 8px;
            border: 1px dashed var(--border);
            font-size: 0.72rem;
            color: var(--text-dim);
            cursor: pointer;
            transition: all 0.2s;
        }
        .add-image-btn:hover {
            border-color: var(--accent);
            color: var(--accent);
        }
        .add-image-btn input { display: none; }
        .save-hint {
            font-size: 0.7rem;
            color: var(--green);
            opacity: 0;
            transition: opacity 0.3s;
        }
        .save-hint.show { opacity: 1; }

        /* List view */
        .list-view {
            display: flex;
            flex-direction: column;
            gap: 10px;
        }
        .list-view .card {
            display: grid;
            grid-template-columns: 140px 1fr auto;
            grid-template-rows: auto auto;
            align-items: center;
            border-radius: 12px;
        }
        .list-view .card:hover { transform: none; }
        .list-view .card-preview { height: 80px; }
        .list-view .review-panel { grid-column: 1 / -1; }
        .list-view .card-body {
            padding: 12px 16px;
            display: flex;
            flex-direction: column;
            gap: 4px;
        }
        .list-view .card-header { margin-bottom: 0; }
        .list-view .card-description {
            -webkit-line-clamp: 1;
            min-height: auto;
            margin-bottom: 0;
        }
        .list-view .card-meta {
            flex-direction: column;
            align-items: flex-end;
            padding: 12px 16px;
            gap: 8px;
        }
        .list-view .stars-inline {
            color: var(--star);
            font-size: 0.85rem;
            font-weight: 600;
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
            .container { padding: 20px; }
            .view-toggle { margin-left: 0; width: 100%; }
            .view-btn { flex: 1; }
            .list-view .card { grid-template-columns: 1fr; }
            .list-view .card-preview { height: 120px; }
        }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <h1>Agents Setup</h1>
            <p class="subtitle">Curated agent tools &amp; repos — sorted by GitHub stars</p>
            <p class="last-built">Data loaded: <span id="buildTime">—</span></p>
            <div class="controls">
                <button class="btn btn-primary" onclick="reloadData()">🔄 Reload</button>
                <button class="btn btn-secondary" onclick="exportJSON()">📤 Export JSON</button>
                <button class="btn btn-secondary" onclick="exportReviews()">💾 Save Reviews</button>
                <button class="btn btn-secondary" onclick="document.getElementById('importReviewsInput').click()">📥 Import Reviews</button>
                <input type="file" id="importReviewsInput" accept="application/json,.json" style="display:none" onchange="importReviews(this)">
                <button class="btn btn-secondary" onclick="copyAll()">📋 Copy All URLs</button>
                <div class="view-toggle">
                    <button class="view-btn" id="gridViewBtn" onclick="setView('grid')">⊞ Grid</button>
                    <button class="view-btn active" id="listViewBtn" onclick="setView('list')">☰ List</button>
                </div>
            </div>
            <div class="stats">
                <div class="stat"><span class="stat-value" id="totalCount">0</span><span>bookmarks</span></div>
                <div class="stat"><span class="stat-value" id="starTotal">0</span><span>total stars</span></div>
                <div class="stat"><span class="stat-value" id="githubCount">0</span><span>GitHub repos</span></div>
                <div class="stat"><span class="stat-value" id="reviewedCount">0</span><span>reviewed by me</span></div>
            </div>
            <p class="save-hint" id="saveHint">✓ Review saved locally</p>
        </header>
        <div class="search-box">
            <span class="search-icon">🔍</span>
            <input type="text" class="search-input" id="searchInput" placeholder="Search bookmarks..." oninput="filterCards()">
        </div>
        <div id="loading" class="loading">
            <div class="spinner"></div>
            <p>Loading bookmarks.json…</p>
        </div>
        <div id="error" class="error" style="display:none;">
            <div class="empty-icon">⚠️</div>
            <p>Could not load <code>.data/bookmarks.json</code></p>
            <p style="font-size:0.9rem;margin-top:8px;">Run <code>./build.sh</code> first, then open via <code>http://localhost/agents-setup/</code></p>
        </div>
        <div id="grid" class="grid" style="display:none;"></div>
        <div id="empty" class="empty" style="display:none;">
            <div class="empty-icon">📂</div>
            <p>No bookmarks found</p>
        </div>
    </div>
    <script>
const JSON_URL = '.data/bookmarks.json';
let data = [];
let filtered = [];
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

function createCard(item, index) {
    const div = document.createElement('div');
    div.className = 'card';
    div.style.animation = `fadeIn 0.35s ease both`;
    div.style.animationDelay = `${Math.min(index * 0.03, 0.5)}s`;
    div.dataset.search = `${item.name} ${item.title || ''} ${item.domain || ''} ${item.description || ''}`.toLowerCase();

    const title = item.title || item.name;
    const domain = item.domain || (() => { try { return new URL(item.url).hostname.replace(/^www\./, ''); } catch { return ''; } })();
    const favicon = item.favicon || `https://www.google.com/s2/favicons?domain=${domain}&sz=64`;
    const shortUrl = item.url.length > 45 ? item.url.substring(0, 45) + '…' : item.url;
    const stars = item.stars || 0;
    const starsLabel = stars ? `⭐ ${formatStars(stars)}` : '';
    const preview = item.image
        ? `<img src="${escapeHtml(item.image)}" alt="" loading="lazy" onerror="this.parentElement.innerHTML='<div class=\\'card-preview-fallback\\'>🔗</div>'">`
        : `<div class="card-preview-fallback">🔗</div>`;

    if (viewMode === 'list') {
        div.innerHTML = `
            <div class="card-preview">${preview}${stars ? `<div class="stars-badge">${starsLabel}</div>` : ''}</div>
            <div class="card-body">
                <div class="card-header">
                    <div class="favicon"><img src="${favicon}" alt="" onerror="this.style.opacity='0.3'"></div>
                    <div class="card-info">
                        <div class="card-title">${escapeHtml(title)}</div>
                        <div class="card-domain">${escapeHtml(domain)}</div>
                    </div>
                </div>
                <div class="card-description">${escapeHtml(item.description || '')}</div>
            </div>
            <div class="card-meta">
                ${stars ? `<div class="stars-inline">${starsLabel}</div>` : ''}
                <div class="card-actions">
                    <a href="${item.url}" target="_blank" rel="noopener" class="card-btn card-btn-open" onclick="event.stopPropagation()">Open</a>
                    <button class="card-btn card-btn-copy" onclick="event.stopPropagation(); copyUrl('${item.url.replace(/'/g, "\\'")}', this)">Copy</button>
                </div>
            </div>`;
    } else {
        div.innerHTML = `
            <div class="card-preview">${preview}${stars ? `<div class="stars-badge">${starsLabel}</div>` : ''}</div>
            <div class="card-body">
                <div class="card-header">
                    <div class="favicon"><img src="${favicon}" alt="" onerror="this.style.opacity='0.3'"></div>
                    <div class="card-info">
                        <div class="card-title">${escapeHtml(title)}</div>
                        <div class="card-domain">${escapeHtml(domain)}</div>
                    </div>
                </div>
                <div class="card-description">${escapeHtml(item.description || '')}</div>
                <div class="card-meta">
                    <div class="card-url" title="${escapeHtml(item.url)}">${escapeHtml(shortUrl)}</div>
                    <div class="card-actions">
                        <a href="${item.url}" target="_blank" rel="noopener" class="card-btn card-btn-open" onclick="event.stopPropagation()">Open</a>
                        <button class="card-btn card-btn-copy" onclick="event.stopPropagation(); copyUrl('${item.url.replace(/'/g, "\\'")}', this)">Copy</button>
                    </div>
                </div>
            </div>`;
    }

    div.onclick = (e) => { if (e.target.tagName !== 'A' && e.target.tagName !== 'BUTTON') window.open(item.url, '_blank', 'noopener'); };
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
    const latest = data.reduce((max, d) => d.cached > max ? d.cached : max, '');
    document.getElementById('buildTime').textContent = latest ? new Date(latest).toLocaleString() : new Date().toLocaleString();
}

async function loadData() {
    document.getElementById('loading').style.display = 'block';
    document.getElementById('error').style.display = 'none';
    document.getElementById('grid').style.display = 'none';

    try {
        const res = await fetch(JSON_URL + '?t=' + Date.now());
        if (!res.ok) throw new Error(res.statusText);
        data = await res.json();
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

async function copyAll() {
    if (!data.length) return;
    await navigator.clipboard.writeText(data.map(d => d.url).join('\n'));
    alert(`Copied ${data.length} URLs to clipboard`);
}

loadData();
    </script>
</body>
</html>
HTMLHEAD

rm -f "$data_file"

echo ""
echo "✅ Built $OUTPUT_FILE ($bookmark_count bookmarks)"
echo "   JSON:  $JSON_FILE (sorted by GitHub stars)"
echo "   Cache: $CACHE_DIR"
echo ""
echo "🚀 Opening $SERVE_URL ..."

open "$SERVE_URL" 2>/dev/null || echo "   Open manually: $SERVE_URL"
