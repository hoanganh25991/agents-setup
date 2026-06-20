# Playwright MCP — auto play + QA

Use when the local game server is already running (e.g. `http://localhost/monk-journey-v49/`).

```text
Open http://localhost/PROJECT_NAME/
List browser_console_messages at level error
Take a screenshot
Press ArrowRight 5 times, then Space, wait 2s, screenshot again
Report any console errors and visual regressions
```

Canvas / WebGL games: prefer screenshots + keyboard over accessibility tree clicks.
