# Copyright (C) 2026 trellis-risk-workflow contributors
# SPDX-License-Identifier: AGPL-3.0-only

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath,
    [switch]$Force,
    [switch]$SkipVerification
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "lib/common.ps1")

function Backup-File {
    param([string]$ProjectRoot, [string]$BackupRoot, [string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return
    }
    $relative = [IO.Path]::GetRelativePath($ProjectRoot, $Path)
    $destination = Join-Path $BackupRoot $relative
    New-Item -ItemType Directory -Path (Split-Path $destination -Parent) -Force | Out-Null
    Copy-Item -LiteralPath $Path -Destination $destination -Force
}

function Get-PatchedConfigText {
    param([string]$Path)

    $content = [IO.File]::ReadAllText($Path)
    $pattern = '(?m)^([ \t]*)session_auto_commit[ \t]*:[^\r\n]*(\r?)$'
    if ([regex]::IsMatch($content, $pattern)) {
        return [regex]::Replace(
            $content,
            $pattern,
            { param($match) "$($match.Groups[1].Value)session_auto_commit: false$($match.Groups[2].Value)" },
            1
        )
    }
    $trimmed = $content.TrimEnd([char]13, [char]10)
    return $trimmed + [Environment]::NewLine + [Environment]::NewLine +
        "# Added by trellis-risk-workflow" + [Environment]::NewLine +
        "session_auto_commit: false" + [Environment]::NewLine
}

function Get-PatchedHooksJson {
    param(
        [string]$Path,
        [string]$Event,
        [string]$ScriptPath,
        [string]$Command,
        [int]$Timeout
    )

    $document = if (Test-Path -LiteralPath $Path) {
        Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -AsHashtable
    } else {
        [ordered]@{ hooks = [ordered]@{} }
    }
    if (-not $document.ContainsKey("hooks")) {
        $document["hooks"] = [ordered]@{}
    }
    $hooks = $document["hooks"]
    if ($hooks -isnot [Collections.IDictionary]) {
        throw "Invalid hooks object in $Path"
    }
    $groups = if ($hooks.Contains($Event)) { @($hooks[$Event]) } else { @() }
    foreach ($group in $groups) {
        if ($group -isnot [Collections.IDictionary] -or -not $group.Contains("hooks")) {
            continue
        }
        foreach ($hook in @($group["hooks"])) {
            if ($hook -isnot [Collections.IDictionary]) {
                continue
            }
            $existingCommand = [string]$hook["command"]
            if ($existingCommand.Contains($ScriptPath, [StringComparison]::OrdinalIgnoreCase)) {
                return $null
            }
        }
    }
    $newGroup = [ordered]@{
        hooks = @([ordered]@{ type = "command"; command = $Command; timeout = $Timeout })
    }
    $hooks[$Event] = @($groups) + @($newGroup)
    return ($document | ConvertTo-Json -Depth 20) + [Environment]::NewLine
}

if ($PSVersionTable.PSVersion.Major -lt 7) {
    throw "PowerShell 7 or newer is required."
}

$packageRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$manifest = Get-PackageManifest $packageRoot
$projectRoot = Resolve-ProjectRoot $ProjectPath
$versionPath = Join-Path $projectRoot ".trellis/.version"
$configPath = Join-Path $projectRoot ".trellis/config.yaml"

if (-not (Test-Path -LiteralPath $versionPath -PathType Leaf)) {
    throw "Trellis is not initialized. Run trellis init --codex first."
}
if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
    throw "Missing Trellis config: $configPath"
}

$trellisVersion = (Get-Content -LiteralPath $versionPath -Raw).Trim()
$adapterContext = Get-AdapterContext $packageRoot $manifest $trellisVersion
$managedFiles = @(Get-EffectiveManagedFiles $packageRoot $manifest $adapterContext)
$statePath = Join-Path $projectRoot ".trellis/.risk-workflow/install-state.json"
$previousState = if (Test-Path -LiteralPath $statePath -PathType Leaf) {
    Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
} else {
    $null
}
$previousHashes = @{}
$installedFilesProperty = if ($null -ne $previousState) {
    $previousState.PSObject.Properties["installedFiles"]
} else {
    $null
}
if ($null -ne $installedFilesProperty -and $null -ne $installedFilesProperty.Value) {
    foreach ($installedFile in @($installedFilesProperty.Value)) {
        $previousHashes[[string]$installedFile.target] = [string]$installedFile.sha256
    }
}
$conflicts = [Collections.Generic.List[string]]::new()
$plans = foreach ($entry in $managedFiles) {
    $source = $entry.Source
    $target = [IO.Path]::GetFullPath((Join-Path $projectRoot $entry.Target))
    Assert-ChildPath $packageRoot $source
    Assert-ChildPath $projectRoot $target
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
        throw "Package file is missing: $source"
    }

    $desiredHash = Get-LowerSha256 $source
    $status = "create"
    if (Test-Path -LiteralPath $target -PathType Leaf) {
        $actualHash = Get-LowerSha256 $target
        $knownDesired = if ($entry.Kind -eq "adapter") {
            @(Get-KnownDesiredHashes $packageRoot $manifest $entry.Target)
        } else {
            @()
        }
        if ($actualHash -eq $desiredHash) {
            $status = "unchanged"
        } elseif (@($entry.BaseSha256) -contains $actualHash) {
            $status = "replace-base"
        } elseif ($previousHashes.ContainsKey($entry.Target) -and $previousHashes[$entry.Target] -eq $actualHash) {
            $status = "replace-package"
        } elseif ($knownDesired -contains $actualHash) {
            $status = "replace-upgrade"
        } elseif ($Force) {
            $status = "replace-forced"
        } else {
            $status = "conflict"
            $conflicts.Add($entry.Target)
        }
    }
    [pscustomobject]@{ Entry = $entry; Source = $source; Target = $target; Status = $status }
}

if ($conflicts.Count -gt 0) {
    $list = $conflicts | ForEach-Object { "  - $_" }
    $newline = [Environment]::NewLine
    throw "Locally modified files would be overwritten:$newline$($list -join $newline)$newline" +
        "Review them or rerun with -Force."
}

$patchedConfig = Get-PatchedConfigText $configPath
$currentConfig = [IO.File]::ReadAllText($configPath)
$configChanged = -not [string]::Equals($patchedConfig, $currentConfig, [StringComparison]::Ordinal)
$hooksPath = Join-Path $projectRoot ".codex/hooks.json"
$hookArguments = @{
    Path = $hooksPath
    Event = $manifest.codexHook.event
    ScriptPath = $manifest.codexHook.scriptPath
    Command = $manifest.codexHook.command
    Timeout = $manifest.codexHook.timeout
}
$patchedHooks = Get-PatchedHooksJson @hookArguments
$hooksChanged = $null -ne $patchedHooks
$fileChanges = @($plans | Where-Object Status -ne "unchanged")
$stateNeedsUpdate = $null -eq $previousState -or
    $previousState.packageVersion -ne $manifest.version -or
    $previousState.trellisVersion -ne $trellisVersion -or
    $null -eq $installedFilesProperty
$needsWrite = $fileChanges.Count -gt 0 -or $configChanged -or $hooksChanged -or $stateNeedsUpdate

if (-not $needsWrite) {
    Write-Host "trellis-risk-workflow $($manifest.version) is already installed for Trellis $trellisVersion."
} elseif ($PSCmdlet.ShouldProcess($projectRoot, "Install Trellis $trellisVersion adapter")) {
    $timestamp = Get-Date -Format "yyyyMMdd-HHmmss-fff"
    $backupRoot = Join-Path $projectRoot ".trellis/.risk-workflow/backups/$timestamp"
    $changedPaths = [Collections.Generic.List[string]]::new()

    foreach ($plan in $fileChanges) {
        Backup-File $projectRoot $backupRoot $plan.Target
        New-Item -ItemType Directory -Path (Split-Path $plan.Target -Parent) -Force | Out-Null
        Copy-Item -LiteralPath $plan.Source -Destination $plan.Target -Force
        $changedPaths.Add($plan.Entry.Target)
    }
    if ($configChanged) {
        Backup-File $projectRoot $backupRoot $configPath
        Write-Utf8NoBom $configPath $patchedConfig
        $changedPaths.Add(".trellis/config.yaml")
    }
    if ($hooksChanged) {
        Backup-File $projectRoot $backupRoot $hooksPath
        New-Item -ItemType Directory -Path (Split-Path $hooksPath -Parent) -Force | Out-Null
        Write-Utf8NoBom $hooksPath $patchedHooks
        $changedPaths.Add(".codex/hooks.json")
    }

    $installedFiles = foreach ($entry in $managedFiles) {
        [ordered]@{ target = $entry.Target; sha256 = Get-LowerSha256 $entry.Source }
    }
    $hasBackups = $fileChanges.Count -gt 0 -or $configChanged -or $hooksChanged
    $state = [ordered]@{
        packageVersion = $manifest.version
        trellisVersion = $trellisVersion
        adapter = $adapterContext.Descriptor.path
        installedAt = (Get-Date).ToUniversalTime().ToString("o")
        backupPath = if ($hasBackups) { [IO.Path]::GetRelativePath($projectRoot, $backupRoot) } else { $null }
        changedFiles = @($changedPaths)
        installedFiles = @($installedFiles)
    }
    New-Item -ItemType Directory -Path (Split-Path $statePath -Parent) -Force | Out-Null
    Write-Utf8NoBom $statePath (($state | ConvertTo-Json -Depth 10) + [Environment]::NewLine)
    Write-Host "Installed trellis-risk-workflow $($manifest.version) for Trellis $trellisVersion."
    if ($hasBackups) {
        Write-Host "Backup: $backupRoot"
    }
}

if (-not $SkipVerification -and -not $WhatIfPreference) {
    & (Join-Path $packageRoot "scripts/verify.ps1") -ProjectPath $projectRoot -PackageRoot $packageRoot
}
