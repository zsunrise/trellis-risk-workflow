# Changelog

All notable changes to this project are documented here.

## 0.2.0 - 2026-07-15

- Split the workflow into a version-independent core and exact Trellis adapters.
- Add a Trellis 0.6.7 adapter while retaining 0.5.19 support.
- Add safe cross-version adaptation for previously shipped workflow files.
- Add `adapt.ps1` and `prepare-upgrade.ps1` maintenance entry points.
- Preserve upstream hook commands without duplicate registration.
- Expand tests to cover adapter upgrades, a real Trellis update, and CI matrices for every supported version.
- Document the repeatable Trellis upgrade and adapter publication workflow.

## 0.1.0 - 2026-07-15

- Add the Codex and Trellis 0.5.19 workflow overlay.
- Add ambiguity-first `trellis-grill` routing.
- Add version and upstream-template hash checks.
- Add local-change conflict protection and backups.
- Add installation, verification, idempotency, and conflict tests.
- Add Chinese and English documentation.
