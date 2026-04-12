# Practical model routing for coding in Cursor

This is a practical playbook for using a cheap coding model first, then escalating only when needed.

## Goal

Optimize for:
- good-enough implementation quality
- low cost most of the time
- stronger model only when the task becomes messy

## Models in this picture

### Qwen 3.6 Plus
Best use:
- cheap first pass
- plan from existing context
- implement a known spec
- local refactors
- test writing
- lint/type fixes

Why:
- very strong value for money
- coding is close enough to GLM 5.1 for many practical tasks
- huge context window is helpful for repo understanding

Tradeoff:
- weaker than GLM 5.1 on long-horizon autonomy
- more likely to drift on messy, multi-step debugging

### GLM 5.1
Best use:
- when the model must think through the task more autonomously
- when recovery after failed attempts matters
- when the task is less clearly specified

Why:
- stronger agentic behavior than Qwen 3.6 Plus
- better for plan -> execute -> verify -> adapt loops

Tradeoff:
- much worse value than Qwen if the task is already well-scoped
- not the cheapest default worker

### Composer 2
Best use:
- serious coding in Cursor
- multi-file implementation
- hard debugging
- long-horizon tasks
- end-to-end feature completion

Why:
- Cursor positions it as frontier-level coding
- trained for long-horizon coding tasks
- likely the best fit for Cursor-native implementation workflows

Tradeoff:
- more expensive than Qwen
- should be used as escalation, or as primary model only for hard work

---

## Simple decision rule

### Use Qwen 3.6 Plus when
- you already know the plan
- the task is clear
- you know roughly which files will change
- success can be validated by tests, lint, or build
- the task is mostly execution, not strategy

### Use GLM 5.1 when
- the task is unclear or under-specified
- the model needs to decide next steps itself
- there are repeated failures
- debugging requires more reasoning than typing
- the work spans several interacting systems

### Use Composer 2 when
- you are in Cursor and want the strongest coding-focused choice
- the task spans many files
- the task needs long-horizon continuation
- the first-pass model gets stuck or starts thrashing
- you want the model to finish the feature, not just draft it

---

## Recommended workflow

## Stage 1: cheap pass with Qwen 3.6 Plus
Use Qwen first for:
- repo scanning
- summarizing relevant files
- building an implementation plan
- first-pass code edits
- boilerplate generation
- test generation
- simple bugfixes

### Good prompts for Qwen

#### Understand the task
> Read the relevant files and summarize the current architecture, affected modules, and likely change points. Do not modify code yet.

#### Create a plan
> Based on the current codebase, propose a minimal implementation plan with exact files to change, risks, and validation steps.

#### Execute a bounded change
> Implement only step 1 of the plan. Keep changes minimal. After editing, explain what changed and what should be tested.

#### Fix mechanical issues
> Run through the errors and fix lint, type, and import issues only. Do not refactor unrelated code.

### What Qwen is good enough for
- CRUD features
- UI components
- API wiring
- schema updates with clear impact
- test coverage
- constrained refactors
- follow-the-spec implementation

---

## Stage 2: escalate when triggered
Escalate to Composer 2 or GLM 5.1 when one of these happens.

### Escalation triggers
- test fails twice
- build keeps breaking after a reasonable fix
- more than 5 files need meaningful changes
- root cause is unclear
- the model starts making inconsistent edits
- architecture decisions are needed
- auth, concurrency, state, data migration, or performance issues appear
- the task needs end-to-end completion, not just partial edits

### Escalation target

#### Prefer Composer 2 if you are in Cursor
Use Composer 2 for:
- multi-file implementation
- debugging across modules
- feature completion
- long-running coding sessions
- higher confidence finishing

#### Prefer GLM 5.1 if you are outside Cursor or want a cheaper autonomous fallback
Use GLM 5.1 for:
- self-directed debugging
- ambiguous tasks
- stronger plan + execute loops than Qwen

---

## Practical routing policy

## Default policy
1. Start with **Qwen 3.6 Plus**
2. If the task is still clean and converging, stay on Qwen
3. If the task gets messy, move to **Composer 2**
4. Use **GLM 5.1** when you want more autonomy than Qwen and are not using Composer 2

## Fast classification

### Route to Qwen
- small feature
- clear spec
- local bug
- easy refactor
- tests already exist
- mostly implementation work

### Route to Composer 2
- medium or large feature
- unclear interaction between modules
- repeated failed fixes
- integration issue
- many files touched
- need strong finish quality

### Route to GLM 5.1
- the task needs more independent reasoning than Qwen
- you want a non-Cursor stronger fallback
- you need a model that can adapt better mid-run

---

## Cost-aware operating pattern

The practical pattern is:

- **Qwen = worker**
- **Composer 2 = finisher**
- **GLM 5.1 = autonomous fallback**

This saves money because most coding tasks do not need frontier intelligence from start to finish.

A lot of tasks are:
1. understand code
2. make obvious edits
3. run tests
4. repair small issues

That is where Qwen is often enough.

The expensive model should be used when the job changes from:
- "write code from a plan"

to:
- "figure out what is going wrong and recover intelligently"

---

## Concrete examples

### Example A: add a new API endpoint
Use **Qwen** if:
- endpoint shape is known
- files are obvious
- tests are straightforward

Escalate to **Composer 2** if:
- auth rules are complicated
- changes ripple into multiple services
- validation or serialization breaks unexpectedly

### Example B: React feature implementation
Use **Qwen** if:
- component structure is already established
- design behavior is clear
- wiring is local

Escalate to **Composer 2** if:
- state flows across many components
- behavior is inconsistent
- UX edge cases require interpretation

### Example C: flaky production bug
Start with **Qwen** for:
- log summarization
- finding likely code paths
- drafting hypotheses

Escalate quickly to **Composer 2** or **GLM 5.1** for:
- root-cause analysis
- iterative debugging
- coordinated fixes across modules

---

## My recommendation for your setup

If you use Cursor and sometimes use Composer 2:

### Best practical stack
- **Default cheap layer:** Qwen 3.6 Plus
- **Main escalation:** Composer 2
- **Optional extra fallback:** GLM 5.1

### Why
- Qwen is cheap and good enough for planned implementation
- Composer 2 is the best fit for serious Cursor coding work
- GLM 5.1 is useful when you want more autonomy than Qwen outside the Composer workflow

---

## Final rule of thumb

### Start with Qwen when
> I know what to build. Just implement it cheaply.

### Escalate to Composer 2 when
> This now needs real coding judgment and long-horizon execution.

### Use GLM 5.1 when
> I want more self-directed reasoning than Qwen, but I am not using Composer 2.
