# effective-html setup (~/.agents only)

**Repo:** https://github.com/plannotator/effective-html

Agent skills for **self-contained HTML artifacts** — plans, architecture diagrams, reports, and other visual deliverables in the effective HTML style (inspired by [html-effectiveness](https://thariqs.github.io/html-effectiveness)).

## Layout

```
~/.agents/skills/
├── html/              # general HTML artifacts (reports, explainers, prototypes)
├── html-diagram/      # full-screen SVG architecture / stack diagrams
└── html-plan/         # pragmatic HTML plan pages
```

Each skill bundles reference examples under `references/html-effectiveness/`.

## Install

```bash
./setup/effective-html/setup.sh              # all 3 skills
./setup/effective-html/setup.sh --skill html # one skill only
```

Re-run anytime to pull the latest skill files.

## Daily use (Cursor)

```text
Use the html-plan skill. Turn this into an effective HTML plan page.
```

```text
Use html-diagram to visualize the architecture of [system].
```

```text
Use the html skill. Create a self-contained HTML comparison of X vs Y.
```

## Optional: review surfaces

Render and annotate HTML with [Plannotator](https://github.com/backnotprop/plannotator) or the [lavish-axi](../lavish-axi/setup.md) skill for collaborative review.

Share HTML instantly with [tot](https://github.com/plannotator/tot).

## Not installed here

- Claude Code marketplace plugin (`/plugin install plannotator-effective-html@effective-html`)
- Codex plugin
- `~/.claude/skills/` (use `~/.agents/skills/` instead)

## Review

Edit `setup/effective-html/review.md` and `review.json`, then run `./webloc.sh build` to sync to the visualizer.
