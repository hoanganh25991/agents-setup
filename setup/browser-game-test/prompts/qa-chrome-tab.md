# Chrome DevTools MCP — debug your real Chrome tab

Prerequisites: Chrome → `chrome://inspect/#remote-debugging` → enable **Remote debugging**.

Use when you are already playing the game in Chrome and want the agent on the same tab.

```text
Connect to my running Chrome tab with the game open.
Read console errors and failed network requests.
Screenshot the current viewport.
Tell me what broke and which file/line to fix.
```

If auto-connect fails, start Chrome with a debug port and use `--browserUrl http://127.0.0.1:9222` instead of `--autoConnect` in MCP args.
