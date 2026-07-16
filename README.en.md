# Trellis Risk Workflow

[简体中文](README.md)

A risk-tiered Trellis workflow for Codex. It keeps planning, project-spec loading, and quality gates for complex work while allowing clear low-risk work to take a shorter route.

Key behavior:

- Run a Clarity Gate before choosing Inline, Task-lite, or Full Trellis.
- Invoke `trellis-grill` only when material ambiguity can change the implementation direction.
- Ask one high-value question at a time until the user confirms the contract.
- Update specs only for durable reusable knowledge.
- Never infer a code commit from completion, archival, or journaling.
- Preserve new Trellis capabilities through exact version adapters instead of carrying one old template forever.

## Compatibility

| Component | Supported |
|---|---|
| Trellis | `0.5.19`, `0.6.7` |
| Platform | Codex |
| PowerShell | 7+ |
| Python launcher | Windows `py -3` |

Unsupported Trellis versions are rejected. A version is added only after its adapter passes behavioral tests.

## Architecture

```text
core/risk-policy.md                 version-independent behavior contract
core/.agents/skills/trellis-grill/  project-local skill not owned by Trellis update
adapters/<version>/adapter.json     exact upstream template hashes
adapters/<version>/overlay/         adapted files based on that release
```

The generated files inside a target project are installation output. This repository's `core/` and `adapters/` directories are the source of truth. The installer never edits `.trellis/.template-hashes.json`.

## Install

~~~powershell
npm install -g @mindfoldhq/trellis@0.6.7
cd D:\projects\your-project
trellis init --codex --yes --user your-name

pwsh -File .\trellis-risk-workflow\scripts\install.ps1 `
  -ProjectPath D:\projects\your-project
~~~

Codex 0.129+ also requires `features.hooks = true` in `~/.codex/config.toml` and one `/hooks` approval for the project's `UserPromptSubmit` hook.

Backups and install state are stored under `.trellis/.risk-workflow/` in the target project.

## Upgrade Trellis safely

~~~powershell
cd D:\projects\your-project
trellis update --dry-run
trellis update --create-new

pwsh -File D:\projects\trellis-risk-workflow\scripts\adapt.ps1 `
  -ProjectPath D:\projects\your-project
~~~

If Trellis reports a pending breaking migration, review it first and then run `trellis update --create-new --migrate`. Adapters preserve workflow semantics; they do not replace Trellis directory rename/delete migrations.

The adapter is selected from `.trellis/.version`. Exact upstream templates and previously shipped adapter outputs are safe replacement bases. Unknown local modifications stop the operation before writes; `-Force` remains an explicit, backed-up override.

If no adapter exists for the new version, keep the `.new` files and wait for compatibility or create an adapter. Do not merely extend the version allowlist.

## Prepare a new adapter

Initialize a clean project with the new Trellis release, then run:

~~~powershell
npm install -g @mindfoldhq/trellis@<new-version>
New-Item -ItemType Directory -Path D:\temp\clean-trellis-project
Set-Location D:\temp\clean-trellis-project
trellis init --codex --yes --user adapter-maintainer

Set-Location D:\projects\trellis-risk-workflow
pwsh -File .\scripts\prepare-upgrade.ps1 `
  -TemplateProjectPath D:\temp\clean-trellis-project `
  -FromVersion 0.6.7
~~~

The script copies clean templates and records base hashes, but does not advertise support. Port `core/risk-policy.md`, preserve upstream features, register the adapter in `manifest.json`, run tests, and update release notes before publishing.

See [`docs/upgrade.md`](docs/upgrade.md) for the full maintenance runbook and conflict matrix.

## Verify and test

~~~powershell
pwsh -File .\scripts\verify.ps1 -ProjectPath D:\projects\your-project
pwsh -File .\scripts\test-package.ps1
pwsh -File .\scripts\test-upgrade.ps1 -FromVersion 0.5.19 -ToVersion 0.6.7
~~~

Package tests cover the currently installed Trellis version. Upgrade tests install isolated CLI versions and execute a real `trellis update`. GitHub Actions tests every advertised version and the supported upgrade chain.

## Excluded project state

Tasks, runtime state, developer identity, journals, and project-specific specs are never copied.

## License and attribution

This project contains modified templates from supported releases of [Mindfold Trellis](https://github.com/mindfold-ai/trellis). Both upstream Trellis and this project use [GNU AGPL-3.0-only](LICENSE). See [NOTICE.md](NOTICE.md).
