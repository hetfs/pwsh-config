#Requires -Version 7.0

<#
.SYNOPSIS
    Creates the optional HETFSCustom.ps1 personal customization file.

.DESCRIPTION
    Creates HETFSCustom.ps1 beside the current user's shared
    all-hosts PowerShell profile file.

    The generated file is user-owned and remains separate from the
    managed pwsh-config runtime.

    Existing files are never overwritten. The profile directory must
    already exist.

    Supports -WhatIf and -Confirm.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Requires: PowerShell 7.0 or later
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param()

$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Resolve the shared PowerShell profile directory
# ---------------------------------------------------------------------------

$ProfilePath = $PROFILE.CurrentUserAllHosts

if ([string]::IsNullOrWhiteSpace($ProfilePath)) {
    throw 'Could not determine the current user shared PowerShell profile path.'
}

try {
    $ProfilePath = [System.IO.Path]::GetFullPath($ProfilePath)
    $ProfileDirectory = [System.IO.Path]::GetDirectoryName($ProfilePath)
}
catch {
    throw "Could not resolve the PowerShell profile path: $($_.Exception.Message)"
}

if ([string]::IsNullOrWhiteSpace($ProfileDirectory)) {
    throw 'Could not determine the PowerShell profile directory.'
}

if (-not (Test-Path -LiteralPath $ProfileDirectory -PathType Container)) {
    throw "PowerShell profile directory does not exist: $ProfileDirectory"
}

$Destination = Join-Path -Path $ProfileDirectory -ChildPath 'HETFSCustom.ps1'

# ---------------------------------------------------------------------------
# Protect existing personal customizations
# ---------------------------------------------------------------------------

if (Test-Path -LiteralPath $Destination -PathType Leaf) {
    Write-Warning "Personal customization file already exists. No changes were made: $Destination"
    return
}

if (Test-Path -LiteralPath $Destination) {
    throw "The destination exists but is not a file: $Destination"
}

if (-not $PSCmdlet.ShouldProcess(
    $Destination,
    'Create personal customization file'
)) {
    return
}

# ---------------------------------------------------------------------------
# Personal customization template
# ---------------------------------------------------------------------------

$Template = @'
#Requires -Version 7.0

<#
.SYNOPSIS
    Defines personal PowerShell customizations.

.DESCRIPTION
    This file is loaded after the managed pwsh-config profile.

    Use this file for personal additions and intentional overrides.
    Keep shared functionality in the managed profile modules.

    This file is user-owned. The pwsh-config installer and updater
    must not overwrite or remove it.

    Startup should remain lightweight:
      - Do not install tools or modules here.
      - Do not download files or access the network.
      - Do not create directories automatically.
      - Do not persistently modify system or user configuration.
#>

# ---------------------------------------------------------------------------
# Personal environment settings
# ---------------------------------------------------------------------------

# Set a personal editor preference.
#
# $env:EDITOR = 'nvim'
# $env:VISUAL = $env:EDITOR

# Set personal environment variables only when they are not already set.
#
# if ([string]::IsNullOrWhiteSpace($env:GOPATH)) {
#     $env:GOPATH = Join-Path -Path $HOME -ChildPath 'go'
# }

# ---------------------------------------------------------------------------
# Personal PATH entries
# ---------------------------------------------------------------------------

# Add an existing personal directory to PATH without adding duplicates.
#
# $PersonalBin = Join-Path -Path $HOME -ChildPath 'bin'
#
# if (Test-Path -LiteralPath $PersonalBin -PathType Container) {
#     $PathEntries = @(
#         $env:PATH -split [regex]::Escape([IO.Path]::PathSeparator)
#     )
#
#     $TargetPath = [IO.Path]::GetFullPath($PersonalBin)
#     $AlreadyPresent = $false
#
#     foreach ($Entry in $PathEntries) {
#         if ([string]::IsNullOrWhiteSpace($Entry)) {
#             continue
#         }
#
#         try {
#             $ExistingPath = [IO.Path]::GetFullPath($Entry)
#
#             if ($IsWindows) {
#                 $AlreadyPresent = $ExistingPath -ieq $TargetPath
#             }
#             else {
#                 $AlreadyPresent = $ExistingPath -ceq $TargetPath
#             }
#
#             if ($AlreadyPresent) {
#                 break
#             }
#         }
#         catch {
#             continue
#         }
#     }
#
#     if (-not $AlreadyPresent) {
#         $env:PATH = @($PersonalBin, $env:PATH) -join [IO.Path]::PathSeparator
#     }
# }

# ---------------------------------------------------------------------------
# Personal functions
# ---------------------------------------------------------------------------

# Add functions that are specific to your workflow.
#
# function Open-MyWorkspace {
#     [CmdletBinding()]
#     param()
#
#     $Workspace = Join-Path -Path $HOME -ChildPath 'Projects'
#
#     if (Test-Path -LiteralPath $Workspace -PathType Container) {
#         Set-Location -LiteralPath $Workspace
#     }
#     else {
#         Write-Warning "Workspace directory not found: $Workspace"
#     }
# }

# ---------------------------------------------------------------------------
# Personal VS Code shortcut
# ---------------------------------------------------------------------------

# Open the current directory in Visual Studio Code with:
#
#     vs
#
# Open a specific directory or file with:
#
#     vs 'C:\Projects\MyProject'
#     vs 'C:\Projects\MyProject\README.md'
#
# Requires the Visual Studio Code CLI (code) to be available in PATH.
#
# function vs {
#     [CmdletBinding()]
#     param(
#         [Parameter(
#             Position = 0,
#             ValueFromRemainingArguments
#         )]
#         [string[]]$Path
#     )
#
#     $CodeCommand = Get-Command `
#         -Name code `
#         -CommandType Application `
#         -ErrorAction SilentlyContinue |
#         Select-Object -First 1
#
#     if ($null -eq $CodeCommand) {
#         Write-Warning 'Visual Studio Code CLI (code) was not found in PATH.'
#         return
#     }
#
#     if ($Path.Count -eq 0) {
#         $Path = @('.')
#     }
#
#     & $CodeCommand.Source @Path
# }

# ---------------------------------------------------------------------------
# Personal aliases
# ---------------------------------------------------------------------------

# Define an alias only when the name is not already in use.
#
# if (
#     -not (Get-Command -Name myedit -ErrorAction SilentlyContinue) -and
#     (Get-Command -Name nvim -CommandType Application -ErrorAction SilentlyContinue)
# ) {
#     Set-Alias -Name myedit -Value nvim -Scope Global
# }

# ---------------------------------------------------------------------------
# Intentional managed-command overrides
# ---------------------------------------------------------------------------

# You may define a function with the same name as a managed function
# when you deliberately want to replace its behavior.
#
# Keep the override here rather than modifying the managed module.
# Review the managed command's parameters and behavior before replacing it.
#
# Example:
#
# function Get-ProfileHelp {
#     [CmdletBinding()]
#     param()
#
#     Write-Information 'This is my personal help implementation.'
# }

# ---------------------------------------------------------------------------
# Optional personal modules
# ---------------------------------------------------------------------------

# Import a module only when it is already installed.
#
# if (Get-Module -ListAvailable -Name Terminal-Icons) {
#     Import-Module -Name Terminal-Icons -ErrorAction SilentlyContinue
# }

# ---------------------------------------------------------------------------
# End of personal customizations
# ---------------------------------------------------------------------------
'@

# ---------------------------------------------------------------------------
# Create the file without overwriting an existing file
# ---------------------------------------------------------------------------

$Encoding = [System.Text.UTF8Encoding]::new($false)

$FileStream = $null
$Writer = $null
$CreatedByThisRun = $false

try {
    # CreateNew is atomic with respect to an existing destination.
    # It fails if another process creates the file first.
    $FileStream = [System.IO.File]::Open(
        $Destination,
        [System.IO.FileMode]::CreateNew,
        [System.IO.FileAccess]::Write,
        [System.IO.FileShare]::None
    )

    $CreatedByThisRun = $true

    $Writer = [System.IO.StreamWriter]::new(
        $FileStream,
        $Encoding
    )

    $Writer.Write($Template)
    $Writer.Flush()

    $Writer.Dispose()

    $Writer = $null
    $FileStream = $null

    Write-Information `
        -MessageData "Created personal customization file: $Destination" `
        -InformationAction Continue
}
catch {
    $CreationError = $_

    if ($null -ne $Writer) {
        $Writer.Dispose()
        $Writer = $null
        $FileStream = $null
    }
    elseif ($null -ne $FileStream) {
        $FileStream.Dispose()
        $FileStream = $null
    }

    # Handle a concurrent creation without touching the other file.
    if (
        -not $CreatedByThisRun -and
        $CreationError.Exception -is [System.IO.IOException] -and
        [System.IO.File]::Exists($Destination)
    ) {
        Write-Warning "Personal customization file already exists. No changes were made: $Destination"
        return
    }

    # Remove only a partial file created by this invocation.
    if ($CreatedByThisRun -and [System.IO.File]::Exists($Destination)) {
        try {
            [System.IO.File]::Delete($Destination)
        }
        catch {
            Write-Warning "Could not remove the incomplete file '$Destination': $($_.Exception.Message)"
        }
    }

    throw "Could not create personal customization file '$Destination': $($CreationError.Exception.Message)"
}
finally {
    if ($null -ne $Writer) {
        $Writer.Dispose()
    }

    if ($null -ne $FileStream) {
        $FileStream.Dispose()
    }
}
