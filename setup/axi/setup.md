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

## How to use AXI

Think of AXI as the **default CLI layer for agents**:

- use `gh-axi` when the task is about GitHub
- use `chrome-devtools-axi` when the task is about browser automation
- fall back to raw MCP only when you need lower-level control or host-native integrations

Typical prompts and flows:

### GitHub with `gh-axi`

```bash
gh-axi
gh-axi prs
gh-axi pr view 123
gh-axi issues
gh-axi runs
```

Use it for:

- summarizing open PRs/issues
- checking CI runs
- viewing PR details with less output noise than raw `gh`

### Browser automation with `chrome-devtools-axi`

```bash
chrome-devtools-axi --help
```

Use it for:

- navigating pages
- clicking/filling/extracting common browser tasks
- compressing browser state into agent-friendlier output

### Recommended agent instruction

Put this in repo-level agent docs when you want AXI preferred:

```md
Use `gh-axi` for GitHub and `chrome-devtools-axi` for browser automation. Prefer AXI over raw CLI/MCP unless lower-level control is required.
```

## Notes

- AXI does **not** replace MCP entirely; it gives you a simpler, token-efficient CLI path for common tasks.
- `gh-axi` wraps the official `gh` CLI, so you may still want `gh auth login`.
- `chrome-devtools-axi` complements `chrome-devtools-mcp`; keep both in mind depending on whether you want a CLI-first or MCP-first workflow.
