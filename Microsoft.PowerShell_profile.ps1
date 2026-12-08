
#Requires -Version 7.0

<#
.SYNOPSIS
    Loads the installed modular PowerShell profile.

.DESCRIPTION
    Loads the managed PowerShell profile components in the following order:

      1. Core initialization.
      2. Shared profile modules.
      3. Exactly one platform-specific extension.
      4. Personal customization.

    Each profile component is dot-sourced directly into the loader's scope.
    A failure in one shared module does not prevent subsequent shared modules
    from loading.

    Core initialization is required before shared modules and platform
    extensions can load. Personal customization is attempted independently
    and always runs last when its file is available.

    Startup does not download, install, update, create directories, or
    persistently modify the environment.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Requires: PowerShell 7.0 or later

    Diagnostic state:
      $script:PwshProfileLoadedModules
      $script:PwshProfileSkippedModules
      $script:PwshProfileFailedModules
      $script:PwshProfileLoadErrors
      $script:PwshProfileLoadWarnings
      $script:PwshProfileCoreInitialized
      $script:PwshProfilePlatform
      $script:PwshProfilePlatformStatus
      $script:PwshProfileCustomizationStatus

    Platform status:
      NotLoaded
      Loaded
      Failed
      NotFound
      Skipped
      Unsupported

    Customization status:
      NotFound
      Loaded
      Failed
      Unavailable

    Modules should avoid writing unintended success-stream output.
    Modules that invoke native executables should explicitly check their
    exit codes when command success is important.
#>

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
    <#
    .SYNOPSIS
        Records and reports a profile loading error.

    .DESCRIPTION
        Records the supplied message and writes a non-terminating error.
        Explicitly uses Continue so diagnostic reporting cannot interrupt
        profile startup when ErrorActionPreference is Stop.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message
    )

    [void]$script:PwshProfileLoadErrors.Add($Message)

    Write-Error `
        -Message $Message `
        -ErrorAction Continue
}

function Add-PwshProfileLoadWarning {
    <#
    .SYNOPSIS
        Records and reports a profile loading warning.

    .DESCRIPTION
        Records the supplied message and writes a warning.
        Explicitly uses Continue so diagnostic reporting cannot interrupt
        profile startup when WarningPreference is Stop.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message
    )

    [void]$script:PwshProfileLoadWarnings.Add($Message)

    Write-Warning `
        -Message $Message `
        -WarningAction Continue
}

# ---------------------------------------------------------------------------
# Runtime paths
# ---------------------------------------------------------------------------

$script:PwshProfileRuntimeRoot = $PSScriptRoot
$script:PwshProfileModuleDirectory = $null
$script:PwshProfilePlatformDirectory = $null
$script:PwshProfilePersonalDirectory = $null

$RuntimeRootAvailable = (
    -not [string]::IsNullOrWhiteSpace($script:PwshProfileRuntimeRoot) -and
    (Test-Path `
        -LiteralPath $script:PwshProfileRuntimeRoot `
        -PathType Container `
        -ErrorAction SilentlyContinue)
)

if ($RuntimeRootAvailable) {
    $script:PwshProfileModuleDirectory = Join-Path `
        -Path $script:PwshProfileRuntimeRoot `
        -ChildPath 'profile'

    $script:PwshProfilePlatformDirectory = Join-Path `
        -Path $script:PwshProfileRuntimeRoot `
        -ChildPath 'profile.d'

    $script:PwshProfilePersonalDirectory = Split-Path `
        -Path $script:PwshProfileRuntimeRoot `
        -Parent
}
else {
    Add-PwshProfileLoadError -Message (
        'The profile runtime directory is unavailable. ' +
        'The managed profile cannot be initialized.'
    )
}

# ---------------------------------------------------------------------------
# Core initialization
# ---------------------------------------------------------------------------

$CoreModuleName = '00-core.ps1'
$CoreModuleLoaded = $false

if ($RuntimeRootAvailable) {
    $CoreModulePath = Join-Path `
        -Path $script:PwshProfileModuleDirectory `
        -ChildPath $CoreModuleName

    if (Test-Path `
        -LiteralPath $CoreModulePath `
        -PathType Leaf `
        -ErrorAction SilentlyContinue) {

        $PreviousErrorActionPreference = $ErrorActionPreference

        try {
            $ErrorActionPreference = 'Stop'

            # Dot-source directly into the loader's scope.
            $null = . $CoreModulePath

            [void]$script:PwshProfileLoadedModules.Add(
                $CoreModuleName
            )

            $script:PwshProfileCoreInitialized = $true
            $CoreModuleLoaded = $true
        }
        catch {
            [void]$script:PwshProfileFailedModules.Add(
                $CoreModuleName
            )

            Add-PwshProfileLoadError -Message (
                "Profile file '{0}' failed: {1}" -f
                $CoreModuleName,
                $_.Exception.Message
            )
        }
        finally {
            $ErrorActionPreference = $PreviousErrorActionPreference
        }
    }
    else {
        [void]$script:PwshProfileFailedModules.Add(
            $CoreModuleName
        )

        Add-PwshProfileLoadError -Message (
            'Required profile file not found: {0}' -f $CoreModulePath
        )
    }
}
else {
    [void]$script:PwshProfileFailedModules.Add(
        $CoreModuleName
    )
}

# ---------------------------------------------------------------------------
# Shared modules
# ---------------------------------------------------------------------------

# Keep this inventory synchronized with the managed installation manifest
# and the diagnostic command inventory.
#
# Module execution order is intentional.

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

        if (-not (Test-Path `
            -LiteralPath $ModulePath `
            -PathType Leaf `
            -ErrorAction SilentlyContinue)) {

            [void]$script:PwshProfileSkippedModules.Add(
                $ModuleName
            )

            Add-PwshProfileLoadWarning -Message (
                'Profile module not found; skipped: {0}' -f $ModulePath
            )

            continue
        }

        $PreviousErrorActionPreference = $ErrorActionPreference

        try {
            $ErrorActionPreference = 'Stop'

            # Dot-source directly into the loader's scope.
            $null = . $ModulePath

            [void]$script:PwshProfileLoadedModules.Add(
                $ModuleName
            )
        }
        catch {
            [void]$script:PwshProfileFailedModules.Add(
                $ModuleName
            )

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
    foreach ($ModuleName in $ProfileModules) {
        [void]$script:PwshProfileSkippedModules.Add(
            $ModuleName
        )
    }

    Add-PwshProfileLoadWarning -Message (
        'Shared profile modules were skipped because core initialization failed.'
    )
}

# ---------------------------------------------------------------------------
# Platform detection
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
        'Unsupported operating system. No platform profile can be loaded.'
    )
}

# ---------------------------------------------------------------------------
# Platform extension
# ---------------------------------------------------------------------------

if ($PlatformProfileName) {
    if ($script:PwshProfileCoreInitialized) {
        $PlatformProfilePath = Join-Path `
            -Path $script:PwshProfilePlatformDirectory `
            -ChildPath $PlatformProfileName

        $PlatformModuleName = "profile.d/$PlatformProfileName"

        if (Test-Path `
            -LiteralPath $PlatformProfilePath `
            -PathType Leaf `
            -ErrorAction SilentlyContinue) {

            $PreviousErrorActionPreference = $ErrorActionPreference

            try {
                $ErrorActionPreference = 'Stop'

                # Dot-source directly into the loader's scope.
                $null = . $PlatformProfilePath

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
    else {
        $script:PwshProfilePlatformStatus = 'Skipped'

        Add-PwshProfileLoadWarning -Message (
            'Platform profile was skipped because core initialization failed.'
        )
    }
}

# ---------------------------------------------------------------------------
# Personal customization
# ---------------------------------------------------------------------------

# Personal customization is deliberately independent of core initialization.
# It always runs last when its file is available.
#
# Customization scripts should check for required profile commands before
# calling them if core initialization may have failed.

if ($script:PwshProfilePersonalDirectory) {
    $CustomProfilePath = Join-Path `
        -Path $script:PwshProfilePersonalDirectory `
        -ChildPath 'HETFSCustom.ps1'

    if (Test-Path `
        -LiteralPath $CustomProfilePath `
        -PathType Leaf `
        -ErrorAction SilentlyContinue) {

        $PreviousErrorActionPreference = $ErrorActionPreference

        try {
            $ErrorActionPreference = 'Stop'

            # Dot-source directly into the loader's scope.
            $null = . $CustomProfilePath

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
    else {
        $script:PwshProfileCustomizationStatus = 'NotFound'
    }
}
else {
    $script:PwshProfileCustomizationStatus = 'Unavailable'

    Add-PwshProfileLoadWarning -Message (
        'Personal customization could not be checked because the runtime root is unavailable.'
    )
}

# ---------------------------------------------------------------------------
# Startup summary
# ---------------------------------------------------------------------------

$ProfileErrorCount = $script:PwshProfileLoadErrors.Count
$ProfileWarningCount = $script:PwshProfileLoadWarnings.Count

if (($ProfileErrorCount + $ProfileWarningCount) -gt 0) {
    $StartupSummary = (
        'PowerShell profile startup completed with {0} error(s) ' +
        'and {1} warning(s).' 
    ) -f $ProfileErrorCount, $ProfileWarningCount

    Write-Warning `
        -Message $StartupSummary `
        -WarningAction Continue

    if (Get-Command `
        -Name Get-ProfileStatus `
        -CommandType Function `
        -ErrorAction SilentlyContinue) {

        Write-Information `
            -MessageData 'Run Get-ProfileStatus for detailed diagnostics.' `
            -InformationAction Continue
    }
}

# ---------------------------------------------------------------------------
# End of profile loader
# ---------------------------------------------------------------------------
