#Requires -Version 7.0

# ============================================================
# Native PowerShell Profile
# Windows | PowerShell 7+
# Native-first | No external dependencies
# ============================================================

Set-StrictMode -Version Latest

# ------------------------------------------------------------
# PowerShell preferences
# ------------------------------------------------------------

$ErrorView = 'ConciseView'

# Preserve existing parameter defaults and update encoding defaults.
if ($null -eq $PSDefaultParameterValues) {
    $PSDefaultParameterValues = @{}
}

$PSDefaultParameterValues['Out-File:Encoding']    = 'utf8'
$PSDefaultParameterValues['Set-Content:Encoding'] = 'utf8'
$PSDefaultParameterValues['Add-Content:Encoding'] = 'utf8'

# ------------------------------------------------------------
# Native formatting
# ------------------------------------------------------------

$PSStyle.Formatting.TableHeader = $PSStyle.Foreground.Cyan
$PSStyle.Formatting.Error       = $PSStyle.Foreground.Red
$PSStyle.Formatting.Warning     = $PSStyle.Foreground.Yellow

# ------------------------------------------------------------
# Environment
# ------------------------------------------------------------

# Prefer Neovim, then Vim.
$env:EDITOR = if (Get-Command nvim -ErrorAction SilentlyContinue) {
    'nvim'
}
elseif (Get-Command vim -ErrorAction SilentlyContinue) {
    'vim'
}
else {
    'notepad.exe'
}

# Add existing user-level tool directories to PATH.
$PathSeparator = [IO.Path]::PathSeparator
$CurrentPath  = @($env:PATH -split [regex]::Escape([string]$PathSeparator))

$UserPathEntries = @(
    Join-Path $HOME '.local/bin'
    Join-Path $HOME '.cargo/bin'
)

foreach ($PathEntry in $UserPathEntries) {
    if (
        (Test-Path -LiteralPath $PathEntry -PathType Container) -and
        ($CurrentPath -notcontains $PathEntry)
    ) {
        $env:PATH = "$PathEntry$PathSeparator$env:PATH"
        $CurrentPath += $PathEntry
    }
}

# ------------------------------------------------------------
# PSReadLine
# ------------------------------------------------------------

if (Get-Module -ListAvailable -Name PSReadLine) {
    try {
        Import-Module PSReadLine -ErrorAction Stop

        Set-PSReadLineOption -EditMode Emacs
        Set-PSReadLineOption -BellStyle None
        Set-PSReadLineOption -HistorySearchCursorMovesToEnd
        Set-PSReadLineOption -MaximumHistoryCount 20000
        Set-PSReadLineOption -HistoryNoDuplicates

        # Use history and plugin predictions when supported.
        try {
            Set-PSReadLineOption -PredictionSource HistoryAndPlugin
            Set-PSReadLineOption -PredictionViewStyle ListView
        }
        catch {
            Set-PSReadLineOption -PredictionSource History
        }

        # History navigation and completion.
        Set-PSReadLineKeyHandler `
            -Key UpArrow `
            -Function HistorySearchBackward

        Set-PSReadLineKeyHandler `
            -Key DownArrow `
            -Function HistorySearchForward

        Set-PSReadLineKeyHandler `
            -Key Tab `
            -Function MenuComplete

        # Syntax highlighting.
        Set-PSReadLineOption -Colors @{
            Command   = 'Cyan'
            String    = 'Green'
            Parameter = 'DarkGray'
            Error     = 'Red'
        }
    }
    catch {
        Write-Warning "PSReadLine configuration: $($_.Exception.Message)"
    }
}

# ------------------------------------------------------------
# Native PSStyle file colors
# ------------------------------------------------------------

try {
    $PSStyle.FileInfo.Directory = $PSStyle.Foreground.Blue
}
catch {
    # File color customization is optional.
}

# ------------------------------------------------------------
# Native aliases
# ------------------------------------------------------------

Set-Alias -Name c   -Value Clear-Host    -Force
Set-Alias -Name h   -Value Get-History   -Force
Set-Alias -Name ll  -Value Get-ChildItem -Force
Set-Alias -Name gci -Value Get-ChildItem -Force
Set-Alias -Name gcm -Value Get-Command   -Force
Set-Alias -Name gps -Value Get-Process   -Force
Set-Alias -Name gsv -Value Get-Service   -Force

# ------------------------------------------------------------
# Native convenience functions
# ------------------------------------------------------------

function Get-PowerShellVersion {
    [CmdletBinding()]
    param()

    $PSVersionTable
}

function Get-ProfilePath {
    [CmdletBinding()]
    param()

    $PROFILE
}

function Edit-Profile {
    [CmdletBinding()]
    param()

    if (Get-Command nvim -ErrorAction SilentlyContinue) {
        nvim $PROFILE
    }
    elseif (Get-Command vim -ErrorAction SilentlyContinue) {
        vim $PROFILE
    }
    else {
        notepad.exe $PROFILE
    }
}

function Get-CommandHelp {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    Get-Help -Name $Name -Full
}

function Get-RecentHistory {
    [CmdletBinding()]
    param(
        [ValidateRange(1, 1000)]
        [int]$Count = 20
    )

    Get-History | Select-Object -Last $Count
}

function which {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    Get-Command -Name $Name -All
}

function .. {
    Set-Location ..
}

function ... {
    Set-Location ../..
}

function mkcd {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Path
    )

    New-Item -ItemType Directory -Path $Path -Force |
        Set-Location
}

function reload {
    [CmdletBinding()]
    param()

    . $PROFILE
}

# ------------------------------------------------------------
# Native Git branch detection
# ------------------------------------------------------------

function Get-GitBranch {
    [CmdletBinding()]
    param()

    $Directory = $PWD.Path

    while ($Directory) {
        $GitPath = Join-Path $Directory '.git'

        if (Test-Path -LiteralPath $GitPath -PathType Container) {
            $GitDirectory = $GitPath
        }
        elseif (Test-Path -LiteralPath $GitPath -PathType Leaf) {
            # Git worktrees use a .git file containing gitdir: ...
            $GitPointer = Get-Content -LiteralPath $GitPath -TotalCount 1

            if ($GitPointer -match '^gitdir:\s*(.+)$') {
                $GitDirectory = $Matches[1]

                if (-not [IO.Path]::IsPathRooted($GitDirectory)) {
                    $GitDirectory = Join-Path $Directory $GitDirectory
                }
            }
            else {
                return '(worktree)'
            }
        }
        else {
            $GitDirectory = $null
        }

        if ($GitDirectory) {
            $HeadPath = Join-Path $GitDirectory 'HEAD'

            if (Test-Path -LiteralPath $HeadPath -PathType Leaf) {
                $Head = Get-Content -LiteralPath $HeadPath -TotalCount 1

                if ($Head -match '^ref:\s*refs/heads/(.+)$') {
                    return $Matches[1]
                }

                if ($Head -match '^[0-9a-fA-F]{7,}$') {
                    return $Head.Substring(0, 7)
                }
            }

            return
        }

        $Parent = Split-Path -Path $Directory -Parent

        if (-not $Parent -or $Parent -eq $Directory) {
            break
        }

        $Directory = $Parent
    }
}

# ------------------------------------------------------------
# Native prompt
# ------------------------------------------------------------

function prompt {
    $LastCommandSucceeded = $?

    $PathColor   = $PSStyle.Foreground.Cyan
    $BranchColor = $PSStyle.Foreground.Magenta
    $Success     = $PSStyle.Foreground.Green
    $Failure     = $PSStyle.Foreground.Red
    $Reset       = $PSStyle.Reset

    $CurrentPath = $PWD.Path

    # Replace the home directory with ~ for a shorter prompt.
    if ($CurrentPath.StartsWith(
            $HOME,
            [StringComparison]::OrdinalIgnoreCase
        )) {
        $CurrentPath = '~' + $CurrentPath.Substring($HOME.Length)
    }

    $Branch = Get-GitBranch

    $GitSegment = if ($Branch) {
        " $BranchColor($Branch)$Reset"
    }
    else {
        ''
    }

    $PromptColor = if ($LastCommandSucceeded) {
        $Success
    }
    else {
        $Failure
    }

    try {
        $Host.UI.RawUI.WindowTitle = $PWD.Path
    }
    catch {
        # Some hosts do not support changing the window title.
    }

    "$PathColor$CurrentPath$Reset$GitSegment`n$PromptColor❯ $Reset"
}

# ------------------------------------------------------------
# Startup
# ------------------------------------------------------------

# Keep startup quiet.
# Use pwsh.exe -NoLogo to suppress the host's built-in welcome banner.
