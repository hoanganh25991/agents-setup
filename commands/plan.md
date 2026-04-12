# Plan prompt

Use this with a cheaper model first (for example Qwen 3.6 Plus).

## Prompt

You are helping me plan a coding change in an existing codebase.

Your job in this step is **planning only**.
Do **not** write code yet unless I explicitly ask.
Do **not** make edits yet.

What I want built:

[PASTE TASK HERE]

What I need from you:
1. Read the relevant files first.
2. Summarize the current architecture relevant to this task.
3. Identify the exact files that likely need changes.
4. Propose the smallest safe implementation plan.
5. Call out assumptions, risks, and edge cases.
6. Give me a validation checklist:
   - tests to run
   - lint/typecheck/build commands
   - manual checks
7. If the task is underspecified, ask the minimum set of clarifying questions.

Output format:

## Understanding
- current behavior
- target behavior
- constraints

## Files to inspect/change
- path: why it matters

## Plan
1. step 1
2. step 2
3. step 3

## Risks
- risk
- risk

## Validation
- command
- command
- manual check

Rules:
- Prefer minimal changes.
- Prefer existing patterns in the repo.
- Do not invent new abstractions unless necessary.
- If a migration/refactor is optional, say so explicitly.
- If confidence is low, say exactly what is unclear.
