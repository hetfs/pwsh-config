#Requires -Version 7.0

<#
.SYNOPSIS
    Initializes shared PowerShell profile infrastructure.

.DESCRIPTION
    Defines shared profile paths, session state, and common helper
    functions used by the remaining profile modules.

    This module is portable across Windows, Linux, and macOS.
    It performs no network operations or persistent environment changes.
#>

# ============================================================
# Profile State
# ============================================================

$script:PwshConfigRoot = [System.IO.Path]::GetFullPath(
    (Join-Path -Path $PSScriptRoot -ChildPath '..')
)

$script:PwshProfileDirectory = [System.IO.Path]::GetFullPath(
    $PSScriptRoot
)

# ============================================================
# Shared Helper Functions
# ============================================================

function Test-ProfileCommand {
    <#
    .SYNOPSIS
        Tests whether an external application is available.

    .DESCRIPTION
        Checks for an executable application without invoking it.

        PowerShell functions, aliases, and cmdlets are not considered
        external applications by this helper.

    .PARAMETER Name
        The executable name or path to search for.

    .OUTPUTS
        System.Boolean
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    $CommandName = $Name.Trim()

    if ([string]::IsNullOrWhiteSpace($CommandName)) {
        return $false
    }

    return $null -ne (
        Get-Command -Name $CommandName `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1
    )
}

function Get-ProfilePath {
    <#
    .SYNOPSIS
        Returns a path relative to the profile project root.

    .DESCRIPTION
        Resolves a relative path against the profile project root.

        Absolute paths and normalized paths that escape the project
        root are rejected to prevent accidental path traversal.

        This is a lexical path check. It does not resolve symbolic
        links or guarantee that the resulting path refers to a
        location physically inside the project root.

    .PARAMETER RelativePath
        The path relative to the project root.

    .OUTPUTS
        System.String
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$RelativePath
    )

    $NormalizedPath = $RelativePath.Trim()

    if ([string]::IsNullOrWhiteSpace($NormalizedPath)) {
        throw 'RelativePath cannot be empty.'
    }

    if ([System.IO.Path]::IsPathRooted($NormalizedPath)) {
        throw "Get-ProfilePath requires a relative path: $RelativePath"
    }

    $ResolvedPath = [System.IO.Path]::GetFullPath(
        (Join-Path -Path $script:PwshConfigRoot -ChildPath $NormalizedPath)
    )

    $RootPath = $script:PwshConfigRoot.TrimEnd(
        [System.IO.Path]::DirectorySeparatorChar,
        [System.IO.Path]::AltDirectorySeparatorChar
    )

    $RootPrefix = $RootPath + [System.IO.Path]::DirectorySeparatorChar

    $PathComparison = if ($IsWindows) {
        [System.StringComparison]::OrdinalIgnoreCase
    }
    else {
        [System.StringComparison]::Ordinal
    }

    $IsInsideRoot = (
        [string]::Equals(
            $ResolvedPath,
            $RootPath,
            $PathComparison
        ) -or
        $ResolvedPath.StartsWith(
            $RootPrefix,
            $PathComparison
        )
    )

    if (-not $IsInsideRoot) {
        throw "Path escapes the profile project root: $RelativePath"
    }

    return $ResolvedPath
}

function Write-ProfileMessage {
    <#
    .SYNOPSIS
        Writes a consistently formatted profile message.

    .DESCRIPTION
        Writes a tagged message to the information stream.

        The caller's InformationAction preference is respected.

    .PARAMETER Message
        The message to display.

    .PARAMETER Tag
        Optional message category.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message,

        [ValidateNotNullOrEmpty()]
        [string]$Tag = 'Profile'
    )

    $FormattedMessage = "[pwsh-config][$Tag] $Message"

    Write-Information -MessageData $FormattedMessage
}

# ============================================================
# Profile Initialization
# ============================================================

# Keep this module intentionally small.
# Shared initialization belongs here; individual configurations
# belong in their respective modules.
