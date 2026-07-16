# Copyright (C) 2026 trellis-risk-workflow contributors
# SPDX-License-Identifier: AGPL-3.0-only

[CmdletBinding()]
param(
    [string]$FromVersion = "0.5.19",
    [string]$ToVersion = "0.6.7"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "lib/common.ps1")

if ($PSVersionTable.PSVersion.Major -lt 7) {
    throw "PowerShell 7 or newer is required."
}
if ($FromVersion -eq $ToVersion) {
    throw "FromVersion and ToVersion must differ."
}

$packageRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$manifest = Get-PackageManifest $packageRoot
$null = Get-AdapterContext $packageRoot $manifest $FromVersion
$targetAdapter = Get-AdapterContext $packageRoot $manifest $ToVersion
$npm = Get-Command npm -ErrorAction SilentlyContinue
if ($null -eq $npm) {
    throw "npm is required for cross-version tests."
}

$tempBase = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$tempRoot = Join-Path $tempBase ("trellis-risk-upgrade-" + [guid]::NewGuid().ToString("N"))
$fromPrefix = Join-Path $tempRoot "cli-from"
$toPrefix = Join-Path $tempRoot "cli-to"
$projectRoot = Join-Path $tempRoot "project"

function Install-TestCli {
    param([string]$Prefix, [string]$Version)

    & $npm.Source install `
        --prefix $Prefix `
        "@mindfoldhq/trellis@$Version" `
        --ignore-scripts `
        --no-audit `
        --no-fund | Out-Host
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to install Trellis $Version for upgrade testing."
    }
    return Join-Path $Prefix "node_modules/.bin/trellis.cmd"
}

try {
    New-Item -ItemType Directory -Path $projectRoot -Force | Out-Null
    $fromCli = Install-TestCli $fromPrefix $FromVersion
    $toCli = Install-TestCli $toPrefix $ToVersion

    Push-Location $projectRoot
    try {
        & $fromCli init --codex --yes --user upgrade-test --no-monorepo
        if ($LASTEXITCODE -ne 0) {
            throw "Trellis $FromVersion init failed."
        }
        & (Join-Path $packageRoot "scripts/install.ps1") -ProjectPath $projectRoot
        & $toCli update --create-new
        if ($LASTEXITCODE -ne 0) {
            throw "Trellis update to $ToVersion failed."
        }
    } finally {
        Pop-Location
    }

    $actualVersion = (Get-Content -LiteralPath (Join-Path $projectRoot ".trellis/.version") -Raw).Trim()
    if ($actualVersion -ne $ToVersion) {
        throw "Expected project version $ToVersion, found $actualVersion."
    }
    if (-not (Test-Path -LiteralPath (Join-Path $projectRoot ".trellis/workflow.md.new"))) {
        throw "Expected Trellis update to preserve the old workflow and create workflow.md.new."
    }

    & (Join-Path $packageRoot "scripts/adapt.ps1") -ProjectPath $projectRoot
    $hookEntry = @($targetAdapter.Adapter.managedFiles |
        Where-Object target -eq ".codex/hooks/inject-workflow-state.py")[0]
    if ($null -ne $hookEntry) {
        $expectedHook = Join-Path $targetAdapter.AdapterRoot $hookEntry.source
        $actualHook = Join-Path $projectRoot $hookEntry.target
        if ((Get-LowerSha256 $expectedHook) -ne (Get-LowerSha256 $actualHook)) {
            throw "Target Trellis hook was not adopted."
        }
    }

    Write-Host "Cross-version test passed: $FromVersion -> $ToVersion."
} finally {
    if (Test-Path -LiteralPath $tempRoot) {
        $resolvedTemp = (Resolve-Path -LiteralPath $tempRoot).Path
        if (-not $resolvedTemp.StartsWith($tempBase, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Refusing to clean a path outside the temporary directory: $resolvedTemp"
        }
        Remove-Item -LiteralPath $resolvedTemp -Recurse -Force
    }
}
