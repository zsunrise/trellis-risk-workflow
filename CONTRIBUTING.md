# Contributing

Contributions are welcome.

## Development requirements

- PowerShell 7+
- Node.js 18.17+
- A Trellis version listed in `manifest.json`
- Windows Python launcher with Python 3

## Before opening a pull request

Run:

~~~powershell
pwsh -File .\scripts\test-package.ps1
pwsh -File .\scripts\test-upgrade.ps1 -FromVersion 0.5.19 -ToVersion 0.6.7
~~~

Keep changes scoped:

- Version-independent behavior belongs in `core/risk-policy.md` or the project-local `trellis-grill` skill.
- Version-specific workflow semantics belong in `adapters/<version>/overlay/`.
- Skill routing changes must stay consistent across every adapter that remains supported.
- Do not add tasks, runtime state, developer identity, workspace journals, or project-specific specs.
- Generate new base hashes from a clean Trellis project with `prepare-upgrade.ps1`.
- Do not register a new adapter in `manifest.json` until its behavior and upstream features have been reviewed.
- Record user-visible changes in `CHANGELOG.md`.

By contributing, you agree that your contribution is licensed under `AGPL-3.0-only`.
