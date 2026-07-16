---
name: trellis-grill
description: "Clarify materially ambiguous goals, requirements, scope, constraints, or acceptance criteria through a relentless one-question-at-a-time interview before Trellis route selection or implementation. Use automatically when unresolved ambiguity could lead to meaningfully different implementations, and also when the user explicitly invokes $trellis-grill, $grill-me, /grilling, or asks to be grilled. Do not use for facts derivable from the repository or for clear low-risk tasks."
---

# Trellis Grill

Turn an ambiguous request into a confirmed, testable contract before planning
or implementation. Treat this as the project-local implementation of
`/grilling`; do not depend on an external `/grilling` command.

## Trigger Gate

Run automatically when unresolved ambiguity can materially change the result:

- The desired outcome or success condition is unclear.
- Scope, preserved behavior, actor, tenant, permission, or data boundaries
  permit meaningfully different implementations.
- A critical constraint or acceptance criterion is missing.
- The user explicitly invokes `$trellis-grill`, `$grill-me`, `/grilling`, or
  asks for a relentless requirements interview.

Do not run when the missing information is derivable from repository evidence,
the request is already clear and low risk, or a safe assumption would not
change behavior. Inspect first; ask only what requires user judgment.

Pressure-testing an already clear plan is a secondary mode. Enter it only when
the user explicitly asks to challenge, grill, or find holes in that plan.

## Load Context

1. Inspect relevant code, specs, configuration, and tests before asking a
   question that the repository can answer.
2. Run `py -3 ./.trellis/scripts/task.py current --source`.
3. When a task is active, read its `prd.md`, `research/`, and `info.md` if they
   exist. Use them as evolving context, not as proof that requirements are
   already clear.
4. When no task is active, keep the interview in chat. Do not create a task or
   edit files solely because clarification began.

## Run The Interview

Ask exactly one high-value question at a time. Continue until every ambiguity
that can change implementation or acceptance is resolved.

Prefer 2–3 concrete options, put the recommended option first, and explain the
decisive tradeoff briefly. Ask in this order when relevant:

1. Goal and success condition
2. In-scope and explicitly preserved behavior
3. Actor, tenant, permission, and data boundaries
4. Critical constraints and compatibility expectations
5. Read, write, async, cron, callback, and other side effects
6. Failure, rollback, recovery, and acceptance evidence

Challenge contradictions and vague words. Do not ask meta questions, repeat
settled questions, or ask the user to provide facts available in the repo.

## Persist Decisions

After every material answer:

- With an active task, immediately revise `Requirements`, `Acceptance
  Criteria`, and `Out of Scope` in `prd.md`.
- Maintain a `## Grilling Decisions` table with `Topic`, `Decision`,
  `Consequence`, and `Verification` columns.
- Without an active task, maintain the same decision matrix in the
  conversation. Persist it only after the clarified request legitimately
  selects task-lite or full Trellis.
- Replace superseded decisions instead of stacking contradictions.

## Exit And Route

Stop only when the goal and material boundaries are explicit, acceptance is
testable, no implementation-changing ambiguity remains, and the user confirms
with wording such as `确认`, `按这个`, or `开始`.

Summarize the accepted contract and remaining risks, then select the normal
Trellis route:

- Inline for clear low-risk work
- Task-lite for bounded moderate-risk work needing traceability
- Full Trellis for cross-session, cross-layer, shared-contract, research-heavy,
  or high-risk work

Return to Phase 1.1 when a formal task is needed. Do not implement code, run
`task.py start`, commit, or push inside this skill.
