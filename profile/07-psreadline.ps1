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
  - Verify prediction settings when their values can be inspected.
  - Keep individual configuration failures isolated.
  - Preserve PowerShell's normal command behavior.
  - Do not claim that history settings protect sensitive information.
  - Keep this shared module portable across Windows, Linux, and macOS.

.NOTES
Project: https://github.com/hetfs/pwsh-config
Module:  07-psreadline.ps1

Load order:
    07 of the shared profile runtime.

Dependencies:
    PowerShell 7.0 or later.
    PSReadLine 2.0.0 or later when available.
    00-core.ps1 for shared diagnostics.

History configuration:
  - SaveIncrementally saves commands as they are entered.
  - HistoryNoDuplicates removes duplicate history entries.
  - HistorySearchCursorMovesToEnd places the cursor at the end
    of a recalled command during history search.
  - MaximumHistoryCount limits the configured history size.

History settings do not protect passwords, tokens, API keys, or
other sensitive information. Commands entered at the prompt may
be persisted in the PowerShell history file. Avoid entering
secrets as command-line arguments.

EditMode is configured as Windows on all supported platforms.
Users who prefer Emacs-style editing can override this setting
in HETFSCustom.ps1.

Ctrl+Backspace and Ctrl+W both delete the previous word.
They provide familiar Windows and Unix keyboard conventions.

Ctrl+L, Ctrl+Z, and Ctrl+Y are not explicitly rebound because
they are already standard PSReadLine bindings.

Syntax highlighting uses the ConsoleColor palette for broad
compatibility. Users requiring 24-bit colors can configure
ANSI color sequences manually with a compatible PSReadLine
version and terminal.

Prediction settings are verified when Get-PSReadLineOption
exposes the corresponding properties. Successful configuration
does not guarantee that every host can display predictions.

Keybinding ownership:
  - This module configures Tab -> MenuComplete.
  - Module 08 configures Shift+Tab -> TabCompletePrevious.
#>

# Keep implementation variables and the diagnostic helper local
# to this module when dot-sourced.

& {
    # ============================================================
    # Diagnostics
    # ============================================================

    function Write-ProfilePSReadLineDiagnostic {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
            [string]$Status,

            [Parameter(Mandatory)]
            [AllowEmptyString()]
            [string]$Message
        )

        $DiagnosticCommand = Get-Command `
            -Name 'Write-PwshConfigDiagnostic' `
            -CommandType Function `
            -ErrorAction SilentlyContinue

        if ($null -ne $DiagnosticCommand) {
            try {
                & $DiagnosticCommand `
                    -Module '07-psreadline' `
                    -Status $Status `
                    -Message $Message

                return
            }
            catch {
                Write-Verbose (
                    'The core diagnostic function could not record a ' +
                    "PSReadLine diagnostic: $($_.Exception.Message)"
                )
            }
        }

        $FullMessage = 'pwsh-config [07-psreadline] {0}: {1}' -f
            $Status,
            $Message

        switch ($Status) {
            'Error' {
                Write-Error `
                    -Message $FullMessage `
                    -ErrorAction Continue
            }

            'Warning' {
                Write-Warning `
                    -Message $FullMessage `
                    -WarningAction Continue
            }

            default {
                Write-Verbose -Message $FullMessage
            }
        }
    }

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
        Write-ProfilePSReadLineDiagnostic `
            -Status 'Skipped' `
            -Message 'The current host is not an interactive PowerShell session.'

        return
    }

    # ============================================================
    # Configuration State
    # ============================================================

    $AppliedOptions = [System.Collections.Generic.List[string]]::new()
    $SkippedOptions = [System.Collections.Generic.List[string]]::new()
    $FailedOptions = [System.Collections.Generic.List[string]]::new()

    $AppliedBindings = [System.Collections.Generic.List[string]]::new()
    $FailedBindings = [System.Collections.Generic.List[string]]::new()

    $VerificationWarnings = [System.Collections.Generic.List[string]]::new()

    # ============================================================
    # Load PSReadLine When Available
    # ============================================================

    $PSReadLineModule = Get-Module -Name PSReadLine |
        Sort-Object -Property Version -Descending |
        Select-Object -First 1

    if (-not $PSReadLineModule) {
        try {
            $AvailablePSReadLineModule = Get-Module `
                -Name PSReadLine `
                -ListAvailable `
                -ErrorAction SilentlyContinue |
                Sort-Object -Property Version -Descending |
                Select-Object -First 1

            if (-not $AvailablePSReadLineModule) {
                Write-ProfilePSReadLineDiagnostic `
                    -Status 'Skipped' `
                    -Message 'PSReadLine is not installed. Interactive configuration was skipped.'

                return
            }

            if ($AvailablePSReadLineModule.Path) {
                Import-Module `
                    -Name $AvailablePSReadLineModule.Path `
                    -ErrorAction Stop
            }
            else {
                Import-Module `
                    -Name PSReadLine `
                    -ErrorAction Stop
            }

            $PSReadLineModule = Get-Module -Name PSReadLine |
                Sort-Object -Property Version -Descending |
                Select-Object -First 1
        }
        catch {
            Write-ProfilePSReadLineDiagnostic `
                -Status 'Warning' `
                -Message (
                    'Unable to load PSReadLine: {0}' -f
                    $_.Exception.Message
                )

            return
        }
    }

    if (-not $PSReadLineModule) {
        Write-ProfilePSReadLineDiagnostic `
            -Status 'Skipped' `
            -Message 'PSReadLine could not be loaded. Interactive configuration was skipped.'

        return
    }

    # ============================================================
    # PSReadLine Version
    # ============================================================

    $PSReadLineVersion = $PSReadLineModule.Version

    if ($PSReadLineVersion -lt [version]'2.0.0') {
        Write-ProfilePSReadLineDiagnostic `
            -Status 'Skipped' `
            -Message (
                'PSReadLine version {0} is below the supported minimum of 2.0.0.' -f
                $PSReadLineVersion
            )

        return
    }

    Write-Verbose (
        'Using PSReadLine version {0}.' -f
        $PSReadLineVersion
    )

    # ============================================================
    # Resolve PSReadLine Commands
    # ============================================================

    $SetPSReadLineOptionCommand = Get-Command `
        -Name 'Set-PSReadLineOption' `
        -Module 'PSReadLine' `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    $SetPSReadLineKeyHandlerCommand = Get-Command `
        -Name 'Set-PSReadLineKeyHandler' `
        -Module 'PSReadLine' `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    $GetPSReadLineOptionCommand = Get-Command `
        -Name 'Get-PSReadLineOption' `
        -Module 'PSReadLine' `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if (-not $SetPSReadLineOptionCommand) {
        Write-ProfilePSReadLineDiagnostic `
            -Status 'Skipped' `
            -Message 'Set-PSReadLineOption is unavailable. PSReadLine configuration was skipped.'

        return
    }

    $SupportedOptionParameters = $SetPSReadLineOptionCommand.Parameters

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
            $SkippedOptions.Add($OptionName)

            Write-Verbose (
                "PSReadLine option '{0}' is not supported by version {1}." -f
                $OptionName,
                $PSReadLineVersion
            )

            continue
        }

        try {
            $OptionArguments = @{
                ErrorAction = 'Stop'
            }

            $OptionArguments[$OptionName] = $PSReadLineOptions[$OptionName]

            & $SetPSReadLineOptionCommand @OptionArguments

            $AppliedOptions.Add($OptionName)
        }
        catch {
            $FailedOptions.Add($OptionName)

            Write-ProfilePSReadLineDiagnostic `
                -Status 'Warning' `
                -Message (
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
            & $SetPSReadLineOptionCommand `
                -Colors $PSReadLineColors `
                -ErrorAction Stop

            $AppliedOptions.Add('Colors')
        }
        catch {
            $FailedOptions.Add('Colors')

            Write-ProfilePSReadLineDiagnostic `
                -Status 'Warning' `
                -Message (
                    'Unable to configure PSReadLine syntax highlighting: {0}' -f
                    $_.Exception.Message
                )
        }
    }
    else {
        $SkippedOptions.Add('Colors')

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
            $SkippedOptions.Add($OptionName)

            Write-Verbose (
                "PSReadLine prediction option '{0}' is not supported by version {1}." -f
                $OptionName,
                $PSReadLineVersion
            )

            continue
        }

        try {
            $OptionArguments = @{
                ErrorAction = 'Stop'
            }

            $ExpectedValue = $PSReadLinePredictionOptions[$OptionName]
            $OptionArguments[$OptionName] = $ExpectedValue

            & $SetPSReadLineOptionCommand @OptionArguments

            $AppliedOptions.Add($OptionName)

            # Verify the configured value when the inspection command
            # and corresponding property are available.

            if ($GetPSReadLineOptionCommand) {
                $CurrentOptions = & $GetPSReadLineOptionCommand `
                    -ErrorAction Stop

                $CurrentProperty = $CurrentOptions.PSObject.Properties[
                    $OptionName
                ]

                if ($null -eq $CurrentProperty) {
                    $VerificationWarnings.Add($OptionName)

                    Write-ProfilePSReadLineDiagnostic `
                        -Status 'Warning' `
                        -Message (
                            "Prediction option '{0}' was accepted, but " +
                            'its effective value could not be inspected.' -f
                            $OptionName
                        )

                    continue
                }

                $ActualValue = [string]$CurrentProperty.Value

                if ($ActualValue -ne [string]$ExpectedValue) {
                    $VerificationWarnings.Add($OptionName)

                    Write-ProfilePSReadLineDiagnostic `
                        -Status 'Warning' `
                        -Message (
                            "Prediction option '{0}' reports '{1}' instead " +
                            "of the requested value '{2}'. The host or " +
                            'PSReadLine implementation may not support the ' +
                            'requested behavior.' -f
                            $OptionName,
                            $ActualValue,
                            $ExpectedValue
                        )
                }
            }
            else {
                $VerificationWarnings.Add($OptionName)

                Write-ProfilePSReadLineDiagnostic `
                    -Status 'Warning' `
                    -Message (
                        "Prediction option '{0}' was configured, but " +
                        'Get-PSReadLineOption is unavailable for verification.' -f
                        $OptionName
                    )
            }
        }
        catch {
            $FailedOptions.Add($OptionName)

            Write-ProfilePSReadLineDiagnostic `
                -Status 'Warning' `
                -Message (
                    "Unable to configure or verify PSReadLine prediction " +
                    "option '{0}': {1}" -f
                    $OptionName,
                    $_.Exception.Message
                )
        }
    }

    # ============================================================
    # Keyboard Shortcuts
    # ============================================================

    if ($SetPSReadLineKeyHandlerCommand) {
        # Tab -> MenuComplete is owned by this module.
        # Shift+Tab -> TabCompletePrevious is owned by Module 08.
        #
        # Ctrl+Backspace and Ctrl+W provide familiar Windows and
        # Unix conventions for deleting the previous word.

        $PSReadLineKeyBindings = @(
            @{
                Chord    = 'UpArrow'
                Function = 'HistorySearchBackward'
            }
            @{
                Chord    = 'DownArrow'
                Function = 'HistorySearchForward'
            }
            @{
                Chord    = 'Ctrl+LeftArrow'
                Function = 'BackwardWord'
            }
            @{
                Chord    = 'Ctrl+RightArrow'
                Function = 'ForwardWord'
            }
            @{
                Chord    = 'Ctrl+Backspace'
                Function = 'BackwardDeleteWord'
            }
            @{
                Chord    = 'Ctrl+Home'
                Function = 'BeginningOfHistory'
            }
            @{
                Chord    = 'Ctrl+End'
                Function = 'EndOfHistory'
            }
            @{
                Chord    = 'Ctrl+W'
                Function = 'BackwardDeleteWord'
            }
            @{
                Chord    = 'Alt+D'
                Function = 'DeleteWord'
            }
            @{
                Chord    = 'Tab'
                Function = 'MenuComplete'
            }
        )

        foreach ($Binding in $PSReadLineKeyBindings) {
            try {
                & $SetPSReadLineKeyHandlerCommand `
                    -Chord $Binding.Chord `
                    -Function $Binding.Function `
                    -ErrorAction Stop

                $AppliedBindings.Add($Binding.Chord)
            }
            catch {
                $FailedBindings.Add($Binding.Chord)

                Write-ProfilePSReadLineDiagnostic `
                    -Status 'Warning' `
                    -Message (
                        "Unable to configure PSReadLine binding '{0}': {1}" -f
                        $Binding.Chord,
                        $_.Exception.Message
                    )
            }
        }
    }
    else {
        Write-ProfilePSReadLineDiagnostic `
            -Status 'Skipped' `
            -Message 'Set-PSReadLineKeyHandler is unavailable. Keyboard shortcuts were skipped.'
    }

    # ============================================================
    # Configuration Summary
    # ============================================================

    $FailedCount = (
        $FailedOptions.Count +
        $FailedBindings.Count
    )

    $WarningCount = $VerificationWarnings.Count

    if ($FailedCount -gt 0 -or $WarningCount -gt 0) {
        $SummaryStatus = 'Warning'
    }
    elseif (
        $AppliedOptions.Count -gt 0 -or
        $AppliedBindings.Count -gt 0
    ) {
        $SummaryStatus = 'Loaded'
    }
    else {
        $SummaryStatus = 'Skipped'
    }

    $SummaryMessage = (
        'PSReadLine {0} configuration completed: ' +
        '{1} options applied, {2} options skipped, ' +
        '{3} options failed, {4} bindings applied, ' +
        '{5} bindings failed, {6} prediction verification warnings.' -f
        $PSReadLineVersion,
        $AppliedOptions.Count,
        $SkippedOptions.Count,
        $FailedOptions.Count,
        $AppliedBindings.Count,
        $FailedBindings.Count,
        $WarningCount
    )

    Write-ProfilePSReadLineDiagnostic `
        -Status $SummaryStatus `
        -Message $SummaryMessage

    # ============================================================
    # Detailed Diagnostics
    # ============================================================

    if ($AppliedOptions.Count -gt 0) {
        Write-Verbose (
            'Applied PSReadLine options: {0}' -f
            ($AppliedOptions -join ', ')
        )
    }

    if ($SkippedOptions.Count -gt 0) {
        Write-Verbose (
            'Skipped PSReadLine options: {0}' -f
            ($SkippedOptions -join ', ')
        )
    }

    if ($FailedOptions.Count -gt 0) {
        Write-Verbose (
            'Failed PSReadLine options: {0}' -f
            ($FailedOptions -join ', ')
        )
    }

    if ($AppliedBindings.Count -gt 0) {
        Write-Verbose (
            'Applied PSReadLine bindings: {0}' -f
            ($AppliedBindings -join ', ')
        )
    }

    if ($FailedBindings.Count -gt 0) {
        Write-Verbose (
            'Failed PSReadLine bindings: {0}' -f
            ($FailedBindings -join ', ')
        )
    }

    if ($VerificationWarnings.Count -gt 0) {
        Write-Verbose (
            'Prediction verification warnings: {0}' -f
            ($VerificationWarnings -join ', ')
        )
    }
}
