#Requires -Version 7.0

<#
.SYNOPSIS
    Registers convenient aliases for frequently used commands.

.DESCRIPTION
    Provides a small collection of portable and platform-aware aliases.

    Existing commands and user-defined aliases are preserved. An alias
    is registered only when its name is available or when an existing
    global alias is owned by this module.

    Application targets must resolve to installed applications.
    Command targets must resolve to available PowerShell commands.

    Aliases are registered in the global scope for interactive use.

    This module does not install applications, modify persistent
    settings, or overwrite user-defined commands.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Module:  03-aliases.ps1

    Ownership marker: pwsh-config:03-aliases

    Load this module after 00-core.ps1 when core diagnostics are available.

    Re-sourcing updates aliases owned by this module and preserves
    unrelated commands.

    The which alias resolves commands through Get-Command. It returns
    PowerShell command metadata and does not reproduce the exact behavior
    of the Unix which utility.

    Platform-specific aliases are registered only when their targets
    are available.

.PUBLIC ALIASES
    e       -> nvim
    which   -> Get-Command
    grep    -> Select-String
    ff      -> Get-ChildItem
    df      -> Get-Volume (when available)
    np      -> notepad.exe (Windows, when available)
#>

# ---------------------------------------------------------------------------
# Private execution scope
# ---------------------------------------------------------------------------

& {

    # -----------------------------------------------------------------------
    # Module identity
    # -----------------------------------------------------------------------

    $OwnershipMarker = 'pwsh-config:03-aliases'

    # -----------------------------------------------------------------------
    # Diagnostics
    # -----------------------------------------------------------------------

    function Write-ProfileAliasDiagnostic {
        <#
        .SYNOPSIS
            Writes alias registration diagnostics.

        .DESCRIPTION
            Uses the shared core diagnostic function when available.
            Falls back to standard PowerShell diagnostic streams when
            the core function is unavailable.
        #>

        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
            [string]$Status,

            [Parameter(Mandatory)]
            [ValidateNotNullOrEmpty()]
            [string]$Message
        )

        $DiagnosticCommand = Get-Command `
            -Name 'Write-PwshConfigDiagnostic' `
            -CommandType Function `
            -ErrorAction SilentlyContinue

        if ($null -ne $DiagnosticCommand) {
            try {
                $null = Write-PwshConfigDiagnostic `
                    -Module '03-aliases' `
                    -Status $Status `
                    -Message $Message

                return
            }
            catch {
                Write-Verbose (
                    'The core diagnostic function could not record an ' +
                    "alias diagnostic: $($_.Exception.Message)"
                )
            }
        }

        switch ($Status) {
            'Error' {
                Write-Error -Message $Message -ErrorAction Continue
            }

            'Warning' {
                Write-Warning -Message $Message -WarningAction Continue
            }

            default {
                Write-Verbose -Message $Message
            }
        }
    }

    # -----------------------------------------------------------------------
    # Alias definitions
    # -----------------------------------------------------------------------

    $ProfileAliases = @(
        [PSCustomObject]@{
            Name        = 'e'
            Value       = 'nvim'
            Description = 'Open Neovim'
            TargetType  = 'Application'
        }

        [PSCustomObject]@{
            Name        = 'which'
            Value       = 'Get-Command'
            Description = 'Resolve a PowerShell command'
            TargetType  = 'Command'
        }

        [PSCustomObject]@{
            Name        = 'grep'
            Value       = 'Select-String'
            Description = 'Search text using Select-String'
            TargetType  = 'Command'
        }

        [PSCustomObject]@{
            Name        = 'ff'
            Value       = 'Get-ChildItem'
            Description = 'List files and directories'
            TargetType  = 'Command'
        }

        [PSCustomObject]@{
            Name        = 'df'
            Value       = 'Get-Volume'
            Description = 'Display available volume information'
            TargetType  = 'Command'
        }
    )

    # Add Windows-specific aliases only on Windows.
    if ($IsWindows) {
        $ProfileAliases += [PSCustomObject]@{
            Name        = 'np'
            Value       = 'notepad.exe'
            Description = 'Open Notepad'
            TargetType  = 'Application'
        }
    }

    # -----------------------------------------------------------------------
    # Registration tracking
    # -----------------------------------------------------------------------

    $RegisteredAliases = [System.Collections.Generic.List[string]]::new()
    $SkippedAliases = [System.Collections.Generic.List[string]]::new()
    $FailedAliases = [System.Collections.Generic.List[string]]::new()

    # -----------------------------------------------------------------------
    # Alias registration
    # -----------------------------------------------------------------------

    foreach ($ProfileAlias in $ProfileAliases) {

        # -------------------------------------------------------------------
        # Validate the alias definition
        # -------------------------------------------------------------------

        if (
            [string]::IsNullOrWhiteSpace($ProfileAlias.Name) -or
            [string]::IsNullOrWhiteSpace($ProfileAlias.Value)
        ) {
            $FailedAliases.Add([string]$ProfileAlias.Name)

            Write-ProfileAliasDiagnostic `
                -Status Warning `
                -Message 'An alias definition contains an empty name or target.'

            continue
        }

        if (
            $ProfileAlias.TargetType -notin @(
                'Application',
                'Command'
            )
        ) {
            $Message = (
                "Invalid TargetType '{0}' for alias '{1}'. " +
                "Expected 'Application' or 'Command'." -f
                $ProfileAlias.TargetType,
                $ProfileAlias.Name
            )

            $FailedAliases.Add($ProfileAlias.Name)

            Write-ProfileAliasDiagnostic `
                -Status Warning `
                -Message $Message

            continue
        }

        # -------------------------------------------------------------------
        # Identify aliases owned by this module
        # -------------------------------------------------------------------

        $ExistingGlobalAlias = Get-Alias `
            -Name $ProfileAlias.Name `
            -Scope Global `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        $IsOwnedAlias = (
            $null -ne $ExistingGlobalAlias -and
            -not [string]::IsNullOrWhiteSpace(
                $ExistingGlobalAlias.Description
            ) -and
            $ExistingGlobalAlias.Description.StartsWith(
                "$OwnershipMarker |",
                [System.StringComparison]::OrdinalIgnoreCase
            )
        )

        # -------------------------------------------------------------------
        # Preserve existing commands
        # -------------------------------------------------------------------

        if (-not $IsOwnedAlias) {
            $ExistingCommand = Get-Command `
                -Name $ProfileAlias.Name `
                -ErrorAction SilentlyContinue |
                Select-Object -First 1

            if ($null -ne $ExistingCommand) {
                $SkippedAliases.Add($ProfileAlias.Name)

                Write-ProfileAliasDiagnostic `
                    -Status Skipped `
                    -Message (
                        "Alias '{0}' was not registered because its name " +
                        'is already occupied by a {1}.' -f
                        $ProfileAlias.Name,
                        $ExistingCommand.CommandType
                    )

                continue
            }
        }

        # -------------------------------------------------------------------
        # Resolve and verify the target
        # -------------------------------------------------------------------

        $TargetCommand = $null

        if ($ProfileAlias.TargetType -eq 'Application') {
            $TargetCommand = Get-Command `
                -Name $ProfileAlias.Value `
                -CommandType Application `
                -ErrorAction SilentlyContinue |
                Select-Object -First 1
        }
        else {
            $TargetCommand = Get-Command `
                -Name $ProfileAlias.Value `
                -CommandType Cmdlet, Function `
                -ErrorAction SilentlyContinue |
                Select-Object -First 1
        }

        if ($null -eq $TargetCommand) {
            $SkippedAliases.Add($ProfileAlias.Name)

            Write-ProfileAliasDiagnostic `
                -Status Skipped `
                -Message (
                    "Alias '{0}' was not registered because target '{1}' " +
                    'is unavailable.' -f
                    $ProfileAlias.Name,
                    $ProfileAlias.Value
                )

            continue
        }

        # -------------------------------------------------------------------
        # Register the alias
        # -------------------------------------------------------------------

        $AliasDescription = '{0} | {1}' -f
            $OwnershipMarker,
            $ProfileAlias.Description

        try {
            Set-Alias `
                -Name $ProfileAlias.Name `
                -Value $TargetCommand.Name `
                -Description $AliasDescription `
                -Scope Global `
                -ErrorAction Stop

            $RegisteredAliases.Add($ProfileAlias.Name)

            Write-Verbose (
                "Registered alias '{0}' -> '{1}'." -f
                $ProfileAlias.Name,
                $TargetCommand.Name
            )
        }
        catch {
            $FailedAliases.Add($ProfileAlias.Name)

            Write-ProfileAliasDiagnostic `
                -Status Warning `
                -Message (
                    "Unable to register alias '{0}': {1}" -f
                    $ProfileAlias.Name,
                    $_.Exception.Message
                )
        }
    }

    # -----------------------------------------------------------------------
    # Registration summary
    # -----------------------------------------------------------------------

    $RegisteredCount = $RegisteredAliases.Count
    $SkippedCount = $SkippedAliases.Count
    $FailedCount = $FailedAliases.Count

    if ($FailedCount -gt 0) {
        $SummaryStatus = 'Warning'
    }
    elseif ($RegisteredCount -gt 0) {
        $SummaryStatus = 'Loaded'
    }
    else {
        $SummaryStatus = 'Skipped'
    }

    $SummaryMessage = (
        'Alias registration completed: {0} registered, ' +
        '{1} skipped, {2} failed.' -f
        $RegisteredCount,
        $SkippedCount,
        $FailedCount
    )

    Write-ProfileAliasDiagnostic `
        -Status $SummaryStatus `
        -Message $SummaryMessage

    # -----------------------------------------------------------------------
    # Verbose registration details
    # -----------------------------------------------------------------------

    if ($RegisteredCount -gt 0) {
        Write-Verbose (
            'Registered aliases: {0}' -f
            ($RegisteredAliases -join ', ')
        )
    }

    if ($SkippedCount -gt 0) {
        Write-Verbose (
            'Skipped aliases: {0}' -f
            ($SkippedAliases -join ', ')
        )
    }

    if ($FailedCount -gt 0) {
        Write-Verbose (
            'Failed aliases: {0}' -f
            ($FailedAliases -join ', ')
        )
    }
}
