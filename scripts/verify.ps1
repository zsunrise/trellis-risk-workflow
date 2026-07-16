# Copyright (C) 2026 trellis-risk-workflow contributors
# SPDX-License-Identifier: AGPL-3.0-only

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath,
    [string]$PackageRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$failures = [Collections.Generic.List[string]]::new()

. (Join-Path $PSScriptRoot "lib/common.ps1")

function Add-Check {
    param([bool]$Condition, [string]$Message)

    if (-not $Condition) {
        $script:failures.Add($Message)
    }
}

function Get-StateBlock {
    param([string]$Text, [string]$State)

    $escaped = [regex]::Escape($State)
    $pattern = "(?s)\[workflow-state:$escaped\]\s*\r?\n(.*?)\r?\n\s*\[/workflow-state:$escaped\]"
    $match = [regex]::Match($Text, $pattern)
    if ($match.Success) {
        return $match.Groups[1].Value
    }
    return ""
}

function Test-SkillFrontmatter {
    param([string]$Path)

    $raw = [IO.File]::ReadAllText($Path)
    $frontmatter = [regex]::Match($raw, '(?s)\A---\r?\n(.*?)\r?\n---')
    if (-not $frontmatter.Success) {
        Add-Check $false "Missing frontmatter: $Path"
        return
    }
    $nameMatch = [regex]::Match($frontmatter.Groups[1].Value, '(?m)^name:\s*([^\r\n]+)$')
    $descMatch = [regex]::Match($frontmatter.Groups[1].Value, '(?m)^description:\s*(.+)$')
    $expected = Split-Path (Split-Path $Path -Parent) -Leaf
    $name = $nameMatch.Groups[1].Value.Trim().Trim('"')
    $description = $descMatch.Groups[1].Value.Trim().Trim('"')
    Add-Check ($name -eq $expected) "Skill name mismatch in $Path"
    Add-Check ($description.Length -ge 25 -and $description.Length -le 1024) "Invalid skill description length in $Path"
}

function Test-HookRegistration {
    param([string]$Path, [string]$Event, [string]$ScriptPath)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        Add-Check $false "Missing Codex hook config: $Path"
        return
    }
    $document = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -AsHashtable
    $found = $false
    foreach ($group in @($document["hooks"][$Event])) {
        foreach ($hook in @($group["hooks"])) {
            $command = [string]$hook["command"]
            if ($command.Contains($ScriptPath, [StringComparison]::OrdinalIgnoreCase)) {
                $found = $true
            }
        }
    }
    Add-Check $found "Codex UserPromptSubmit hook is not registered"
}

if ($PSVersionTable.PSVersion.Major -lt 7) {
    throw "PowerShell 7 or newer is required."
}

$projectRoot = Resolve-ProjectRoot $ProjectPath
$packageRoot = (Resolve-Path -LiteralPath $PackageRoot).Path
$manifest = Get-PackageManifest $packageRoot
$versionPath = Join-Path $projectRoot ".trellis/.version"
Add-Check (Test-Path -LiteralPath $versionPath -PathType Leaf) "Trellis is not initialized"

$adapterContext = $null
$managedFiles = @()
$version = ""
if (Test-Path -LiteralPath $versionPath -PathType Leaf) {
    $version = (Get-Content -LiteralPath $versionPath -Raw).Trim()
    try {
        $adapterContext = Get-AdapterContext $packageRoot $manifest $version
        $managedFiles = @(Get-EffectiveManagedFiles $packageRoot $manifest $adapterContext)
    } catch {
        Add-Check $false $_.Exception.Message
    }
}

foreach ($entry in $managedFiles) {
    $target = Join-Path $projectRoot $entry.Target
    $exists = Test-Path -LiteralPath $target -PathType Leaf
    Add-Check $exists "Missing installed file: $($entry.Target)"
    if ($exists) {
        Add-Check ((Get-LowerSha256 $entry.Source) -eq (Get-LowerSha256 $target)) "Installed file differs from package: $($entry.Target)"
    }
}

$workflowPath = Join-Path $projectRoot ".trellis/workflow.md"
if (Test-Path -LiteralPath $workflowPath -PathType Leaf) {
    $workflow = [IO.File]::ReadAllText($workflowPath)
    $noTask = Get-StateBlock $workflow "no_task"
    $planning = Get-StateBlock $workflow "planning"
    $planningInline = Get-StateBlock $workflow "planning-inline"
    Add-Check ($noTask.Contains("Clarity Gate")) "no_task is missing the Clarity Gate"
    Add-Check ($noTask.IndexOf("trellis-grill") -ge 0) "no_task does not route to trellis-grill"
    Add-Check ($noTask.IndexOf("trellis-grill") -lt $noTask.IndexOf("Inline")) "Clarity Gate must run before route selection"
    Add-Check ($planning.Contains("material ambiguity") -and $planning.Contains("trellis-grill")) "planning breadcrumb is missing grilling"
    Add-Check ($planningInline.Contains("material ambiguity") -and $planningInline.Contains("trellis-grill")) "planning-inline breadcrumb is missing grilling"

    $step11 = [regex]::Match($workflow, '(?s)#### 1\.1 .*?(?=#### 1\.2 )').Value
    $step12 = [regex]::Match($workflow, '(?s)#### 1\.2 .*?(?=#### 1\.3 )').Value
    Add-Check ($step11.Contains("trellis-grill") -and $step11.Contains("user confirms")) "Phase 1.1 clarity contract is incomplete"
    Add-Check (-not [regex]::IsMatch($step12, 'trellis-grill|plan grilling', 'IgnoreCase')) "Phase 1.2 still contains plan grilling"
    Add-Check ($workflow.Contains("Delivery handoff")) "Phase 3.4 is not a delivery handoff"
    Add-Check ($workflow.Contains('Spec update `[when valuable]`')) "Spec update is not conditional"
    Add-Check ([regex]::IsMatch($workflow, "Commit only when (the user explicitly requests|the user's current request explicitly asks)", 'IgnoreCase')) "Explicit commit boundary is missing"
    Add-Check (-not [regex]::IsMatch($workflow, 'never implicit|after a proposal exists|grilling only by explicit', 'IgnoreCase')) "Old grilling semantics remain"
}

$skillFiles = $managedFiles |
    Where-Object { $_.Target -like ".agents/skills/*/SKILL.md" } |
    ForEach-Object { Join-Path $projectRoot $_.Target }
foreach ($skillFile in $skillFiles) {
    Test-SkillFrontmatter $skillFile
}

$metadataPath = Join-Path $projectRoot ".agents/skills/trellis-grill/agents/openai.yaml"
if (Test-Path -LiteralPath $metadataPath -PathType Leaf) {
    $metadata = [IO.File]::ReadAllText($metadataPath)
    Add-Check ([regex]::IsMatch($metadata, '(?m)^\s*allow_implicit_invocation:\s*true\s*$')) "trellis-grill implicit invocation is disabled"
}

$finishPath = Join-Path $projectRoot ".agents/skills/trellis-finish-work/SKILL.md"
if (Test-Path -LiteralPath $finishPath -PathType Leaf) {
    $finish = [IO.File]::ReadAllText($finishPath)
    Add-Check ([regex]::IsMatch($finish, 'without (forcing|implicitly) committing|never implicit|neither requires nor creates', 'IgnoreCase')) "finish-work does not preserve the no-implicit-commit boundary"
    Add-Check (-not $finish.Contains("Code commits are NOT done here — those happen in workflow Phase 3.4")) "finish-work still requires pre-archive commits"
}

$configPath = Join-Path $projectRoot ".trellis/config.yaml"
if (Test-Path -LiteralPath $configPath -PathType Leaf) {
    $config = [IO.File]::ReadAllText($configPath)
    Add-Check ([regex]::IsMatch($config, '(?m)^\s*session_auto_commit:\s*false\s*$')) "session_auto_commit must be false"
}

$hooksPath = Join-Path $projectRoot ".codex/hooks.json"
Test-HookRegistration $hooksPath $manifest.codexHook.event $manifest.codexHook.scriptPath

$python = Get-Command py -ErrorAction SilentlyContinue
Add-Check ($null -ne $python) "Python launcher 'py' is required"
if ($null -ne $python) {
    $hookPath = Join-Path $projectRoot ".codex/hooks/inject-workflow-state.py"
    & $python.Source -3 -c "from pathlib import Path; import sys; p=Path(sys.argv[1]); compile(p.read_text(encoding='utf-8'), str(p), 'exec')" $hookPath
    Add-Check ($LASTEXITCODE -eq 0) "Codex hook has invalid Python syntax"

    $getContext = Join-Path $projectRoot ".trellis/scripts/get_context.py"
    Push-Location $projectRoot
    try {
        $phase11 = (& $python.Source -3 $getContext --mode phase --step 1.1 --platform codex 2>&1 | Out-String)
        Add-Check ($LASTEXITCODE -eq 0 -and $phase11.Contains("trellis-grill")) "Phase 1.1 context output is invalid"
        $phase12 = (& $python.Source -3 $getContext --mode phase --step 1.2 --platform codex 2>&1 | Out-String)
        Add-Check ($LASTEXITCODE -eq 0 -and $phase12.Contains("Research")) "Phase 1.2 context output is invalid"
    } finally {
        Pop-Location
    }

    $payload = @{ cwd = $projectRoot; session_id = "risk-workflow-verification"; _trellis_platform = "codex" } |
        ConvertTo-Json -Compress
    $hookOutput = ($payload | & $python.Source -3 -X utf8 $hookPath 2>&1 | Out-String)
    Add-Check ($LASTEXITCODE -eq 0 -and $hookOutput.Contains("workflow-state")) "Codex hook runtime check failed"
    if ($hookOutput.Contains("Status: no_task")) {
        Add-Check ($hookOutput.Contains("Clarity Gate")) "Runtime no_task output is missing the Clarity Gate"
    }
}

$markdownFiles = $managedFiles |
    Where-Object { $_.Target.EndsWith(".md") } |
    ForEach-Object { Join-Path $projectRoot $_.Target }
foreach ($path in $markdownFiles) {
    $raw = [IO.File]::ReadAllText($path)
    $fenceCount = [regex]::Matches($raw, '(?m)^\x60{3}').Count
    Add-Check (($fenceCount % 2) -eq 0) "Unbalanced Markdown fences: $path"
    Add-Check (-not [regex]::IsMatch($raw, '(?m)[ \t]+$')) "Trailing whitespace: $path"
}

if ($failures.Count -gt 0) {
    $details = $failures | ForEach-Object { "  - $_" }
    $newline = [Environment]::NewLine
    throw "Verification failed:$newline$($details -join $newline)"
}

Write-Host "Verification passed for trellis-risk-workflow $($manifest.version) on Trellis $version."
