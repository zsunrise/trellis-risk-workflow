# Copyright (C) 2026 trellis-risk-workflow contributors
# SPDX-License-Identifier: AGPL-3.0-only

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [string]$TemplateProjectPath,
    [string]$FromVersion,
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "lib/common.ps1")

if ($PSVersionTable.PSVersion.Major -lt 7) {
    throw "PowerShell 7 or newer is required."
}

$packageRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$manifest = Get-PackageManifest $packageRoot
$templateRoot = Resolve-ProjectRoot $TemplateProjectPath
$versionPath = Join-Path $templateRoot ".trellis/.version"
if (-not (Test-Path -LiteralPath $versionPath -PathType Leaf)) {
    throw "Template project is not initialized by Trellis: $templateRoot"
}
$newVersion = (Get-Content -LiteralPath $versionPath -Raw).Trim()
$hashesPath = Join-Path $templateRoot ".trellis/.template-hashes.json"
if (-not (Test-Path -LiteralPath $hashesPath -PathType Leaf)) {
    throw "Template hash registry is missing: $hashesPath"
}
$hashRegistry = Get-Content -LiteralPath $hashesPath -Raw | ConvertFrom-Json -AsHashtable
if (-not $hashRegistry.ContainsKey("hashes")) {
    throw "Invalid Trellis template hash registry: $hashesPath"
}

if ([string]::IsNullOrWhiteSpace($FromVersion)) {
    $availableAdapters = @($manifest.adapters)
    $FromVersion = [string]$availableAdapters[-1].trellisVersion
}
$sourceContext = Get-AdapterContext $packageRoot $manifest $FromVersion
$adapterRoot = [IO.Path]::GetFullPath((Join-Path $packageRoot "adapters/$newVersion"))
Assert-ChildPath $packageRoot $adapterRoot

if (Test-Path -LiteralPath $adapterRoot) {
    if (-not $Force) {
        throw "Adapter already exists: $adapterRoot. Use -Force only to rebuild it intentionally."
    }
    if ($PSCmdlet.ShouldProcess($adapterRoot, "Remove existing adapter scaffold")) {
        Remove-Item -LiteralPath $adapterRoot -Recurse -Force
    }
}

if (-not $PSCmdlet.ShouldProcess($adapterRoot, "Create adapter scaffold from Trellis $newVersion")) {
    return
}

$entries = [Collections.Generic.List[object]]::new()
foreach ($sourceEntry in @($sourceContext.Adapter.managedFiles)) {
    $targetRelative = [string]$sourceEntry.target
    $templateFile = [IO.Path]::GetFullPath((Join-Path $templateRoot $targetRelative))
    Assert-ChildPath $templateRoot $templateFile
    if (-not (Test-Path -LiteralPath $templateFile -PathType Leaf)) {
        Write-Warning "Skipping target absent from Trellis ${newVersion}: $targetRelative"
        continue
    }

    $normalizedTarget = $targetRelative.Replace("\", "/")
    $trackedHash = [string]$hashRegistry["hashes"][$normalizedTarget]
    $actualHash = Get-LowerSha256 $templateFile
    if ([string]::IsNullOrWhiteSpace($trackedHash) -or $trackedHash -ne $actualHash) {
        throw "Template project is not clean for ${normalizedTarget}. Initialize a disposable project and retry."
    }

    $overlayRelative = "overlay/" + $normalizedTarget
    $destination = [IO.Path]::GetFullPath((Join-Path $adapterRoot $overlayRelative))
    Assert-ChildPath $adapterRoot $destination
    New-Item -ItemType Directory -Path (Split-Path $destination -Parent) -Force | Out-Null
    Copy-Item -LiteralPath $templateFile -Destination $destination -Force
    $entries.Add([ordered]@{
        source = $overlayRelative
        target = $normalizedTarget
        baseSha256 = @($actualHash)
    })
}

$adapter = [ordered]@{
    trellisVersion = $newVersion
    upstreamTemplate = "native"
    managedFiles = @($entries)
}
$adapterPath = Join-Path $adapterRoot "adapter.json"
Write-Utf8NoBom $adapterPath (($adapter | ConvertTo-Json -Depth 20) + [Environment]::NewLine)

Write-Host "Created adapter scaffold: $adapterRoot"
Write-Host "Next: port core/risk-policy.md into the overlay, verify behavior, then register the adapter in manifest.json."
