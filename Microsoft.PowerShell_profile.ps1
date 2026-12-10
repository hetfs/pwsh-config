#Requires -Version 7.0

<#
.SYNOPSIS
Loads the installed modular PowerShell profile.

.DESCRIPTION
Loads the managed PowerShell profile components in the following order:

  1. Core initialization (00-core.ps1).
  2. Shared profile modules, in the standard order below.
  3. Exactly one platform-specific extension.
  4. Personal customization (HETFSCustom.ps1).

Each component is dot-sourced directly into the loader's scope. A failure
in one shared module does not prevent later shared modules from loading.

Core initialization is required before shared modules and the platform
extension can load. Personal customization is attempted independently
and always runs last when its file is available.

Startup does not download, install, update, create directories, or
persistently modify the environment.

.NOTES
Project: https://github.com/hetfs/pwsh-config
Requires: PowerShell 7.0 or later

Standard shared module order:
  01-environment 02-editor 03-aliases 04-functions 05-navigation
  06-git 07-psreadline 08-completions 09-prompt 10-docker 11-eza
  12-bat 13-ripgrep 14-delta 15-fzf 16-zoxide 17-help

Keep the module list below synchronized with the installer's managed
inventory and with the module list in 17-help.ps1.

Platform files:
  profile.d/windows.ps1
  profile.d/linux.ps1
  profile.d/macos.ps1

Diagnostic state (script scope, shared with dot-sourced modules):
  $script:PwshProfileLoadedModules
  $script:PwshProfileSkippedModules
  $script:PwshProfileFailedModules
  $script:PwshProfileLoadErrors
  $script:PwshProfileLoadWarnings
  $script:PwshProfileCoreInitialized
  $script:PwshProfilePlatform
  $script:PwshProfilePlatformStatus
  $script:PwshProfileCustomizationStatus
  $script:PwshProfileDirectory

PwshProfileDirectory is owned and initialized by 00-core.ps1.
The loader discovers the module directory but never assigns that variable.

Platform status:
  NotLoaded, Loaded, Failed, NotFound, Skipped, Unsupported

Customization status:
  NotFound, Loaded, Failed, Unavailable

Reserved names:
  Variables starting with 'PwshLoader' belong to this loader.
  Components are dot-sourced into this scope and must not assign
  variables with that prefix.

  The loader removes its temporary variables and helper functions
  when startup finishes. The PwshProfile diagnostic state remains.

Modules should avoid writing unintended success-stream output. Such
output is discarded. Modules that invoke native executables should
check their exit codes explicitly when success matters.
#>

# ---------------------------------------------------------------------------
# Diagnostics state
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
    <#
    .SYNOPSIS
    Records and reports a profile loading error.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message
    )

    [void]$script:PwshProfileLoadErrors.Add($Message)

    Write-Error -Message $Message -ErrorAction Continue
}

function Add-PwshProfileLoadWarning {
    <#
    .SYNOPSIS
    Records and reports a profile loading warning.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message
    )

    [void]$script:PwshProfileLoadWarnings.Add($Message)

    Write-Warning -Message $Message -WarningAction Continue
}

function Test-PwshLoaderRegularFile {
    <#
    .SYNOPSIS
    Checks whether a component is a regular, non-reparse-point file.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf -ErrorAction SilentlyContinue)) {
        return $false
    }

    try {
        $Item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop

        return (
            -not $Item.PSIsContainer -and
            -not ($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        )
    }
    catch {
        return $false
    }
}

function Test-PwshLoaderDirectory {
    <#
    .SYNOPSIS
    Checks whether a runtime directory is a regular directory.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Container -ErrorAction SilentlyContinue)) {
        return $false
    }

    try {
        $Item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop

        return (
            $Item.PSIsContainer -and
            -not ($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        )
    }
    catch {
        return $false
    }
}

function Test-PwshLoaderPathEntryExists {
    <#
    .SYNOPSIS
    Checks whether a filesystem entry exists, including non-regular entries.

    .DESCRIPTION
    Used to distinguish a missing customization file from an existing
    path that cannot be loaded as a regular file.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    try {
        $null = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
        return $true
    }
    catch {
        return $false
    }
}

# ---------------------------------------------------------------------------
# Runtime paths
# ---------------------------------------------------------------------------

$script:PwshProfileRuntimeRoot = $PSScriptRoot
$script:PwshProfileModuleDirectory = $null
$script:PwshProfilePlatformDirectory = $null
$script:PwshProfilePersonalDirectory = $null

# PwshProfileDirectory is deliberately not initialized here.
# 00-core.ps1 owns its initialization and ReadOnly protection.

$PwshLoaderRootAvailable = $false

if (-not [string]::IsNullOrWhiteSpace($script:PwshProfileRuntimeRoot)) {
    $PwshLoaderRootAvailable = Test-PwshLoaderDirectory `
        -Path $script:PwshProfileRuntimeRoot
}

if ($PwshLoaderRootAvailable) {
    $script:PwshProfileModuleDirectory = Join-Path `
        -Path $script:PwshProfileRuntimeRoot `
        -ChildPath 'profile'

    $script:PwshProfilePlatformDirectory = Join-Path `
        -Path $script:PwshProfileRuntimeRoot `
        -ChildPath 'profile.d'

    $script:PwshProfilePersonalDirectory = Split-Path `
        -Path $script:PwshProfileRuntimeRoot `
        -Parent

    if (-not (Test-PwshLoaderDirectory -Path $script:PwshProfileModuleDirectory)) {
        Add-PwshProfileLoadError -Message (
            'The shared profile module directory is unavailable or is a reparse point: {0}' -f
            $script:PwshProfileModuleDirectory
        )
    }
}
else {
    Add-PwshProfileLoadError -Message (
        'The profile runtime directory is unavailable or is a reparse point. ' +
        'The managed profile cannot be initialized.'
    )
}

# ---------------------------------------------------------------------------
# Platform detection
# ---------------------------------------------------------------------------

$PwshLoaderPlatformFile = $null

if ($IsWindows) {
    $PwshLoaderPlatformFile = 'windows.ps1'
    $script:PwshProfilePlatform = 'Windows'
}
elseif ($IsLinux) {
    $PwshLoaderPlatformFile = 'linux.ps1'
    $script:PwshProfilePlatform = 'Linux'
}
elseif ($IsMacOS) {
    $PwshLoaderPlatformFile = 'macos.ps1'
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
# Component inventory
# ---------------------------------------------------------------------------

$PwshLoaderSharedModules = @(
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

$PwshLoaderComponents = [System.Collections.Generic.List[object]]::new()

[void]$PwshLoaderComponents.Add(
    [pscustomobject]@{
        Id   = '00-core.ps1'
        Kind = 'Core'
        Path = if ($PwshLoaderRootAvailable) {
            Join-Path -Path $script:PwshProfileModuleDirectory -ChildPath '00-core.ps1'
        }
        else {
            $null
        }
    }
)

foreach ($PwshLoaderName in $PwshLoaderSharedModules) {
    [void]$PwshLoaderComponents.Add(
        [pscustomobject]@{
            Id   = $PwshLoaderName
            Kind = 'Shared'
            Path = if ($PwshLoaderRootAvailable) {
                Join-Path -Path $script:PwshProfileModuleDirectory -ChildPath $PwshLoaderName
            }
            else {
                $null
            }
        }
    )
}

if ($PwshLoaderPlatformFile) {
    [void]$PwshLoaderComponents.Add(
        [pscustomobject]@{
            Id   = "profile.d/$PwshLoaderPlatformFile"
            Kind = 'Platform'
            Path = if ($PwshLoaderRootAvailable) {
                Join-Path -Path $script:PwshProfilePlatformDirectory -ChildPath $PwshLoaderPlatformFile
            }
            else {
                $null
            }
        }
    )
}

[void]$PwshLoaderComponents.Add(
    [pscustomobject]@{
        Id   = 'HETFSCustom.ps1'
        Kind = 'Custom'
        Path = if ($script:PwshProfilePersonalDirectory) {
            Join-Path -Path $script:PwshProfilePersonalDirectory -ChildPath 'HETFSCustom.ps1'
        }
        else {
            $null
        }
    }
)

$PwshLoaderKindLabels = @{
    Core     = 'core file'
    Shared   = 'module'
    Platform = 'platform profile'
    Custom   = 'personal customization'
}

# ---------------------------------------------------------------------------
# Load components
# ---------------------------------------------------------------------------

foreach ($PwshLoaderComponent in $PwshLoaderComponents) {
    $PwshLoaderId = $PwshLoaderComponent.Id
    $PwshLoaderKind = $PwshLoaderComponent.Kind
    $PwshLoaderPath = $PwshLoaderComponent.Path

    # Shared modules and the platform extension require successful core
    # initialization. Personal customization does not.

    if (
        ($PwshLoaderKind -eq 'Shared' -or $PwshLoaderKind -eq 'Platform') -and
        -not $script:PwshProfileCoreInitialized
    ) {
        [void]$script:PwshProfileSkippedModules.Add($PwshLoaderId)

        if ($PwshLoaderKind -eq 'Platform') {
            $script:PwshProfilePlatformStatus = 'Skipped'
        }

        continue
    }

    if ([string]::IsNullOrWhiteSpace($PwshLoaderPath)) {
        $PwshLoaderFileFound = $false
    }
    else {
        $PwshLoaderFileFound = Test-PwshLoaderRegularFile -Path $PwshLoaderPath
    }

    if (-not $PwshLoaderFileFound) {
        switch ($PwshLoaderKind) {
            'Core' {
                [void]$script:PwshProfileFailedModules.Add($PwshLoaderId)

                if ($PwshLoaderRootAvailable) {
                    Add-PwshProfileLoadError -Message (
                        'Required profile file is missing, inaccessible, or is a reparse point: {0}' -f
                        $PwshLoaderPath
                    )
                }
            }

            'Shared' {
                [void]$script:PwshProfileSkippedModules.Add($PwshLoaderId)

                Add-PwshProfileLoadWarning -Message (
                    'Profile module is missing, inaccessible, or is a reparse point; skipped: {0}' -f
                    $PwshLoaderPath
                )
            }

            'Platform' {
                [void]$script:PwshProfileSkippedModules.Add($PwshLoaderId)
                $script:PwshProfilePlatformStatus = 'NotFound'

                Add-PwshProfileLoadWarning -Message (
                    'Platform profile is missing, inaccessible, or is a reparse point; skipped: {0}' -f
                    $PwshLoaderPath
                )
            }

            'Custom' {
                if ([string]::IsNullOrWhiteSpace($PwshLoaderPath)) {
                    $script:PwshProfileCustomizationStatus = 'Unavailable'

                    Add-PwshProfileLoadWarning -Message (
                        'Personal customization could not be checked because the runtime root is unavailable.'
                    )
                }
                elseif (Test-PwshLoaderPathEntryExists -Path $PwshLoaderPath) {
                    $script:PwshProfileCustomizationStatus = 'Unavailable'

                    Add-PwshProfileLoadWarning -Message (
                        'Personal customization exists but is not an accessible regular file: {0}' -f
                        $PwshLoaderPath
                    )
                }
                else {
                    $script:PwshProfileCustomizationStatus = 'NotFound'
                }
            }
        }

        continue
    }

    $PwshLoaderSavedPreference = $ErrorActionPreference

    try {
        $ErrorActionPreference = 'Stop'

        # Dot-source into the loader's scope.
        # Discard unintended success-stream output.
        $null = . $PwshLoaderPath

        [void]$script:PwshProfileLoadedModules.Add($PwshLoaderId)

        switch ($PwshLoaderKind) {
            'Core' {
                $script:PwshProfileCoreInitialized = $true
            }

            'Platform' {
                $script:PwshProfilePlatformStatus = 'Loaded'
            }

            'Custom' {
                $script:PwshProfileCustomizationStatus = 'Loaded'
            }
        }
    }
    catch {
        [void]$script:PwshProfileFailedModules.Add($PwshLoaderId)

        switch ($PwshLoaderKind) {
            'Platform' {
                $script:PwshProfilePlatformStatus = 'Failed'
            }

            'Custom' {
                $script:PwshProfileCustomizationStatus = 'Failed'
            }
        }

        $PwshLoaderLocation = ''

        if ($_.InvocationInfo -and $_.InvocationInfo.ScriptName) {
            $PwshLoaderLocation = ' [{0}:{1}]' -f
                (Split-Path -Path $_.InvocationInfo.ScriptName -Leaf),
                $_.InvocationInfo.ScriptLineNumber
        }

        Add-PwshProfileLoadError -Message (
            "Profile {0} '{1}' failed: {2}{3}" -f
            $PwshLoaderKindLabels[$PwshLoaderKind],
            $PwshLoaderId,
            $_.Exception.Message,
            $PwshLoaderLocation
        )
    }
    finally {
        $ErrorActionPreference = $PwshLoaderSavedPreference
    }
}

# ---------------------------------------------------------------------------
# Post-load diagnostics
# ---------------------------------------------------------------------------

if (-not $script:PwshProfileCoreInitialized) {
    Add-PwshProfileLoadWarning -Message (
        'Shared profile modules and the platform profile were skipped because core initialization failed.'
    )
}

# ---------------------------------------------------------------------------
# Startup summary
# ---------------------------------------------------------------------------

$PwshLoaderErrorCount = $script:PwshProfileLoadErrors.Count
$PwshLoaderWarningCount = $script:PwshProfileLoadWarnings.Count

if (($PwshLoaderErrorCount + $PwshLoaderWarningCount) -gt 0) {
    $PwshLoaderSummary = (
        'PowerShell profile startup completed with {0} error(s) and {1} warning(s).'
    ) -f $PwshLoaderErrorCount, $PwshLoaderWarningCount

    Write-Warning -Message $PwshLoaderSummary -WarningAction Continue

    if (
        Get-Command -Name Get-ProfileStatus -CommandType Function -ErrorAction SilentlyContinue
    ) {
        Write-Information `
            -MessageData 'Run Get-ProfileStatus for detailed diagnostics.' `
            -InformationAction Continue
    }
}

# ---------------------------------------------------------------------------
# Cleanup
# ---------------------------------------------------------------------------

Remove-Variable -Name 'PwshLoader*' -ErrorAction SilentlyContinue

Remove-Item -Path 'Function:\Add-PwshProfileLoadError' -ErrorAction SilentlyContinue
Remove-Item -Path 'Function:\Add-PwshProfileLoadWarning' -ErrorAction SilentlyContinue
Remove-Item -Path 'Function:\Test-PwshLoaderRegularFile' -ErrorAction SilentlyContinue
Remove-Item -Path 'Function:\Test-PwshLoaderDirectory' -ErrorAction SilentlyContinue
Remove-Item -Path 'Function:\Test-PwshLoaderPathEntryExists' -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# End of profile loader
# ---------------------------------------------------------------------------
