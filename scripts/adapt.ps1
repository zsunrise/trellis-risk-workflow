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

$arguments = @{
    ProjectPath = $ProjectPath
    Force = $Force
    SkipVerification = $SkipVerification
}
if ($WhatIfPreference) {
    $arguments.WhatIf = $true
}

Write-Host "Applying the adapter selected by the target project's .trellis/.version file."
& (Join-Path $PSScriptRoot "install.ps1") @arguments
