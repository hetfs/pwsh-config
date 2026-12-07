#Requires -Version 7.0

<#
.SYNOPSIS
    Loads the installed modular PowerShell profile.

.DESCRIPTION
    Loads the managed core, shared modules, one platform extension,
    and personal customization in that order.

    Startup does not download, install, update, create directories, or
    persistently modify the environment.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Requires: PowerShell 7.0 or later
#>

Set-StrictMode -Version Latest

# ---------------------------------------------------------------------------
# Runtime paths
# ---------------------------------------------------------------------------

$ProfileRuntimeRoot = $PSScriptRoot
$ProfileDirectory = Join-Path -Path $ProfileRuntimeRoot -ChildPath 'profile'
$PlatformProfileDirectory = Join-Path -Path $ProfileRuntimeRoot -ChildPath 'profile.d'
$PersonalProfileDirectory = Split-Path -Path $ProfileRuntimeRoot -Parent

# ---------------------------------------------------------------------------
# Diagnostics
# ---------------------------------------------------------------------------

$script:PwshProfileLoadedModules = [System.Collections.Generic.List[string]]::new()
$script:PwshProfileSkippedModules = [System.Collections.Generic.List[string]]::new()
$script:PwshProfileFailedModules = [System.Collections.Generic.List[string]]::new()
$script:PwshProfileLoadErrors = [System.Collections.Generic.List[string]]::new()
$script:PwshProfileLoadWarnings = [System.Collections.Generic.List[string]]::new()

$script:PwshProfileCoreInitialized = $false
$script:PwshProfilePlatform = 'Unknown'
$script:PwshProfilePlatformStatus = 'NotLoaded'
$script:PwshProfileCustomizationStatus = 'NotFound'

function Add-PwshProfileLoadError {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    [void]$script:PwshProfileLoadErrors.Add($Message)
    Write-Warning $Message
}

function Add-PwshProfileLoadWarning {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    [void]$script:PwshProfileLoadWarnings.Add($Message)
    Write-Warning $Message
}

function Invoke-PwshProfileFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$ModuleName,

        [switch]$Required
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        if ($Required) {
            Add-PwshProfileLoadError -Message (
                'Required profile file not found: {0}' -f $Path
            )
            [void]$script:PwshProfileFailedModules.Add($ModuleName)
        }
        else {
            [void]$script:PwshProfileSkippedModules.Add($ModuleName)
            Add-PwshProfileLoadWarning -Message (
                'Profile file not found; skipped: {0}' -f $Path
            )
        }

        return $false
    }

    $PreviousErrorActionPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = 'Stop'
        . $Path | Out-Null

        [void]$script:PwshProfileLoadedModules.Add($ModuleName)
        return $true
    }
    catch {
        [void]$script:PwshProfileFailedModules.Add($ModuleName)
        Add-PwshProfileLoadError -Message (
            "Profile file '{0}' failed: {1}" -f
            $ModuleName, $_.Exception.Message
        )
        return $false
    }
    finally {
        $ErrorActionPreference = $PreviousErrorActionPreference
    }
}

# ---------------------------------------------------------------------------
# Core
# ---------------------------------------------------------------------------

$CoreModule = Join-Path -Path $ProfileDirectory -ChildPath '00-core.ps1'

$script:PwshProfileCoreInitialized = Invoke-PwshProfileFile `
    -Path $CoreModule `
    -ModuleName '00-core.ps1' `
    -Required

# ---------------------------------------------------------------------------
# Shared modules (explicit order)
# ---------------------------------------------------------------------------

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
    '10-eza.ps1'
    '11-docker.ps1'
    '12-bat.ps1'
    '13-ripgrep.ps1'
    '14-delta.ps1'
    '15-fzf.ps1'
    '16-zoxide.ps1'
    '17-help.ps1'
)

if ($script:PwshProfileCoreInitialized) {
    foreach ($ModuleName in $ProfileModules) {
        $ModulePath = Join-Path -Path $ProfileDirectory -ChildPath $ModuleName

        [void](Invoke-PwshProfileFile `
            -Path $ModulePath `
            -ModuleName $ModuleName)
    }
}
else {
    foreach ($ModuleName in $ProfileModules) {
        [void]$script:PwshProfileSkippedModules.Add($ModuleName)
    }

    Add-PwshProfileLoadWarning -Message (
        'Shared profile modules were skipped because core initialization failed.'
    )
}

# ---------------------------------------------------------------------------
# Exactly one platform extension
# ---------------------------------------------------------------------------

$PlatformProfileName = $null

if ($IsWindows) {
    $PlatformProfileName = 'windows.ps1'
    $script:PwshProfilePlatform = 'Windows'
}
elseif ($IsLinux) {
    $PlatformProfileName = 'linux.ps1'
    $script:PwshProfilePlatform = 'Linux'
}
elseif ($IsMacOS) {
    $PlatformProfileName = 'macOS.ps1'
    $script:PwshProfilePlatform = 'macOS'
}
else {
    $script:PwshProfilePlatform = 'Unsupported'
    $script:PwshProfilePlatformStatus = 'Unsupported'

    Add-PwshProfileLoadError -Message (
        'Unsupported operating system. No platform profile was loaded.'
    )
}

if ($script:PwshProfileCoreInitialized -and $PlatformProfileName) {
    $PlatformProfilePath = Join-Path `
        -Path $PlatformProfileDirectory `
        -ChildPath $PlatformProfileName

    $PlatformModuleName = "profile.d/$PlatformProfileName"

    if (Invoke-PwshProfileFile `
        -Path $PlatformProfilePath `
        -ModuleName $PlatformModuleName) {
        $script:PwshProfilePlatformStatus = 'Loaded'
    }
    else {
        if ($script:PwshProfileFailedModules.Contains($PlatformModuleName)) {
            $script:PwshProfilePlatformStatus = 'Failed'
        }
        else {
            $script:PwshProfilePlatformStatus = 'NotFound'
        }
    }
}
elseif (-not $script:PwshProfileCoreInitialized) {
    $script:PwshProfilePlatformStatus = 'Skipped'

    Add-PwshProfileLoadWarning -Message (
        'Platform profile was skipped because core initialization failed.'
    )
}

# ---------------------------------------------------------------------------
# Personal customization (last)
# ---------------------------------------------------------------------------

$CustomProfile = Join-Path `
    -Path $PersonalProfileDirectory `
    -ChildPath 'HETFSCustom.ps1'

if (Test-Path -LiteralPath $CustomProfile -PathType Leaf) {
    if (Invoke-PwshProfileFile `
        -Path $CustomProfile `
        -ModuleName 'HETFSCustom.ps1') {
        $script:PwshProfileCustomizationStatus = 'Loaded'
    }
    else {
        $script:PwshProfileCustomizationStatus = 'Failed'
    }
}

# ---------------------------------------------------------------------------
# Startup summary
# ---------------------------------------------------------------------------

$ProfileErrorCount = $script:PwshProfileLoadErrors.Count
$ProfileWarningCount = $script:PwshProfileLoadWarnings.Count

if (($ProfileErrorCount + $ProfileWarningCount) -gt 0) {
    Write-Warning (
        'PowerShell profile startup completed with {0} error(s) and {1} warning(s).' -f
        $ProfileErrorCount, $ProfileWarningCount
    )
}

# Diagnostic state:
# $script:PwshProfileLoadedModules
# $script:PwshProfileSkippedModules
# $script:PwshProfileFailedModules
# $script:PwshProfileLoadErrors
# $script:PwshProfileLoadWarnings
# $script:PwshProfileCoreInitialized
# $script:PwshProfilePlatform
# $script:PwshProfilePlatformStatus
# $script:PwshProfileCustomizationStatus

