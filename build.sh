#!/bin/bash

# Webloc Visualizer Builder
# Crawls URLs from .webloc files, caches content, builds index.html

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CACHE_DIR="$SCRIPT_DIR/.data"
OUTPUT_FILE="$SCRIPT_DIR/index.html"

echo "🔗 Webloc Visualizer Builder"
echo "============================"

# Create cache directory
mkdir -p "$CACHE_DIR"

# Find all webloc files
echo "📁 Scanning for .webloc files..."
webloc_files=($(find "$SCRIPT_DIR" -maxdepth 1 -name "*.webloc" -type f | sort))

total=${#webloc_files[@]}
echo "📝 Found $total webloc files"

# Build JSON data - write to temp file first
data_file=$(mktemp)
echo "[" > "$data_file"
first=true

for file in "${webloc_files[@]}"; do
    filename=$(basename "$file" .webloc)
    cache_file="$CACHE_DIR/${filename}.json"

    # Extract URL from webloc
    url=$(grep -o '<string>https*://[^<]*</string>' "$file" 2>/dev/null | sed 's/<string>//;s/<\/string>//' | head -1 | tr -d '\r\n')

    if [[ -z "$url" ]]; then
        echo "  ⚠️  Skipping $filename - no URL found"
        continue
    fi

    # Check if cached and recent (less than 7 days old)
    if [[ -f "$cache_file" ]]; then
        cache_age=$(( ($(date +%s) - $(stat -f%m "$cache_file")) / 86400 ))
        if (( cache_age < 7 )); then
            echo "  ✓ Using cache: $filename"
            cached=$(cat "$cache_file")
        else
            echo "  🔄 Cache stale ($cache_age days), re-crawling: $filename"
            cached=""
        fi
    else
        echo "  🌐 Crawling: $url"
        cached=""
    fi

    # Crawl if not cached
    if [[ -z "$cached" ]]; then
        title=""
        description=""
        domain=""
        favicon=""

        # Fetch page
        html=$(curl -sL --max-time 20 --user-agent "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36" "$url" 2>/dev/null || echo "")

        if [[ -n "$html" ]]; then
            domain=$(echo "$url" | awk -F/ '{print $3}' | sed 's/^www\.//')
            favicon="https://www.google.com/s2/favicons?domain=$domain&sz=64"

            # Extract title
            title=$(echo "$html" | grep -o '<title>[^<]*</title>' | sed 's/<title>//;s/<\/title>//' | head -1 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | tr -d '\r\n')

            # Extract description
            description=$(echo "$html" | grep -oi '<meta[^>]*name=["'\''"]\?description["'\''"]\?[^>]*>' | grep -o 'content=["'\''"][^"'\''\"]*["'\''"]' | sed 's/content=//;s/"//g;s/'\''//g' | head -1 | tr -d '\r\n')

            # Try og:description if no description
            if [[ -z "$description" ]]; then
                description=$(echo "$html" | grep -oi '<meta[^>]*property=["'\''"]\?og:description["'\''"]\?[^>]*>' | grep -o 'content=["'\''"][^"'\''\"]*["'\''"]' | sed 's/content=//;s/"//g;s/'\''//g' | head -1 | tr -d '\r\n')
            fi

            # Try og:title if no title
            if [[ -z "$title" ]]; then
                title=$(echo "$html" | grep -oi '<meta[^>]*property=["'\''"]\?og:title["'\''"]\?[^>]*>' | grep -o 'content=["'\''"][^"'\''\"]*["'\''"]' | sed 's/content=//;s/"//g;s/'\''//g' | head -1 | tr -d '\r\n')
            fi
        fi

        # Fallback title from filename
        if [[ -z "$title" ]]; then
            title=$(echo "$filename" | sed 's/-/ /g;s/_/ /g' | awk '{for(i=1;i<=NF;i++) $i=toupper(substr($i,1,1)) substr($i,2)}1')
        fi

        # Build JSON using printf to handle special chars
        printf '{"name":"%s","title":"%s","url":"%s","domain":"%s","description":"%s","favicon":"%s","cached":"%s"}' \
            "$(echo "$filename" | sed 's/\\/\\\\/g; s/"/\\"/g')" \
            "$(echo "$title" | sed 's/\\/\\\\/g; s/"/\\"/g')" \
            "$(echo "$url" | sed 's/\\/\\\\/g; s/"/\\"/g')" \
            "$(echo "$domain" | sed 's/\\/\\\\/g; s/"/\\"/g')" \
            "$(echo "$description" | sed 's/\\/\\\\/g; s/"/\\"/g')" \
            "$(echo "$favicon" | sed 's/\\/\\\\/g; s/"/\\"/g')" \
            "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$cache_file"

        cached=$(cat "$cache_file")
        echo "     ↳ Title: ${title:0:50}"
    fi

    # Add comma if not first
    if [[ "$first" == true ]]; then
        first=false
    else
        echo "," >> "$data_file"
    fi
    echo "$cached" >> "$data_file"
done

echo "]" >> "$data_file"

echo ""
echo "🔨 Building index.html..."

# Escape the JSON for embedding in JavaScript
json_data=$(cat "$data_file")

# Generate the HTML
cat > "$OUTPUT_FILE" << 'HTMLHEAD'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Webloc Visualizer</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        :root {
            --bg: #0a0a14;
            --card: #151525;
            --card-hover: #1e1e35;
            --text: #e8e8f5;
            --text-dim: #8b8ba7;
            --accent: #6366f1;
            --accent-hover: #818cf8;
            --border: #2a2a45;
        }
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            background: var(--bg);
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
            background: linear-gradient(135deg, var(--accent) 0%, #c084fc 50%, #f472b6 100%);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
            margin-bottom: 8px;
            letter-spacing: -0.02em;
        }
        .subtitle { color: var(--text-dim); font-size: 1.1rem; }
        .last-built {
            color: var(--text-dim);
            font-size: 0.85rem;
            margin-top: 8px;
        }
        .controls {
            display: flex;
            gap: 12px;
            margin-top: 24px;
            flex-wrap: wrap;
        }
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
            background: linear-gradient(135deg, var(--accent), #8b5cf6);
            color: white;
            box-shadow: 0 4px 14px rgba(99, 102, 241, 0.4);
        }
        .btn-primary:hover {
            box-shadow: 0 6px 20px rgba(99, 102, 241, 0.5);
        }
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
        .stat-value {
            color: var(--accent);
            font-weight: 600;
            font-size: 1.1rem;
        }
        .grid {
            display: grid;
            grid-template-columns: repeat(auto-fill, minmax(360px, 1fr));
            gap: 24px;
        }
        .card {
            background: var(--card);
            border: 1px solid var(--border);
            border-radius: 16px;
            padding: 24px;
            transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
            cursor: pointer;
            position: relative;
            overflow: hidden;
        }
        .card::before {
            content: '';
            position: absolute;
            top: 0; left: 0; right: 0;
            height: 3px;
            background: linear-gradient(90deg, var(--accent), #c084fc, #f472b6);
            opacity: 0;
            transition: opacity 0.3s;
        }
        .card:hover {
            transform: translateY(-4px);
            background: var(--card-hover);
            border-color: var(--accent);
            box-shadow: 0 20px 40px rgba(0,0,0,0.4);
        }
        .card:hover::before { opacity: 1; }
        .card-header {
            display: flex;
            gap: 16px;
            margin-bottom: 12px;
        }
        .favicon {
            width: 48px; height: 48px;
            border-radius: 12px;
            background: var(--bg);
            display: flex;
            align-items: center;
            justify-content: center;
            flex-shrink: 0;
            overflow: hidden;
        }
        .favicon img { width: 24px; height: 24px; object-fit: contain; }
        .card-info { flex: 1; min-width: 0; }
        .card-title {
            font-size: 1.1rem;
            font-weight: 600;
            color: var(--text);
            margin-bottom: 4px;
            word-break: break-word;
            line-height: 1.3;
        }
        .card-domain { font-size: 0.85rem; color: var(--accent); font-weight: 500; }
        .card-description {
            font-size: 0.9rem;
            color: var(--text-dim);
            line-height: 1.5;
            margin-bottom: 16px;
            display: -webkit-box;
            -webkit-line-clamp: 2;
            -webkit-box-orient: vertical;
            overflow: hidden;
            min-height: 2.7em;
        }
        .card-meta {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 12px;
        }
        .card-url {
            font-size: 0.8rem;
            color: var(--text-dim);
            overflow: hidden;
            text-overflow: ellipsis;
            white-space: nowrap;
            flex: 1;
        }
        .card-actions { display: flex; gap: 8px; }
        .card-btn {
            padding: 8px 16px;
            border-radius: 8px;
            font-size: 0.8rem;
            font-weight: 500;
            text-decoration: none;
            transition: all 0.2s;
            border: 1px solid transparent;
        }
        .card-btn-open { background: var(--accent); color: white; }
        .card-btn-open:hover { background: var(--accent-hover); }
        .card-btn-copy {
            background: transparent;
            color: var(--text-dim);
            border-color: var(--border);
        }
        .card-btn-copy:hover { border-color: var(--text); color: var(--text); }
        .empty {
            text-align: center;
            padding: 100px 20px;
            color: var(--text-dim);
        }
        .empty-icon { font-size: 4rem; margin-bottom: 20px; opacity: 0.3; }
        .search-box { position: relative; margin-bottom: 24px; }
        .search-input {
            width: 100%;
            padding: 16px 20px 16px 48px;
            background: var(--card);
            border: 1px solid var(--border);
            border-radius: 12px;
            color: var(--text);
            font-size: 1rem;
            transition: all 0.2s;
        }
        .search-input:focus { outline: none; border-color: var(--accent); }
        .search-icon { position: absolute; left: 16px; top: 50%; transform: translateY(-50%); }
        @media (max-width: 768px) {
            h1 { font-size: 2rem; }
            .grid { grid-template-columns: 1fr; }
            .container { padding: 20px; }
        }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <h1>Webloc Visualizer</h1>
            <p class="subtitle">Visual bookmark manager with crawled content</p>
            <p class="last-built">Last built: <span id="buildTime"></span></p>
            <div class="controls">
                <button class="btn btn-primary" onclick="rebuild()">🔄 Rebuild</button>
                <button class="btn btn-secondary" onclick="exportJSON()">📤 Export JSON</button>
                <button class="btn btn-secondary" onclick="copyAll()">📋 Copy All URLs</button>
            </div>
            <div class="stats">
                <div class="stat">
                    <span class="stat-value" id="totalCount">0</span>
                    <span>bookmarks</span>
                </div>
                <div class="stat">
                    <span class="stat-value" id="cachedCount">0</span>
                    <span>cached</span>
                </div>
            </div>
        </header>
        <div class="search-box">
            <span class="search-icon">🔍</span>
            <input type="text" class="search-input" id="searchInput" placeholder="Search bookmarks..." oninput="filterCards()">
        </div>
        <div id="grid" class="grid"></div>
        <div id="empty" class="empty" style="display: none;">
            <div class="empty-icon">📂</div>
            <p>No bookmarks found</p>
            <p style="font-size: 0.9rem; margin-top: 8px;">Run ./build.sh to crawl and build</p>
        </div>
    </div>
    <script>
HTMLHEAD

# Insert the JSON data embedded directly as const
echo 'const DATA = '"$json_data"';' >> "$OUTPUT_FILE"

cat >> "$OUTPUT_FILE" << 'HTMLTAIL'
const data = DATA;
let filtered = [...data];

document.getElementById('buildTime').textContent = new Date().toLocaleString();
document.getElementById('totalCount').textContent = data.length;
document.getElementById('cachedCount').textContent = data.filter(d => d.title && d.title !== d.name).length;

function createCard(item, index) {
    const div = document.createElement('div');
    div.className = 'card';
    div.style.animation = `fadeIn 0.4s ease both`;
    div.style.animationDelay = `${index * 0.05}s`;
    div.dataset.search = `${item.name} ${item.title || ''} ${item.domain || ''} ${item.description || ''}`.toLowerCase();

    const title = item.title || item.name;
    const domain = item.domain || new URL(item.url).hostname.replace(/^www\./, '');
    const favicon = item.favicon || `https://www.google.com/s2/favicons?domain=${domain}&sz=64`;
    const shortUrl = item.url.substring(0, 40) + '...';
    const desc = (item.description || '').replace(/"/g, '&quot;');

    div.innerHTML = `
        <div class="card-header">
            <div class="favicon"><img src="${favicon}" onerror="this.style.opacity='0.3'" alt=""></div>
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
                <button class="card-btn card-btn-copy" onclick="event.stopPropagation(); copyUrl('${item.url}', this)">Copy</button>
            </div>
        </div>
    `;
    div.onclick = () => window.open(item.url, '_blank', 'noopener');
    return div;
}

function escapeHtml(text) {
    const div = document.createElement('div');
    div.textContent = text || '';
    return div.innerHTML;
}

function render() {
    const grid = document.getElementById('grid');
    const empty = document.getElementById('empty');

    if (!filtered.length) {
        grid.innerHTML = '';
        empty.style.display = 'block';
        return;
    }
    empty.style.display = 'none';
    grid.innerHTML = '';
    filtered.forEach((item, i) => grid.appendChild(createCard(item, i)));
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

async function copyUrl(url, btn) {
    await navigator.clipboard.writeText(url);
    const original = btn.textContent;
    btn.textContent = 'Copied!';
    setTimeout(() => btn.textContent = original, 1500);
}

function rebuild() {
    if (confirm('Rebuild will re-crawl all URLs. Continue?')) {
        window.location.reload();
    }
}

function exportJSON() {
    const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'weblocs-backup.json';
    a.click();
    URL.revokeObjectURL(url);
}

async function copyAll() {
    const urls = data.map(d => d.url).join('\n');
    await navigator.clipboard.writeText(urls);
    alert(`Copied ${data.length} URLs to clipboard`);
}

render();
    </script>
    <style>
        @keyframes fadeIn { from { opacity: 0; transform: translateY(20px); } to { opacity: 1; transform: translateY(0); } }
    </style>
</body>
</html>
HTMLTAIL

# Clean up temp file
rm -f "$data_file"

echo ""
echo "✅ Built $OUTPUT_FILE with $(echo "$json_data" | jq '. | length') bookmarks"
echo "   Cache: $CACHE_DIR"
echo ""
echo "🚀 Opening in browser..."

open "$OUTPUT_FILE"
