#Requires -Version 7.0

<#
.SYNOPSIS
    Provides portable directory navigation functions.

.DESCRIPTION
    Adds shortcuts for common user directories, moving up directory
    levels, creating directories and entering them, and navigating
    to the pwsh-config profile runtime root.

    Design principles:
      - Preserve existing commands and user-defined functions.
      - Register functions only when their names are available.
      - Use literal paths for filesystem navigation.
      - Support -WhatIf and -Confirm for directory creation.
      - Do not modify persistent environment variables.
      - Do not create directories during profile startup.
      - Keep shared navigation functions portable.
      - Register navigation aliases only when their names are available.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Module:  05-navigation.ps1

    Load this module after 00-core.ps1 when core diagnostics are available.

    Public functions:
        home       Navigate to the user's home directory.
        desktop    Navigate to the user's Desktop directory.
        documents  Navigate to the user's Documents directory.
        downloads  Navigate to the user's Downloads directory.
        temp       Navigate to the temporary directory.
        up         Move up one or more directory levels.
        mkcd       Create a directory and navigate into it.
        proot      Navigate to the pwsh-config profile runtime root.

    Public aliases:
        dtop -> desktop
        docs -> documents
        dl   -> downloads
        tmp  -> temp
        mcd  -> mkcd

    proot navigates to the installed pwsh-config profile runtime root.
    It does not navigate to a Git repository root. Use groot from
    04-git.ps1 to navigate to the current Git repository root.

    proot depends on Get-ProfilePath from 00-core.ps1. An existing
    user-defined Get-ProfilePath command takes precedence.

    Desktop and Documents use .NET special-folder APIs. These APIs
    may not honor Linux XDG user-directory overrides.

    Downloads uses the conventional Downloads subdirectory under
    the .NET UserProfile special folder. Localized or relocated
    Downloads directories may require a user-specific override
    in HETFSCustom.ps1.

    The temp function uses the .NET temporary-directory API.
    If the operating system provides a relative temporary path,
    it is resolved against the current filesystem location.
#>

# Do not enable strict mode in a dot-sourced interactive profile module.

# ============================================================
# Diagnostics
# ============================================================

function Write-ProfileNavigationDiagnostic {
    <#
    .SYNOPSIS
        Writes navigation module diagnostics.

    .DESCRIPTION
        Uses the shared core diagnostic function when available.
        Falls back to standard PowerShell diagnostic streams when
        the core function is unavailable.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
        [string]$Status,

        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Message
    )

    $DiagnosticCommand = Get-Command `
        -Name 'Write-PwshConfigDiagnostic' `
        -CommandType Function `
        -ErrorAction SilentlyContinue

    if ($null -ne $DiagnosticCommand) {
        try {
            Write-PwshConfigDiagnostic `
                -Module '05-navigation' `
                -Status $Status `
                -Message $Message
            return
        }
        catch {
            Write-Verbose (
                'The core diagnostic function could not record a ' +
                "navigation diagnostic: $($_.Exception.Message)"
            )
        }
    }

    $FullMessage = 'pwsh-config [05-navigation] {0}: {1}' -f $Status, $Message

    switch ($Status) {
        'Error'   { Write-Error   -Message $FullMessage -ErrorAction Continue }
        'Warning' { Write-Warning -Message $FullMessage }
        default   { Write-Verbose -Message $FullMessage }
    }
}

function Stop-ProfileNavigation {
    <#
    .SYNOPSIS
        Records a navigation error and throws a terminating exception.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message
    )

    Write-ProfileNavigationDiagnostic -Status 'Error' -Message $Message
    throw $Message
}

# ============================================================
# Internal navigation helper
# ============================================================

function Set-ProfileNavigationLocation {
    <#
    .SYNOPSIS
        Validates a directory path and changes the current location.

    .DESCRIPTION
        Uses literal filesystem paths and records navigation failures
        through the profile diagnostic system when available.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Container -ErrorAction SilentlyContinue)) {
        Stop-ProfileNavigation -Message (
            'Navigation target does not exist or is not a directory: {0}' -f $Path
        )
    }

    try {
        Set-Location -LiteralPath $Path -ErrorAction Stop
    }
    catch {
        Stop-ProfileNavigation -Message (
            'Unable to navigate to "{0}". {1}' -f $Path, $_.Exception.Message
        )
    }
}

# ============================================================
# Common directories
# ============================================================

if (-not (Get-Command -Name 'home' -ErrorAction SilentlyContinue)) {
    function home {
        <#
        .SYNOPSIS
            Navigate to the current user's home directory.
        #>
        [CmdletBinding()]
        param()

        Set-ProfileNavigationLocation -Path $HOME
    }
}

if (-not (Get-Command -Name 'desktop' -ErrorAction SilentlyContinue)) {
    function desktop {
        <#
        .SYNOPSIS
            Navigate to the current user's Desktop directory.

        .DESCRIPTION
            Uses the .NET DesktopDirectory special-folder API.
            Linux XDG user-directory overrides may not be honored.
        #>
        [CmdletBinding()]
        param()

        $DesktopPath = [Environment]::GetFolderPath(
            [Environment+SpecialFolder]::DesktopDirectory
        )

        if ([string]::IsNullOrWhiteSpace($DesktopPath)) {
            Stop-ProfileNavigation -Message (
                'Could not determine the Desktop directory on this system.'
            )
        }

        Set-ProfileNavigationLocation -Path $DesktopPath
    }
}

if (-not (Get-Command -Name 'documents' -ErrorAction SilentlyContinue)) {
    function documents {
        <#
        .SYNOPSIS
            Navigate to the current user's Documents directory.

        .DESCRIPTION
            Uses the .NET MyDocuments special-folder API.
            Linux XDG user-directory overrides may not be honored.
        #>
        [CmdletBinding()]
        param()

        $DocumentsPath = [Environment]::GetFolderPath(
            [Environment+SpecialFolder]::MyDocuments
        )

        if ([string]::IsNullOrWhiteSpace($DocumentsPath)) {
            Stop-ProfileNavigation -Message (
                'Could not determine the Documents directory on this system.'
            )
        }

        Set-ProfileNavigationLocation -Path $DocumentsPath
    }
}

if (-not (Get-Command -Name 'downloads' -ErrorAction SilentlyContinue)) {
    function downloads {
        <#
        .SYNOPSIS
            Navigate to the current user's Downloads directory.

        .DESCRIPTION
            Uses the conventional Downloads subdirectory under the
            .NET UserProfile special folder.

            Localized or relocated Downloads directories may require
            a user-specific override in HETFSCustom.ps1.
        #>
        [CmdletBinding()]
        param()

        $UserProfile = [Environment]::GetFolderPath(
            [Environment+SpecialFolder]::UserProfile
        )

        if ([string]::IsNullOrWhiteSpace($UserProfile)) {
            Stop-ProfileNavigation -Message (
                'Could not determine the current user profile directory.'
            )
        }

        $DownloadsPath = Join-Path -Path $UserProfile -ChildPath 'Downloads'
        Set-ProfileNavigationLocation -Path $DownloadsPath
    }
}

if (-not (Get-Command -Name 'temp' -ErrorAction SilentlyContinue)) {
    function temp {
        <#
        .SYNOPSIS
            Navigate to the current user's temporary directory.

        .DESCRIPTION
            Uses the .NET platform-aware temporary-directory API.
            Relative paths are resolved against the current filesystem
            location before navigation.
        #>
        [CmdletBinding()]
        param()

        $TemporaryPath = [System.IO.Path]::GetTempPath()

        if ([string]::IsNullOrWhiteSpace($TemporaryPath)) {
            Stop-ProfileNavigation -Message (
                'Could not determine the temporary directory.'
            )
        }

        try {
            $TemporaryPath = [System.IO.Path]::GetFullPath($TemporaryPath)
        }
        catch {
            Stop-ProfileNavigation -Message (
                'Could not resolve the temporary directory. {0}' -f $_.Exception.Message
            )
        }

        Set-ProfileNavigationLocation -Path $TemporaryPath
    }
}

# ============================================================
# Directory navigation
# ============================================================

if (-not (Get-Command -Name 'up' -ErrorAction SilentlyContinue)) {
    function up {
        <#
        .SYNOPSIS
            Move up one or more directory levels.

        .DESCRIPTION
            Calculates the complete destination before changing the
            current location. If the requested number of parent levels
            is unavailable, the current location remains unchanged.

        .PARAMETER Levels
            Number of parent directory levels to move up.

        .EXAMPLE
            up

            Move to the parent directory.

        .EXAMPLE
            up 3

            Move up three directory levels.
        #>
        [CmdletBinding()]
        param(
            [Parameter(Position = 0)]
            [ValidateRange(1, 100)]
            [int]$Levels = 1
        )

        $CurrentLocation = Get-Location

        if ($CurrentLocation.Provider.Name -ne 'FileSystem') {
            Stop-ProfileNavigation -Message (
                'up can only be used from a FileSystem location.'
            )
        }

        $CurrentPath = $CurrentLocation.ProviderPath

        if ([string]::IsNullOrWhiteSpace($CurrentPath)) {
            Stop-ProfileNavigation -Message (
                'Could not determine the current filesystem directory.'
            )
        }

        try {
            $TargetPath = [System.IO.Path]::GetFullPath($CurrentPath)
        }
        catch {
            Stop-ProfileNavigation -Message (
                'Could not resolve the current directory. {0}' -f $_.Exception.Message
            )
        }

        for ($Level = 0; $Level -lt $Levels; $Level++) {
            $ParentDirectory = [System.IO.DirectoryInfo]::new($TargetPath).Parent

            if ($null -eq $ParentDirectory) {
                Stop-ProfileNavigation -Message (
                    'Cannot move up {0} level(s): the filesystem root has been reached.' -f $Levels
                )
            }

            $TargetPath = $ParentDirectory.FullName
        }

        Set-ProfileNavigationLocation -Path $TargetPath
    }
}

# ============================================================
# Directory creation
# ============================================================

if (-not (Get-Command -Name 'mkcd' -ErrorAction SilentlyContinue)) {
    function mkcd {
        <#
        .SYNOPSIS
            Create a directory and navigate into it.

        .DESCRIPTION
            Creates the requested directory if it does not exist,
            then navigates into it.

            Existing directories are reused. Existing files are not
            overwritten.

            Supports -WhatIf and -Confirm.

        .PARAMETER Path
            Directory path to create. Relative paths are resolved
            against the current filesystem location.

        .OUTPUTS
            None.

        .EXAMPLE
            mkcd projects

            Create the projects directory and enter it.

        .EXAMPLE
            mkcd C:\Development\NewProject -WhatIf

            Preview the directory creation and navigation.
        #>
        [CmdletBinding(SupportsShouldProcess)]
        param(
            [Parameter(Mandatory, Position = 0)]
            [ValidateNotNullOrEmpty()]
            [string]$Path
        )

        if ([string]::IsNullOrWhiteSpace($Path)) {
            Stop-ProfileNavigation -Message (
                'mkcd: A directory path must be specified.'
            )
        }

        $CurrentLocation = Get-Location

        if ($CurrentLocation.Provider.Name -ne 'FileSystem') {
            Stop-ProfileNavigation -Message (
                'mkcd: The command can only be used from a FileSystem location.'
            )
        }

        try {
            if ([System.IO.Path]::IsPathRooted($Path)) {
                $TargetPath = [System.IO.Path]::GetFullPath($Path)
            }
            else {
                $TargetPath = [System.IO.Path]::GetFullPath(
                    (Join-Path -Path $CurrentLocation.ProviderPath -ChildPath $Path)
                )
            }
        }
        catch {
            Stop-ProfileNavigation -Message (
                'mkcd: Could not resolve the requested directory path. {0}' -f $_.Exception.Message
            )
        }

        if (Test-Path -LiteralPath $TargetPath -PathType Leaf) {
            Stop-ProfileNavigation -Message (
                'mkcd: A file already exists at the requested path: {0}' -f $TargetPath
            )
        }

        if ($PSCmdlet.ShouldProcess($TargetPath, 'Create directory and navigate')) {
            try {
                [void][System.IO.Directory]::CreateDirectory($TargetPath)
            }
            catch {
                Stop-ProfileNavigation -Message (
                    'mkcd: Could not create "{0}". {1}' -f $TargetPath, $_.Exception.Message
                )
            }

            Set-ProfileNavigationLocation -Path $TargetPath
        }
    }
}

# ============================================================
# Profile runtime navigation
# ============================================================

if (-not (Get-Command -Name 'proot' -ErrorAction SilentlyContinue)) {
    function proot {
        <#
        .SYNOPSIS
            Navigate to the pwsh-config profile runtime root.

        .DESCRIPTION
            Uses Get-ProfilePath from 00-core.ps1 to resolve the
            installed pwsh-config runtime root.

            This is not the Git repository root. Use groot from
            04-git.ps1 to navigate to a Git repository root.
        #>
        [CmdletBinding()]
        param()

        if (-not (Get-Command -Name 'Get-ProfilePath' -ErrorAction SilentlyContinue)) {
            Stop-ProfileNavigation -Message (
                'proot: Get-ProfilePath is unavailable. Ensure profile/00-core.ps1 has loaded.'
            )
        }

        try {
            $ProfileRoot = Get-ProfilePath -RelativePath '.'
        }
        catch {
            Stop-ProfileNavigation -Message (
                'proot: Could not resolve the pwsh-config profile root. {0}' -f $_.Exception.Message
            )
        }

        if ([string]::IsNullOrWhiteSpace([string]$ProfileRoot)) {
            Stop-ProfileNavigation -Message (
                'proot: The pwsh-config profile root is empty.'
            )
        }

        Set-ProfileNavigationLocation -Path ([string]$ProfileRoot)

        Write-ProfileNavigationDiagnostic -Status 'Info' -Message (
            'Navigated to the pwsh-config profile runtime root: {0}' -f $ProfileRoot
        )
    }
}

# ============================================================
# Navigation alias registration
# ============================================================

$ProfileNavigationAliases = @(
    [pscustomobject]@{ Name = 'dtop'; Value = 'desktop';   Description = 'Navigate to the Desktop directory' }
    [pscustomobject]@{ Name = 'docs'; Value = 'documents'; Description = 'Navigate to the Documents directory' }
    [pscustomobject]@{ Name = 'dl';   Value = 'downloads'; Description = 'Navigate to the Downloads directory' }
    [pscustomobject]@{ Name = 'tmp';  Value = 'temp';      Description = 'Navigate to the temporary directory' }
    [pscustomobject]@{ Name = 'mcd';  Value = 'mkcd';      Description = 'Create a directory and navigate into it' }
)

$RegisteredAliases = [System.Collections.Generic.List[string]]::new()
$SkippedAliases    = [System.Collections.Generic.List[string]]::new()
$FailedAliases     = [System.Collections.Generic.List[string]]::new()

foreach ($ProfileAlias in $ProfileNavigationAliases) {
    $ExistingCommand = Get-Command `
        -Name $ProfileAlias.Name `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($null -ne $ExistingCommand) {
        $SkippedAliases.Add($ProfileAlias.Name)

        Write-Verbose (
            "Skipping navigation alias '{0}': the name is already occupied by a {1}." -f
            $ProfileAlias.Name,
            $ExistingCommand.CommandType
        )

        continue
    }

    $TargetCommand = Get-Command `
        -Name $ProfileAlias.Value `
        -CommandType Function `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($null -eq $TargetCommand) {
        $SkippedAliases.Add($ProfileAlias.Name)

        Write-ProfileNavigationDiagnostic -Status 'Skipped' -Message (
            "Navigation alias '{0}' was skipped because target function '{1}' is unavailable." -f
            $ProfileAlias.Name,
            $ProfileAlias.Value
        )

        continue
    }

    try {
        Set-Alias `
            -Name $ProfileAlias.Name `
            -Value $TargetCommand.Name `
            -Description $ProfileAlias.Description `
            -Scope Global `
            -ErrorAction Stop

        $RegisteredAliases.Add($ProfileAlias.Name)

        Write-Verbose (
            "Registered navigation alias '{0}' -> '{1}'." -f
            $ProfileAlias.Name,
            $ProfileAlias.Value
        )
    }
    catch {
        $FailedAliases.Add($ProfileAlias.Name)

        Write-ProfileNavigationDiagnostic -Status 'Warning' -Message (
            "Unable to register navigation alias '{0}': {1}" -f
            $ProfileAlias.Name,
            $_.Exception.Message
        )
    }
}

# ============================================================
# Registration summary
# ============================================================

$RegisteredCount = $RegisteredAliases.Count
$SkippedCount    = $SkippedAliases.Count
$FailedCount     = $FailedAliases.Count

$SummaryStatus = if ($FailedCount -gt 0) {
    'Warning'
} elseif ($RegisteredCount -gt 0) {
    'Loaded'
} else {
    'Skipped'
}

Write-ProfileNavigationDiagnostic -Status $SummaryStatus -Message (
    'Navigation module loaded. {0} aliases registered, {1} skipped, {2} failed.' -f
    $RegisteredCount,
    $SkippedCount,
    $FailedCount
)

if ($RegisteredCount -gt 0) {
    Write-Verbose ('Registered navigation aliases: {0}' -f ($RegisteredAliases -join ', '))
}
if ($SkippedCount -gt 0) {
    Write-Verbose ('Skipped navigation aliases: {0}' -f ($SkippedAliases -join ', '))
}
if ($FailedCount -gt 0) {
    Write-Verbose ('Failed navigation aliases: {0}' -f ($FailedAliases -join ', '))
}

# ============================================================
# Cleanup
#
# Public functions, aliases, and helpers remain available.
# Temporary initialization variables are removed.
# ============================================================

Remove-Variable -Name @(
    'ProfileNavigationAliases'
    'ProfileAlias'
    'ExistingCommand'
    'TargetCommand'
    'RegisteredAliases'
    'SkippedAliases'
    'FailedAliases'
    'RegisteredCount'
    'SkippedCount'
    'FailedCount'
    'SummaryStatus'
) -Scope Script -ErrorAction SilentlyContinue
