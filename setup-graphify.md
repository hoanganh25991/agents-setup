# Graphify setup (~/.agents only)

Install **only** under **`~/.agents`** — not Claude, not Cursor local.

## Layout

```
~/.agents/
├── skills/graphify/SKILL.md    # /graphify
└── rules/graphify.mdc          # alwaysApply
```

## Install

```bash
./setup-graphify.sh              # CLI + ~/.agents
./setup-graphify.sh --build      # + build graph for current repo (offline, code only)
./setup-graphify.sh --hooks      # + git hook to auto-rebuild after commit
./setup-graphify.sh --global-graph  # register graph in ~/.graphify/global.json
```

## Daily use

**Chat:** `/graphify .` · `graphify query "..."` · `graphify path "A" "B"`

**Terminal (offline):**
```bash
graphify update . && graphify cluster-only .
open graphify-out/graph.html
```

**New repo:** run `/graphify .` or `./setup-graphify.sh --build`, then commit `graphify-out/` so new sessions boot immediately.

## Not installed here

- `~/.claude/skills/`
- `~/.cursor/rules/`
- `<repo>/.cursor/rules/`
