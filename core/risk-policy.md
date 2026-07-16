# Trellis Risk Workflow Policy

This file is the version-independent contract for the risk workflow. Version adapters translate this contract into the concrete Trellis workflow and platform entry files shipped by each supported release.

## Clarity Gate

Run the gate before selecting a route. Load `trellis-grill` only when unresolved ambiguity in the goal, expected outcome, scope, constraints, or acceptance criteria could lead to materially different implementations.

- Ask one high-value question at a time.
- Include concrete options and a recommendation.
- Resolve repository facts through inspection instead of asking the user.
- Do not create a task merely because grilling started.
- Exit after the user confirms and material implementation-direction ambiguity is gone.

An explicit request to challenge an already-clear plan may use the pressure-test mode, but that mode is never a mandatory post-planning step.

## Risk Routes

### Inline

Use for read-only work, explicit commands, documentation/configuration changes, and clear low-risk local edits.

- Do not create a Trellis task.
- Load applicable project rules before editing code.
- Run the smallest sufficient verification after changes.

### Task-lite

Use for clear, bounded medium work.

- Create a task and concise `prd.md`.
- Record goal, scope, acceptance criteria, verification, and out-of-scope.
- Do not force multi-round brainstorming, research, spec updates, or commits.

### Full Trellis

Use for unclear, cross-session, cross-layer/module, shared contract/schema/persistence/concurrency, high-risk, or multi-agent work.

- Preserve complete planning artifacts and quality gates.
- Upgrade Task-lite when scope or risk expands.
- Downgrade when the work becomes safely bounded.

## Completion Contract

- Run relevant verification before reporting completion.
- Update specs only for durable reusable contracts, conventions, decisions, or recurring pitfalls.
- Delivery handoff must list changed files, exact verification evidence, and remaining risks.
- Commit only when the user explicitly requests it or approves a concrete commit plan.
- Archiving and journaling must not implicitly commit code or Trellis bookkeeping.

## Adapter Contract

Every supported Trellis version must have an exact adapter with upstream base hashes. Installation stops when a managed target is neither a known upstream template nor a previously shipped adapter result, unless the user explicitly forces a backed-up replacement.

Adapters must preserve new upstream capabilities. Passing file-hash checks is insufficient; package tests must verify the Clarity Gate, route order, conditional spec updates, delivery handoff, no implicit commit, skill metadata, hook execution, and Trellis phase parsing.
