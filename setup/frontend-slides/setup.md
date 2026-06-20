# frontend-slides setup (~/.agents only)

**Repo:** https://github.com/zarazhangrui/frontend-slides

Agent skill for **PowerPoint-like web slides** — single HTML files, fade in/out, no npm build step.

## Layout

```
~/.agents/skills/frontend-slides/
├── SKILL.md                 # workflow map
├── STYLE_PRESETS.md         # 12 curated themes
├── animation-patterns.md    # fade/slide animations
├── html-template.md         # slide structure + keyboard nav
├── viewport-base.css
├── bold-template-pack/      # optional design-forward templates
└── scripts/
    ├── extract-pptx.py      # PPT → web (optional)
    ├── deploy.sh            # Vercel deploy (optional)
    └── export-pdf.sh        # PDF export (optional)
```

## Install

```bash
./setup/frontend-slides/setup.sh              # clone/update skill
./setup/frontend-slides/setup.sh --ppt        # + python-pptx for .pptx conversion
```

Re-run anytime to `git pull` the latest skill files.

## Daily use (Cursor)

Ask in chat:

```text
Use the frontend-slides skill. Create a 5-slide deck about [topic].
Simple content, fade transitions, 16:9.
```

Or convert an existing deck:

```text
Use frontend-slides to convert my-deck.pptx to a web slideshow.
```

The skill will:

1. Ask about your content
2. Show 3 style previews to pick from
3. Generate a single self-contained HTML file (or folder)
4. Open it in your browser

## Keyboard controls (generated decks)

| Key | Action |
|-----|--------|
| → / Space | Next slide or fragment |
| ← | Previous |
| Home / End | First / last slide |
| F | Fullscreen |

## Optional extras

| Need | Install |
|------|---------|
| Convert `.pptx` | `./setup/frontend-slides/setup.sh --ppt` |
| Deploy live URL | Node.js + [Vercel](https://vercel.com) — `scripts/deploy.sh` |
| Export PDF | Node.js — `scripts/export-pdf.sh` (Playwright, static snapshot) |
| Export PPTX | Node.js + python-pptx — `setup/frontend-slides/scripts/export-pptx.sh` |

## Not installed here

- Claude Code marketplace plugin (`/plugin install frontend-slides`)
- `~/.claude/skills/` (use `~/.agents/skills/` instead)

## Review

Edit `setup/frontend-slides/review.md` and `review.json`, then run `./webloc.sh build` to sync to the visualizer.
