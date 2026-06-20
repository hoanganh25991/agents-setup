# AXI setup

**Repo:** https://github.com/kunchenguid/axi

AXI is a design system for **agent-native CLIs**: tools that feel lighter than traditional CLIs and often cheaper/simpler than raw MCP usage for common workflows.

In this repo, `axi` is tracked as a **hub** item:

- the core `axi` repo explains the principles
- official AXIs provide ready-to-use CLIs
- nearby MCPs remain useful when you want lower-level protocol access

## Recommended starting set

Install the official AXIs first:

```bash
./setup/axi/setup.sh
```

This installs:

- `gh-axi` for GitHub workflows
- `chrome-devtools-axi` for browser automation

Optional: install the AXI skill scaffold for building your own AXI:

```bash
./setup/axi/setup.sh --skill
```

## What to bookmark and review

### Core repo

- `axi` — principles, benchmarks, catalog, and author guidance

### Official AXIs

- `gh-axi` — GitHub issues, PRs, workflows, releases
- `chrome-devtools-axi` — browser automation on top of Chrome DevTools
- `lavish-axi` — human review / feedback loops for agent artifacts

### Common community AXIs

- `npm-axi` — inspect npm packages and versions
- `sqlite-axi` — read-only SQLite schema + query workflows
- `slack-axi` — Slack reading/search/draft workflows
- `gws-axi` — Google Workspace workflows

### Related MCPs

- `chrome-devtools-mcp` — lower-level MCP server behind many browser-automation setups
- `modelcontextprotocol/servers` — reference MCP servers and links to the broader MCP ecosystem

## Daily use

Add this to `AGENTS.md` or `CLAUDE.md` in repos where you want the tools preferred:

```md
Use `gh-axi` for GitHub and `chrome-devtools-axi` for browser automation.
```

Quick smoke tests:

```bash
gh-axi
chrome-devtools-axi --help
```

## Notes

- AXI does **not** replace MCP entirely; it gives you a simpler, token-efficient CLI path for common tasks.
- `gh-axi` wraps the official `gh` CLI, so you may still want `gh auth login`.
- `chrome-devtools-axi` complements `chrome-devtools-mcp`; keep both in mind depending on whether you want a CLI-first or MCP-first workflow.
