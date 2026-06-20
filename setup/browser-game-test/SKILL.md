---
name: browser-game-test
description: Test HTML/JS games on localhost via Playwright MCP (auto QA), Chrome DevTools MCP (real tab debug), or browser-tools-mcp (passive console). Use when developing canvas/WebGL/Three.js games at http://localhost/PROJECT, checking console errors, screenshots, recording, or auto-play keyboard tests.
---

# Browser game test (localhost HTML/JS)

Three MCP tools, one workflow. Local game server must already be running.

| Tool | When to use |
|------|-------------|
| **playwright** | Agent opens URL, auto-plays, screenshots, console QA |
| **chrome-devtools** | Same Chrome tab you are playing in |
| **browser-tools** | Passive console/network while you play manually |

Install stack: `./setup/browser-game-test/setup.sh` from agents-setup repo.

## Playwright — auto play + QA

```
Open http://localhost/PROJECT/
browser_console_messages level=error
Screenshot, then press game keys (WASD / arrows / Space), screenshot again
```

Canvas games: use keyboard + screenshots; a11y tree often misses `<canvas>`.

## Chrome DevTools — real tab

Requires Chrome remote debugging (`chrome://inspect/#remote-debugging`).

```
Read console errors on my open game tab
Check failed network requests
Screenshot and suggest fixes
```

## browser-tools — passive console

Requires `./setup/browser-game-test/scripts/start-browser-tools.sh` + Chrome extension + DevTools on game tab.

```
mcp_getConsoleErrors
Screenshot
Summarize what broke
```

## Prompt templates

Repo copies: `setup/browser-game-test/prompts/`

- `qa-playwright.md`
- `qa-chrome-tab.md`
- `console-passive.md`

## Pair with

- **threejs-game** skill — Three.js performance and game patterns
- **agent-browser** CLI — headed record/screenshot without MCP
- **chrome-devtools-axi** — lighter CLI when MCP is overkill
