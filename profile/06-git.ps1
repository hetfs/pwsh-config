#Requires -Version 7.0

<#
.SYNOPSIS
    Provides convenient Git functions for PowerShell.

.DESCRIPTION
    Defines lightweight Git command shortcuts while preserving
    the native Git executable's behavior and output.

    Git must be installed and available on PATH.

    Design principles:
      - Preserve existing commands and user-defined functions.
      - Register shortcuts only when their names are available.
      - Pass arguments directly to Git.
      - Preserve Git output and exit-code behavior.
      - Do not modify Git configuration.
      - Do not automatically stage or commit changes.
      - Do not automatically push or pull repositories.
      - Do not delete branches or rewrite Git history.
#>

# ============================================================
# Git Availability
# ============================================================

# Keep this module independent of optional shared profile helpers.
$GitCommand = Get-Command -Name git -CommandType Application -ErrorAction SilentlyContinue

if ($null -eq $GitCommand) {
    Write-Warning 'Git was not found on PATH. Git profile functions were not loaded.'
    return
}

# ============================================================
# Internal Git Invocation Helper
# ============================================================

if (-not (Get-Command -Name Invoke-PwshConfigGit -ErrorAction SilentlyContinue)) {
    function Invoke-PwshConfigGit {
        <#
        .SYNOPSIS
            Invokes the native Git executable with supplied arguments.
        #>

        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [ValidateNotNull()]
            [string[]]$Arguments
        )

        $GitCommand = Get-Command -Name git -CommandType Application -ErrorAction SilentlyContinue

        if ($null -eq $GitCommand) {
            Write-Error 'Git is no longer available on PATH.' -ErrorAction Continue
            return
        }

        & $GitCommand.Source @Arguments
    }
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
            Validates the current PowerShell location and asks Git
            to resolve the repository root.

        .OUTPUTS
            System.String
        #>

        [CmdletBinding()]
        [OutputType([string])]
        param()

        $CurrentLocation = Get-Location

        if ($CurrentLocation.Provider.Name -ne 'FileSystem') {
            throw 'Git operations require a FileSystem location.'
        }

        $GitCommand = Get-Command -Name git -CommandType Application -ErrorAction SilentlyContinue

        if ($null -eq $GitCommand) {
            throw 'Git is no longer available on PATH.'
        }

        $RepositoryRoot = & $GitCommand.Source rev-parse --show-toplevel 2>$null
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
            Displays Git repository status.

        .DESCRIPTION
            Passes additional arguments directly to git status.
        #>

        $GitArguments = @('status') + @($args)

        [void](Get-PwshConfigGitRoot)

        Invoke-PwshConfigGit -Arguments $GitArguments
    }
}

# ============================================================
# Branch Management
# ============================================================

if (-not (Get-Command -Name gbr -ErrorAction SilentlyContinue)) {
    function gbr {
        <#
        .SYNOPSIS
            Lists or manages Git branches.

        .DESCRIPTION
            Passes additional arguments directly to git branch.
        #>

        $GitArguments = @('branch') + @($args)

        [void](Get-PwshConfigGitRoot)

        Invoke-PwshConfigGit -Arguments $GitArguments
    }
}

# ============================================================
# Git History
# ============================================================

if (-not (Get-Command -Name glog -ErrorAction SilentlyContinue)) {
    function glog {
        <#
        .SYNOPSIS
            Displays a concise Git commit history.

        .DESCRIPTION
            Shows the latest 15 commits by default.
            Additional arguments are passed directly to git log.
        #>

        $GitArguments = @(
            'log'
            '--oneline'
            '--decorate'
            '-15'
        ) + @($args)

        [void](Get-PwshConfigGitRoot)

        Invoke-PwshConfigGit -Arguments $GitArguments
    }
}

# ============================================================
# Git Differences
# ============================================================

if (-not (Get-Command -Name gdiff -ErrorAction SilentlyContinue)) {
    function gdiff {
        <#
        .SYNOPSIS
            Displays unstaged Git changes.

        .DESCRIPTION
            Passes additional arguments directly to git diff.
        #>

        $GitArguments = @('diff') + @($args)

        [void](Get-PwshConfigGitRoot)

        Invoke-PwshConfigGit -Arguments $GitArguments
    }
}

if (-not (Get-Command -Name gds -ErrorAction SilentlyContinue)) {
    function gds {
        <#
        .SYNOPSIS
            Displays staged Git changes.

        .DESCRIPTION
            Uses git diff --cached to display changes in the index.
            Passes additional arguments directly to git diff.
        #>

        $GitArguments = @('diff', '--cached') + @($args)

        [void](Get-PwshConfigGitRoot)

        Invoke-PwshConfigGit -Arguments $GitArguments
    }
}

# ============================================================
# Repository Navigation
# ============================================================

if (-not (Get-Command -Name groot -ErrorAction SilentlyContinue)) {
    function groot {
        <#
        .SYNOPSIS
            Navigates to the root of the current Git repository.
        #>

        $RepositoryRoot = Get-PwshConfigGitRoot

        Set-Location -LiteralPath $RepositoryRoot -ErrorAction Stop
    }
}

# ============================================================
# Initialization
# ============================================================

Write-Verbose 'Git profile functions loaded.'

