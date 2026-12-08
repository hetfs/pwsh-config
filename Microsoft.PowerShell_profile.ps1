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

$script:PwshProfileRuntimeRoot = $PSScriptRoot
$script:PwshProfileModuleDirectory = Join-Path `
    -Path $script:PwshProfileRuntimeRoot `
    -ChildPath 'profile'

$script:PwshProfilePlatformDirectory = Join-Path `
    -Path $script:PwshProfileRuntimeRoot `
    -ChildPath 'profile.d'

$script:PwshProfilePersonalDirectory = Split-Path `
    -Path $script:PwshProfileRuntimeRoot `
    -Parent

# ---------------------------------------------------------------------------
# Diagnostics
# ---------------------------------------------------------------------------

$script:PwshProfileLoadedModules =
    [System.Collections.Generic.List[string]]::new()

$script:PwshProfileSkippedModules =
    [System.Collections.Generic.List[string]]::new()

$script:PwshProfileFailedModules =
    [System.Collections.Generic.List[string]]::new()

$script:PwshProfileLoadErrors =
    [System.Collections.Generic.List[string]]::new()

$script:PwshProfileLoadWarnings =
    [System.Collections.Generic.List[string]]::new()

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

# ---------------------------------------------------------------------------
# Core
# ---------------------------------------------------------------------------

$CoreModulePath = Join-Path `
    -Path $script:PwshProfileModuleDirectory `
    -ChildPath '00-core.ps1'

if (Test-Path -LiteralPath $CoreModulePath -PathType Leaf) {
    $PreviousErrorActionPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = 'Stop'

        # Dot-source directly in the loader's scope.
        . $CoreModulePath | Out-Null

        [void]$script:PwshProfileLoadedModules.Add('00-core.ps1')
        $script:PwshProfileCoreInitialized = $true
    }
    catch {
        [void]$script:PwshProfileFailedModules.Add('00-core.ps1')

        Add-PwshProfileLoadError -Message (
            "Profile file '00-core.ps1' failed: {0}" -f
            $_.Exception.Message
        )
    }
    finally {
        $ErrorActionPreference = $PreviousErrorActionPreference
    }
}
else {
    [void]$script:PwshProfileFailedModules.Add('00-core.ps1')

    Add-PwshProfileLoadError -Message (
        'Required profile file not found: {0}' -f $CoreModulePath
    )
}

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
    '10-docker.ps1'
    '11-eza.ps1'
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
            -Path $script:PwshProfileModuleDirectory `
            -ChildPath $ModuleName

        if (-not (Test-Path -LiteralPath $ModulePath -PathType Leaf)) {
            [void]$script:PwshProfileSkippedModules.Add($ModuleName)

            Add-PwshProfileLoadWarning -Message (
                'Profile file not found; skipped: {0}' -f $ModulePath
            )

            continue
        }

        $PreviousErrorActionPreference = $ErrorActionPreference

        try {
            $ErrorActionPreference = 'Stop'

            # Dot-source directly in the loader's scope.
            . $ModulePath | Out-Null

            [void]$script:PwshProfileLoadedModules.Add($ModuleName)
        }
        catch {
            [void]$script:PwshProfileFailedModules.Add($ModuleName)

            Add-PwshProfileLoadError -Message (
                "Profile file '{0}' failed: {1}" -f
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
    foreach ($ModuleName in $ProfileModules) {
        [void]$script:PwshProfileSkippedModules.Add($ModuleName)
    }

    Add-PwshProfileLoadWarning -Message (
        'Shared profile modules were skipped because core loading failed.'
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
        -Path $script:PwshProfilePlatformDirectory `
        -ChildPath $PlatformProfileName

    $PlatformModuleName = "profile.d/$PlatformProfileName"

    if (Test-Path -LiteralPath $PlatformProfilePath -PathType Leaf) {
        $PreviousErrorActionPreference = $ErrorActionPreference

        try {
            $ErrorActionPreference = 'Stop'

            # Dot-source directly in the loader's scope.
            . $PlatformProfilePath | Out-Null

            [void]$script:PwshProfileLoadedModules.Add(
                $PlatformModuleName
            )

            $script:PwshProfilePlatformStatus = 'Loaded'
        }
        catch {
            [void]$script:PwshProfileFailedModules.Add(
                $PlatformModuleName
            )

            $script:PwshProfilePlatformStatus = 'Failed'

            Add-PwshProfileLoadError -Message (
                "Platform profile '{0}' failed: {1}" -f
                $PlatformModuleName,
                $_.Exception.Message
            )
        }
        finally {
            $ErrorActionPreference = $PreviousErrorActionPreference
        }
    }
    else {
        [void]$script:PwshProfileSkippedModules.Add(
            $PlatformModuleName
        )

        $script:PwshProfilePlatformStatus = 'NotFound'

        Add-PwshProfileLoadWarning -Message (
            'Platform profile not found; skipped: {0}' -f
            $PlatformProfilePath
        )
    }
}
elseif (-not $script:PwshProfileCoreInitialized) {
    $script:PwshProfilePlatformStatus = 'Skipped'

    Add-PwshProfileLoadWarning -Message (
        'Platform profile was skipped because core loading failed.'
    )
}

# ---------------------------------------------------------------------------
# Personal customization (last)
# ---------------------------------------------------------------------------

$CustomProfilePath = Join-Path `
    -Path $script:PwshProfilePersonalDirectory `
    -ChildPath 'HETFSCustom.ps1'

if (Test-Path -LiteralPath $CustomProfilePath -PathType Leaf) {
    $PreviousErrorActionPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = 'Stop'

        # Dot-source directly in the loader's scope.
        . $CustomProfilePath | Out-Null

        [void]$script:PwshProfileLoadedModules.Add(
            'HETFSCustom.ps1'
        )

        $script:PwshProfileCustomizationStatus = 'Loaded'
    }
    catch {
        [void]$script:PwshProfileFailedModules.Add(
            'HETFSCustom.ps1'
        )

        $script:PwshProfileCustomizationStatus = 'Failed'

        Add-PwshProfileLoadError -Message (
            "Personal customization failed: {0}" -f
            $_.Exception.Message
        )
    }
    finally {
        $ErrorActionPreference = $PreviousErrorActionPreference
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
        $ProfileErrorCount,
        $ProfileWarningCount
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
