# gnhf setup (~/.gnhf + ~/.agents)

**Repo:** https://github.com/kunchenguid/gnhf

Autonomous agent loop — each iteration makes one small change, commits, appends notes, and repeats until stopped or a cap is reached. Use when you want long-running agents (overnight, background) with a clean commit history.

## What is ACP?

**ACP = Agent Client Protocol** — a standard protocol for clients (like GNHF) to talk to agents over stdin/stdout (ndjson stream).

GNHF has no native `--agent cursor`. Instead, the Cursor Agent CLI runs as an ACP server:

```bash
agent acp    # Cursor listens for ACP; GNHF sends prompts over the protocol
```

GNHF calls it via `--agent acp:cursor` (mapped to `agent acp` in config).

## Prerequisites

| Tool | Purpose |
|------|---------|
| **Git** | GNHF requires a git repo with a clean working tree |
| **Node.js + npm** | Install `gnhf` |
| **Cursor Agent CLI** (`agent`) | Agent backend when using Cursor |
| **Cursor login** | `agent login` — must be signed in |

Install Cursor Agent CLI (once):

```bash
curl https://cursor.com/install -fsS | bash
agent --version
agent login
agent status          # should show "Logged in"
```

Docs: https://cursor.com/docs/cli/overview

## Layout (machine-wide)

```
~/.gnhf/config.yml                 # default agent backend + ACP overrides
~/.agents/skills/gnhf/SKILL.md     # skill for Cursor chat (/gnhf or natural language)
```

Per-run GNHF metadata (local, gitignored):

```
<repo>/.gnhf/runs/<runId>/
  notes.md
  gnhf.log
  iteration-*.jsonl
```

Worktree mode (main checkout unchanged):

```
<repo>-gnhf-worktrees/<run-slug>/   # branch gnhf/<run-slug> lives here
```

## Install (machine-wide)

```bash
./setup/gnhf/setup.sh
```

The script will:

1. `npm install -g gnhf`
2. Check `agent` CLI + login
3. Write `~/.gnhf/config.yml` with `acp:cursor`
4. Link the skill into `~/.agents/skills/gnhf/`

Re-run anytime to update gnhf and refresh config/skill.

### Default config (`~/.gnhf/config.yml`)

```yaml
agent: claude
acpRegistryOverrides:
  cursor: "/Users/<you>/.local/bin/agent acp"
preventSleep: false
```

Change the `agent` path if `which agent` differs. To use Claude/Codex/Copilot directly (not via Cursor): set `agent: copilot` (or `claude`, `codex`, …) and skip `acp:cursor`.

## Setup for a new project

GNHF **does not need config files in the repo**. Each project only needs a git repo and a clean working tree.

### Step 1 — Initialize git (if needed)

```bash
cd /path/to/my-project
git init
git add .
git commit -m "initial commit"
```

GNHF only sees **tracked** files. Untracked files (e.g. uncommitted `TODO.md`) are invisible in the worktree.

### Step 2 — Preflight check

```bash
git status --short    # must be empty
git branch --show-current
```

### Step 3 — Run GNHF

**Recommended for new projects** — use a worktree without touching the current branch:

```bash
cd /path/to/my-project

gnhf --worktree \
  --agent acp:cursor \
  --max-iterations 20 \
  --stop-when "tests pass and no unrelated files changed" \
  "Concrete objective with clear verification criteria"
```

**Run on the current branch** (e.g. `main` or a feature branch):

```bash
gnhf --current-branch \
  --agent acp:cursor \
  --max-iterations 10 \
  "Implement feature X; stop when npm test passes"
```

**Push after each successful iteration:**

```bash
gnhf --current-branch --push --agent acp:cursor "..."
```

### Step 4 — Review results

After GNHF stops, read the terminal summary or:

```bash
# If using worktree — path printed in exit summary
cd ../my-project-gnhf-worktrees/<run-slug>
git log --oneline -10
git diff main..HEAD --stat

# Merge or cherry-pick back to the main repo
cd /path/to/my-project
git merge gnhf/<run-slug>
# or
git cherry-pick <commit>

# Clean up worktree
git worktree remove "../my-project-gnhf-worktrees/<run-slug>"
```

### Step 5 — Resume (same project)

On branch `gnhf/<slug>` or same prompt + `--worktree`:

```bash
gnhf    # resume current run
```

## Daily use

**Terminal:**

```bash
gnhf --worktree --agent acp:cursor --max-iterations 5 "fix flaky tests in pkg/auth"
```

**Cursor chat** (after installing the skill):

```text
I'm going to sleep. Use GNHF with Cursor, worktree mode, max 15 iterations,
stop when all tests pass: "refactor auth module without behavior change"
```

**Pipe a long prompt:**

```bash
cat docs/spec.md | gnhf --worktree --agent acp:cursor --max-iterations 30
```

## Common flags

| Flag | Meaning |
|------|---------|
| `--agent acp:cursor` | Use Cursor Agent via ACP |
| `--worktree` | Isolated worktree + `gnhf/...` branch |
| `--current-branch` | Run on the checked-out branch |
| `--push` | Push after each successful commit |
| `--max-iterations N` | Cap iteration count |
| `--max-tokens N` | Cap token usage |
| `--stop-when "..."` | Stop when the agent reports the condition |
| `--prevent-sleep off` | Do not prevent system sleep (macOS: caffeinate) |

## Notes

- **Working tree must be clean** before start/resume.
- **Files must be git-tracked** — agents in worktrees do not see untracked files.
- Cursor via ACP is **not official** in GNHF; smoke-tested OK with `agent acp`.
- Token totals prefixed with `~` are estimates (ACP).
- Disable telemetry: `GNHF_TELEMETRY=0 gnhf ...`
- Other native agents: `--agent copilot`, `--agent claude`, `--agent codex`, …

## Pair with

- **lavish-axi** — review artifacts/plans between GNHF rounds
- **deep-plan** — spec/plan before overnight GNHF runs
- **graphify** — codebase context before writing GNHF prompts

## Troubleshooting

```bash
which gnhf && gnhf --version
which agent && agent status
cat ~/.gnhf/config.yml
```

| Symptom | Fix |
|---------|-----|
| `agent not found` | Install Cursor CLI: `curl https://cursor.com/install -fsS \| bash` |
| Not logged in | `agent login` |
| 0 commits after run | Target file untracked or agent did not emit JSON success — check `.gnhf/runs/.../gnhf.log` |
| ACP errors | Verify `acpRegistryOverrides.cursor` path matches `which agent` |
