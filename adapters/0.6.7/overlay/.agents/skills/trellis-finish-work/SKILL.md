---
name: trellis-finish-work
description: "Wrap up a Trellis session after delivery handoff by archiving selected tasks and recording the developer journal without implicitly committing code. Use only when the user asks to finish, archive, or record the session."
---

# Finish Work

Archive selected Trellis tasks and record the session after Phase 3.4 delivery handoff. This skill never commits code, task metadata, or journals unless the user separately requests and approves a commit.

## Preconditions

- Required implementation verification has completed, or missing verification was reported accurately.
- Phase 3.4 delivery handoff already lists changed files, verification evidence, and remaining risks.
- The user asked to finish, archive, or record the session.

If any precondition is missing, return to the relevant workflow phase instead of silently filling the gap here.

## Step 1: Survey current state

```bash
python ./.trellis/scripts/get_context.py --mode record
git status --porcelain
```

Classify dirty paths as current-task work, unrelated user/parallel work, or Trellis bookkeeping. Report unrelated work and leave it untouched. Uncommitted current-task files are allowed when Phase 3.4 already reported them; do not block archival merely because the tree is dirty.

If the context lists other tasks that appear complete, ask once whether the user wants those archived too. Default to archiving only the current task.

## Step 2: Archive selected tasks without committing

For each task the user selected:

```bash
python ./.trellis/scripts/task.py archive <task-name> --no-commit
```

Do not run `git add`, `git commit`, `git push`, amend, merge, or rebase.

## Step 3: Record the session without committing

```bash
python ./.trellis/scripts/add_session.py \
  --title "Session Title" \
  --summary "Brief summary" \
  --no-commit
```

Add `--commit "hash1,hash2"` only for commits that already exist and genuinely belong to this session. Never invent or create commit hashes during wrap-up.

## Step 4: Report outcome

Report:

- Tasks archived
- Journal path updated
- Dirty paths intentionally left uncommitted
- Any archive or journal failure

Do not describe the repository as clean, committed, pushed, or ready to merge without corresponding Git evidence.
