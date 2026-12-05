# Yazi Terminal Integration Installer

#Requires -Version 7.0

<#
.SYNOPSIS
    Adds or updates Yazi terminal integration in HETFSCustom.ps1.

.DESCRIPTION
    Installs the Yazi terminal integration into the repository's
    HETFSCustom.ps1 file.

    The integration:
      - Selects the default or alternate Yazi configuration.
      - Sets YAZI_CONFIG_HOME for the current PowerShell session.
      - Persists YAZI_CONFIG_HOME at the current user's environment scope.
      - Defines the y function for Yazi shell integration.
      - Returns to the directory selected in Yazi.

    The script is idempotent. Existing managed Yazi integration
    sections are replaced instead of duplicated.

.PARAMETER Variant
    Selects the Yazi configuration variant.

    Valid values:
      default
      alternate

.PARAMETER CustomProfilePath
    Optional path to the HETFSCustom.ps1 file.

.EXAMPLE
    .\yazi-terminal-integration.ps1

.EXAMPLE
    .\yazi-terminal-integration.ps1 -Variant alternate

.EXAMPLE
    .\yazi-terminal-integration.ps1 -WhatIf
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [ValidateSet('default', 'alternate')]
    [string]$Variant = 'default',

    [string]$CustomProfilePath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'


# ============================================================
# 00. Paths
# ============================================================

$RepositoryRoot = Resolve-Path (
    Join-Path $PSScriptRoot '..\..'
)

if ([string]::IsNullOrWhiteSpace($CustomProfilePath)) {
    $CustomProfilePath = Join-Path (
        $RepositoryRoot.Path
    ) 'HETFSCustom.ps1'
}

$CustomProfilePath = [System.IO.Path]::GetFullPath(
    $CustomProfilePath
)


# ============================================================
# 01. Managed Section
# ============================================================

$SectionStart = '# >>> Yazi Terminal Integration >>>'
$SectionEnd   = '# <<< Yazi Terminal Integration <<<'

$YaziConfiguration = @'
# >>> Yazi Terminal Integration >>>

# ============================================================
# Yazi Terminal Integration
# Windows-first | PowerShell 7+
# ============================================================
#
# Configuration variants:
#
#   Default:
#     %USERPROFILE%\.config\yazi
#
#   Alternate:
#     %USERPROFILE%\.config\yazi-alt
#
# Environment:
#   YAZI_CONFIG_HOME
#
# Select the configuration variant using:
#   $YaziConfigVariant = 'default'
#   $YaziConfigVariant = 'alternate'
#
# ============================================================
# 00. Configuration
# ============================================================

# Select the Yazi configuration variant.
# Valid values: 'default', 'alternate'

$YaziConfigVariant = '__YAZI_VARIANT__'

if ([string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
    throw 'USERPROFILE is not defined. Cannot configure Yazi.'
}

$YaziConfigHome = switch ($YaziConfigVariant.ToLowerInvariant()) {
    'default' {
        Join-Path $env:USERPROFILE '.config\yazi'
    }

    'alternate' {
        Join-Path $env:USERPROFILE '.config\yazi-alt'
    }

    default {
        throw "Invalid Yazi configuration variant: '$YaziConfigVariant'. Use 'default' or 'alternate'."
    }
}


# ============================================================
# 01. Environment
# ============================================================

# Apply to the current PowerShell session.
$env:YAZI_CONFIG_HOME = $YaziConfigHome

# Persist the selected configuration for future sessions.
$PersistedYaziConfigHome = [Environment]::GetEnvironmentVariable(
    'YAZI_CONFIG_HOME',
    [EnvironmentVariableTarget]::User
)

if ($PersistedYaziConfigHome -ne $YaziConfigHome) {
    [Environment]::SetEnvironmentVariable(
        'YAZI_CONFIG_HOME',
        $YaziConfigHome,
        [EnvironmentVariableTarget]::User
    )
}


# ============================================================
# 02. Shell Integration
# ============================================================

function y {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Arguments
    )

    $YaziCommand = Get-Command yazi.exe `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if (-not $YaziCommand) {
        Write-Error 'Yazi executable was not found. Install Yazi or check PATH.'
        return
    }

    $TemporaryFile = New-TemporaryFile

    try {
        & $YaziCommand.Source @Arguments "--cwd-file=$($TemporaryFile.FullName)"

        if ($LASTEXITCODE -ne 0) {
            Write-Warning "Yazi exited with code $LASTEXITCODE."
        }

        if ([IO.File]::Exists($TemporaryFile.FullName)) {
            $SelectedDirectory = [IO.File]::ReadAllText(
                $TemporaryFile.FullName,
                [Text.Encoding]::UTF8
            ).Trim()

            if (
                -not [string]::IsNullOrWhiteSpace($SelectedDirectory) -and
                $SelectedDirectory -ne $PWD.Path -and
                (Test-Path -LiteralPath $SelectedDirectory -PathType Container)
            ) {
                Set-Location -LiteralPath $SelectedDirectory
            }
        }
    }
    finally {
        Remove-Item -LiteralPath $TemporaryFile.FullName `
            -Force `
            -ErrorAction SilentlyContinue
    }
}

# <<< Yazi Terminal Integration <<<
'@

$YaziConfiguration = $YaziConfiguration.Replace(
    '__YAZI_VARIANT__',
    $Variant
)


# ============================================================
# 02. Read Existing File
# ============================================================

if (Test-Path -LiteralPath $CustomProfilePath -PathType Leaf) {
    $ExistingContent = [System.IO.File]::ReadAllText(
        $CustomProfilePath,
        [System.Text.Encoding]::UTF8
    )
}
else {
    $ExistingContent = ''
}


# ============================================================
# 03. Replace or Append Managed Section
# ============================================================

$StartPattern = [regex]::Escape($SectionStart)
$EndPattern   = [regex]::Escape($SectionEnd)

$ManagedSectionPattern = "(?s)$StartPattern.*?$EndPattern"

if ($ExistingContent -match $ManagedSectionPattern) {
    $UpdatedContent = [regex]::Replace(
        $ExistingContent,
        $ManagedSectionPattern,
        [System.Text.RegularExpressions.MatchEvaluator]{
            param($Match)

            return $YaziConfiguration
        },
        1
    )

    $Action = 'Update Yazi terminal integration'
}
else {
    $UpdatedContent = $ExistingContent.TrimEnd()

    if (-not [string]::IsNullOrWhiteSpace($UpdatedContent)) {
        $UpdatedContent += "`r`n`r`n"
    }

    $UpdatedContent += $YaziConfiguration
    $UpdatedContent += "`r`n"

    $Action = 'Add Yazi terminal integration'
}


# ============================================================
# 04. Write Configuration
# ============================================================

if ($PSCmdlet.ShouldProcess($CustomProfilePath, $Action)) {
    $ParentDirectory = Split-Path -Path $CustomProfilePath -Parent

    if (-not (Test-Path -LiteralPath $ParentDirectory -PathType Container)) {
        New-Item -Path $ParentDirectory -ItemType Directory -Force |
            Out-Null
    }

    [System.IO.File]::WriteAllText(
        $CustomProfilePath,
        $UpdatedContent,
        [System.Text.UTF8Encoding]::new($false)
    )

    Write-Host ''
    Write-Host 'Yazi terminal integration installed.' -ForegroundColor Green
    Write-Host "Profile: $CustomProfilePath"
    Write-Host "Variant: $Variant"
    Write-Host ''
    Write-Host 'Restart PowerShell or dot-source HETFSCustom.ps1 to apply it.'
}
