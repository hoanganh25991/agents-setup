# Execute prompt

Use this after you already have a plan.
Best for a cheap model when the task is clear and bounded.

## Prompt

You are implementing a coding task in an existing codebase.

I already have the plan.
Your job is to **execute carefully**.

Task:

[PASTE TASK HERE]

Plan to follow:

[PASTE PLAN HERE]

Execution rules:
1. Follow the plan exactly unless you find a clear technical issue.
2. Keep changes as small and local as possible.
3. Reuse existing code patterns, naming, and architecture.
4. Do not refactor unrelated code.
5. If you must deviate from the plan, explain why before doing it.
6. After changes, review your own work for broken imports, types, edge cases, and inconsistent naming.
7. If tests or checks fail, first try small mechanical fixes.
8. If the task becomes unclear or starts touching many systems, stop and say escalation is needed.

What I need from you:
1. Identify the exact files to edit.
2. Implement the change.
3. Summarize each edit clearly.
4. Provide a post-change validation checklist.
5. Report anything that looks risky or incomplete.

Output format:

## Files changed
- path
- path

## What changed
- concise summary per file

## Notes
- assumptions
- anything intentionally left unchanged

## Validation
- tests to run
- lint/typecheck/build commands
- manual checks

Stop and escalate if any of these happen:
- root cause is unclear
- more than 5 files need meaningful changes
- tests fail repeatedly
- architecture decision is needed
- auth, concurrency, migration, or performance complexity appears
