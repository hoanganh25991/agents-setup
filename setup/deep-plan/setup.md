# deep-plan setup (~/.agents only)

**Repo:** https://github.com/piercelamb/deep-plan

Install **only** under **`~/.agents`** — not Claude marketplace plugins, not `~/.claude`, not `~/.cursor`.

## Layout

```
~/.agents/
├── deep-plan/                      # git clone — plugin root (scripts, config, uv venv)
│   ├── scripts/
│   ├── skills/deep-plan/
│   └── agents/
├── skills/deep-plan/               # symlink → deep-plan/skills/deep-plan/
│   └── SKILL.md                    # /deep-plan
├── agents/
│   ├── section-writer.md
│   └── opus-plan-reviewer.md
└── rules/deep-plan.mdc             # injects DEEP_PLUGIN_ROOT
```

## Prerequisites

- [uv](https://docs.astral.sh/uv/) (Python 3.11+)
- (Optional) External LLM API key for plan review:
  - `GEMINI_API_KEY` or Google Cloud ADC
  - `OPENAI_API_KEY`
  - Without keys, review can fall back to an Opus subagent

## Install

```bash
./setup/deep-plan/setup.sh              # clone/update + link into ~/.agents
./setup/deep-plan/setup.sh --validate   # install + run validate-env.sh
```

Re-run the script anytime to `git pull` the plugin and refresh symlinks.

## Verify

```bash
bash ~/.agents/deep-plan/scripts/checks/validate-env.sh
```

Expect JSON with `"valid": true` (warnings about missing API keys are OK if you plan to use Opus review).

## Daily use

**Chat:** `/deep-plan @path/to/your-spec.md`

The planning directory is inferred from the spec file's parent folder. The workflow writes artifacts there (`claude-research.md`, `claude-plan.md`, `sections/`, etc.).

**Resume:** re-run with the same spec file — existing artifacts are detected and the workflow continues from the right step.

## How ~/.agents differs from Claude/Cursor plugin install

| Piece | Claude/Cursor plugin | This setup |
|-------|---------------------|------------|
| Plugin root | Marketplace cache / `--plugin-dir` | `~/.agents/deep-plan/` |
| Skill | Bundled in plugin | `~/.agents/skills/deep-plan/` |
| `DEEP_PLUGIN_ROOT` | SessionStart hook | `~/.agents/rules/deep-plan.mdc` |
| `DEEP_SESSION_ID` | SessionStart hook | May be absent — omit `--session-id` when allowed |
| Section file writes | SubagentStop hook | Verify files after each batch; write manually if missing |

## Not installed here

- `~/.claude/plugins/` / `/plugin install deep-plan`
- `~/.cursor/skills-cursor/`
- `<repo>/.cursor/rules/`
- Project `.claude/settings.json` plugin paths

## Review

Edit `setup/deep-plan/review.md` and `review.json`, then run `./webloc.sh build` to sync to the visualizer.

| Reviewed | Rating |
|----------|--------|
| yes      | 5/5    |
