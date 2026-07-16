# Development Workflow

---

## Core Principles

1. **Plan in proportion to risk** — clarify enough to act safely; do not turn a local edit into ceremony
2. **Specs injected, not remembered** — guidelines are injected via hook/skill, not recalled from memory
3. **Persist durable context** — record decisions that must survive sessions; keep transient details in the conversation
4. **Use formal tasks selectively** — one formal task at a time; low-risk inline work does not create task debt
5. **Capture reusable learnings** — update specs only when a convention, contract, pitfall, or decision is worth preserving

---

## Trellis System

### Developer Identity

On first use, initialize your identity:

```bash
py -3 ./.trellis/scripts/init_developer.py <your-name>
```

Creates `.trellis/.developer` (gitignored) + `.trellis/workspace/<your-name>/`.

### Spec System

`.trellis/spec/` holds coding guidelines organized by package and layer.

- `.trellis/spec/<package>/<layer>/index.md` — entry point with **Pre-Development Checklist** + **Quality Check**. Actual guidelines live in the `.md` files it points to.
- `.trellis/spec/guides/index.md` — cross-package thinking guides.

```bash
py -3 ./.trellis/scripts/get_context.py --mode packages   # list packages / layers
```

**When to update spec**: new pattern/convention found · bug-fix prevention to codify · new technical decision.

### Task System

Every formal task has its own directory under `.trellis/tasks/{MM-DD-name}/` holding `prd.md`, `implement.jsonl`, `check.jsonl`, `task.json`, optional `research/`, `info.md`. Inline work intentionally has no task directory.

```bash
# Task lifecycle
py -3 ./.trellis/scripts/task.py create "<title>" [--slug <name>] [--parent <dir>]
py -3 ./.trellis/scripts/task.py start <name>          # set active task (session-scoped when available)
py -3 ./.trellis/scripts/task.py current --source      # show active task and source
py -3 ./.trellis/scripts/task.py finish                # clear active task (triggers after_finish hooks)
py -3 ./.trellis/scripts/task.py archive <name>        # move to archive/{year-month}/
py -3 ./.trellis/scripts/task.py list [--mine] [--status <s>]
py -3 ./.trellis/scripts/task.py list-archive

# Code-spec context (injected into implement/check agents via JSONL).
# `implement.jsonl` / `check.jsonl` are seeded on `task create` for sub-agent-capable
# platforms; the AI curates real spec + research entries during Phase 1.3.
py -3 ./.trellis/scripts/task.py add-context <name> <action> <file> <reason>
py -3 ./.trellis/scripts/task.py list-context <name> [action]
py -3 ./.trellis/scripts/task.py validate <name>

# Task metadata
py -3 ./.trellis/scripts/task.py set-branch <name> <branch>
py -3 ./.trellis/scripts/task.py set-base-branch <name> <branch>    # PR target
py -3 ./.trellis/scripts/task.py set-scope <name> <scope>

# Hierarchy (parent/child)
py -3 ./.trellis/scripts/task.py add-subtask <parent> <child>
py -3 ./.trellis/scripts/task.py remove-subtask <parent> <child>

# PR creation
py -3 ./.trellis/scripts/task.py create-pr [name] [--dry-run]
```

> Run `py -3 ./.trellis/scripts/task.py --help` to see the authoritative, up-to-date list.

**Current-task mechanism**: `task.py create` creates the task directory and (when session identity is available) auto-sets the per-session active-task pointer so the planning breadcrumb fires immediately. `task.py start` writes the same pointer (idempotent if already set) and flips `task.json.status` from `planning` to `in_progress`. State is stored under `.trellis/.runtime/sessions/`. If no context key is available from hook input, `TRELLIS_CONTEXT_ID`, or a platform-native session environment variable, there is no active task and `task.py start` fails with a session identity hint. `task.py finish` deletes the current session file (status unchanged). `task.py archive <task>` writes `status=completed`, moves the directory to `archive/`, and deletes any runtime session files that still point at the archived task.

### Workspace System

Records every AI session for cross-session tracking under `.trellis/workspace/<developer>/`.

- `journal-N.md` — session log. **Max 2000 lines per file**; a new `journal-(N+1).md` is auto-created when exceeded.
- `index.md` — personal index (total sessions, last active).

```bash
py -3 ./.trellis/scripts/add_session.py --title "Title" --commit "hash" --summary "Summary"
```

### Context Script

```bash
py -3 ./.trellis/scripts/get_context.py                            # full session runtime
py -3 ./.trellis/scripts/get_context.py --mode packages            # available packages + spec layers
py -3 ./.trellis/scripts/get_context.py --mode phase --step <X.Y>  # detailed guide for a workflow step
```

---

<!--
  WORKFLOW-STATE BREADCRUMB CONTRACT (read this before editing the tag blocks below)

  The 4 [workflow-state:STATUS] blocks embedded in the ## Phase Index section
  below are the SINGLE source of truth for the per-turn `<workflow-state>`
  breadcrumb that every supported AI platform's UserPromptSubmit hook
  reads. inject-workflow-state.py (Python platforms) and
  inject-workflow-state.js (OpenCode plugin) only parse them — there is no
  fallback dict baked into the scripts after v0.5.0-rc.0.

  STATUS charset: [A-Za-z0-9_-]+. When the hook can't find a tag, it
  degrades to a generic "Refer to workflow.md for current step." line —
  intentionally visible so users notice and fix a broken workflow.md.

  INVARIANT (verify with the local parser checks; upstream templates may also enforce it):
    Every workflow-walkthrough step marked `[required · once]` must have a
    matching enforcement line in its phase's [workflow-state:*] block. The
    breadcrumb is the only per-turn channel; if a mandatory step isn't
    mentioned there, the AI may silently skip it (Phase 1.3 context curation
    and Phase 3.4 delivery handoff both depend on this reinforcement).

  TAG ↔ PHASE scoping:
    [workflow-state:no_task]      → no active task; before Phase 1
    [workflow-state:planning]     → all of Phase 1 (status='planning')
    [workflow-state:in_progress]  → Phase 2 + Phase 3.1-3.4
                                    (status stays 'in_progress' from
                                    task.py start until task.py archive)
    [workflow-state:completed]    → currently DEAD: cmd_archive flips
                                    status and moves the dir in the same
                                    call, so the resolver loses the
                                    pointer (block kept for a future
                                    explicit in_progress→completed
                                    transition)

  Editing checklist:
    - When you change a [workflow-state:STATUS] block, also check the
      matching phase's `[required · once]` walkthrough steps for sync
    - For local customization, restart the AI session or invoke the hook
      directly to verify the new breadcrumb body
    - Runtime implementation: `.codex/hooks/inject-workflow-state.py`
-->

## Phase Index

```
Clarity Gate     → resolve material ambiguity before choosing Inline / Task-lite / Full
Route 0: Inline  → low-risk, clear work; read applicable rules → edit → targeted verification
Phase 1: Plan    → task-lite uses a concise PRD; full Trellis adds brainstorm + research
Phase 2: Execute → write code and pass quality checks
Phase 3: Finish  → verify, preserve valuable lessons, and hand off
```

<!-- Per-turn breadcrumb: shown when there is no active task (before Phase 1) -->

[workflow-state:no_task]
No active task. Run the Clarity Gate before choosing a route; file writes alone do not require a formal task.

**Clarity Gate** — first inspect the repository for facts that can be derived without asking. If the goal, expected outcome, scope, key constraints, or acceptance criteria still contain material ambiguity whose answers would lead to different implementations, load `trellis-grill` now. It asks one high-value question at a time with concrete options and a recommendation. Keep decisions in the conversation; do not create a task solely for clarification. Continue to route selection only after the user confirms and no implementation-direction ambiguity remains.

An explicit `$grill-me`, `$trellis-grill`, `/grilling`, or equivalent request always loads `trellis-grill`. When the requirements are already clear, treat it as the skill's secondary plan-challenge mode rather than a mandatory workflow stage.

**A Inline (default for low risk)** — Q&A/read-only work, explicit commands, docs/copy/config changes, or a clear local fix with limited blast radius. Do not create a task. Before code, read the applicable repo instructions/specs (load `trellis-before-dev` when project coding rules are relevant); after editing, run the smallest verification that proves the result.

**B Task-lite** — use when traceability helps but requirements are already clear: a bounded multi-file change, moderate regression risk, or work likely to need one short continuation. Create a task, write a concise PRD with acceptance criteria, load applicable specs, then start it. Skip multi-round brainstorm and research unless ambiguity appears. On Codex inline mode, skip JSONL curation; on sub-agent routes, curate only the context the agents actually need.

**C Full Trellis** — use when any high-risk trigger applies after clarification: requirements needed substantial discovery, cross-session work, cross-layer/cross-module behavior, shared contract/types/schema/persistence/concurrency, external technical research, significant rollback risk, or multi-agent coordination. Create a task, load `trellis-brainstorm`, persist decisions/research, configure context, then start implementation.

Escalate A → B/C if scope or risk grows. The AI may classify autonomously and should state its assumption briefly when the boundary is not obvious. Never require magic override phrases merely to use inline mode.
[/workflow-state:no_task]

### Phase 1: Plan
- 1.0 Create formal task `[required · once]` (Route B/C only; status enters planning)
- 1.1 Clarify and capture requirements `[required · once]` (resolve material ambiguity first; then task-lite PRD or full `trellis-brainstorm`)
- 1.2 Research `[on demand]` (only when repository evidence is insufficient)
- 1.3 Configure context `[required · once]` — sub-agent routes only
- 1.4 Activate task `[required · once]` (run `task.py start`; status → in_progress)
- 1.5 Completion criteria

<!-- Per-turn breadcrumb: shown throughout Phase 1 (status='planning') -->

[workflow-state:planning]
Phase 1.0 is satisfied because the formal task already exists. Classify it as task-lite or full from its risk and PRD.
Phase 1.1 (required, once): first resolve any material ambiguity in goal, outcome, scope, key constraints, or acceptance criteria with `trellis-grill`. Update `prd.md` after every material answer and continue only after the user confirms that no implementation-direction ambiguity remains. Then task-lite gets a concise PRD; full Trellis loads `trellis-brainstorm` for broader discovery and persists its decisions.
An explicit request to challenge an already-clear plan uses `trellis-grill` in its secondary pressure-test mode; it is not a fixed post-PRD stage.
Phase 1.3 (required, once for sub-agent routes): before `task.py start`, curate `implement.jsonl` / `check.jsonl` with only the spec and research files the agents need. Skip this in main-session inline mode.
Phase 1.4 (required, once): run `task.py start <task-dir>` after the selected planning depth is complete.
[/workflow-state:planning]

<!-- Per-turn breadcrumb: shown throughout Phase 1 when codex.dispatch_mode=inline.
     Codex-only opt-in alternate to [workflow-state:planning]. The main agent
     edits code directly in Phase 2, so Phase 1.3 jsonl curation is skipped —
     the inline workflow loads `trellis-before-dev` instead of injecting JSONL
     into a sub-agent. -->

[workflow-state:planning-inline]
Phase 1.0 is satisfied because the formal task already exists. Classify it as task-lite or full from its risk and PRD.
Phase 1.1 (required, once): first resolve any material ambiguity in goal, outcome, scope, key constraints, or acceptance criteria with `trellis-grill`. Update `prd.md` after every material answer and continue only after the user confirms that no implementation-direction ambiguity remains. Then task-lite gets a concise PRD; full Trellis loads `trellis-brainstorm` for broader discovery and persists its decisions.
An explicit request to challenge an already-clear plan uses `trellis-grill` in its secondary pressure-test mode; it is not a fixed post-PRD stage.
Phase 1.3 JSONL curation is skipped in inline dispatch mode — the main session loads `trellis-before-dev` directly in Phase 2.
Phase 1.4 (required, once): run `task.py start <task-dir>` after the selected planning depth is complete.
[/workflow-state:planning-inline]

### Phase 2: Execute
- 2.1 Implement `[required · repeatable]`
- 2.2 Quality check `[required · repeatable]`
- 2.3 Rollback `[on demand]`

<!-- Per-turn breadcrumb: shown while status='in_progress'.
     Scope: all of Phase 2 + Phase 3.1-3.4 (status stays 'in_progress' from
     task.py start until task.py archive; only archive flips it). The body
     therefore must cover every required step from implementation through
     delivery handoff. -->

[workflow-state:in_progress]
**Tools**: `trellis-implement` / `trellis-research` are sub-agent types only (Task/Agent tool, NOT Skill — there is no skill by these names). `trellis-update-spec` is a skill. `trellis-check` exists as both; prefer the Agent form when verifying after code changes.
**Flow**: trellis-implement → trellis-check → conditional `trellis-update-spec` → delivery handoff (Phase 3.4) → optional `/trellis:finish-work`.
**Main-session default**: dispatch the `trellis-implement` / `trellis-check` sub-agents on configured sub-agent routes. Phase 3.3 runs only when the task produced a reusable convention, contract, pitfall, or technical decision. Phase 3.4 (required, once) is a concise handoff of changed files, verification evidence, and remaining risks.
**Git boundary**: do not commit merely because implementation is complete. Commit only when the user's current request explicitly asks for it or the user approves a concrete commit plan. A dirty working tree is valid handoff state and must be reported truthfully.
**Sub-agent self-exemption**: if you are already running as `trellis-implement`, implement directly from the loaded task context and do NOT spawn another `trellis-implement`; if you are already running as `trellis-check`, review/fix directly and do NOT spawn another `trellis-check`. The default dispatch rule applies to the main session only.
**Sub-agent dispatch protocol (all platforms, all sub-agents)**: When you spawn `trellis-implement` / `trellis-check` / `trellis-research`, your dispatch prompt **MUST** start with one line: `Active task: <task path from \`task.py current\`>`. No exceptions. On class-2 platforms (codex / copilot / gemini / qoder) the sub-agent depends on this line because there is no hook to inject task context. On class-1 platforms (claude / cursor / opencode / kiro / codebuddy / droid) the line is normally redundant — the hook injects context directly — but it serves as a critical fallback when the hook fails (Windows + Claude Code PreToolUse silent skip, `--continue` resume, fork distribution, hooks disabled, etc.). For `trellis-research`, the line tells the sub-agent which `{task_dir}/research/` to write into.
Use the configured dispatch mode unless the user explicitly requests a different execution style or the task boundary makes dispatch unsafe.
[/workflow-state:in_progress]

<!-- Per-turn breadcrumb: shown while status='in_progress' when
     codex.dispatch_mode=inline. Codex-only opt-in alternate to
     [workflow-state:in_progress]. The main session edits code directly
     instead of dispatching sub-agents. -->

[workflow-state:in_progress-inline]
**Flow** (inline mode): main session loads `trellis-before-dev` → edits code → loads `trellis-check` → runs relevant lint / type-check / tests → fixes findings → conditionally updates spec → delivery handoff.
**Main-session default (inline dispatch_mode)**: the main agent edits code directly. Do NOT dispatch `trellis-implement` / `trellis-check` sub-agents. Load the `trellis-before-dev` skill before writing code; load the `trellis-check` skill before reporting completion.
Phase 3.3 is conditional: load `trellis-update-spec` only when the task produced reusable knowledge. Phase 3.4 (required, once) is a handoff of changed files, verification evidence, and remaining risks. Commit only when the user explicitly requests it or approves a concrete commit plan; uncommitted work may be handed off.
[/workflow-state:in_progress-inline]

### Phase 3: Finish
- 3.1 Quality verification `[required · repeatable]`
- 3.2 Debug retrospective `[on demand]`
- 3.3 Spec update `[when valuable]`
- 3.4 Delivery handoff `[required · once]`
- 3.5 Task wrap-up `[on request]`

<!-- Per-turn breadcrumb: shown while status='completed'.
     Currently DEAD in normal flow: cmd_archive writes status='completed' in
     the same call that moves the task dir to archive/, so the active-task
     resolver loses the pointer and the hook never fires on archived tasks.
     Block preserved for a future status-transition redesign (e.g. an
     explicit in_progress→completed command). Edit through the same spec
     channel as the live blocks. -->

[workflow-state:completed]
Delivery handoff completed. Run `/trellis:finish-work` when the user wants to archive the task and record the session.
Uncommitted code is allowed; report it clearly and never include it in an automatic task/journal commit.
`task.py archive` deletes any runtime session files that still point at the archived task.
[/workflow-state:completed]

### Rules

1. With no active task, classify the request as inline, task-lite, or full Trellis before acting
2. Inline work still loads applicable rules and runs proportionate verification; it simply skips task bookkeeping
3. Inside a formal task, identify the current Phase and run its applicable `[required]` steps in order
4. Escalate the route when scope or risk grows; phases may roll back when execution reveals a PRD defect
5. Steps tagged `[once]` are skipped if their output already exists; do not repeat ceremony

### Skill Routing

When a user request matches one of these intents, load the corresponding skill (or dispatch the corresponding sub-agent) first — do not skip skills.

[Claude Code, Cursor, OpenCode, codex-sub-agent, Kiro, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

| User intent | Route |
|---|---|
| Materially unclear goal, scope, constraints, or acceptance | `trellis-grill` before route selection; persist decisions when a task exists |
| Requirements clarified + full Trellis planning needed | `trellis-brainstorm` |
| Clear, bounded formal task | Write a concise PRD; do not force multi-round brainstorm |
| Explicit challenge or pressure test of an already-clear plan | `trellis-grill` secondary mode |
| About to write code / start implementing | Dispatch the `trellis-implement` sub-agent per Phase 2.1 |
| Finished writing / want to verify | Dispatch the `trellis-check` sub-agent per Phase 2.2 |
| Stuck / fixed same bug several times | `trellis-break-loop` |
| Reusable convention / contract / pitfall learned | `trellis-update-spec` |

**Why `trellis-before-dev` is NOT in this table:** you are not the one writing code — the `trellis-implement` sub-agent is. Sub-agent platforms get spec context via `implement.jsonl` injection / prelude, not via the main thread loading `trellis-before-dev`.

[/Claude Code, Cursor, OpenCode, codex-sub-agent, Kiro, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

[codex-inline, Kilo, Antigravity, Windsurf]

| User intent | Skill |
|---|---|
| Materially unclear goal, scope, constraints, or acceptance | `trellis-grill` before route selection; persist decisions when a task exists |
| Requirements clarified + full Trellis planning needed | `trellis-brainstorm` |
| Clear, bounded formal task | Write a concise PRD; do not force multi-round brainstorm |
| Explicit challenge or pressure test of an already-clear plan | `trellis-grill` secondary mode |
| About to write code / start implementing | `trellis-before-dev` (then implement directly in the main session) |
| Finished writing / want to verify | `trellis-check` |
| Stuck / fixed same bug several times | `trellis-break-loop` |
| Reusable convention / contract / pitfall learned | `trellis-update-spec` |

[/codex-inline, Kilo, Antigravity, Windsurf]

### DO NOT skip skills

[Claude Code, Cursor, OpenCode, codex-sub-agent, Kiro, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

| What you're thinking | Why it's wrong |
|---|---|
| "This looks local, so I can ignore project rules" | Inline changes skip task bookkeeping, not applicable specs or verification |
| "I already thought it through in plan mode" | Plan-mode output lives in memory — sub-agents can't see it; must be persisted to prd.md |
| "I already know the spec" | The spec may have been updated since you last read it; the sub-agent gets the fresh copy, you may not |
| "Code first, check later" | `trellis-check` surfaces issues you won't notice yourself; earlier is cheaper |

[/Claude Code, Cursor, OpenCode, codex-sub-agent, Kiro, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

[codex-inline, Kilo, Antigravity, Windsurf]

| What you're thinking | Why it's wrong |
|---|---|
| "Inline means no guardrails" | Inline skips task bookkeeping only; read applicable rules and verify the result |
| "This formal task is clear, but I should still run a long interview" | Task-lite needs a concise PRD, not ritual; escalate only when ambiguity or risk appears |
| "I already know the spec" | The spec may have been updated since you last read it; read again |
| "Code first, check later" | `trellis-check` surfaces issues you won't notice yourself; earlier is cheaper |

[/codex-inline, Kilo, Antigravity, Windsurf]

### Loading Step Detail

At each step, run this to fetch detailed guidance:

```bash
py -3 ./.trellis/scripts/get_context.py --mode phase --step <step>
# e.g. py -3 ./.trellis/scripts/get_context.py --mode phase --step 1.1
```

---

## Phase 1: Plan

Goal: persist only the planning depth the formal task needs, then provide the context required for safe implementation.

#### 1.0 Create formal task `[required · once]`

Run this step only for task-lite or full Trellis. Inline work never creates a task. Create the task directory (status enters `planning`, the session active-task pointer auto-targets the new task when session identity is available):

```bash
py -3 ./.trellis/scripts/task.py create "<task title>" --slug <name>
```

`--slug` is the human-readable name only. Do **not** include the `MM-DD-` date prefix; `task.py create` adds that prefix automatically.

After this command succeeds, the per-turn breadcrumb auto-switches to `[workflow-state:planning]`, telling the AI to capture either a concise task-lite PRD or the full planning artifacts.

⚠️ **Run only `create` here — do not also run `start`**. `start` flips status to `in_progress`, which switches the breadcrumb to the implementation phase before brainstorm + jsonl are done — the AI will silently skip them. Save `start` for step 1.4, after jsonl curation is complete.

Skip when `py -3 ./.trellis/scripts/task.py current --source` already points to a task.

#### 1.1 Clarify and capture requirements `[required · once]`

Run the Clarity Gate before choosing planning depth:

1. Inspect repository code, docs, configs, and conventions for derivable facts; do not ask the user for those.
2. If goal, expected outcome, scope, key constraints, or acceptance criteria still contain material ambiguity that can change the implementation direction, load `trellis-grill`.
3. Ask one high-value question at a time with concrete options and a recommendation. After every material answer, update the relevant PRD sections and its `Grilling Decisions` table.
4. Continue only after the user confirms and no material implementation-direction ambiguity remains.

Then choose the lightest adequate planning depth:

- **Task-lite**: write a concise `prd.md` containing goal, scope, acceptance criteria, verification, and explicit out-of-scope. If the user's request already resolves these, do not ask a confirmation question merely for process.
- **Full Trellis**: load `trellis-brainstorm` and explore requirements interactively. Persist decisions and update the PRD after each material answer.

An explicit request to challenge an already-clear plan also loads `trellis-grill`, but only as its secondary pressure-test mode. This is not a required post-PRD stage.

Return to Phase 1.1 whenever implementation reveals material ambiguity or risk. Upgrade task-lite to full Trellis instead of forcing a weak assumption.

#### 1.2 Research `[on demand]`

Research can happen at any time when a technical choice or external contract cannot be resolved from the repository. Task-lite normally skips this step; if substantial research becomes necessary, upgrade the task to full Trellis and persist the findings.

[Claude Code, Cursor, OpenCode, codex-sub-agent, Kiro, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

Spawn the research sub-agent:

- **Agent type**: `trellis-research`
- **Task description**: Research <specific question>
- **Key requirement**: Research output MUST be persisted to `{TASK_DIR}/research/`

[/Claude Code, Cursor, OpenCode, codex-sub-agent, Kiro, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

[codex-inline, Kilo, Antigravity, Windsurf]

Do the research in the main session directly and write findings into `{TASK_DIR}/research/`. (For `codex-inline` this avoids the `fork_turns="none"` isolation that prevents `trellis-research` sub-agents from resolving the active task path.)

[/codex-inline, Kilo, Antigravity, Windsurf]

**Research artifact conventions**:
- One file per research topic (e.g. `research/auth-library-comparison.md`)
- Record third-party library usage examples, API references, version constraints in files
- Note relevant spec file paths you discovered for later reference

Brainstorm and research can interleave freely — pause to research a technical question, then return to talk with the user.

**Key principle**: Research output must be written to files, not left only in the chat. Conversations get compacted; files don't.

#### 1.3 Configure context `[required · once]`

[Claude Code, Cursor, OpenCode, codex-sub-agent, Kiro, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

For sub-agent routes, curate `implement.jsonl` and `check.jsonl` so Phase 2 agents get the right spec context. These files were seeded on `task create` with a single self-describing `_example` line; fill only the entries the selected task depth needs.

**Location**: `{TASK_DIR}/implement.jsonl` and `{TASK_DIR}/check.jsonl` (already exist).

**Format**: one JSON object per line — `{"file": "<path>", "reason": "<why>"}`. Paths are repo-root relative.

**What to put in**:
- **Spec files** — `.trellis/spec/<package>/<layer>/index.md` and any specific guideline files (`error-handling.md`, `conventions.md`, etc.) relevant to this task
- **Research files** — `{TASK_DIR}/research/*.md` that the sub-agent will need to consult

**What NOT to put in**:
- Code files (`src/**`, `packages/**/*.ts`, etc.) — those are read by the sub-agent during implementation, not pre-registered here
- Files you're about to modify — same reason

**Split between the two files**:
- `implement.jsonl` → specs + research the implement sub-agent needs to write code correctly
- `check.jsonl` → specs for the check sub-agent (quality guidelines, check conventions, same research if needed)

**How to discover relevant specs**:

```bash
py -3 ./.trellis/scripts/get_context.py --mode packages
```

Lists every package + its spec layers with paths. Pick the entries that match this task's domain.

**How to append entries**:

Either edit the jsonl file directly in your editor, or use:

```bash
py -3 ./.trellis/scripts/task.py add-context "$TASK_DIR" implement "<path>" "<reason>"
py -3 ./.trellis/scripts/task.py add-context "$TASK_DIR" check "<path>" "<reason>"
```

Delete the seed `_example` line once real entries exist (optional — it's skipped automatically by consumers).

Skip when: `implement.jsonl` has agent-curated entries (the seed row alone doesn't count).

[/Claude Code, Cursor, OpenCode, codex-sub-agent, Kiro, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

[codex-inline, Kilo, Antigravity, Windsurf]

Skip this step. Context is loaded directly by the `trellis-before-dev` skill in Phase 2.

[/codex-inline, Kilo, Antigravity, Windsurf]

#### 1.4 Activate task `[required · once]`

Once `prd.md` is complete, no material implementation-direction ambiguity remains, and required 1.3 JSONL curation is done, flip the task status to `in_progress`:

```bash
py -3 ./.trellis/scripts/task.py start <task-dir>
```

After this command succeeds, the breadcrumb auto-switches to `[workflow-state:in_progress]`, and the rest of Phase 2 / 3 follows.

If `task.py start` errors with a session-identity message (no context key from hook input, `TRELLIS_CONTEXT_ID`, or platform-native session env), follow the hint in the error to set up session identity, then retry.

#### 1.5 Completion criteria

| Condition | Required |
|------|:---:|
| `prd.md` exists | ✅ |
| Goal, scope, acceptance criteria, and verification are explicit | ✅ |
| No material implementation-direction ambiguity remains | ✅ |
| `task.py start` has been run (status = in_progress) | ✅ |
| User decision recorded when a real preference/blocker existed | conditional |
| `research/` has artifacts (full Trellis when research was needed) | conditional |
| Grilling decisions reflected in `prd.md` when the clarity gate or explicit mode ran | conditional |
| `info.md` technical design (complex tasks) | optional |

[Claude Code, Cursor, OpenCode, codex-sub-agent, Kiro, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

| `implement.jsonl` has agent-curated entries (not just the seed row) | ✅ |

[/Claude Code, Cursor, OpenCode, codex-sub-agent, Kiro, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

---

## Phase 2: Execute

Goal: turn the prd into code that passes quality checks.

#### 2.1 Implement `[required · repeatable]`

[Claude Code, Cursor, OpenCode, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

Spawn the implement sub-agent:

- **Agent type**: `trellis-implement`
- **Task description**: Implement the requirements per prd.md, consulting materials under `{TASK_DIR}/research/`; finish by running project lint and type-check
- **Dispatch prompt guard**: Tell the spawned agent it is already the `trellis-implement` sub-agent and must implement directly, not spawn another `trellis-implement` / `trellis-check`.

The platform hook/plugin auto-handles:
- Reads `implement.jsonl` and injects the referenced spec files into the agent prompt
- Injects prd.md content

[/Claude Code, Cursor, OpenCode, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

[codex-sub-agent]

Spawn the implement sub-agent:

- **Agent type**: `trellis-implement`
- **Task description**: Implement the requirements per prd.md, consulting materials under `{TASK_DIR}/research/`; finish by running project lint and type-check
- **Dispatch prompt guard**: The prompt MUST start with `Active task: <task path>`, then explicitly say the spawned agent is already `trellis-implement` and must implement directly without spawning another `trellis-implement` / `trellis-check`.

The Codex sub-agent definition auto-handles the context load requirement:
- Resolves the active task with `task.py current --source`, then reads `prd.md` and `info.md` if present
- Reads `implement.jsonl` and requires the agent to load each referenced spec file before coding

[/codex-sub-agent]

[Kiro]

Spawn the implement sub-agent:

- **Agent type**: `trellis-implement`
- **Task description**: Implement the requirements per prd.md, consulting materials under `{TASK_DIR}/research/`; finish by running project lint and type-check
- **Dispatch prompt guard**: Tell the spawned agent it is already the `trellis-implement` sub-agent and must implement directly, not spawn another `trellis-implement` / `trellis-check`.

The platform prelude auto-handles the context load requirement:
- Reads `implement.jsonl` and injects the referenced spec files into the agent prompt
- Injects prd.md content

[/Kiro]

[codex-inline, Kilo, Antigravity, Windsurf]

1. Load the `trellis-before-dev` skill to read project guidelines
2. Read `{TASK_DIR}/prd.md` for requirements
3. Consult materials under `{TASK_DIR}/research/`
4. Implement the code per requirements
5. Run project lint and type-check

[/codex-inline, Kilo, Antigravity, Windsurf]

#### 2.2 Quality check `[required · repeatable]`

[Claude Code, Cursor, OpenCode, codex-sub-agent, Kiro, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

Spawn the check sub-agent:

- **Agent type**: `trellis-check`
- **Task description**: Review all code changes against spec and prd; fix any findings directly; ensure lint and type-check pass
- **Dispatch prompt guard**: Tell the spawned agent it is already the `trellis-check` sub-agent and must review/fix directly, not spawn another `trellis-check` / `trellis-implement`.

The check agent's job:
- Review code changes against specs
- Auto-fix issues it finds
- Run lint and typecheck to verify

[/Claude Code, Cursor, OpenCode, codex-sub-agent, Kiro, Gemini, Qoder, CodeBuddy, Copilot, Droid, Pi]

[codex-inline, Kilo, Antigravity, Windsurf]

Load the `trellis-check` skill and verify the code per its guidance:
- Spec compliance
- lint / type-check / tests
- Cross-layer consistency (when changes span layers)

If issues are found → fix → re-check, until green.

[/codex-inline, Kilo, Antigravity, Windsurf]

#### 2.3 Rollback `[on demand]`

- `check` reveals a prd defect → return to Phase 1, fix `prd.md`, then redo 2.1
- Implementation went wrong → revert code, redo 2.1
- Need more research → research (same as Phase 1.2), write findings into `research/`

---

## Phase 3: Finish

Goal: ensure code quality, capture lessons, record the work.

#### 3.1 Quality verification `[required · repeatable]`

Load the `trellis-check` skill and do a final verification:
- Spec compliance
- lint / type-check / tests
- Cross-layer consistency (when changes span layers)

If issues are found → fix → re-check, until green.

#### 3.2 Debug retrospective `[on demand]`

If this task involved repeated debugging (the same issue was fixed multiple times), load the `trellis-break-loop` skill to:
- Classify the root cause
- Explain why earlier fixes failed
- Propose prevention

The goal is to capture debugging lessons so the same class of issue doesn't recur.

#### 3.3 Spec update `[when valuable]`

Load `trellis-update-spec` only when this task produced durable knowledge that future work should execute against:

- A new or changed contract, convention, invariant, or technical decision
- A recurring pitfall with a concrete prevention mechanism
- A cross-layer rule that is not already documented

Skip this step for one-off implementation details, obvious fixes, or knowledge already captured. Do not create a spec update merely to satisfy ceremony.

#### 3.4 Delivery handoff `[required · once]`

Before reporting completion:

1. Summarize the files and behavior changed.
2. Report the exact verification commands and outcomes.
3. State any unverified area, remaining risk, or unrelated dirty work left untouched.
4. Do not commit unless the user's current request explicitly asks for a commit or the user approves a concrete commit plan.

An uncommitted working tree is a valid handoff state. Never describe work as committed, ready to merge, or pushed without corresponding Git evidence.

#### 3.5 Task wrap-up `[on request]`

When the user asks to finish/archive the formal task, run `/finish-work`. Archiving and journaling must not silently include or commit code changes.

---

## Customizing Trellis (for forks)

This section is for developers who want to modify the Trellis workflow itself. All customization is done by editing this file; the scripts are parsers only.

### Changing what a step means

Edit the corresponding step's walkthrough body in the Phase 1 / 2 / 3 sections above. **Critical constraint**: if you change a step's `[required · once]` marker or add a new `[required · once]` step, you MUST also add a matching enforcement line to that phase's `[workflow-state:STATUS]` tag block — otherwise the per-turn breadcrumb omits the reinforcement and the AI may skip the step. Verify this with the local parser checks.

All 4 tag blocks live in the `## Phase Index` section above, immediately after each phase summary:

| Scope | Corresponding tag |
|---|---|
| No active task (before Phase 1) | `[workflow-state:no_task]` (after the Phase Index ASCII art) |
| All of Phase 1 (task created → ready for implementation) | `[workflow-state:planning]` (after Phase 1 summary) |
| Phase 2 + Phase 3.1–3.4 (implementation + check + wrap-up) | `[workflow-state:in_progress]` (after Phase 2 summary) |
| After Phase 3.5 (archived) | `[workflow-state:completed]` (after Phase 3 summary; **currently DEAD**) |

### Changing the per-turn prompt text

Directly edit the body of the corresponding `[workflow-state:STATUS]` block. After editing, run `trellis update` (if you're a template maintainer) or restart your AI session (if you're customizing your own project) — no script changes required.

### Adding a custom status

Add a new block:

```
[workflow-state:my-status]
your per-turn prompt text
[/workflow-state:my-status]
```

Constraints:
- STATUS charset: `[A-Za-z0-9_-]+` (underscores and hyphens allowed, e.g. `in-review`, `blocked-by-team`)
- A lifecycle hook must write `task.json.status` to your custom value, otherwise the tag is never read
- Lifecycle hooks live in `task.json.hooks.after_*` and bind to one of `after_create / after_start / after_finish / after_archive`

### Adding a lifecycle hook

Add a `hooks` field to your `task.json`:

```json
{
  "hooks": {
    "after_finish": [
      "your-script-or-command-here"
    ]
  }
}
```

Supported events: `after_create / after_start / after_finish / after_archive`. Note that `after_finish` ≠ a status change (it only clears the active-task pointer); use `after_archive` for "task is done" notifications.

### Runtime implementation

The current project does not contain the upstream `workflow-state-contract.md`. Treat these local files as authoritative:

- `.codex/hooks/inject-workflow-state.py` — Codex parser; reads breadcrumb bodies from this file
- `.trellis/scripts/common/active_task.py` — active-task and status resolution
- `.trellis/scripts/common/workflow_phase.py` — phase section filtering and platform mode selection
