#Requires -Version 7.0

<#
.SYNOPSIS
    Configures PSReadLine for an improved interactive PowerShell experience.

.DESCRIPTION
    Configures command history, syntax highlighting, predictive IntelliSense,
    and convenient keyboard shortcuts.

    Design principles:
      - Never install or update modules during profile startup.
      - Configure PSReadLine only in an interactive session.
      - Load PSReadLine only when it is available.
      - Configure options only when supported by the installed version.
      - Keep individual configuration failures isolated.
      - Preserve PowerShell's normal command behavior.
      - Avoid claiming that history settings protect sensitive information.
      - Keep this shared module portable across Windows, Linux, and macOS.
#>

# Run in a child scope so temporary variables do not leak into the profile
# scope or overwrite variables defined by the user.
& {
    # ============================================================
    # Interactive Session Detection
    # ============================================================

    $IsInteractivePwshProfile = $false

    try {
        $IsInteractivePwshProfile = (
            $Host.Name -in @(
                'ConsoleHost'
                'Visual Studio Code Host'
            ) -and
            -not [Console]::IsInputRedirected -and
            -not [Console]::IsOutputRedirected
        )
    }
    catch {
        $IsInteractivePwshProfile = $false
    }

    if (-not $IsInteractivePwshProfile) {
        return
    }

    # ============================================================
    # Load PSReadLine When Available
    # ============================================================

    $PSReadLineModule = Get-Module -Name PSReadLine

    if (-not $PSReadLineModule) {
        try {
            $AvailablePSReadLineModule = Get-Module `
                -Name PSReadLine `
                -ListAvailable `
                -ErrorAction SilentlyContinue |
                Sort-Object -Property Version -Descending |
                Select-Object -First 1

            if (-not $AvailablePSReadLineModule) {
                Write-Verbose 'PSReadLine is not installed. Interactive configuration was skipped.'
                return
            }

            if ($AvailablePSReadLineModule.Path) {
                Import-Module -Name $AvailablePSReadLineModule.Path -ErrorAction Stop
            }
            else {
                Import-Module -Name PSReadLine -ErrorAction Stop
            }

            $PSReadLineModule = Get-Module -Name PSReadLine
        }
        catch {
            Write-Verbose (
                "Unable to load PSReadLine: " +
                $_.Exception.Message
            )

            return
        }
    }

    if (-not $PSReadLineModule) {
        Write-Verbose 'PSReadLine could not be loaded. Interactive configuration was skipped.'
        return
    }

    # ============================================================
    # Resolve PSReadLine Commands
    # ============================================================

    $SetPSReadLineOptionCommand = Get-Command `
        -Name Set-PSReadLineOption `
        -Module PSReadLine `
        -ErrorAction SilentlyContinue

    $SetPSReadLineKeyHandlerCommand = Get-Command `
        -Name Set-PSReadLineKeyHandler `
        -Module PSReadLine `
        -ErrorAction SilentlyContinue

    if (-not $SetPSReadLineOptionCommand) {
        Write-Verbose 'Set-PSReadLineOption is unavailable. PSReadLine configuration was skipped.'
        return
    }

    $SupportedOptionParameters = $SetPSReadLineOptionCommand.Parameters

    $SetPSReadLineOptionCommandName = 'PSReadLine\Set-PSReadLineOption'
    $SetPSReadLineKeyHandlerCommandName = 'PSReadLine\Set-PSReadLineKeyHandler'

    # ============================================================
    # General Options
    # ============================================================

    $PSReadLineOptions = [ordered]@{
        HistorySaveStyle              = 'SaveIncrementally'
        HistoryNoDuplicates           = $true
        HistorySearchCursorMovesToEnd = $true
        MaximumHistoryCount           = 10000
        BellStyle                     = 'None'
        EditMode                      = 'Windows'
    }

    foreach ($OptionName in $PSReadLineOptions.Keys) {
        if (-not $SupportedOptionParameters.ContainsKey($OptionName)) {
            Write-Verbose "PSReadLine option '$OptionName' is not supported."
            continue
        }

        try {
            $OptionArguments = @{
                ErrorAction = 'Stop'
            }

            $OptionArguments[$OptionName] = $PSReadLineOptions[$OptionName]

            & $SetPSReadLineOptionCommandName @OptionArguments
        }
        catch {
            Write-Verbose (
                "Unable to configure PSReadLine option '{0}': {1}" -f
                $OptionName,
                $_.Exception.Message
            )
        }
    }

    # ============================================================
    # Syntax Highlighting
    # ============================================================

    if ($SupportedOptionParameters.ContainsKey('Colors')) {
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
            & $SetPSReadLineOptionCommandName `
                -Colors $PSReadLineColors `
                -ErrorAction Stop
        }
        catch {
            Write-Verbose (
                "Unable to configure PSReadLine syntax highlighting: " +
                $_.Exception.Message
            )
        }
    }
    else {
        Write-Verbose 'PSReadLine syntax highlighting options are unavailable.'
    }

    # ============================================================
    # Predictive IntelliSense
    # ============================================================

    $PSReadLinePredictionOptions = [ordered]@{
        PredictionSource    = 'History'
        PredictionViewStyle = 'ListView'
    }

    foreach ($OptionName in $PSReadLinePredictionOptions.Keys) {
        if (-not $SupportedOptionParameters.ContainsKey($OptionName)) {
            Write-Verbose "PSReadLine prediction option '$OptionName' is not supported."
            continue
        }

        try {
            $OptionArguments = @{
                ErrorAction = 'Stop'
            }

            $OptionArguments[$OptionName] = $PSReadLinePredictionOptions[$OptionName]

            & $SetPSReadLineOptionCommandName @OptionArguments
        }
        catch {
            Write-Verbose (
                "Unable to configure PSReadLine prediction option '{0}': {1}" -f
                $OptionName,
                $_.Exception.Message
            )
        }
    }

    # ============================================================
    # Keyboard Shortcuts
    # ============================================================

    if ($SetPSReadLineKeyHandlerCommand) {
        $PSReadLineKeyBindings = @(
            @{ Chord = 'UpArrow';        Function = 'HistorySearchBackward' }
            @{ Chord = 'DownArrow';      Function = 'HistorySearchForward' }
            @{ Chord = 'Ctrl+LeftArrow'; Function = 'BackwardWord' }
            @{ Chord = 'Ctrl+RightArrow'; Function = 'ForwardWord' }
            @{ Chord = 'Ctrl+Backspace'; Function = 'BackwardDeleteWord' }
            @{ Chord = 'Ctrl+Home';      Function = 'BeginningOfHistory' }
            @{ Chord = 'Ctrl+End';       Function = 'EndOfHistory' }
            @{ Chord = 'Ctrl+L';         Function = 'ClearScreen' }
            @{ Chord = 'Ctrl+W';         Function = 'BackwardDeleteWord' }
            @{ Chord = 'Alt+D';          Function = 'DeleteWord' }
            @{ Chord = 'Ctrl+Z';         Function = 'Undo' }
            @{ Chord = 'Ctrl+Y';         Function = 'Redo' }
            @{ Chord = 'Tab';           Function = 'MenuComplete' }
        )

        foreach ($Binding in $PSReadLineKeyBindings) {
            try {
                & $SetPSReadLineKeyHandlerCommandName `
                    -Chord $Binding.Chord `
                    -Function $Binding.Function `
                    -ErrorAction Stop
            }
            catch {
                Write-Verbose (
                    "Unable to configure PSReadLine binding '{0}': {1}" -f
                    $Binding.Chord,
                    $_.Exception.Message
                )
            }
        }
    }
    else {
        Write-Verbose 'Set-PSReadLineKeyHandler is unavailable. Keyboard shortcuts were skipped.'
    }

    Write-Verbose 'PSReadLine profile configuration loaded.'
}

