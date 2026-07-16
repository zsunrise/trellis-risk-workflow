# Copyright (C) 2026 trellis-risk-workflow contributors
# SPDX-License-Identifier: AGPL-3.0-only

Set-StrictMode -Version Latest

function Resolve-ProjectRoot {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        throw "Project path does not exist: $Path"
    }
    return (Resolve-Path -LiteralPath $Path).Path
}

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)

    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Assert-ChildPath {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$Candidate
    )

    $separator = [IO.Path]::DirectorySeparatorChar
    $prefix = $Root.TrimEnd($separator) + $separator
    if (-not $Candidate.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Path escapes the expected root: $Candidate"
    }
}

function Write-Utf8NoBom {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Content
    )

    [IO.File]::WriteAllText($Path, $Content, [Text.UTF8Encoding]::new($false))
}

function Get-PackageManifest {
    param([Parameter(Mandatory = $true)][string]$PackageRoot)

    $path = Join-Path $PackageRoot "manifest.json"
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Package manifest is missing: $path"
    }
    return Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
}

function Get-AdapterContext {
    param(
        [Parameter(Mandatory = $true)][string]$PackageRoot,
        [Parameter(Mandatory = $true)]$Manifest,
        [Parameter(Mandatory = $true)][string]$TrellisVersion
    )

    $descriptor = @($Manifest.adapters) |
        Where-Object trellisVersion -eq $TrellisVersion |
        Select-Object -First 1
    if ($null -eq $descriptor) {
        $supported = @($Manifest.adapters.trellisVersion) -join ", "
        throw "Unsupported Trellis version $TrellisVersion. Supported: $supported"
    }

    $adapterPath = [IO.Path]::GetFullPath((Join-Path $PackageRoot $descriptor.path))
    Assert-ChildPath $PackageRoot $adapterPath
    if (-not (Test-Path -LiteralPath $adapterPath -PathType Leaf)) {
        throw "Adapter manifest is missing: $adapterPath"
    }
    $adapter = Get-Content -LiteralPath $adapterPath -Raw | ConvertFrom-Json
    if ($adapter.trellisVersion -ne $TrellisVersion) {
        throw "Adapter version mismatch in $adapterPath"
    }

    return [pscustomobject]@{
        Descriptor = $descriptor
        Adapter = $adapter
        AdapterPath = $adapterPath
        AdapterRoot = Split-Path $adapterPath -Parent
    }
}

function Get-EffectiveManagedFiles {
    param(
        [Parameter(Mandatory = $true)][string]$PackageRoot,
        [Parameter(Mandatory = $true)]$Manifest,
        [Parameter(Mandatory = $true)]$AdapterContext
    )

    $results = [Collections.Generic.List[object]]::new()
    foreach ($entry in @($AdapterContext.Adapter.managedFiles)) {
        $results.Add([pscustomobject]@{
            Source = [IO.Path]::GetFullPath((Join-Path $AdapterContext.AdapterRoot $entry.source))
            Target = [string]$entry.target
            BaseSha256 = @($entry.baseSha256)
            Kind = "adapter"
        })
    }
    foreach ($entry in @($Manifest.coreFiles)) {
        $results.Add([pscustomobject]@{
            Source = [IO.Path]::GetFullPath((Join-Path $PackageRoot $entry.source))
            Target = [string]$entry.target
            BaseSha256 = @($entry.baseSha256)
            Kind = "core"
        })
    }
    return @($results)
}

function Get-KnownDesiredHashes {
    param(
        [Parameter(Mandatory = $true)][string]$PackageRoot,
        [Parameter(Mandatory = $true)]$Manifest,
        [Parameter(Mandatory = $true)][string]$Target
    )

    $hashes = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($descriptor in @($Manifest.adapters)) {
        $context = Get-AdapterContext $PackageRoot $Manifest $descriptor.trellisVersion
        foreach ($entry in @($context.Adapter.managedFiles | Where-Object target -eq $Target)) {
            $source = [IO.Path]::GetFullPath((Join-Path $context.AdapterRoot $entry.source))
            if (Test-Path -LiteralPath $source -PathType Leaf) {
                $null = $hashes.Add((Get-LowerSha256 $source))
            }
        }
    }
    return @($hashes)
}
