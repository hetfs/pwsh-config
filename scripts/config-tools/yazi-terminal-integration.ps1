# Yazi Terminal Integration Installer

#Requires -Version 7.0

<#
.SYNOPSIS
    Adds or updates Yazi terminal integration in
    Microsoft.PowerShell_profile.ps1.

.DESCRIPTION
    Appends the Yazi terminal integration to the repository's
    Microsoft.PowerShell_profile.ps1.

    The integration:
      - Selects the default or alternate Yazi configuration.
      - Sets YAZI_CONFIG_HOME for the current session.
      - Persists YAZI_CONFIG_HOME at the current user's environment scope.
      - Defines the y function for Yazi shell integration.
      - Returns to the directory selected in Yazi.

    The script is idempotent. Existing managed Yazi sections
    are replaced instead of duplicated.

.PARAMETER Variant
    Selects the Yazi configuration variant.

.PARAMETER ProfilePath
    Optional path to Microsoft.PowerShell_profile.ps1.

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

    [string]$ProfilePath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'


# ============================================================
# 00. Paths
# ============================================================

$RepositoryRoot = Resolve-Path (
    Join-Path $PSScriptRoot '..\..'
)

if ([string]::IsNullOrWhiteSpace($ProfilePath)) {
    $ProfilePath = Join-Path (
        $RepositoryRoot.Path
    ) 'Microsoft.PowerShell_profile.ps1'
}

$ProfilePath = [System.IO.Path]::GetFullPath(
    $ProfilePath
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
    $tmp = (New-TemporaryFile).FullName

    try {
        yazi.exe @args "--cwd-file=$tmp"

        if ([IO.File]::Exists($tmp)) {
            $cwd = [IO.File]::ReadAllText(
                $tmp,
                [Text.Encoding]::UTF8
            ).Trim()

            if (
                -not [string]::IsNullOrWhiteSpace($cwd) -and
                $cwd -ne $PWD.Path -and
                (Test-Path -LiteralPath $cwd -PathType Container)
            ) {
                Set-Location -LiteralPath $cwd
            }
        }
    }
    finally {
        Remove-Item -LiteralPath $tmp `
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
# 02. Read Existing Profile
# ============================================================

if (Test-Path -LiteralPath $ProfilePath -PathType Leaf) {
    $ExistingContent = [System.IO.File]::ReadAllText(
        $ProfilePath,
        [System.Text.Encoding]::UTF8
    )
}
else {
    throw "PowerShell profile file not found: $ProfilePath"
}


# ============================================================
# 03. Replace or Append Managed Section
# ============================================================

$StartPattern = [regex]::Escape($SectionStart)
$EndPattern   = [regex]::Escape($SectionEnd)

$ManagedSectionPattern = "(?s)$StartPattern.*?$EndPattern"

$SectionMatch = [regex]::Match(
    $ExistingContent,
    $ManagedSectionPattern
)

if ($SectionMatch.Success) {
    $UpdatedContent = (
        $ExistingContent.Substring(
            0,
            $SectionMatch.Index
        ) +
        $YaziConfiguration +
        $ExistingContent.Substring(
            $SectionMatch.Index + $SectionMatch.Length
        )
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

    $Action = 'Append Yazi terminal integration'
}


# ============================================================
# 04. Write Profile
# ============================================================

if ($PSCmdlet.ShouldProcess($ProfilePath, $Action)) {
    [System.IO.File]::WriteAllText(
        $ProfilePath,
        $UpdatedContent,
        [System.Text.UTF8Encoding]::new($false)
    )

    Write-Host ''
    Write-Host 'Yazi terminal integration updated.' -ForegroundColor Green
    Write-Host "Profile: $ProfilePath"
    Write-Host "Variant: $Variant"
    Write-Host ''
    Write-Host 'Restart PowerShell to apply the updated profile.'
}
