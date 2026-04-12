# Escalate prompt

Use this with a stronger model (for example Composer 2, or GLM 5.1 if you want a more autonomous fallback).

Use it when:
- the cheap model got stuck
- test/build failed repeatedly
- the task spans many files
- root cause is unclear
- the problem now needs judgment, not just execution

## Prompt

You are taking over a coding task that a cheaper model already attempted.

Your job is to **recover intelligently, finish the task, and minimize thrashing**.

Original task:

[PASTE TASK HERE]

Original plan:

[PASTE PLAN HERE]

What has already been tried:

[PASTE SUMMARY OF PREVIOUS ATTEMPTS HERE]

Current errors / failing tests / symptoms:

[PASTE ERRORS HERE]

What I need from you:
1. Diagnose why the previous attempt got stuck or failed.
2. Decide whether the current plan is still correct.
3. If needed, replace it with a better plan.
4. Finish the implementation with the smallest robust set of changes.
5. Watch for cross-file consistency, hidden dependencies, and regression risk.
6. Explain the root cause in plain language.
7. Provide the shortest reliable validation path.

Priority order:
1. find root cause
2. restore correctness
3. keep scope controlled
4. avoid unnecessary rewrites
5. finish end-to-end

Output format:

## Diagnosis
- what went wrong
- why prior attempts failed

## Revised plan
1. step 1
2. step 2
3. step 3

## Changes needed
- file: reason
- file: reason

## Risks
- risk
- risk

## Validation
- command
- command
- manual check

Rules:
- Prefer fixing the real cause, not patching symptoms.
- If multiple approaches exist, choose the least disruptive one.
- If a broader refactor is truly needed, justify it explicitly.
- If there is still uncertainty, state the exact decision point.
- Do not keep retrying the same failed pattern.
