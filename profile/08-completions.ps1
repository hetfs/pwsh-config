#Requires -Version 7.0

<#
.SYNOPSIS
    Configures interactive command completion.

.DESCRIPTION
    Improves PowerShell command completion using PSReadLine menu
    completion and command tooltips.

    Design principles:
      - Preserve PowerShell's built-in argument completion engine.
      - Avoid third-party completion dependencies.
      - Configure PSReadLine only in an interactive session.
      - Handle individual configuration failures independently.
      - Do not install modules or download completion scripts at startup.
      - Keep profile initialization quiet.
      - Keep the shared profile module portable across platforms.
#>

# Keep implementation variables local to this module when dot-sourced.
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
    # Resolve PSReadLine Commands
    # ============================================================

    $PSReadLineKeyHandlerCommand = Get-Command `
        -Name Set-PSReadLineKeyHandler `
        -Module PSReadLine `
        -ErrorAction SilentlyContinue

    $PSReadLineOptionCommand = Get-Command `
        -Name Set-PSReadLineOption `
        -Module PSReadLine `
        -ErrorAction SilentlyContinue

    if (-not $PSReadLineKeyHandlerCommand -and -not $PSReadLineOptionCommand) {
        try {
            $AvailablePSReadLineModule = Get-Module `
                -Name PSReadLine `
                -ListAvailable `
                -ErrorAction SilentlyContinue |
                Sort-Object -Property Version -Descending |
                Select-Object -First 1

            if ($AvailablePSReadLineModule) {
                Import-Module -Name PSReadLine -ErrorAction Stop
            }
        }
        catch {
            Write-Verbose (
                "Unable to load PSReadLine: " +
                $_.Exception.Message
            )
        }

        $PSReadLineKeyHandlerCommand = Get-Command `
            -Name Set-PSReadLineKeyHandler `
            -Module PSReadLine `
            -ErrorAction SilentlyContinue

        $PSReadLineOptionCommand = Get-Command `
            -Name Set-PSReadLineOption `
            -Module PSReadLine `
            -ErrorAction SilentlyContinue
    }

    if (-not $PSReadLineKeyHandlerCommand -and -not $PSReadLineOptionCommand) {
        Write-Verbose 'PSReadLine is unavailable. Completion enhancements were skipped.'
        return
    }


    # ============================================================
    # Completion Tooltips
    # ============================================================

    if (
        $PSReadLineOptionCommand -and
        $PSReadLineOptionCommand.Parameters.ContainsKey('ShowToolTips')
    ) {
        try {
            & $PSReadLineOptionCommand `
                -ShowToolTips $true `
                -ErrorAction Stop
        }
        catch {
            Write-Verbose (
                "Unable to enable PSReadLine completion tooltips: " +
                $_.Exception.Message
            )
        }
    }

    # ============================================================
    # Keyboard Completion
    # ============================================================

    if ($PSReadLineKeyHandlerCommand) {
        # Tab -> MenuComplete is configured by 07-psreadline.ps1.
        # This module owns only the reverse-completion binding.
        $PSReadLineCompletionBindings = @(
            @{
                Chord    = 'Shift+Tab'
                Function = 'TabCompletePrevious'
            }
        )

        foreach ($Binding in $PSReadLineCompletionBindings) {
            try {
                & $PSReadLineKeyHandlerCommand `
                    -Chord $Binding.Chord `
                    -Function $Binding.Function `
                    -ErrorAction Stop
            }
            catch {
                Write-Verbose (
                    "Unable to configure the '{0}' completion binding: {1}" -f
                    $Binding.Chord,
                    $_.Exception.Message
                )
            }
        }
    }

    Write-Verbose 'Command completion profile configuration loaded.'
}

