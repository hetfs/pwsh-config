
#Requires -Version 7.0

<#
.SYNOPSIS
    Configures interactive command completion.

.DESCRIPTION
    Improves PSReadLine completion behavior using menu-based completion
    and command tooltips.

    Design principles:
      - Preserve PowerShell's built-in argument completion engine.
      - Avoid third-party completion dependencies.
      - Configure PSReadLine only when its commands are available.
      - Handle individual configuration failures independently.
      - Do not install modules or download completion scripts at startup.
#>

Set-StrictMode -Version Latest

# ---------------------------------------------------------------------------
# Verify PSReadLine availability
# ---------------------------------------------------------------------------

$PSReadLineKeyHandlerCommand = Get-Command `
    -Name Set-PSReadLineKeyHandler `
    -CommandType Cmdlet `
    -ErrorAction SilentlyContinue

$PSReadLineOptionCommand = Get-Command `
    -Name Set-PSReadLineOption `
    -CommandType Cmdlet `
    -ErrorAction SilentlyContinue

if (-not $PSReadLineKeyHandlerCommand -and -not $PSReadLineOptionCommand) {
    Write-Verbose 'PSReadLine is unavailable. Completion enhancements were skipped.'
    return
}

# ---------------------------------------------------------------------------
# Completion tooltips
# ---------------------------------------------------------------------------

if ($PSReadLineOptionCommand) {
    try {
        if ($PSReadLineOptionCommand.Parameters.ContainsKey('ShowToolTips')) {
            Set-PSReadLineOption -ShowToolTips -ErrorAction Stop
        }
    }
    catch {
        Write-Warning (
            'Unable to enable PSReadLine completion tooltips: ' +
            $_.Exception.Message
        )
    }
}

# ---------------------------------------------------------------------------
# Keyboard completion
# ---------------------------------------------------------------------------

if ($PSReadLineKeyHandlerCommand) {
    $PSReadLineCompletionBindings = @(
        @{
            Key      = 'Tab'
            Function = 'MenuComplete'
        }
        @{
            Key      = 'Shift+Tab'
            Function = 'TabCompletePrevious'
        }
    )

    foreach ($Binding in $PSReadLineCompletionBindings) {
        try {
            Set-PSReadLineKeyHandler `
                -Key $Binding.Key `
                -Function $Binding.Function `
                -ErrorAction Stop
        }
        catch {
            Write-Warning (
                "Unable to configure the '$($Binding.Key)' completion binding: " +
                $_.Exception.Message
            )
        }
    }
}
