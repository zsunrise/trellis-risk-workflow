# Copyright (C) 2026 trellis-risk-workflow contributors
# SPDX-License-Identifier: AGPL-3.0-only

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "lib/common.ps1")

if ($PSVersionTable.PSVersion.Major -lt 7) {
    throw "PowerShell 7 or newer is required."
}

$packageRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$manifest = Get-PackageManifest $packageRoot
$declaredVersions = @($manifest.compatibility.trellisVersions | Sort-Object)
$adapterVersions = @($manifest.adapters.trellisVersion | Sort-Object)
if (($declaredVersions -join ",") -ne ($adapterVersions -join ",")) {
    throw "Compatibility versions and registered adapters do not match."
}
foreach ($descriptor in @($manifest.adapters)) {
    $context = Get-AdapterContext $packageRoot $manifest $descriptor.trellisVersion
    $targets = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in @($context.Adapter.managedFiles)) {
        if (-not $targets.Add([string]$entry.target)) {
            throw "Duplicate target in adapter $($descriptor.trellisVersion): $($entry.target)"
        }
        $source = Join-Path $context.AdapterRoot $entry.source
        if (-not (Test-Path -LiteralPath $source -PathType Leaf) -or @($entry.baseSha256).Count -eq 0) {
            throw "Incomplete adapter entry for $($entry.target) in $($descriptor.trellisVersion)."
        }
    }
}
$trellis = Get-Command trellis -ErrorAction SilentlyContinue
if ($null -eq $trellis) {
    throw "The trellis CLI is required for package tests."
}
$trellisVersion = (& $trellis.Source --version | Select-Object -First 1).Trim()
$currentAdapter = Get-AdapterContext $packageRoot $manifest $trellisVersion

$tempBase = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$tempRoot = Join-Path $tempBase ("trellis-risk-workflow-" + [guid]::NewGuid().ToString("N"))
$normalProject = Join-Path $tempRoot "normal"
$conflictProject = Join-Path $tempRoot "conflict"
$upgradeProject = Join-Path $tempRoot "upgrade"
$preparePackage = Join-Path $tempRoot "prepare-package"
$prepareProject = Join-Path $tempRoot "prepare-project"
$dirtyPrepareProject = Join-Path $tempRoot "prepare-dirty"
$stateUpgradePackage = Join-Path $tempRoot "state-upgrade-package"

function Initialize-TestProject {
    param([string]$Path)

    New-Item -ItemType Directory -Path $Path -Force | Out-Null
    Push-Location $Path
    try {
        & $trellis.Source init --codex --yes --user workflow-test --no-monorepo
        if ($LASTEXITCODE -ne 0) {
            throw "trellis init failed for $Path"
        }
    } finally {
        Pop-Location
    }
}

function Get-BackupCount {
    param([string]$ProjectPath)

    $path = Join-Path $ProjectPath ".trellis/.risk-workflow/backups"
    if (-not (Test-Path -LiteralPath $path -PathType Container)) {
        return 0
    }
    return @(Get-ChildItem -LiteralPath $path -Directory).Count
}

try {
    Initialize-TestProject $normalProject
    & (Join-Path $packageRoot "scripts/install.ps1") -ProjectPath $normalProject
    $backupCountBefore = Get-BackupCount $normalProject
    & (Join-Path $packageRoot "scripts/install.ps1") -ProjectPath $normalProject
    $backupCountAfter = Get-BackupCount $normalProject
    if ($backupCountAfter -ne $backupCountBefore) {
        throw "Idempotency test failed: the second installation created another backup."
    }

    $hooks = Get-Content -LiteralPath (Join-Path $normalProject ".codex/hooks.json") -Raw |
        ConvertFrom-Json -AsHashtable
    $hookCount = @($hooks.hooks.UserPromptSubmit.hooks.command |
        Where-Object { $_.Contains($manifest.codexHook.scriptPath, [StringComparison]::OrdinalIgnoreCase) }).Count
    if ($hookCount -ne 1) {
        throw "Hook merge test failed: expected one workflow-state hook, found $hookCount."
    }

    New-Item -ItemType Directory -Path $stateUpgradePackage -Force | Out-Null
    Get-ChildItem -LiteralPath $packageRoot -Force |
        Where-Object Name -ne ".git" |
        Copy-Item -Destination $stateUpgradePackage -Recurse -Force
    $upgradedPolicy = Join-Path $stateUpgradePackage "core/risk-policy.md"
    [IO.File]::AppendAllText(
        $upgradedPolicy,
        [Environment]::NewLine + "<!-- package state upgrade test -->" + [Environment]::NewLine,
        [Text.UTF8Encoding]::new($false)
    )
    & (Join-Path $stateUpgradePackage "scripts/install.ps1") -ProjectPath $normalProject
    if ((Get-LowerSha256 $upgradedPolicy) -ne (Get-LowerSha256 (Join-Path $normalProject ".trellis/risk-workflow/policy.md"))) {
        throw "Install-state upgrade test failed."
    }

    Initialize-TestProject $conflictProject
    $workflow = Join-Path $conflictProject ".trellis/workflow.md"
    [IO.File]::AppendAllText(
        $workflow,
        [Environment]::NewLine + "# local customization" + [Environment]::NewLine,
        [Text.UTF8Encoding]::new($false)
    )
    $blocked = $false
    try {
        & (Join-Path $packageRoot "scripts/install.ps1") `
            -ProjectPath $conflictProject `
            -SkipVerification
    } catch {
        $blocked = $_.Exception.Message.Contains("Locally modified files")
    }
    if (-not $blocked) {
        throw "Conflict test failed: a locally modified workflow was not blocked."
    }

    & (Join-Path $packageRoot "scripts/install.ps1") `
        -ProjectPath $conflictProject `
        -Force
    $backupRoot = Join-Path $conflictProject ".trellis/.risk-workflow/backups"
    $backupWorkflow = Get-ChildItem -LiteralPath $backupRoot -Recurse -File |
        Where-Object FullName -like "*\.trellis\workflow.md" |
        Select-Object -First 1
    if ($null -eq $backupWorkflow -or -not ([IO.File]::ReadAllText($backupWorkflow.FullName).Contains("# local customization"))) {
        throw "Force backup test failed: the local workflow was not preserved."
    }

    $otherDescriptor = @($manifest.adapters) |
        Where-Object trellisVersion -ne $trellisVersion |
        Select-Object -First 1
    if ($null -ne $otherDescriptor) {
        Initialize-TestProject $upgradeProject
        $otherContext = Get-AdapterContext $packageRoot $manifest $otherDescriptor.trellisVersion
        $oldWorkflowEntry = @($otherContext.Adapter.managedFiles |
            Where-Object target -eq ".trellis/workflow.md")[0]
        $oldWorkflow = Join-Path $otherContext.AdapterRoot $oldWorkflowEntry.source
        Copy-Item -LiteralPath $oldWorkflow -Destination (Join-Path $upgradeProject ".trellis/workflow.md") -Force
        & (Join-Path $packageRoot "scripts/adapt.ps1") -ProjectPath $upgradeProject
        $currentWorkflowEntry = @($currentAdapter.Adapter.managedFiles |
            Where-Object target -eq ".trellis/workflow.md")[0]
        $expected = Join-Path $currentAdapter.AdapterRoot $currentWorkflowEntry.source
        if ((Get-LowerSha256 $expected) -ne (Get-LowerSha256 (Join-Path $upgradeProject ".trellis/workflow.md"))) {
            throw "Cross-version adapter test failed."
        }
    }

    New-Item -ItemType Directory -Path $preparePackage -Force | Out-Null
    Get-ChildItem -LiteralPath $packageRoot -Force |
        Where-Object Name -ne ".git" |
        Copy-Item -Destination $preparePackage -Recurse -Force
    Initialize-TestProject $prepareProject
    $scaffoldVersion = "test-$trellisVersion"
    Write-Utf8NoBom (Join-Path $prepareProject ".trellis/.version") $scaffoldVersion
    & (Join-Path $preparePackage "scripts/prepare-upgrade.ps1") `
        -TemplateProjectPath $prepareProject `
        -FromVersion $trellisVersion
    if (-not (Test-Path -LiteralPath (Join-Path $preparePackage "adapters/$scaffoldVersion/adapter.json"))) {
        throw "Adapter scaffold test failed."
    }

    Initialize-TestProject $dirtyPrepareProject
    Write-Utf8NoBom (Join-Path $dirtyPrepareProject ".trellis/.version") "dirty-$trellisVersion"
    [IO.File]::AppendAllText(
        (Join-Path $dirtyPrepareProject ".trellis/workflow.md"),
        [Environment]::NewLine + "# dirty template" + [Environment]::NewLine,
        [Text.UTF8Encoding]::new($false)
    )
    $dirtyBlocked = $false
    try {
        & (Join-Path $preparePackage "scripts/prepare-upgrade.ps1") `
            -TemplateProjectPath $dirtyPrepareProject `
            -FromVersion $trellisVersion
    } catch {
        $dirtyBlocked = $_.Exception.Message.Contains("not clean")
    }
    if (-not $dirtyBlocked) {
        throw "Dirty adapter template test failed."
    }

    Write-Host "Package tests passed for Trellis $trellisVersion."
} finally {
    if (Test-Path -LiteralPath $tempRoot) {
        $resolvedTemp = (Resolve-Path -LiteralPath $tempRoot).Path
        if (-not $resolvedTemp.StartsWith($tempBase, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Refusing to clean a path outside the temporary directory: $resolvedTemp"
        }
        Remove-Item -LiteralPath $resolvedTemp -Recurse -Force
    }
}
