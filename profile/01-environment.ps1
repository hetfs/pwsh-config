
#Requires -Version 7.0

<#
.SYNOPSIS
    Configures the PowerShell profile environment.

.DESCRIPTION
    Provides helpers for managing the current process environment.

    Changes are session-scoped. This module does not modify persistent
    user or machine environment variables.

    Responsibilities:
      - Manage the current process PATH.
      - Add existing user-level tool directories.
      - Preserve unrelated PATH entries.
      - Maintain deterministic user-directory ordering.
      - Report environment configuration diagnostics.

    By default, existing ~/.local/bin and ~/.cargo/bin directories
    are configured automatically when the profile loads.

    Automatic initialization can be disabled by setting:

        PWSH_CONFIG_SKIP_USER_PATHS=1

    The Add-ProfileUserPaths function remains available when automatic
    initialization is disabled.

.NOTES
    Load order:
      This module expects 00-core.ps1 to provide
      Write-PwshConfigDiagnostic. A local diagnostic fallback is used
      when the core function is unavailable.

    PATH changes affect only the current PowerShell process.
#>

# ============================================================
# Diagnostics
# ============================================================

function Write-ProfileEnvironmentDiagnostic {
    <#
    .SYNOPSIS
        Writes an environment-module diagnostic.

    .DESCRIPTION
        Delegates to the core diagnostic implementation when available.
        Provides a standalone fallback for isolated module testing.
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
        Write-PwshConfigDiagnostic `
            -Module '01-environment' `
            -Status $Status `
            -Message $Message

        return
    }

    $FullMessage = 'pwsh-config [01-environment] {0}: {1}' -f
        $Status,
        $Message

    switch ($Status) {
        'Warning' {
            Write-Warning -Message $FullMessage -WarningAction Continue
        }

        'Error' {
            Write-Error -Message $FullMessage -ErrorAction Continue
        }

        default {
            Write-Verbose -Message $FullMessage
        }
    }
}

# ============================================================
# PATH Management
# ============================================================

function Add-ProfilePath {
    <#
    .SYNOPSIS
        Adds an existing directory to the current process PATH.

    .DESCRIPTION
        Adds a directory to PATH without adding a duplicate normalized
        path entry.

        Environment variables in the supplied path are expanded before
        validation. Surrounding quotes are removed to support paths
        supplied by installers and configuration files.

        Existing PATH entries are preserved except for empty entries,
        which are removed when PATH is rebuilt.

        Duplicate detection compares normalized full paths. Symbolic
        links are not resolved, so different paths to the same physical
        directory may still be treated as separate entries.

        Path comparisons are case-insensitive on Windows and
        case-sensitive on Unix-like platforms.

    .PARAMETER Path
        Directory to add to PATH.

    .PARAMETER Position
        Where to place the directory.

        Prepend (default) places the directory first, allowing it to
        take precedence over existing entries.

        Append places it last, allowing existing entries to take
        precedence.

    .OUTPUTS
        System.Boolean
        True when PATH was changed; otherwise, False.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [ValidateSet('Prepend', 'Append')]
        [string]$Position = 'Prepend'
    )

    $ExpandedPath = [Environment]::ExpandEnvironmentVariables(
        $Path.Trim()
    )

    if ([string]::IsNullOrWhiteSpace($ExpandedPath)) {
        Write-ProfileEnvironmentDiagnostic `
            -Status 'Warning' `
            -Message 'The supplied PATH directory is empty.'

        return $false
    }

    # Remove surrounding quotes from paths supplied by configuration.
    $ExpandedPath = $ExpandedPath.Trim('"').Trim("'")

    if ([string]::IsNullOrWhiteSpace($ExpandedPath)) {
        Write-ProfileEnvironmentDiagnostic `
            -Status 'Warning' `
            -Message 'The supplied PATH directory is empty after quote removal.'

        return $false
    }

    if (-not (Test-Path `
        -LiteralPath $ExpandedPath `
        -PathType Container `
        -ErrorAction SilentlyContinue)) {

        Write-ProfileEnvironmentDiagnostic `
            -Status 'Skipped' `
            -Message "PATH directory does not exist: $ExpandedPath"

        return $false
    }

    try {
        $ResolvedPath = [System.IO.Path]::GetFullPath($ExpandedPath)
    }
    catch {
        Write-ProfileEnvironmentDiagnostic `
            -Status 'Warning' `
            -Message (
                "Invalid PATH directory '{0}': {1}" -f
                $ExpandedPath,
                $_.Exception.Message
            )

        return $false
    }

    $PathSeparator = [string][System.IO.Path]::PathSeparator

    $PathComparison = if ($IsWindows) {
        [System.StringComparison]::OrdinalIgnoreCase
    }
    else {
        [System.StringComparison]::Ordinal
    }

    $CurrentEntries = @()

    if (-not [string]::IsNullOrWhiteSpace($env:PATH)) {
        $CurrentEntries = @(
            $env:PATH -split [regex]::Escape($PathSeparator) |
                Where-Object {
                    -not [string]::IsNullOrWhiteSpace($_)
                }
        )
    }

    foreach ($Entry in $CurrentEntries) {
        $NormalizedEntry = $Entry.Trim().Trim('"').Trim("'")

        if ([string]::IsNullOrWhiteSpace($NormalizedEntry)) {
            continue
        }

        try {
            $ExistingPath = [System.IO.Path]::GetFullPath(
                [Environment]::ExpandEnvironmentVariables(
                    $NormalizedEntry
                )
            )
        }
        catch {
            # Preserve existing entries that cannot be normalized.
            continue
        }

        if ([string]::Equals(
            $ExistingPath,
            $ResolvedPath,
            $PathComparison
        )) {
            Write-ProfileEnvironmentDiagnostic `
                -Status 'Info' `
                -Message (
                    "PATH already contains '{0}' (existing entry: '{1}')." -f
                    $ResolvedPath,
                    $Entry
                )

            return $false
        }
    }

    if ($Position -eq 'Prepend') {
        $UpdatedEntries = @($ResolvedPath) + $CurrentEntries
    }
    else {
        $UpdatedEntries = $CurrentEntries + @($ResolvedPath)
    }

    $env:PATH = $UpdatedEntries -join $PathSeparator

    Write-ProfileEnvironmentDiagnostic `
        -Status 'Info' `
        -Message "Added to PATH ($Position): $ResolvedPath"

    return $true
}

# ============================================================
# User Tool Directories
# ============================================================

function Add-ProfileUserPaths {
    <#
    .SYNOPSIS
        Adds existing user-level tool directories to PATH.

    .DESCRIPTION
        Configures the following directories when they exist:

          - ~/.local/bin
          - ~/.cargo/bin

        Existing matching entries are repositioned to enforce the
        declared order. Duplicate matching entries are removed.

        Unrelated PATH entries retain their original relative order.
        Entries that cannot be normalized are preserved.

        Prepend places the configured directories before existing
        entries. Append places them after existing entries.

        The function returns one structured result for each configured
        directory.

        PATH modifications are limited to the current PowerShell process.

    .PARAMETER Position
        Where to place the user directories.

        Prepend (default) places them at the beginning of PATH.
        Append places them at the end of PATH.

    .OUTPUTS
        PSCustomObject[]
        One result per configured user directory. Each result includes
        Path, Exists, WasPresent, Added, Position, and Status.
    #>

    [CmdletBinding()]
    param(
        [ValidateSet('Prepend', 'Append')]
        [string]$Position = 'Prepend'
    )

    $Results = [System.Collections.Generic.List[object]]::new()

    if ([string]::IsNullOrWhiteSpace($HOME)) {
        Write-ProfileEnvironmentDiagnostic `
            -Status 'Warning' `
            -Message 'HOME is not set; skipping user tool directory configuration.'

        $Results.Add(
            [PSCustomObject]@{
                Path       = $null
                Exists     = $false
                WasPresent = $false
                Added      = $false
                Position   = $Position
                Status     = 'Skipped'
            }
        )

        return $Results.ToArray()
    }

    $UserPathEntries = @(
        (Join-Path -Path $HOME -ChildPath '.local/bin')
        (Join-Path -Path $HOME -ChildPath '.cargo/bin')
    )

    $PathSeparator = [string][System.IO.Path]::PathSeparator

    $PathComparison = if ($IsWindows) {
        [System.StringComparison]::OrdinalIgnoreCase
    }
    else {
        [System.StringComparison]::Ordinal
    }

    # Resolve existing user directories in their declared order.
    $ValidEntries = [System.Collections.Generic.List[object]]::new()

    foreach ($Entry in $UserPathEntries) {
        if (-not (Test-Path `
            -LiteralPath $Entry `
            -PathType Container `
            -ErrorAction SilentlyContinue)) {

            $Results.Add(
                [PSCustomObject]@{
                    Path       = $Entry
                    Exists     = $false
                    WasPresent = $false
                    Added      = $false
                    Position   = $Position
                    Status     = 'Skipped'
                }
            )

            Write-ProfileEnvironmentDiagnostic `
                -Status 'Skipped' `
                -Message "User tool directory does not exist: $Entry"

            continue
        }

        try {
            $ResolvedPath = [System.IO.Path]::GetFullPath($Entry)
        }
        catch {
            $Results.Add(
                [PSCustomObject]@{
                    Path       = $Entry
                    Exists     = $false
                    WasPresent = $false
                    Added      = $false
                    Position   = $Position
                    Status     = 'Warning'
                }
            )

            Write-ProfileEnvironmentDiagnostic `
                -Status 'Warning' `
                -Message (
                    "Invalid user tool directory '{0}': {1}" -f
                    $Entry,
                    $_.Exception.Message
                )

            continue
        }

        $ValidEntries.Add(
            [PSCustomObject]@{
                Path         = $Entry
                ResolvedPath = $ResolvedPath
                WasPresent   = $false
                ExistingCount = 0
            }
        )
    }

    # Nothing to configure when no user directories exist.
    if ($ValidEntries.Count -eq 0) {
        return $Results.ToArray()
    }

    $CurrentEntries = @()

    if (-not [string]::IsNullOrWhiteSpace($env:PATH)) {
        $CurrentEntries = @(
            $env:PATH -split [regex]::Escape($PathSeparator)
        )
    }

    # Identify existing occurrences of configured directories.
    foreach ($CurrentEntry in $CurrentEntries) {
        $NormalizedEntry = $CurrentEntry.Trim().Trim('"').Trim("'")

        if ([string]::IsNullOrWhiteSpace($NormalizedEntry)) {
            continue
        }

        try {
            $ExistingPath = [System.IO.Path]::GetFullPath(
                [Environment]::ExpandEnvironmentVariables(
                    $NormalizedEntry
                )
            )
        }
        catch {
            # Entries that cannot be normalized remain untouched.
            continue
        }

        foreach ($UserEntry in $ValidEntries) {
            if ([string]::Equals(
                $ExistingPath,
                $UserEntry.ResolvedPath,
                $PathComparison
            )) {
                $UserEntry.WasPresent = $true
                $UserEntry.ExistingCount++
                break
            }
        }
    }

    # Remove matching entries before reinserting them. This enforces
    # deterministic ordering and removes duplicate user-directory entries.
    $RemainingEntries = [System.Collections.Generic.List[string]]::new()

    foreach ($CurrentEntry in $CurrentEntries) {
        if ([string]::IsNullOrWhiteSpace($CurrentEntry)) {
            continue
        }

        $NormalizedEntry = $CurrentEntry.Trim().Trim('"').Trim("'")
        $IsManagedEntry = $false

        if (-not [string]::IsNullOrWhiteSpace($NormalizedEntry)) {
            try {
                $ExistingPath = [System.IO.Path]::GetFullPath(
                    [Environment]::ExpandEnvironmentVariables(
                        $NormalizedEntry
                    )
                )

                foreach ($UserEntry in $ValidEntries) {
                    if ([string]::Equals(
                        $ExistingPath,
                        $UserEntry.ResolvedPath,
                        $PathComparison
                    )) {
                        $IsManagedEntry = $true
                        break
                    }
                }
            }
            catch {
                # Preserve entries that cannot be normalized.
            }
        }

        if (-not $IsManagedEntry) {
            $RemainingEntries.Add($CurrentEntry)
        }
    }

    $ManagedPaths = @(
        $ValidEntries | ForEach-Object {
            $_.ResolvedPath
        }
    )

    if ($Position -eq 'Prepend') {
        $UpdatedEntries = @($ManagedPaths) + @($RemainingEntries.ToArray())
    }
    else {
        $UpdatedEntries = @($RemainingEntries.ToArray()) + @($ManagedPaths)
    }

    $UpdatedPath = $UpdatedEntries -join $PathSeparator

    $PathChanged = -not [string]::Equals(
        $env:PATH,
        $UpdatedPath,
        [System.StringComparison]::Ordinal
    )

    if ($PathChanged) {
        $env:PATH = $UpdatedPath
    }

    # Return one result for each existing user directory.
    foreach ($UserEntry in $ValidEntries) {
        $Added = -not $UserEntry.WasPresent

        $Status = if ($Added) {
            'Added'
        }
        elseif ($PathChanged) {
            'Configured'
        }
        else {
            'AlreadyPresent'
        }

        $Results.Add(
            [PSCustomObject]@{
                Path          = $UserEntry.ResolvedPath
                Exists        = $true
                WasPresent    = $UserEntry.WasPresent
                Added         = $Added
                ExistingCount = $UserEntry.ExistingCount
                Position      = $Position
                Status        = $Status
            }
        )

        $Message = switch ($Status) {
            'Added' {
                "Added user tool directory ($Position): $($UserEntry.ResolvedPath)"
            }

            'Configured' {
                "Ensured user tool directory ordering ($Position): $($UserEntry.ResolvedPath)"
            }

            default {
                "User tool directory already configured: $($UserEntry.ResolvedPath)"
            }
        }

        Write-ProfileEnvironmentDiagnostic `
            -Status 'Info' `
            -Message $Message
    }

    $AddedCount = @(
        $Results | Where-Object {
            $_.Exists -and $_.Added
        }
    ).Count

    $ExistingCount = @(
        $Results | Where-Object {
            $_.Exists -and $_.WasPresent
        }
    ).Count

    Write-ProfileEnvironmentDiagnostic `
        -Status 'Info' `
        -Message (
            'User tool directories: {0} available, {1} newly added, {2} already present.' -f
            $ValidEntries.Count,
            $AddedCount,
            $ExistingCount
        )

    return $Results.ToArray()
}

# ============================================================
# Environment Initialization
# ============================================================

$SkipAutomaticUserPaths = [string]::Equals(
    $env:PWSH_CONFIG_SKIP_USER_PATHS,
    '1',
    [System.StringComparison]::Ordinal
)

if ($SkipAutomaticUserPaths) {
    Write-ProfileEnvironmentDiagnostic `
        -Status 'Skipped' `
        -Message 'Automatic user PATH initialization disabled by PWSH_CONFIG_SKIP_USER_PATHS.'
}
else {
    # Suppress function output during profile initialization.
    # Manual calls to Add-ProfileUserPaths still return structured results.
    $null = Add-ProfileUserPaths -Position Prepend
}

Write-ProfileEnvironmentDiagnostic `
    -Status 'Loaded' `
    -Message 'Environment configuration initialized.'
