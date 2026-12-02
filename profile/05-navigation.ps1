
#Requires -Version 7.0

<#
.SYNOPSIS
    Provides convenient directory navigation functions.

.DESCRIPTION
    Adds shortcuts for common Windows directories, moving up directory
    levels, creating directories and entering them, and navigating to
    the pwsh-config repository root.

    This module does not modify the user's persistent environment or
    create directories during profile startup.
#>

Set-StrictMode -Version Latest

# ============================================================
# Internal Navigation Helper
# ============================================================

if (-not (Get-Command -Name Set-ProfileNavigationLocation -ErrorAction SilentlyContinue)) {
    function Set-ProfileNavigationLocation {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [ValidateNotNullOrEmpty()]
            [string]$Path
        )

        if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
            throw "Navigation target does not exist or is not a directory: $Path"
        }

        Set-Location -LiteralPath $Path -ErrorAction Stop
    }
}

# ============================================================
# Common Directories
# ============================================================

if (-not (Get-Command -Name home -ErrorAction SilentlyContinue)) {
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

if (-not (Get-Command -Name desktop -ErrorAction SilentlyContinue)) {
    function desktop {
        <#
        .SYNOPSIS
            Navigate to the current user's Desktop directory.
        #>
        [CmdletBinding()]
        param()

        $Path = [Environment]::GetFolderPath(
            [Environment+SpecialFolder]::DesktopDirectory
        )

        if ([string]::IsNullOrWhiteSpace($Path)) {
            throw 'Could not determine the Desktop directory.'
        }

        Set-ProfileNavigationLocation -Path $Path
    }
}

if (-not (Get-Command -Name documents -ErrorAction SilentlyContinue)) {
    function documents {
        <#
        .SYNOPSIS
            Navigate to the current user's Documents directory.
        #>
        [CmdletBinding()]
        param()

        $Path = [Environment]::GetFolderPath(
            [Environment+SpecialFolder]::MyDocuments
        )

        if ([string]::IsNullOrWhiteSpace($Path)) {
            throw 'Could not determine the Documents directory.'
        }

        Set-ProfileNavigationLocation -Path $Path
    }
}

if (-not (Get-Command -Name downloads -ErrorAction SilentlyContinue)) {
    function downloads {
        <#
        .SYNOPSIS
            Navigate to the current user's Downloads directory.
        #>
        [CmdletBinding()]
        param()

        $Path = Join-Path -Path $HOME -ChildPath 'Downloads'

        Set-ProfileNavigationLocation -Path $Path
    }
}

if (-not (Get-Command -Name temp -ErrorAction SilentlyContinue)) {
    function temp {
        <#
        .SYNOPSIS
            Navigate to the current user's temporary directory.
        #>
        [CmdletBinding()]
        param()

        if ([string]::IsNullOrWhiteSpace($env:TEMP)) {
            throw 'The TEMP environment variable is not configured.'
        }

        Set-ProfileNavigationLocation -Path $env:TEMP
    }
}

# ============================================================
# Directory Navigation
# ============================================================

if (-not (Get-Command -Name up -ErrorAction SilentlyContinue)) {
    function up {
        <#
        .SYNOPSIS
            Move up one or more directory levels.

        .PARAMETER Levels
            Number of parent directory levels to move up.
        #>
        [CmdletBinding()]
        param(
            [Parameter(Position = 0)]
            [ValidateRange(1, 100)]
            [int]$Levels = 1
        )

        for ($Index = 0; $Index -lt $Levels; $Index++) {
            Set-Location -Path '..' -ErrorAction Stop
        }
    }
}

# ============================================================
# Directory Creation
# ============================================================

if (-not (Get-Command -Name mkcd -ErrorAction SilentlyContinue)) {
    function mkcd {
        <#
        .SYNOPSIS
            Create a directory and navigate into it.

        .PARAMETER Path
            Directory path to create. Relative paths are resolved
            against the current filesystem location.
        #>
        [CmdletBinding()]
        param(
            [Parameter(Mandatory, Position = 0)]
            [ValidateNotNullOrEmpty()]
            [string]$Path
        )

        $CurrentLocation = Get-Location

        if ($CurrentLocation.Provider.Name -ne 'FileSystem') {
            throw 'mkcd can only be used from a FileSystem location.'
        }

        if ([System.IO.Path]::IsPathRooted($Path)) {
            $TargetPath = [System.IO.Path]::GetFullPath($Path)
        }
        else {
            $TargetPath = [System.IO.Path]::GetFullPath(
                (Join-Path -Path $CurrentLocation.Path -ChildPath $Path)
            )
        }

        if (Test-Path -LiteralPath $TargetPath -PathType Leaf) {
            throw "A file already exists at the requested path: $TargetPath"
        }

        [void][System.IO.Directory]::CreateDirectory($TargetPath)

        Set-Location -LiteralPath $TargetPath -ErrorAction Stop
    }
}

# ============================================================
# Project Navigation
# ============================================================

if (-not (Get-Command -Name croot -ErrorAction SilentlyContinue)) {
    function croot {
        <#
        .SYNOPSIS
            Navigate to the pwsh-config repository root.
        #>
        [CmdletBinding()]
        param()

        if (-not (Get-Variable -Name PwshConfigRoot -Scope Script -ErrorAction SilentlyContinue)) {
            throw 'The project root is unavailable. Ensure profile/00-core.ps1 has loaded.'
        }

        Set-ProfileNavigationLocation -Path $script:PwshConfigRoot
    }
}

Write-Verbose 'Navigation functions loaded.'

# ============================================================
# Cleanup
# ============================================================

Remove-Variable -Name Path, CurrentLocation, TargetPath, Index `
    -ErrorAction SilentlyContinue
