# lavish-axi setup (~/.agents)

**Repo:** https://github.com/kunchenguid/lavish-axi

HTML review surface for agent artifacts — annotate elements, send feedback, long-poll loop. Part of the [AXI](https://axi.md) ecosystem.

## Layout

```
~/.agents/skills/lavish/SKILL.md   # agent skill (/lavish in Cursor)
```

CLI runs on demand via `npx -y lavish-axi` (no global install required).

## Install

```bash
./setup/lavish-axi/setup.sh              # skill only (recommended)
./setup/lavish-axi/setup.sh --hooks      # + global CLI + SessionStart hooks
```

Re-run anytime to refresh the skill from GitHub.

## Daily use

**Cursor chat:**

```text
/lavish let's discuss our plan here
```

Or natural language:

```text
Use lavish-axi to turn this into a visual HTML artifact I can annotate.
```

**Typical agent loop:**

```bash
# 1. Agent writes artifact.html (default: .lavish/*.html in cwd)
npx -y lavish-axi .lavish/plan.html          # open browser review UI
npx -y lavish-axi poll .lavish/plan.html     # wait for your feedback (long-poll)
npx -y lavish-axi end .lavish/plan.html      # done
```

## Playbooks

```bash
npx -y lavish-axi playbook          # list: diagram, table, comparison, plan, code, input, slides
npx -y lavish-axi playbook plan     # focused guidance for one type
npx -y lavish-axi design            # Tailwind + DaisyUI CDN fallback
```

## Optional: Session hooks

If you want open Lavish sessions surfaced at the start of every agent session:

```bash
./setup/lavish-axi/setup.sh --hooks
```

Then **restart Cursor**.

## Pair with

- **effective-html** — html / html-diagram / html-plan artifacts in effective HTML style
- **frontend-slides** — agent-generated slide decks (HTML)
- **gh-axi** — GitHub workflows
- **deep-plan** — planning artifacts worth visual review

## Review

Edit `setup/lavish-axi/review.md` and `review.json`, then run `./webloc.sh build` to sync to the visualizer.

| Reviewed | Rating |
|----------|--------|
| yes      | 5/5    |
