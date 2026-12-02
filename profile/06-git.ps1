#Requires -Version 7.0

<#
.SYNOPSIS
    Provides convenient Git functions for PowerShell.

.DESCRIPTION
    Defines lightweight Git command shortcuts while preserving the
    native Git executable's behavior and output.

    Git must be installed and available on PATH.

    This module does not:
      - Modify Git configuration.
      - Automatically stage or commit changes.
      - Automatically push or pull repositories.
      - Delete branches or rewrite Git history.
#>

Set-StrictMode -Version Latest

# ============================================================
# Git Availability
# ============================================================

if (-not (Test-ProfileCommand -Name git)) {
    Write-Warning 'Git was not found. Git profile functions were not loaded.'
    return
}

# ============================================================
# Internal Repository Helper
# ============================================================

if (-not (Get-Command -Name Get-PwshConfigGitRoot -ErrorAction SilentlyContinue)) {
    function Get-PwshConfigGitRoot {
        <#
        .SYNOPSIS
            Gets the root directory of the current Git repository.

        .DESCRIPTION
            Validates the current PowerShell location and asks Git to
            resolve the repository root.

        .OUTPUTS
            System.String

        .NOTES
            Throws an informative error when the current location is
            outside a Git repository.
        #>
        [CmdletBinding()]
        [OutputType([string])]
        param()

        $CurrentLocation = Get-Location

        if ($CurrentLocation.Provider.Name -ne 'FileSystem') {
            throw 'Git operations require a FileSystem location.'
        }

        $RepositoryRoot = & git rev-parse --show-toplevel 2>$null
        $GitExitCode = $LASTEXITCODE

        if (
            $GitExitCode -ne 0 -or
            [string]::IsNullOrWhiteSpace(($RepositoryRoot -join ''))
        ) {
            throw 'The current directory is not inside a Git repository.'
        }

        $RepositoryRoot = ($RepositoryRoot -join "`n").Trim()

        if (-not (Test-Path -LiteralPath $RepositoryRoot -PathType Container)) {
            throw "Git returned an invalid repository root: $RepositoryRoot"
        }

        return $RepositoryRoot
    }
}

# ============================================================
# Git Status
# ============================================================

if (-not (Get-Command -Name gst -ErrorAction SilentlyContinue)) {
    function gst {
        <#
        .SYNOPSIS
            Display Git repository status.

        .DESCRIPTION
            Passes additional arguments directly to git status.
        #>
        [CmdletBinding()]
        param()

        [void](Get-PwshConfigGitRoot)
        & git status @args
    }
}

# ============================================================
# Branch Management
# ============================================================

if (-not (Get-Command -Name gbr -ErrorAction SilentlyContinue)) {
    function gbr {
        <#
        .SYNOPSIS
            List or manage Git branches.

        .DESCRIPTION
            Passes additional arguments directly to git branch.
        #>
        [CmdletBinding()]
        param()

        [void](Get-PwshConfigGitRoot)
        & git branch @args
    }
}

# ============================================================
# Git History
# ============================================================

if (-not (Get-Command -Name glog -ErrorAction SilentlyContinue)) {
    function glog {
        <#
        .SYNOPSIS
            Display a concise Git commit history.
        #>
        [CmdletBinding()]
        param()

        [void](Get-PwshConfigGitRoot)
        & git log --oneline --decorate -15 @args
    }
}

# ============================================================
# Git Differences
# ============================================================

if (-not (Get-Command -Name gdiff -ErrorAction SilentlyContinue)) {
    function gdiff {
        <#
        .SYNOPSIS
            Display unstaged Git changes.

        .DESCRIPTION
            Passes additional arguments directly to git diff.
        #>
        [CmdletBinding()]
        param()

        [void](Get-PwshConfigGitRoot)
        & git diff @args
    }
}

if (-not (Get-Command -Name gds -ErrorAction SilentlyContinue)) {
    function gds {
        <#
        .SYNOPSIS
            Display staged Git changes.

        .DESCRIPTION
            Uses git diff --cached to display changes in the index.
            Passes additional arguments directly to git diff.
        #>
        [CmdletBinding()]
        param()

        [void](Get-PwshConfigGitRoot)
        & git diff --cached @args
    }
}

# ============================================================
# Repository Navigation
# ============================================================

if (-not (Get-Command -Name groot -ErrorAction SilentlyContinue)) {
    function groot {
        <#
        .SYNOPSIS
            Navigate to the root of the current Git repository.
        #>
        [CmdletBinding()]
        param()

        $RepositoryRoot = Get-PwshConfigGitRoot

        Set-Location -LiteralPath $RepositoryRoot -ErrorAction Stop
    }
}

# ============================================================
# Initialization
# ============================================================

Write-Verbose 'Git profile functions loaded.'

