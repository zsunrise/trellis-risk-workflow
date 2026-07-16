---
name: trellis-start
description: "Initializes an AI development session by reading workflow guides, developer identity, git status, active tasks, and project guidelines from .trellis/. Classifies incoming tasks and routes to brainstorm, direct edit, or task workflow. Use when beginning a new coding session, resuming work, starting a new task, or re-establishing project context."
---

# Start Session

Initialize a Trellis-managed development session. This platform has no session-start hook, so manually load the equivalent context by following these steps (each one mirrors a section the hook would otherwise inject).

---

## Step 1: Current state
Identity, git status, current task, active tasks, journal location.

```bash
py -3 ./.trellis/scripts/get_context.py
```

If this output includes a line beginning `Trellis update available:`, copy the full line verbatim when summarizing session context. Do not shorten operational command hints.

## Step 2: Workflow overview
Phase Index + skill routing table + DO-NOT-skip rules.

```bash
py -3 ./.trellis/scripts/get_context.py --mode phase
```

Full guide in `.trellis/workflow.md` (read on demand).

## Step 3: Guideline indexes
Discover packages + spec layers, then read each relevant index file.

```bash
py -3 ./.trellis/scripts/get_context.py --mode packages
cat .trellis/spec/guides/index.md
cat .trellis/spec/<package>/<layer>/index.md   # for each relevant layer
```

Index files list the specific guideline docs to read when you actually start coding.

## Step 4: Decide next action
From Step 1 you know the current task. Check the task directory:

Before classifying or resuming a route, run the clarity gate. Inspect the repository for derivable facts first. If the goal, expected outcome, scope, key constraints, or acceptance criteria still contain material ambiguity that can change the implementation direction, load `trellis-grill`. Ask one high-value question at a time until the user confirms and the ambiguity is resolved. With no task, keep decisions in the conversation and do not create a task solely for clarification; with a task, update `prd.md` after every material answer.

An explicit `$grill-me`, `$trellis-grill`, `/grilling`, or equivalent request always loads `trellis-grill`. If the plan is already clear, use its secondary challenge mode.

- **Material ambiguity remains** → resolve it with `trellis-grill` before any route classification or implementation step.
- **Active task + `prd.md` exists** → Phase 2 step 2.1. Load the step detail:
  ```bash
  py -3 ./.trellis/scripts/get_context.py --mode phase --step 2.1 --platform codex
  ```
- **Active task + no `prd.md`** → Phase 1.1. For task-lite, write a concise PRD from already-clear requirements; for full Trellis, load `trellis-brainstorm`.
- **No active task after the clarity gate** → classify risk before acting:
  - **Inline**: Q&A/read-only work, explicit commands, docs/copy/config changes, or a clear low-risk local fix. Do not create a task; read applicable rules and run proportionate verification.
  - **Task-lite**: bounded moderate-risk work where traceability helps. Create a task, write a concise PRD, then start it; do not force multi-round brainstorm or research.
  - **Full Trellis**: requirements needed substantial discovery, cross-session, cross-layer/module, shared contract/types/schema/persistence/concurrency, research-heavy, high-risk, or multi-agent work. Create a task, then load `trellis-brainstorm`.

Escalate the route if scope or risk grows. A file write by itself is not a reason to create a task, and the user does not need to provide an override phrase for inline work.

---

## Skill routing (quick reference)

| User intent | Skill |
|---|---|
| Materially unclear goal, scope, constraints, or acceptance | `trellis-grill` before route selection |
| Requirements clarified + full Trellis trigger | `trellis-brainstorm` |
| Clear bounded formal task | Concise PRD, then `task.py start` |
| Explicit challenge / pressure test of a clear plan | `trellis-grill` secondary mode |
| About to write code | `trellis-before-dev` |
| Done coding / quality check | `trellis-check` |
| Stuck / fixed same bug multiple times | `trellis-break-loop` |
| Learned something worth capturing | `trellis-update-spec` |

Full rules + anti-rationalization table in `.trellis/workflow.md`.
