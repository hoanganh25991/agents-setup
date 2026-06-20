# last30days setup (~/.agents)

**Repo:** https://github.com/mvanhorn/last30days-skill

Research skill — aggregates signals from Reddit, X, YouTube, TikTok, HN, Polymarket, GitHub, and the web over the last ~30 days. The agent reads `SKILL.md` and runs the Python engine `scripts/last30days.py`.

## Layout

```
~/.agents/skills/last30days/       # skill + scripts (source of truth)
~/.cursor/skills/last30days        # symlink → ~/.agents/... (Cursor discovery)
~/.local/bin/last30days            # terminal wrapper → last30days.py
~/.config/last30days/.env          # API keys (wizard on first run)
```

## Prerequisites

| Tool | Version | Notes |
|------|---------|-------|
| Node.js | 18+ | `npx skills` installs the skill |
| Python | **3.12+** | Required by the engine |
| Cursor Agent CLI | optional | `agent` for headless; IDE chat does not need it |

```bash
curl https://cursor.com/install -fsS | bash   # if agent CLI not installed
agent login
```

## Install

```bash
./setup/last30days/setup.sh
./setup/last30days/setup.sh --diagnose   # + check sources/API
```

The script will:

1. `npx skills add mvanhorn/last30days-skill -g -a cursor`
2. Install wrapper `~/.local/bin/last30days`
3. Symlink `~/.cursor/skills/last30days` → `~/.agents/skills/last30days`
4. Set `LAST30DAYS_REASONING_PROVIDER=local` in `~/.config/last30days/.env`

Re-run anytime to pull the latest skill.

## Does Cursor have `agent --skill xxx`?

**No.** Cursor Agent CLI does **not** have a `--skill` flag like Claude Code's plugin system.

| Platform | How to invoke the skill |
|----------|-------------------------|
| **Cursor IDE chat** | `/last30days AI video tools` |
| **Cursor agent CLI** | `agent -p -f --trust "/last30days AI video tools"` |
| **Pipe skill into agent** | `npx skills use mvanhorn/last30days-skill@last30days \| agent -p -f --trust "Research: …"` |
| **Terminal engine directly** | `last30days "AI video tools"` (no agent LLM) |

Claude Code uses `/last30days`; Codex auto-discovers `.agents/skills/`. Cursor uses the slash command or a prompt with a `/last30days` prefix.

## Use Cursor subscription, not OpenAI

last30days has **two LLM layers** — with the right setup you pay Cursor, not OpenAI:

| Layer | Who runs it | Billing |
|-------|-------------|---------|
| **Planning + synthesis** | Cursor agent (reads `SKILL.md`) | Your Cursor subscription |
| **Data fetch** (Reddit, X, YouTube, …) | Python engine | ScrapeCreators / Serper / … (not OpenAI) |
| **Engine-internal planner/rerank** | Only when the agent **does not** pass `--plan` | May call OpenAI/Gemini if keys exist |

The skill is designed for **hosting agent = Cursor**:

1. Cursor agent resolves handles/subreddits (Step 0.55 — Cursor web search)
2. Cursor agent writes JSON query plan (Step 0.75 — **LAW 7**)
3. Agent runs engine: `last30days.py … --plan "$QUERY_PLAN_FILE" --emit=compact`
4. Cursor agent reads compact output and writes the final briefing (LAW 1–9)

The engine **does not need** OpenAI when the agent follows the flow above.

### Required config (written by setup.sh)

In `~/.config/last30days/.env`:

```bash
LAST30DAYS_REASONING_PROVIDER=local
```

Prevents the engine from calling OpenAI/Gemini for plan/rerank when the agent forgets `--plan`. You do **not** need to remove `OPENAI_API_KEY` from the machine if other apps use it — this line is enough for last30days to skip it.

### Correct invocation (Cursor tokens only)

**Cursor chat** (recommended):

```text
/last30days best noise cancelling headphones
```

**Cursor agent CLI**:

```bash
agent -p -f --trust "/last30days Cursor vs Claude Code this week"
```

**Avoid** if you want a rich briefing and Cursor-only LLM billing:

```bash
# Engine-only — no agent synthesis; weaker plan
last30days "topic" --emit md
```

Terminal `last30days` is still useful for `--diagnose`, `setup`, or raw `--emit compact` when you synthesize yourself.

### Non-OpenAI costs (may still apply)

| Service | When |
|---------|------|
| **ScrapeCreators** | TikTok, Instagram, Reddit backup |
| **Serper / Brave / …** | Web grounding if enabled in `.env` |
| **Cursor subscription** | Planning + synthesis via `/last30days` or `agent -p` |

Reddit, HN, Polymarket, GitHub (`gh`) = free tier, no OpenAI.

### Billing flow

```
User: /last30days topic
        │
        ▼
┌─────────────────────┐
│  Cursor agent       │  ← Cursor subscription
│  plan + synthesize  │
└─────────┬───────────┘
          │ bash: last30days.py --plan … --emit=compact
          ▼
┌─────────────────────┐
│  Python engine      │  ← ScrapeCreators / Reddit / … only
│  (local provider)   │     LAST30DAYS_REASONING_PROVIDER=local
└─────────────────────┘
```

## Daily use

### Cursor chat (recommended)

```text
/last30days best noise cancelling headphones
```

```text
/last30days OpenClaw vs Claude Code — what are people saying this week?
```

First run: setup wizard asks for API keys (ScrapeCreators, X cookies, …). Reddit + HN + Polymarket work zero-config.

### Cursor agent CLI (headless / script)

**Silent by default:** `agent -p` with `--output-format text` (the default) buffers everything until the full turn finishes. `/last30days` often takes **3–8 minutes** (WebSearch → query plan → `last30days.py` 1–3 min → synthesis), so the terminal looks frozen even though work is in progress.

**Recommended — live progress:**

```bash
last30days-agent "top github ai agents"
```

Prints tool activity on stderr (`WebSearch`, `last30days.py`, …) and the final briefing on stdout.

**Manual streaming:**

```bash
agent -p -f --trust \
  --output-format stream-json --stream-partial-output \
  "/last30days Cursor agent skills ecosystem"
```

**Interactive (best UX, auto-approve tools):**

```bash
agent -f "/last30days top github ai agents"
# same as --yolo (Run Everything)
```

`-f` / `--yolo` auto-approves shell and other tool calls. `--trust` is **headless only** (`-p`); it does not replace `-f` in interactive mode.

**Headless + auto-approve:**

```bash
agent -p -f --trust "/last30days top github ai agents"
# or with live progress:
last30days-agent "top github ai agents"
```

**Persist Run Everything** (all future `agent` sessions): set in `~/.cursor/cli-config.json`:

```json
"approvalMode": "unrestricted"
```

Default is `"allowlist"` (prompts for tools not on the allow list). Your machine currently uses `allowlist`.

Pipe skill instructions (when slash does not load in `-p`):

```bash
npx skills use mvanhorn/last30days-skill@last30days \
  | agent -p -f --trust "Topic: AI coding agents March 2026"
```

### Terminal CLI (engine only)

The wrapper calls the Python engine directly — **fast, no Cursor agent tokens**, but output is raw research (no full agent synthesis layer):

```bash
last30days "AI video tools" --quick --emit md
last30days "Peter Steinberger" --deep --emit json --save-dir ~/Documents/Last30Days
last30days --diagnose test          # check available sources/API
last30days setup                    # run setup wizard from terminal
```

Useful flags:

| Flag | Meaning |
|------|---------|
| `--quick` | Lower latency |
| `--deep` | Higher recall |
| `--emit md\|json\|compact` | Output format |
| `--save-dir PATH` | Save briefing |
| `--diagnose` | Provider health check |

## Setup for a new project

The skill is **global** — no per-repo files required. You only need:

1. Run `./setup/last30days/setup.sh` once on the machine
2. `~/.local/bin` on `PATH` (Cursor CLI installer usually adds it)
3. Open any project in Cursor → `/last30days <topic>`

To share keys across a team: follow the pattern in `~/.config/last30days/.env` (never commit secrets to git).

## Config & keys

File: `~/.config/last30days/.env`

| Key | Purpose |
|-----|---------|
| `SCRAPECREATORS_API_KEY` | TikTok, Instagram, Reddit backup |
| `AUTH_TOKEN` + `CT0` | X/Twitter (or auto-detected browser cookies) |
| `LAST30DAYS_REASONING_PROVIDER=local` | **Cursor setup:** engine skips OpenAI/Gemini |
| `OPENAI_API_KEY` / `OPENROUTER_API_KEY` | Only when *not* using the Cursor agent path (ignored if `local`) |
| `BRAVE_API_KEY` / `SERPER` / … | Web search backends |

Zero-config sources (no key): Reddit, Hacker News, Polymarket, GitHub (if `gh` CLI is installed).

Wizard:

```bash
last30days setup
# or run /last30days once in Cursor chat
```

## Verify

```bash
./setup/last30days/setup.sh --diagnose
npx skills list -g | grep last30days
ls -la ~/.agents/skills/last30days/SKILL.md
which last30days && last30days --help
```

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `/last30days` not available | Restart Cursor; re-run setup.sh |
| `last30days: command not found` | Add `~/.local/bin` to PATH |
| Python error | Need 3.12+: `brew install python@3.12` |
| Safari cookie denied | System Settings → Privacy → Full Disk Access for Terminal |
| Agent CLI looks frozen for minutes | Normal for `agent -p` + `/last30days`; use `last30days-agent "topic"` or drop `-p` |
| Still seeing OpenAI usage | Set `LAST30DAYS_REASONING_PROVIDER=local`; use `/last30days`, not bare `last30days` |
| Weak output / DEGRADED RUN | Agent skipped `--plan` — re-run `/last30days` with the same topic |

## Pair with

- **tavily-research** — supplemental web research
- **lavish-axi** — review briefing as HTML
- **gnhf** — overnight research loops (`--agent acp:cursor` + prompt with `/last30days`)

## Not installed here

- Claude Code marketplace plugin (`/plugin marketplace add mvanhorn/last30days-skill`)
- OpenClaw `clawhub install last30days-official`
