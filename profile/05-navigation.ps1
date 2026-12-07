#Requires -Version 7.0

<#
.SYNOPSIS
    Provides portable directory navigation functions.

.DESCRIPTION
    Adds shortcuts for common user directories, moving up
    directory levels, creating directories and entering them,
    and navigating to the pwsh-config profile runtime root.

    Design principles:
      - Preserve existing commands and user-defined functions.
      - Register functions only when their names are available.
      - Use literal paths for filesystem navigation.
      - Support -WhatIf and -Confirm for directory creation.
      - Do not modify persistent environment variables.
      - Do not create directories during profile startup.
      - Keep shared navigation functions portable.
#>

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

        $DesktopPath = [Environment]::GetFolderPath(
            [Environment+SpecialFolder]::DesktopDirectory
        )

        if ([string]::IsNullOrWhiteSpace($DesktopPath)) {
            throw 'Could not determine the Desktop directory on this system.'
        }

        Set-ProfileNavigationLocation -Path $DesktopPath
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

        $DocumentsPath = [Environment]::GetFolderPath(
            [Environment+SpecialFolder]::MyDocuments
        )

        if ([string]::IsNullOrWhiteSpace($DocumentsPath)) {
            throw 'Could not determine the Documents directory on this system.'
        }

        Set-ProfileNavigationLocation -Path $DocumentsPath
    }
}

if (-not (Get-Command -Name downloads -ErrorAction SilentlyContinue)) {
    function downloads {
        <#
        .SYNOPSIS
            Navigate to the current user's Downloads directory.

        .DESCRIPTION
            Uses the conventional Downloads directory under the
            current user's home directory.
        #>

        [CmdletBinding()]
        param()

        $DownloadsPath = Join-Path -Path $HOME -ChildPath 'Downloads'

        Set-ProfileNavigationLocation -Path $DownloadsPath
    }
}

if (-not (Get-Command -Name temp -ErrorAction SilentlyContinue)) {
    function temp {
        <#
        .SYNOPSIS
            Navigate to the current user's temporary directory.

        .DESCRIPTION
            Uses the .NET platform-aware temporary directory API.
        #>

        [CmdletBinding()]
        param()

        $TemporaryPath = [System.IO.Path]::GetTempPath()

        if ([string]::IsNullOrWhiteSpace($TemporaryPath)) {
            throw 'Could not determine the temporary directory.'
        }

        Set-ProfileNavigationLocation -Path $TemporaryPath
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

        for ($Level = 0; $Level -lt $Levels; $Level++) {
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

        .DESCRIPTION
            Creates the requested directory if it does not exist,
            then navigates into it.

            Supports -WhatIf and -Confirm.

        .PARAMETER Path
            Directory path to create. Relative paths are resolved
            against the current filesystem location.
        #>

        [CmdletBinding(SupportsShouldProcess)]
        param(
            [Parameter(Mandatory, Position = 0)]
            [ValidateNotNullOrEmpty()]
            [string]$Path
        )

        if ([string]::IsNullOrWhiteSpace($Path)) {
            throw 'A directory path must be specified.'
        }

        $CurrentLocation = Get-Location

        if ($CurrentLocation.Provider.Name -ne 'FileSystem') {
            throw 'mkcd can only be used from a FileSystem location.'
        }

        if ([System.IO.Path]::IsPathRooted($Path)) {
            $TargetPath = [System.IO.Path]::GetFullPath($Path)
        }
        else {
            $TargetPath = [System.IO.Path]::GetFullPath(
                (Join-Path `
                    -Path $CurrentLocation.ProviderPath `
                    -ChildPath $Path)
            )
        }

        if (Test-Path -LiteralPath $TargetPath -PathType Leaf) {
            throw "A file already exists at the requested path: $TargetPath"
        }

        if ($PSCmdlet.ShouldProcess(
            $TargetPath,
            'Create directory and navigate'
        )) {
            [void][System.IO.Directory]::CreateDirectory($TargetPath)

            Set-Location -LiteralPath $TargetPath -ErrorAction Stop
        }
    }
}

# ============================================================
# Project Navigation
# ============================================================

if (-not (Get-Command -Name croot -ErrorAction SilentlyContinue)) {
    function croot {
        <#
        .SYNOPSIS
            Navigate to the pwsh-config profile runtime root.
        #>

        [CmdletBinding()]
        param()

        if (-not (Get-Command -Name Get-ProfilePath -ErrorAction SilentlyContinue)) {
            throw 'Get-ProfilePath is unavailable. Ensure profile/00-core.ps1 has loaded.'
        }

        try {
            $ProjectRoot = Get-ProfilePath -RelativePath '.'
        }
        catch {
            throw "Could not resolve the pwsh-config profile root. $($_.Exception.Message)"
        }

        if ([string]::IsNullOrWhiteSpace([string]$ProjectRoot)) {
            throw 'The pwsh-config profile root is empty.'
        }

        Set-ProfileNavigationLocation -Path ([string]$ProjectRoot)
    }
}

Write-Verbose 'Navigation functions loaded.'
