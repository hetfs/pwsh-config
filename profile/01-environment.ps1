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
      - Preserve existing PATH entries.
#>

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
        validation. Existing PATH entries are preserved except for
        empty entries, which are removed when PATH is rebuilt.

        Duplicate detection compares normalized full paths. Symbolic
        links are not resolved, so different paths to the same physical
        directory may still be treated as separate entries.

        Path comparisons are case-insensitive on Windows and
        case-sensitive on Unix-like platforms.

    .PARAMETER Path
        Directory to add to PATH.

    .PARAMETER Position
        Whether to prepend or append the directory.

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
        Write-Verbose 'PATH directory is empty.'
        return $false
    }

    # Remove surrounding quotes from paths supplied by configuration.
    $ExpandedPath = $ExpandedPath.Trim('"').Trim("'")

    if (-not (Test-Path -LiteralPath $ExpandedPath -PathType Container)) {
        Write-Verbose "PATH directory does not exist: $ExpandedPath"
        return $false
    }

    try {
        $ResolvedPath = [System.IO.Path]::GetFullPath($ExpandedPath)
    }
    catch {
        Write-Verbose "Invalid PATH directory: $ExpandedPath"
        return $false
    }

    $PathSeparator = [string][System.IO.Path]::PathSeparator

    $CurrentEntries = @()

    if (-not [string]::IsNullOrWhiteSpace($env:PATH)) {
        $CurrentEntries = @(
            $env:PATH -split [regex]::Escape($PathSeparator) |
                Where-Object {
                    -not [string]::IsNullOrWhiteSpace($_)
                }
        )
    }

    $PathComparison = if ($IsWindows) {
        [System.StringComparison]::OrdinalIgnoreCase
    }
    else {
        [System.StringComparison]::Ordinal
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
            Write-Verbose "PATH already contains: $ResolvedPath"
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

    Write-Verbose "Added to PATH ($Position): $ResolvedPath"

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
        Adds common user-level executable directories when they exist.

        Directories are prepended in the declared order.

        PATH modifications are limited to the current PowerShell process.
    #>

    [CmdletBinding()]
    param()

    $UserPathEntries = @(
        (Join-Path -Path $HOME -ChildPath '.local/bin')
        (Join-Path -Path $HOME -ChildPath '.cargo/bin')
    )

    # Prepend in reverse order so the final PATH preserves the
    # declared order: .local/bin before .cargo/bin.
    for ($Index = $UserPathEntries.Count - 1; $Index -ge 0; $Index--) {
        Add-ProfilePath `
            -Path $UserPathEntries[$Index] `
            -Position Prepend |
            Out-Null
    }
}

# ============================================================
# Environment Initialization
# ============================================================

Add-ProfileUserPaths
