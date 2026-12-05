#Requires -Version 7.0

<#
.SYNOPSIS
    Install the DuckDB CLI configuration file.

.DESCRIPTION
    Copies the repository's duckdb/.duckdbrc file to the current
    user's home directory.

    Existing configuration is preserved unless -Force is specified.
    When replacing an existing configuration, a backup is created.

.PARAMETER Force
    Replace an existing configuration after creating a backup.

.EXAMPLE
    pwsh -NoProfile -File .\duckdb-config.ps1

.EXAMPLE
    pwsh -NoProfile -File .\duckdb-config.ps1 -Force

.EXAMPLE
    pwsh -NoProfile -File .\duckdb-config.ps1 -WhatIf
#>

[CmdletBinding(
    SupportsShouldProcess = $true,
    ConfirmImpact = 'Medium'
)]
param(
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ------------------------------------------------------------
# Resolve paths
# ------------------------------------------------------------

$RepositoryRoot = Split-Path -Parent (
    Split-Path -Parent $PSScriptRoot
)

$SourceFile = Join-Path -Path $RepositoryRoot -ChildPath 'duckdb\.duckdbrc'

$UserHome = [Environment]::GetFolderPath(
    [Environment+SpecialFolder]::UserProfile
)

if ([string]::IsNullOrWhiteSpace($UserHome)) {
    throw 'Unable to determine the current user home directory.'
}

$DestinationFile = Join-Path -Path $UserHome -ChildPath '.duckdbrc'

# ------------------------------------------------------------
# Validate source
# ------------------------------------------------------------

if (-not (Test-Path -LiteralPath $SourceFile -PathType Leaf)) {
    throw "DuckDB configuration source was not found: $SourceFile"
}

$SourceFile = (Resolve-Path -LiteralPath $SourceFile).Path

# ------------------------------------------------------------
# Check destination
# ------------------------------------------------------------

if (Test-Path -LiteralPath $DestinationFile) {
    if (-not (Test-Path -LiteralPath $DestinationFile -PathType Leaf)) {
        throw "The destination exists but is not a file: $DestinationFile"
    }

    $SourceHash = (Get-FileHash -LiteralPath $SourceFile -Algorithm SHA256).Hash
    $DestinationHash = (Get-FileHash -LiteralPath $DestinationFile -Algorithm SHA256).Hash

    if ($SourceHash -eq $DestinationHash) {
        Write-Host 'DuckDB configuration is already up to date.' -ForegroundColor Green
        Write-Host "Configuration: $DestinationFile" -ForegroundColor Cyan
        return
    }

    if (-not $Force) {
        throw @"
An existing DuckDB configuration differs from the repository version.

Destination: $DestinationFile

Use -Force to replace it. The existing file will be backed up.
"@
    }
}

# ------------------------------------------------------------
# Install configuration
# ------------------------------------------------------------

$BackupFile = $null
$TemporaryFile = Join-Path -Path $UserHome -ChildPath (
    ".duckdbrc.$([guid]::NewGuid().ToString('N')).tmp"
)

try {
    if (Test-Path -LiteralPath $DestinationFile -PathType Leaf) {
        $BackupFile = "$DestinationFile.bak"
        $BackupIndex = 1

        while (Test-Path -LiteralPath $BackupFile) {
            $BackupFile = "$DestinationFile.bak.$BackupIndex"
            $BackupIndex++
        }
    }

    $Action = if ($BackupFile) {
        "Install configuration and back up existing file to '$BackupFile'"
    }
    else {
        'Install DuckDB configuration'
    }

    if ($PSCmdlet.ShouldProcess($DestinationFile, $Action)) {
        # Stage the new file before replacing the destination.
        Copy-Item -LiteralPath $SourceFile -Destination $TemporaryFile

        if ($BackupFile) {
            Copy-Item -LiteralPath $DestinationFile -Destination $BackupFile

            Write-Host "Backup created: $BackupFile" -ForegroundColor Yellow
        }

        Move-Item -LiteralPath $TemporaryFile -Destination $DestinationFile -Force

        Write-Host 'DuckDB configuration installed successfully.' -ForegroundColor Green
        Write-Host "Configuration: $DestinationFile" -ForegroundColor Cyan
    }
}
finally {
    if (Test-Path -LiteralPath $TemporaryFile -PathType Leaf) {
        Remove-Item -LiteralPath $TemporaryFile -Force
    }
}

