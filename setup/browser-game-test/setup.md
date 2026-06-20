# Browser game test setup

Two MCP servers for **HTML/JS games on localhost** — console errors, screenshots, keyboard auto-play.

| MCP | Repo | Role |
|-----|------|------|
| Playwright | [microsoft/playwright-mcp](https://github.com/microsoft/playwright-mcp) | Agent opens `http://localhost/PROJECT/`, QA, screenshots, key presses |
| Chrome DevTools | [ChromeDevTools/chrome-devtools-mcp](https://github.com/ChromeDevTools/chrome-devtools-mcp) | Debug the **same Chrome tab** you play in |

## Layout

```
~/.agents/skills/browser-game-test/SKILL.md   # agent skill
~/.cursor/mcp.json                            # merged MCP entries (global)
setup/browser-game-test/
├── mcp.servers.json                          # source fragment
└── prompts/                                  # copy-paste agent prompts
```

## Prerequisites

- Node.js 20+ (`node --version`)
- Local web server already serving games (e.g. `http://localhost/monk-journey-v49/`)
- Cursor with MCP support

## Install

```bash
./setup/browser-game-test/setup.sh              # MCP + skill
./setup/browser-game-test/setup.sh --playwright   # + Playwright Chromium binary
```

Re-run anytime to refresh the skill or re-merge MCP config.

Then **restart Cursor** (or Settings → Tools & MCP → refresh servers).

## One-time browser setup

### Chrome DevTools MCP (real tab)

1. Open Chrome → `chrome://inspect/#remote-debugging`
2. Enable **Allow remote debugging**
3. When the agent connects, approve the permission dialog in Chrome

## Daily use

Assume your game server is already running.

### Playwright — auto play + QA

Best default when you want the agent to drive the browser.

```text
Use playwright MCP:
Open http://localhost/monk-journey-v49/
List console errors
Screenshot, press ArrowRight and Space for 5 seconds, screenshot again
```

More prompts: `setup/browser-game-test/prompts/qa-playwright.md`

### Chrome DevTools — debug tab you are playing

```text
Use chrome-devtools MCP on my open Chrome tab.
Read console errors and failed network requests.
Suggest fixes with file/line hints.
```

More prompts: `setup/browser-game-test/prompts/qa-chrome-tab.md`

## Which tool when?

```
You code → refresh browser manually
              │
              ├─ Agent should auto-test?     → Playwright MCP
              └─ Same tab you're playing?    → Chrome DevTools MCP
```

**Canvas / WebGL / Three.js:** accessibility trees often miss the game canvas. Prefer **screenshots + keyboard** (`browser_press_key`, Playwright keys) over element clicks.

## MCP config (reference)

Merged into `~/.cursor/mcp.json` from `mcp.servers.json`:

```json
{
  "mcpServers": {
    "playwright": {
      "command": "npx",
      "args": ["-y", "@playwright/mcp@latest"]
    },
    "chrome-devtools": {
      "command": "npx",
      "args": ["-y", "chrome-devtools-mcp@latest", "--autoConnect"]
    }
  }
}
```

Per-project override: copy the same block to `.cursor/mcp.json` in a game repo.

## Troubleshooting

| Issue | Fix |
|-------|-----|
| Playwright MCP fails to start | Run `./setup/browser-game-test/setup.sh --playwright` |
| chrome-devtools cannot connect | Enable remote debugging; approve Chrome dialog |
| Agent clicks wrong element on canvas | Use keyboard + screenshots instead |
| Cursor Browser Tab broken | Use Playwright MCP; built-in tab has known regressions |

## Pair with

- **agent-browser** — CLI record/screenshot with dashboard ([vercel-labs/agent-browser](https://github.com/vercel-labs/agent-browser))
- **chrome-devtools-axi** — lighter CLI ([setup/chrome-devtools-axi/setup.md](../chrome-devtools-axi/setup.md))
- **threejs-game** skill — Three.js game patterns

## Review

Edit `setup/browser-game-test/review.json`, then run `./webloc.sh build`.

| Reviewed | Rating |
|----------|--------|
| no       | —      |
