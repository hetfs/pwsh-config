#Requires -Version 7.0

<#
.SYNOPSIS
    Loads the installed modular PowerShell profile.

.DESCRIPTION
    Loads the managed profile core and modules from the installed
    runtime directory.

    Personal customization is loaded last from the parent PowerShell
    profile directory, outside the managed runtime.

    Startup performs no downloads, installations, or updates.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Requires: PowerShell 7.0 or later
#>

Set-StrictMode -Version Latest

# ============================================================
# Runtime Paths
# ============================================================

# The installed runtime root is the directory containing this file.
$ProfileRuntimeRoot = $PSScriptRoot

# Managed profile modules.
$ProfileDirectory = Join-Path `
    -Path $ProfileRuntimeRoot `
    -ChildPath 'profile'

# Personal customization is stored outside the managed runtime.
$PersonalProfileDirectory = Split-Path `
    -Path $ProfileRuntimeRoot `
    -Parent

# ============================================================
# Profile Load Error Collection
# ============================================================

# Initialize the collection before loading the core module.
$script:PwshProfileLoadErrors = [System.Collections.Generic.List[string]]::new()

# ============================================================
# Error Handling Helper
# ============================================================

function Add-PwshProfileLoadError {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    [void]$script:PwshProfileLoadErrors.Add($Message)

    Write-Warning $Message
}

# ============================================================
# Core Initialization
# ============================================================

$CoreModule = Join-Path `
    -Path $ProfileDirectory `
    -ChildPath '00-core.ps1'

if (-not (Test-Path -LiteralPath $CoreModule -PathType Leaf)) {
    Add-PwshProfileLoadError -Message (
        "PowerShell profile core module not found: {0}" -f $CoreModule
    )

    return
}

$PreviousErrorActionPreference = $ErrorActionPreference

try {
    $ErrorActionPreference = 'Stop'

    . $CoreModule
}
catch {
    $Message = (
        "Failed to initialize the PowerShell profile: {0}" -f
        $_.Exception.Message
    )

    Add-PwshProfileLoadError -Message $Message

    return
}
finally {
    $ErrorActionPreference = $PreviousErrorActionPreference
}

# ============================================================
# Profile Modules
# ============================================================

$ProfileModules = @(
    '01-environment.ps1'
    '02-editor.ps1'
    '03-aliases.ps1'
    '04-functions.ps1'
    '05-navigation.ps1'
    '06-git.ps1'
    '07-psreadline.ps1'
    '08-completions.ps1'
    '09-prompt.ps1'
    '10-docker.ps1'
    '11-help.ps1'
)

foreach ($ModuleName in $ProfileModules) {
    $ModulePath = Join-Path `
        -Path $ProfileDirectory `
        -ChildPath $ModuleName

    # Missing optional modules do not prevent profile startup.
    if (-not (Test-Path -LiteralPath $ModulePath -PathType Leaf)) {
        continue
    }

    $PreviousErrorActionPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = 'Stop'

        . $ModulePath
    }
    catch {
        $Message = (
            "Profile module '{0}' failed: {1}" -f
            $ModuleName,
            $_.Exception.Message
        )

        Add-PwshProfileLoadError -Message $Message
    }
    finally {
        $ErrorActionPreference = $PreviousErrorActionPreference
    }
}

# ============================================================
# Personal Customization
# ============================================================

# HETFSCustom.ps1 is stored beside the installed runtime folder:
#
# Documents\PowerShell\
# ├── Microsoft.PowerShell_profile.ps1
# ├── HETFSCustom.ps1
# └── pwsh-config\
#     └── Microsoft.PowerShell_profile.ps1

$CustomProfile = Join-Path `
    -Path $PersonalProfileDirectory `
    -ChildPath 'HETFSCustom.ps1'

if (Test-Path -LiteralPath $CustomProfile -PathType Leaf) {
    $PreviousErrorActionPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = 'Stop'

        . $CustomProfile
    }
    catch {
        $Message = (
            "Personal customization file failed: {0}" -f
            $_.Exception.Message
        )

        Add-PwshProfileLoadError -Message $Message
    }
    finally {
        $ErrorActionPreference = $PreviousErrorActionPreference
    }
}

# ============================================================
# Startup Summary
# ============================================================

if ($script:PwshProfileLoadErrors.Count -gt 0) {
    Write-Warning (
        "PowerShell profile loaded with {0} error(s)." -f
        $script:PwshProfileLoadErrors.Count
    )
}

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

$YaziConfigVariant = 'default'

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
