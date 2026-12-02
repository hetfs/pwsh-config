
#Requires -Version 7.0

<#
.SYNOPSIS
    Configures the PowerShell profile environment.

.DESCRIPTION
    Provides helpers for managing the current process environment.

    Changes are session-scoped. This module does not modify persistent
    user or machine environment variables.
#>

# ============================================================
# PATH Management
# ============================================================

function Add-ProfilePath {
    <#
    .SYNOPSIS
        Adds an existing directory to the current process PATH.

    .DESCRIPTION
        Adds a directory to PATH without creating duplicate entries.

        Environment variables in the supplied path are expanded before
        validation. Existing PATH entries are preserved.

    .PARAMETER Path
        Directory to add to PATH.

    .PARAMETER Position
        Whether to prepend or append the directory.

    .OUTPUTS
        System.Boolean
        True when the PATH was changed; otherwise, False.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [ValidateSet('Prepend', 'Append')]
        [string]$Position = 'Prepend'
    )

    $ExpandedPath = [Environment]::ExpandEnvironmentVariables($Path)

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

    $CurrentEntries = @(
        $env:PATH -split [System.IO.Path]::PathSeparator |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    )

    foreach ($Entry in $CurrentEntries) {
        try {
            $ExistingPath = [System.IO.Path]::GetFullPath($Entry.Trim())

            if ([string]::Equals(
                $ExistingPath,
                $ResolvedPath,
                [System.StringComparison]::OrdinalIgnoreCase
            )) {
                Write-Verbose "PATH already contains: $ResolvedPath"
                return $false
            }
        }
        catch {
            # Preserve PATH entries that cannot be normalized.
            continue
        }
    }

    if ($Position -eq 'Prepend') {
        $UpdatedEntries = @($ResolvedPath) + $CurrentEntries
    }
    else {
        $UpdatedEntries = $CurrentEntries + @($ResolvedPath)
    }

    $env:PATH = $UpdatedEntries -join [System.IO.Path]::PathSeparator

    Write-Verbose "Added to PATH ($Position): $ResolvedPath"

    return $true
}
