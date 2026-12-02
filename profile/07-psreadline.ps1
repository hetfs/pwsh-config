
#Requires -Version 7.0

<#
.SYNOPSIS
    Configures PSReadLine for an improved interactive PowerShell experience.

.DESCRIPTION
    Configures command history, syntax highlighting, predictions, and
    convenient keyboard shortcuts.

    Design principles:
      - Never install or update modules during profile startup.
      - Load PSReadLine only when it is available.
      - Enable predictions only when the installed version supports them.
      - Preserve PowerShell's normal command behavior.
      - Avoid claiming that history settings protect sensitive information.
#>

Set-StrictMode -Version Latest

# ---------------------------------------------------------------------------
# Load PSReadLine
# ---------------------------------------------------------------------------

try {
    $PSReadLineModule = Get-Module -Name PSReadLine

    if (-not $PSReadLineModule) {
        $AvailableModule = Get-Module -ListAvailable -Name PSReadLine |
            Sort-Object -Property Version -Descending |
            Select-Object -First 1

        if (-not $AvailableModule) {
            Write-Verbose 'PSReadLine is not installed. Interactive configuration was skipped.'
            return
        }

        Import-Module -Name PSReadLine -ErrorAction Stop
        $PSReadLineModule = Get-Module -Name PSReadLine
    }

    if (-not $PSReadLineModule) {
        Write-Verbose 'PSReadLine could not be loaded. Interactive configuration was skipped.'
        return
    }
}
catch {
    Write-Warning "Unable to load PSReadLine: $($_.Exception.Message)"
    return
}

# ---------------------------------------------------------------------------
# Command history
# ---------------------------------------------------------------------------

try {
    Set-PSReadLineOption `
        -HistorySaveStyle SaveIncrementally `
        -HistoryNoDuplicates `
        -MaximumHistoryCount 10000 `
        -ErrorAction Stop
}
catch {
    Write-Warning "Unable to configure PSReadLine history: $($_.Exception.Message)"
}

# ---------------------------------------------------------------------------
# Syntax highlighting
# ---------------------------------------------------------------------------

$PSReadLineColors = @{
    Command            = [ConsoleColor]::Yellow
    Comment            = [ConsoleColor]::DarkGreen
    ContinuationPrompt = [ConsoleColor]::DarkGray
    Default            = [ConsoleColor]::Gray
    Emphasis           = [ConsoleColor]::Cyan
    Error              = [ConsoleColor]::Red
    Keyword            = [ConsoleColor]::Magenta
    Member             = [ConsoleColor]::Cyan
    Number             = [ConsoleColor]::Green
    Operator           = [ConsoleColor]::DarkGray
    Parameter          = [ConsoleColor]::DarkCyan
    Selection          = [ConsoleColor]::DarkGray
    String             = [ConsoleColor]::Yellow
    Type               = [ConsoleColor]::DarkCyan
    Variable           = [ConsoleColor]::Green
}

try {
    Set-PSReadLineOption -Colors $PSReadLineColors -ErrorAction Stop
}
catch {
    Write-Warning "Unable to configure PSReadLine syntax highlighting: $($_.Exception.Message)"
}

# ---------------------------------------------------------------------------
# Command predictions
# ---------------------------------------------------------------------------

try {
    $PSReadLineOptionCommand = Get-Command `
        -Name Set-PSReadLineOption `
        -CommandType Cmdlet `
        -ErrorAction Stop

    $SupportsPredictionSource = $PSReadLineOptionCommand.Parameters.ContainsKey(
        'PredictionSource'
    )

    $SupportsPredictionViewStyle = $PSReadLineOptionCommand.Parameters.ContainsKey(
        'PredictionViewStyle'
    )

    if ($SupportsPredictionSource -and $SupportsPredictionViewStyle) {
        Set-PSReadLineOption `
            -PredictionSource History `
            -PredictionViewStyle InlineView `
            -ErrorAction Stop
    }
    else {
        Write-Verbose 'This PSReadLine version does not support the configured prediction options.'
    }
}
catch {
    Write-Warning "Unable to configure PSReadLine predictions: $($_.Exception.Message)"
}

# ---------------------------------------------------------------------------
# Keyboard shortcuts
# ---------------------------------------------------------------------------

try {
    $PSReadLineKeyBindings = @(
        @{
            Key      = 'UpArrow'
            Function = 'HistorySearchBackward'
        }
        @{
            Key      = 'DownArrow'
            Function = 'HistorySearchForward'
        }
        @{
            Key      = 'Ctrl+LeftArrow'
            Function = 'BackwardWord'
        }
        @{
            Key      = 'Ctrl+RightArrow'
            Function = 'ForwardWord'
        }
        @{
            Key      = 'Ctrl+Backspace'
            Function = 'BackwardDeleteWord'
        }
        @{
            Key      = 'Ctrl+Home'
            Function = 'BeginningOfHistory'
        }
        @{
            Key      = 'Ctrl+End'
            Function = 'EndOfHistory'
        }
        @{
            Key      = 'Ctrl+l'
            Function = 'ClearScreen'
        }
    )

    foreach ($Binding in $PSReadLineKeyBindings) {
        Set-PSReadLineKeyHandler `
            -Key $Binding.Key `
            -Function $Binding.Function `
            -ErrorAction Stop
    }
}
catch {
    Write-Warning "Unable to configure one or more PSReadLine keyboard shortcuts: $($_.Exception.Message)"
}
