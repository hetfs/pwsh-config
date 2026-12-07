#Requires -Version 7.0

<#
.SYNOPSIS
    Loads the installed modular PowerShell profile.

.DESCRIPTION
    Loads the managed profile core and shared modules from the
    installed runtime directory.

    After shared modules are loaded, exactly one platform-specific
    extension is loaded from profile.d:

        Windows -> windows.ps1
        Linux   -> linux.ps1
        macOS   -> macOS.ps1

    Personal customization is loaded last from the parent PowerShell
    profile directory, outside the managed runtime.

    Startup performs no downloads, installations, updates, directory
    creation, or persistent environment modifications.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Requires: PowerShell 7.0 or later
#>

# ============================================================
# Runtime Paths
# ============================================================

# The installed runtime root is the directory containing this file.
$ProfileRuntimeRoot = $PSScriptRoot

# Managed shared profile modules.
$ProfileDirectory = Join-Path `
    -Path $ProfileRuntimeRoot `
    -ChildPath 'profile'

# Managed platform-specific extensions.
$PlatformProfileDirectory = Join-Path `
    -Path $ProfileRuntimeRoot `
    -ChildPath 'profile.d'

# Personal customization is stored beside the runtime directory.
$PersonalProfileDirectory = Split-Path `
    -Path $ProfileRuntimeRoot `
    -Parent

# ============================================================
# Profile Load Diagnostics
# ============================================================

# The loader owns these collections.
# Core and profile modules may use the error helper to report
# errors without taking ownership of the collections.

$script:PwshProfileLoadedModules = (
    [System.Collections.Generic.List[string]]::new()
)

$script:PwshProfileSkippedModules = (
    [System.Collections.Generic.List[string]]::new()
)

$script:PwshProfileFailedModules = (
    [System.Collections.Generic.List[string]]::new()
)

$script:PwshProfileLoadErrors = (
    [System.Collections.Generic.List[string]]::new()
)

$script:PwshProfileLoadWarnings = (
    [System.Collections.Generic.List[string]]::new()
)

$script:PwshProfileCoreInitialized = $false

$script:PwshProfilePlatform = 'Unknown'

$script:PwshProfilePlatformStatus = 'NotLoaded'

$script:PwshProfileCustomizationStatus = 'NotFound'

# ============================================================
# Diagnostic Helpers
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

function Add-PwshProfileLoadWarning {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    [void]$script:PwshProfileLoadWarnings.Add($Message)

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

    [void]$script:PwshProfileFailedModules.Add('00-core.ps1')
}
else {
    $PreviousErrorActionPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = 'Stop'

        . $CoreModule

        $script:PwshProfileCoreInitialized = $true

        [void]$script:PwshProfileLoadedModules.Add('00-core.ps1')
    }
    catch {
        Add-PwshProfileLoadError -Message (
            "Failed to initialize the PowerShell profile core: {0}" -f
            $_.Exception.Message
        )

        [void]$script:PwshProfileFailedModules.Add('00-core.ps1')
    }
    finally {
        $ErrorActionPreference = $PreviousErrorActionPreference
    }
}

# ============================================================
# Shared Profile Modules
# ============================================================

# Explicit loading order is intentional.
# Do not replace this list with alphabetical discovery.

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
        $ModulePath = Join-Path `
            -Path $ProfileDirectory `
            -ChildPath $ModuleName

        # Missing modules are skipped but reported.
        if (-not (Test-Path -LiteralPath $ModulePath -PathType Leaf)) {
            [void]$script:PwshProfileSkippedModules.Add($ModuleName)

            Add-PwshProfileLoadWarning -Message (
                "Profile module not found; skipped: {0}" -f $ModuleName
            )

            continue
        }

        $PreviousErrorActionPreference = $ErrorActionPreference

        try {
            $ErrorActionPreference = 'Stop'

            . $ModulePath

            [void]$script:PwshProfileLoadedModules.Add($ModuleName)
        }
        catch {
            [void]$script:PwshProfileFailedModules.Add($ModuleName)

            Add-PwshProfileLoadError -Message (
                "Profile module '{0}' failed: {1}" -f
                $ModuleName,
                $_.Exception.Message
            )
        }
        finally {
            $ErrorActionPreference = $PreviousErrorActionPreference
        }
    }
}
else {
    # Core is required. Record managed modules that could not run.
    foreach ($ModuleName in $ProfileModules) {
        [void]$script:PwshProfileSkippedModules.Add($ModuleName)
    }

    Add-PwshProfileLoadWarning -Message (
        'Managed profile modules were skipped because core initialization failed.'
    )
}

# ============================================================
# Platform Extension
# ============================================================

# Load exactly one platform extension after all shared modules.
# Platform-specific behavior belongs in profile.d, not profile/.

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

    if (-not (Test-Path -LiteralPath $PlatformProfilePath -PathType Leaf)) {
        $script:PwshProfilePlatformStatus = 'NotFound'

        [void]$script:PwshProfileSkippedModules.Add(
            "profile.d/$PlatformProfileName"
        )

        Add-PwshProfileLoadWarning -Message (
            "Platform profile not found; skipped: {0}" -f
            $PlatformProfilePath
        )
    }
    else {
        $PreviousErrorActionPreference = $ErrorActionPreference

        try {
            $ErrorActionPreference = 'Stop'

            . $PlatformProfilePath

            $script:PwshProfilePlatformStatus = 'Loaded'

            [void]$script:PwshProfileLoadedModules.Add(
                "profile.d/$PlatformProfileName"
            )
        }
        catch {
            $script:PwshProfilePlatformStatus = 'Failed'

            [void]$script:PwshProfileFailedModules.Add(
                "profile.d/$PlatformProfileName"
            )

            Add-PwshProfileLoadError -Message (
                "Platform profile '{0}' failed: {1}" -f
                $PlatformProfileName,
                $_.Exception.Message
            )
        }
        finally {
            $ErrorActionPreference = $PreviousErrorActionPreference
        }
    }
}
elseif (-not $script:PwshProfileCoreInitialized) {
    $script:PwshProfilePlatformStatus = 'Skipped'

    Add-PwshProfileLoadWarning -Message (
        'Platform profile was skipped because core initialization failed.'
    )
}

# ============================================================
# Personal Customization
# ============================================================

# HETFSCustom.ps1 is stored outside the managed runtime:
#
# Documents\PowerShell\
# ├── Microsoft.PowerShell_profile.ps1
# ├── HETFSCustom.ps1
# └── pwsh-config\
#     ├── Microsoft.PowerShell_profile.ps1
#     ├── profile\
#     └── profile.d\
#
# Personal customization loads last so user-defined settings
# can override shared and platform-specific behavior.

$CustomProfile = Join-Path `
    -Path $PersonalProfileDirectory `
    -ChildPath 'HETFSCustom.ps1'

if (Test-Path -LiteralPath $CustomProfile -PathType Leaf) {
    $PreviousErrorActionPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = 'Stop'

        . $CustomProfile

        $script:PwshProfileCustomizationStatus = 'Loaded'
    }
    catch {
        $script:PwshProfileCustomizationStatus = 'Failed'

        Add-PwshProfileLoadError -Message (
            "Personal customization file failed: {0}" -f
            $_.Exception.Message
        )
    }
    finally {
        $ErrorActionPreference = $PreviousErrorActionPreference
    }
}

# ============================================================
# Startup Summary
# ============================================================

$ProfileIssueCount = (
    $script:PwshProfileLoadErrors.Count +
    $script:PwshProfileLoadWarnings.Count
)

if ($ProfileIssueCount -gt 0) {
    Write-Warning (
        'PowerShell profile startup completed with {0} error(s) and {1} warning(s).' -f
        $script:PwshProfileLoadErrors.Count,
        $script:PwshProfileLoadWarnings.Count
    )
}

# ============================================================
# Available Diagnostics
# ============================================================
#
# $script:PwshProfileLoadedModules
# $script:PwshProfileSkippedModules
# $script:PwshProfileFailedModules
# $script:PwshProfileLoadErrors
# $script:PwshProfileLoadWarnings
# $script:PwshProfileCoreInitialized
# $script:PwshProfilePlatform
# $script:PwshProfilePlatformStatus
# $script:PwshProfileCustomizationStatus
#
# ============================================================
