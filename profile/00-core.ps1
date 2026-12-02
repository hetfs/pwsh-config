#Requires -Version 7.0

<#
.SYNOPSIS
    Initializes shared PowerShell profile infrastructure.

.DESCRIPTION
    Defines shared profile paths, session state, and common helper
    functions used by the remaining profile modules.
#>

# ============================================================
# Profile State
# ============================================================

$script:PwshConfigRoot = Split-Path -Path $PSScriptRoot -Parent
$script:PwshProfileDirectory = $PSScriptRoot

# Collect errors encountered while loading profile modules.
$script:PwshProfileLoadErrors = [System.Collections.Generic.List[string]]::new()

# ============================================================
# Shared Helper Functions
# ============================================================

function Test-ProfileCommand {
    <#
    .SYNOPSIS
        Tests whether an external application is available.

    .PARAMETER Name
        The executable name to search for.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    return $null -ne (
        Get-Command -Name $Name -CommandType Application -ErrorAction SilentlyContinue
    )
}

function Get-ProfilePath {
    <#
    .SYNOPSIS
        Returns a path relative to the profile project root.

    .PARAMETER RelativePath
        The path relative to the project root.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$RelativePath
    )

    return Join-Path -Path $script:PwshConfigRoot -ChildPath $RelativePath
}

function Write-ProfileMessage {
    <#
    .SYNOPSIS
        Writes a consistently formatted profile message.

    .PARAMETER Message
        The message to display.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message
    )

    Write-Information -MessageData $Message -InformationAction Continue
}

# ============================================================
# Profile Initialization
# ============================================================

# Keep this module intentionally small.
# Shared initialization belongs here; individual configurations
# belong in their respective modules.

