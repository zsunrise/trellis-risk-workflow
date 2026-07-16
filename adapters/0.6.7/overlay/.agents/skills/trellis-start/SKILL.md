---
name: trellis-start
description: "Initializes an AI development session by reading workflow guides, developer identity, git status, active tasks, and project guidelines from .trellis/. Classifies incoming tasks and routes to brainstorm, direct edit, or task workflow. Use when beginning a new coding session, resuming work, starting a new task, or re-establishing project context."
---

# Start Session

Initialize a Trellis-managed development session. This platform has no session-start hook, so manually load the equivalent compact context by following these steps.

---

## Step 1: Current state
Identity, git status, current task, active tasks, journal location.

```bash
python ./.trellis/scripts/get_context.py
```

If this output includes a line beginning `Trellis update available:`, copy the full line verbatim when summarizing session context. Do not shorten operational command hints.

## Step 2: Workflow overview
Compact Phase Index, request triage rules, planning artifact contract, and the step-detail command.

```bash
python ./.trellis/scripts/get_context.py --mode phase
```

Full guide in `.trellis/workflow.md` (read on demand).

## Step 3: Guideline indexes
Discover packages + spec layers, then read each relevant index file.

```bash
python ./.trellis/scripts/get_context.py --mode packages
cat .trellis/spec/guides/index.md
cat .trellis/spec/<package>/<layer>/index.md   # for each relevant layer
```

Index files list the specific guideline docs to read when you actually start coding.

## Step 4: Decide next action
From Step 1 you know the current task and status. Check the task directory:

- **Active task status `planning` + material ambiguity remains** → Phase 1.1. Load `trellis-grill`, ask one high-value question at a time, and persist each material answer.
- **Active task status `planning` + clear Task-lite scope** → stay in Phase 1. A concise `prd.md` can be enough; do not force brainstorm or research.
- **Active task status `planning` + clear Full Trellis scope** → load `trellis-brainstorm`; complex work needs `prd.md`, `design.md`, and `implement.md`.
- **Active task status `in_progress`** → Phase 2 step 2.1. Load the step detail:
  ```bash
  python ./.trellis/scripts/get_context.py --mode phase --step 2.1 --platform codex
  ```
- **No active task** → run the Clarity Gate before classifying. Material ambiguity loads `trellis-grill` without creating a task. Then choose Inline for clear low-risk work, Task-lite for clear bounded medium work, or Full Trellis for high-risk/long-running work. Create a task only for the latter two routes.

---

## Skill routing (quick reference)

| User intent | Skill |
|---|---|
| Materially ambiguous goal, scope, constraint, or acceptance | `trellis-grill` |
| Clear complex feature planning | `trellis-brainstorm` |
| About to write code | `trellis-before-dev` |
| Done coding / quality check | `trellis-check` |
| Stuck / fixed same bug multiple times | `trellis-break-loop` |
| Learned a durable contract, convention, or pitfall | `trellis-update-spec` |

Full rules + anti-rationalization table in `.trellis/workflow.md`.
