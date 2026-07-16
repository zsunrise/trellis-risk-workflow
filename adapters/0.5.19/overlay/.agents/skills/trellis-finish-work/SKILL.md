---
name: trellis-finish-work
description: "Wrap up the current session after delivery handoff: report dirty work, archive completed formal tasks, and record session progress without forcing code commits. Use when the user asks to finish or archive the work."
---

# Finish Work

Wrap up the current session: archive the active formal task (and any other completed-but-unarchived tasks the user explicitly selects) and record the session journal. Code commits are never implicit: this skill neither requires nor creates a code commit.

## Step 1: Survey current state

```bash
py -3 ./.trellis/scripts/get_context.py --mode record
```

This prints:

- **My active tasks** — review whether any besides the current one are actually done (code merged, AC met) and should be archived this round.
- **Git status** — quick visual on what's dirty.
- **Recent commits** — include relevant hashes in the journal only when they actually belong to this task.

If `--mode record` surfaces other completed tasks not tied to the current session, surface them to the user with a one-shot confirmation: "These N tasks look done — archive them too in this round? [y/N]". Default is no; the current active task is always archived in Step 3 regardless.

## Step 2: Sanity check — classify dirty paths

Run:

```bash
git status --porcelain
```

Filter out paths under `.trellis/workspace/` and `.trellis/tasks/` — those are managed by `add_session.py` and `task.py archive` auto-commits and will appear dirty as part of this skill's own work.

For each remaining dirty path, decide whether it belongs to **the current task** or to **other parallel work** (e.g., another terminal window editing the same repo). Heuristics:

- Paths referenced in the current task's `prd.md` / `implement.jsonl` / `check.jsonl` → current task
- Paths in code areas matching the task's stated scope, or that you remember editing this session → current task
- Paths in unrelated areas you have no recollection of touching this session → other parallel work

Then report and continue:

- **Any remaining path looks like current-task work** — report it as uncommitted handoff state and continue to Step 3. Do not stage or commit it. The user's request to finish/archive authorizes task bookkeeping, not a Git commit.
- **All remaining paths look unrelated** (other parallel-window work) — report them once and continue to Step 3:
  > "FYI, dirty files outside this task's scope — leaving them for the other window: `<list>`."
- **Genuinely unsure** — classify conservatively as unrelated, leave it untouched, and say that the ownership could not be verified.

## Step 3: Archive task(s)

```bash
py -3 ./.trellis/scripts/task.py archive <task-name>
```

At minimum: the current active task (if any). Plus any extra tasks the user confirmed in Step 1. This project sets `session_auto_commit: false`, so archiving updates local Trellis state without creating a Git commit.

If there is no active task and the user did not confirm any cleanup archives, skip this step.

## Step 4: Record session journal

```bash
py -3 ./.trellis/scripts/add_session.py \
  --title "Session Title" \
  --commit "hash1,hash2" \
  --summary "Brief summary"
```

Use verified work-commit hashes when they exist; otherwise pass `--commit "-"`. Because `session_auto_commit: false`, journal recording remains local and does not create a Git commit. Never infer a commit hash from task status or dirty files.
