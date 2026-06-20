#!/usr/bin/env bash
# export-pptx.sh — Export an HTML presentation to PowerPoint (.pptx)
#
# Usage:
#   bash setup/frontend-slides/scripts/export-pptx.sh <path-to-html> [output.pptx]
#
# Notes:
#   - Each slide becomes a full-bleed image inside PPTX (visual match, not editable text)
#   - Animations are not preserved (same idea as export-pdf.sh)
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

info() { echo -e "${CYAN}ℹ${NC} $*"; }
ok()   { echo -e "${GREEN}✓${NC} $*"; }
err()  { echo -e "${RED}✗${NC} $*" >&2; }

if [[ $# -lt 1 ]]; then
  err "Usage: bash setup/frontend-slides/scripts/export-pptx.sh <path-to-html> [output.pptx]"
  exit 1
fi

INPUT_HTML="$1"
if [[ ! -f "$INPUT_HTML" ]]; then
  err "File not found: $INPUT_HTML"
  exit 1
fi

INPUT_HTML=$(cd "$(dirname "$INPUT_HTML")" && pwd)/$(basename "$INPUT_HTML")
SERVE_DIR=$(dirname "$INPUT_HTML")
HTML_FILENAME=$(basename "$INPUT_HTML")

if [[ $# -ge 2 ]]; then
  OUTPUT_PPTX="$2"
else
  OUTPUT_PPTX="$(dirname "$INPUT_HTML")/$(basename "$INPUT_HTML" .html).pptx"
fi
mkdir -p "$(dirname "$OUTPUT_PPTX")"
OUTPUT_PPTX="$(cd "$(dirname "$OUTPUT_PPTX")" && pwd)/$(basename "$OUTPUT_PPTX")"

if ! command -v npx &>/dev/null; then
  err "Node.js (npx) is required. Install: brew install node"
  exit 1
fi

if ! command -v python3 &>/dev/null; then
  err "python3 is required"
  exit 1
fi

if ! python3 -c "import pptx" 2>/dev/null; then
  info "Installing python-pptx..."
  if command -v uv &>/dev/null; then
    uv pip install --system python-pptx 2>/dev/null || uv pip install python-pptx
  else
    python3 -m pip install --user python-pptx
  fi
fi

TEMP_DIR=$(mktemp -d)
SCREENSHOT_DIR="$TEMP_DIR/screenshots"
mkdir -p "$SCREENSHOT_DIR"
CAPTURE_SCRIPT="$TEMP_DIR/capture-slides.mjs"

cat > "$CAPTURE_SCRIPT" << 'EOF'
import { chromium } from 'playwright';
import { createServer } from 'http';
import { readFileSync, mkdirSync, writeFileSync } from 'fs';
import { join, extname } from 'path';

const SERVE_DIR = process.argv[2];
const HTML_FILE = process.argv[3];
const SCREENSHOT_DIR = process.argv[4];
const PATHS_FILE = process.argv[5];
const VP_WIDTH = 1920;
const VP_HEIGHT = 1080;

const MIME_TYPES = {
  '.html': 'text/html', '.css': 'text/css', '.js': 'application/javascript',
  '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg',
  '.svg': 'image/svg+xml', '.woff2': 'font/woff2',
};

const server = createServer((req, res) => {
  const decodedUrl = decodeURIComponent(req.url);
  const filePath = join(SERVE_DIR, decodedUrl === '/' ? HTML_FILE : decodedUrl);
  try {
    const content = readFileSync(filePath);
    const ext = extname(filePath).toLowerCase();
    res.writeHead(200, { 'Content-Type': MIME_TYPES[ext] || 'application/octet-stream' });
    res.end(content);
  } catch {
    res.writeHead(404);
    res.end('Not found');
  }
});

await new Promise((resolve) => server.listen(0, resolve));
const port = server.address().port;

const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: VP_WIDTH, height: VP_HEIGHT } });
await page.goto(`http://localhost:${port}/`, { waitUntil: 'networkidle' });
await page.evaluate(() => document.fonts.ready);
await page.waitForTimeout(1500);

const slideCount = await page.evaluate(() => document.querySelectorAll('.slide').length);
if (slideCount === 0) {
  console.error('No .slide elements found.');
  process.exit(1);
}

mkdirSync(SCREENSHOT_DIR, { recursive: true });
const paths = [];

for (let i = 0; i < slideCount; i++) {
  await page.evaluate((index) => {
    const slides = document.querySelectorAll('.slide');
    slides.forEach((slide, idx) => {
      if (idx === index) {
        slide.style.display = '';
        slide.style.opacity = '1';
        slide.style.visibility = 'visible';
        slide.classList.add('active', 'visible');
      } else {
        slide.style.display = 'none';
        slide.classList.remove('active', 'visible');
      }
    });
    const current = slides[index];
    current?.querySelectorAll('.reveal').forEach((el) => {
      el.style.opacity = '1';
      el.style.transform = 'none';
      el.style.visibility = 'visible';
    });
  }, i);
  await page.waitForTimeout(400);
  const screenshotPath = join(SCREENSHOT_DIR, `slide-${String(i + 1).padStart(3, '0')}.png`);
  await page.screenshot({ path: screenshotPath, fullPage: false });
  paths.push(screenshotPath);
  console.error(`Captured ${i + 1}/${slideCount}`);
}

await browser.close();
server.close();
writeFileSync(PATHS_FILE, JSON.stringify(paths));
EOF

BUILD_PPTX="$TEMP_DIR/build_pptx.py"
cat > "$BUILD_PPTX" << 'EOF'
import json
import sys
from pathlib import Path

from pptx import Presentation
from pptx.util import Inches

paths_file = Path(sys.argv[1])
output_path = sys.argv[2]
screenshots = json.loads(paths_file.read_text())

# 16:9 widescreen
prs = Presentation()
prs.slide_width = Inches(13.333)
prs.slide_height = Inches(7.5)
blank_layout = prs.slide_layouts[6]

for img_path in screenshots:
    slide = prs.slides.add_slide(blank_layout)
    slide.shapes.add_picture(
        img_path,
        left=0,
        top=0,
        width=prs.slide_width,
        height=prs.slide_height,
    )

prs.save(output_path)
print(output_path)
EOF

info "Setting up Playwright..."
cd "$TEMP_DIR"
cat > package.json << 'PKG'
{ "name": "slide-export-pptx", "private": true, "type": "module" }
PKG
npm install playwright &>/dev/null
npx playwright install chromium &>/dev/null
ok "Playwright ready"

PATHS_FILE="$TEMP_DIR/paths.json"

info "Capturing slides..."
node "$CAPTURE_SCRIPT" "$SERVE_DIR" "$HTML_FILENAME" "$SCREENSHOT_DIR" "$PATHS_FILE" >&2

info "Building PPTX..."
python3 "$BUILD_PPTX" "$PATHS_FILE" "$OUTPUT_PPTX" >/dev/null

rm -rf "$TEMP_DIR"

echo ""
ok "PPTX exported: $OUTPUT_PPTX"
echo ""
echo "  Note: slides are images inside PowerPoint (looks correct, text not editable)."
echo ""

if command -v open &>/dev/null; then
  open "$OUTPUT_PPTX"
fi
