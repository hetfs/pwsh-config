#Requires -Version 7.0

<#
.SYNOPSIS
Configures interactive command completion.

.DESCRIPTION
Configures PSReadLine completion tooltips and reverse menu
completion for interactive PowerShell sessions.

PSReadLine is loaded by 07-psreadline.ps1. This module consumes
that configuration and does not independently import, install,
or update PSReadLine.

PowerShell's native argument-completion engine remains unchanged.
Existing user-defined keybindings are preserved.

Design principles:
  - Preserve PowerShell's built-in argument-completion engine.
  - Avoid third-party completion dependencies.
  - Configure PSReadLine only in an interactive session.
  - Rely on 07-psreadline.ps1 for PSReadLine loading.
  - Preserve existing user-defined keybindings.
  - Handle individual configuration failures independently.
  - Do not install modules or download completion scripts at startup.
  - Keep profile initialization predictable and portable.

.NOTES
Load order:
Module 08 of the shared profile runtime.

Dependency:
  07-psreadline.ps1 must run before this module and is responsible
  for loading PSReadLine.

Compatibility:
  ShowToolTips and TabCompletePrevious are available in supported
  PSReadLine releases. Runtime command and parameter metadata are
  checked before configuration where possible.

Keybindings:
  Tab -> MenuComplete is configured by 07-psreadline.ps1.
  Shift+Tab -> TabCompletePrevious is configured by this module.

Customization:
  Existing Shift+Tab bindings are preserved when they differ
  from the completion binding configured by this module.
#>

# Keep implementation variables and the diagnostic helper local
# to this module when dot-sourced.

& {
    # ============================================================
    # Diagnostics
    # ============================================================

    function Write-ProfileCompletionDiagnostic {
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

        if ($DiagnosticCommand) {
            try {
                & $DiagnosticCommand `
                    -Module '08-completions' `
                    -Status $Status `
                    -Message $Message

                return
            }
            catch {
                # Fall back to local diagnostics if the core
                # diagnostic implementation is unavailable.
            }
        }

        $FullMessage = 'pwsh-config [08-completions] {0}: {1}' -f
            $Status,
            $Message

        switch ($Status) {
            'Warning' {
                Write-Warning `
                    -Message $FullMessage `
                    -WarningAction Continue
            }

            'Error' {
                Write-Error `
                    -Message $FullMessage `
                    -ErrorAction Continue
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
        Write-ProfileCompletionDiagnostic `
            -Status 'Skipped' `
            -Message 'Completion enhancements require an interactive PowerShell host.'

        return
    }

    # ============================================================
    # Resolve PSReadLine Commands
    # ============================================================

    # PSReadLine is loaded by 07-psreadline.ps1.
    # Do not independently import or install it here.

    $PSReadLineKeyHandlerCommand = Get-Command `
        -Name 'Set-PSReadLineKeyHandler' `
        -Module 'PSReadLine' `
        -ErrorAction SilentlyContinue

    $PSReadLineOptionCommand = Get-Command `
        -Name 'Set-PSReadLineOption' `
        -Module 'PSReadLine' `
        -ErrorAction SilentlyContinue

    $PSReadLineGetKeyHandlerCommand = Get-Command `
        -Name 'Get-PSReadLineKeyHandler' `
        -Module 'PSReadLine' `
        -ErrorAction SilentlyContinue

    if (
        -not $PSReadLineKeyHandlerCommand -and
        -not $PSReadLineOptionCommand
    ) {
        Write-ProfileCompletionDiagnostic `
            -Status 'Skipped' `
            -Message 'PSReadLine is unavailable. Check 07-psreadline.ps1 and its diagnostics.'

        return
    }

    # Track individual outcomes so the final diagnostic reflects
    # what actually happened rather than merely reporting execution.

    $TooltipsApplied = $false
    $TooltipsSkipped = $false
    $TooltipsFailed = $false

    $BindingsApplied = 0
    $BindingsAlreadyConfigured = 0
    $BindingsSkipped = 0
    $BindingsFailed = 0

    # ============================================================
    # Completion Tooltips
    # ============================================================

    if (-not $PSReadLineOptionCommand) {
        $TooltipsSkipped = $true

        Write-ProfileCompletionDiagnostic `
            -Status 'Skipped' `
            -Message 'Set-PSReadLineOption is unavailable; completion tooltips were not configured.'
    }
    elseif (
        -not $PSReadLineOptionCommand.Parameters.ContainsKey('ShowToolTips')
    ) {
        # Check parameter availability instead of assuming a
        # particular PSReadLine version.

        $TooltipsSkipped = $true

        Write-ProfileCompletionDiagnostic `
            -Status 'Skipped' `
            -Message 'The installed PSReadLine version does not expose ShowToolTips.'
    }
    else {
        try {
            # ShowToolTips is a SwitchParameter.
            # Do not pass $true as a positional argument.

            & $PSReadLineOptionCommand `
                -ShowToolTips `
                -ErrorAction Stop

            $TooltipsApplied = $true

            Write-ProfileCompletionDiagnostic `
                -Status 'Loaded' `
                -Message 'PSReadLine completion tooltips enabled.'
        }
        catch {
            $TooltipsFailed = $true

            Write-ProfileCompletionDiagnostic `
                -Status 'Warning' `
                -Message (
                    'Unable to enable PSReadLine completion tooltips: {0}' -f
                    $_.Exception.Message
                )
        }
    }

    # ============================================================
    # Keyboard Completion
    # ============================================================

    if (-not $PSReadLineKeyHandlerCommand) {
        $BindingsSkipped++

        Write-ProfileCompletionDiagnostic `
            -Status 'Skipped' `
            -Message 'Set-PSReadLineKeyHandler is unavailable; reverse menu completion was not configured.'
    }
    elseif (-not $PSReadLineGetKeyHandlerCommand) {
        # Do not overwrite an existing binding when its current
        # assignment cannot be inspected safely.

        $BindingsSkipped++

        Write-ProfileCompletionDiagnostic `
            -Status 'Skipped' `
            -Message 'Get-PSReadLineKeyHandler is unavailable; the existing Shift+Tab binding cannot be inspected safely.'
    }
    else {
        # Tab -> MenuComplete is configured by 07-psreadline.ps1.
        # This module owns only the reverse-completion binding.

        $PSReadLineCompletionBindings = @(
            @{
                Chord    = 'Shift+Tab'
                Function = 'TabCompletePrevious'
            }
        )

        # Inspect the Function parameter's ValidateSet metadata
        # when available. Runtime validation remains necessary
        # when metadata is absent or incomplete.

        $PSReadLineFunctions = @()
        $PSReadLineFunctionMetadataAvailable = $false

        try {
            $FunctionParameter = $PSReadLineKeyHandlerCommand.Parameters['Function']

            if ($FunctionParameter) {
                $ValidateSetAttributes = @(
                    $FunctionParameter.Attributes |
                        Where-Object {
                            $_ -is [System.Management.Automation.ValidateSetAttribute]
                        }
                )

                foreach ($ValidateSetAttribute in $ValidateSetAttributes) {
                    $PSReadLineFunctions += @(
                        $ValidateSetAttribute.ValidValues
                    )
                }

                $PSReadLineFunctions = @(
                    $PSReadLineFunctions | Select-Object -Unique
                )

                $PSReadLineFunctionMetadataAvailable = (
                    $PSReadLineFunctions.Count -gt 0
                )
            }
        }
        catch {
            Write-ProfileCompletionDiagnostic `
                -Status 'Info' `
                -Message 'PSReadLine key-handler function metadata could not be inspected. Runtime validation will be used.'
        }

        foreach ($Binding in $PSReadLineCompletionBindings) {
            # ----------------------------------------------------
            # Inspect Existing Bindings
            # ----------------------------------------------------

            $ExistingBindings = @()

            try {
                $ExistingBindings = @(
                    & $PSReadLineGetKeyHandlerCommand `
                        -Chord $Binding.Chord `
                        -ErrorAction Stop
                )
            }
            catch {
                $BindingsSkipped++

                Write-ProfileCompletionDiagnostic `
                    -Status 'Skipped' `
                    -Message (
                        "Unable to inspect the '{0}' binding. It was left unchanged: {1}" -f
                        $Binding.Chord,
                        $_.Exception.Message
                    )

                continue
            }

            if ($ExistingBindings.Count -gt 0) {
                # Get-PSReadLineKeyHandler can return multiple
                # entries for a chord, including mode-specific
                # bindings. Inspect every returned entry.

                $ConflictingBindings = @(
                    $ExistingBindings |
                        Where-Object {
                            $_.Function -ne $Binding.Function
                        }
                )

                if ($ConflictingBindings.Count -eq 0) {
                    $BindingsAlreadyConfigured++

                    Write-ProfileCompletionDiagnostic `
                        -Status 'Info' `
                        -Message (
                            "The '{0}' chord is already bound to '{1}'." -f
                            $Binding.Chord,
                            $Binding.Function
                        )

                    continue
                }

                $ExistingFunctions = @(
                    foreach ($ExistingBinding in $ConflictingBindings) {
                        if ($ExistingBinding.Function) {
                            $ExistingBinding.Function
                        }
                        elseif ($ExistingBinding.ScriptBlock) {
                            'a custom script block'
                        }
                        else {
                            'an existing handler'
                        }
                    }
                ) | Select-Object -Unique

                $ExistingFunctionDescription = $ExistingFunctions -join ', '

                $BindingsSkipped++

                Write-ProfileCompletionDiagnostic `
                    -Status 'Skipped' `
                    -Message (
                        "The '{0}' chord already has {1}. The existing binding was preserved." -f
                        $Binding.Chord,
                        $ExistingFunctionDescription
                    )

                continue
            }

            # ----------------------------------------------------
            # Check Function Availability
            # ----------------------------------------------------

            if (
                $PSReadLineFunctionMetadataAvailable -and
                $Binding.Function -notin $PSReadLineFunctions
            ) {
                $BindingsSkipped++

                Write-ProfileCompletionDiagnostic `
                    -Status 'Skipped' `
                    -Message (
                        "PSReadLine does not expose the '{0}' function. The '{1}' binding was skipped." -f
                        $Binding.Function,
                        $Binding.Chord
                    )

                continue
            }

            # ----------------------------------------------------
            # Register Binding
            # ----------------------------------------------------

            try {
                & $PSReadLineKeyHandlerCommand `
                    -Chord $Binding.Chord `
                    -Function $Binding.Function `
                    -ErrorAction Stop

                $BindingsApplied++

                Write-ProfileCompletionDiagnostic `
                    -Status 'Loaded' `
                    -Message (
                        "Bound '{0}' to '{1}'." -f
                        $Binding.Chord,
                        $Binding.Function
                    )
            }
            catch {
                $BindingsFailed++

                Write-ProfileCompletionDiagnostic `
                    -Status 'Warning' `
                    -Message (
                        "Unable to configure the '{0}' completion binding: {1}" -f
                        $Binding.Chord,
                        $_.Exception.Message
                    )
            }
        }
    }

    # ============================================================
    # Configuration Summary
    # ============================================================

    $TooltipsStatus = if ($TooltipsApplied) {
        'enabled'
    }
    elseif ($TooltipsFailed) {
        'failed'
    }
    elseif ($TooltipsSkipped) {
        'skipped'
    }
    else {
        'not configured'
    }

    $Summary = (
        'Completion configuration finished. ' +
        "Tooltips: $TooltipsStatus. " +
        "Bindings: $BindingsApplied applied, " +
        "$BindingsAlreadyConfigured already configured, " +
        "$BindingsSkipped skipped, " +
        "$BindingsFailed failed."
    )

    if ($TooltipsFailed -or $BindingsFailed -gt 0) {
        Write-ProfileCompletionDiagnostic `
            -Status 'Warning' `
            -Message $Summary
    }
    elseif (
        $TooltipsApplied -or
        $BindingsAlreadyConfigured -gt 0 -or
        $BindingsApplied -gt 0
    ) {
        Write-ProfileCompletionDiagnostic `
            -Status 'Loaded' `
            -Message $Summary
    }
    else {
        Write-ProfileCompletionDiagnostic `
            -Status 'Skipped' `
            -Message $Summary
    }
}
