#Requires -Version 7.0

<#
.SYNOPSIS
    Provides optional Git pager integration with Delta.

.DESCRIPTION
    Integrates Delta with Git through process-scoped environment
    configuration.

    Delta and Git are optional external dependencies. This module:
      - Registers its commands even when Delta or Git is unavailable.
      - Checks dependencies when commands are invoked.
      - Preserves existing user commands, aliases, and cmdlets.
      - Supports Windows, Linux, and macOS.
      - Does not install or update external tools.
      - Does not modify persistent Git configuration.
      - Does not modify persistent environment variables.
      - Never overrides an existing non-Delta GIT_PAGER without -Force.
      - Provides explicit commands to enable and disable Delta.
      - Preserves its session state when the profile is re-sourced.

    Commands:
      Enable-DeltaGitPager    Enables Delta as the Git pager.
      Disable-DeltaGitPager   Restores the previous GIT_PAGER value.
      Get-DeltaStatus         Reports dependency and integration status.

.NOTES
    Load order: module 14 of the shared profile runtime.

    This file must be dot-sourced from the top-level profile. Sourcing it
    inside a function or child scope can discard its functions and state
    when that scope ends.

    Scope:
      Only the process-scoped GIT_PAGER environment variable is modified.
      User-scoped and machine-scoped environment values are never changed.

    State:
      Enable records the process-scoped GIT_PAGER value before changing it.
      Disable restores that value only when GIT_PAGER still contains the
      value configured by this module.

      If another tool changes GIT_PAGER after Enable, Disable preserves the
      newer value and clears the saved restore state.

    Git pager precedence:
      A pager.<command> setting can override the general pager setting.
      GIT_PAGER takes precedence over core.pager.
      Git configuration is never modified by this module.

    Delta appearance and behavior are controlled by Delta's own
    configuration. This module does not modify that configuration.

    Runtime messages use Write-Verbose and Write-Warning. The shared
    diagnostics helper is used only during module loading.

    Native executables are ignored when checking whether a PowerShell
    command name is free. User customizations loaded after this module
    can override these functions by redefining them.
#>

# ---------------------------------------------------------------------------
# Diagnostics integration
#
# Use the shared diagnostics function when available.
# Do not create global diagnostic functions or temporary shims.
# ---------------------------------------------------------------------------

$PwshConfigDeltaDiagnosticCommand = Get-Command `
    -Name 'Write-PwshConfigDiagnostic' `
    -CommandType Function `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1
# ---------------------------------------------------------------------------
# Diagnostics integration
#
# Use the shared diagnostics function when available.
# Create a temporary fallback only when the command name is completely free.
# Remove the fallback only when this module created it.
# ---------------------------------------------------------------------------

$PwshConfigDeltaDiagnosticCommand = Get-Command `
    -Name 'Write-PwshConfigDiagnostic' `
    -ErrorAction SilentlyContinue

if ($null -eq $PwshConfigDeltaDiagnosticCommand) {
    function Write-PwshConfigDiagnostic {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [string]$Module,

            [Parameter(Mandatory)]
            [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
            [string]$Status,

            [Parameter()]
            [string]$Message
        )

        $Prefix = "pwsh-config [$Module] $Status"

        if ([string]::IsNullOrWhiteSpace($Message)) {
            Write-Verbose $Prefix
        }
        else {
            Write-Verbose "$Prefix : $Message"
        }
    }

    $PwshConfigDeltaDiagnosticShimCreated = $true
}

# ---------------------------------------------------------------------------
# Session state
#
# This state intentionally survives profile re-sourcing.
#
# Enabled:
#   Whether this module currently owns an active Delta configuration.
#
# PreviousGitPager:
#   The value captured before this module enabled Delta.
#
# PreviousGitPagerExists:
#   Whether a previous non-empty process value existed.
#
# ConfiguredGitPager:
#   The value configured by this module.
#
# State is kept in the script scope because this file is dot-sourced from
# the top-level profile.
# ---------------------------------------------------------------------------

$PwshConfigDeltaStateVariable = Get-Variable `
    -Name 'PwshConfigDeltaState' `
    -Scope Script `
    -ErrorAction SilentlyContinue

if ($null -eq $PwshConfigDeltaStateVariable) {
    $script:PwshConfigDeltaState = [pscustomobject]@{
        Enabled                = $false
        PreviousGitPager       = $null
        PreviousGitPagerExists = $false
        ConfiguredGitPager     = $null
    }
}
else {
    $ExistingState = $PwshConfigDeltaStateVariable.Value

    $RequiredStateProperties = @(
        'Enabled',
        'PreviousGitPager',
        'PreviousGitPagerExists',
        'ConfiguredGitPager'
    )

    $StateIsValid = $null -ne $ExistingState

    if ($StateIsValid) {
        foreach ($PropertyName in $RequiredStateProperties) {
            if ($null -eq $ExistingState.PSObject.Properties[$PropertyName]) {
                $StateIsValid = $false
                break
            }
        }
    }

    if (-not $StateIsValid) {
        Write-Warning (
            'The existing Delta integration state is invalid. ' +
            'A new state object will be created.'
        )

        $script:PwshConfigDeltaState = [pscustomobject]@{
            Enabled                = $false
            PreviousGitPager       = $null
            PreviousGitPagerExists = $false
            ConfiguredGitPager     = $null
        }
    }
}

# ---------------------------------------------------------------------------
# Command registration
#
# Preserve existing aliases, functions, cmdlets, scripts, and filters.
# Replace only functions carrying this module's ownership marker.
#
# The marker is captured in a closure so cleanup cannot invalidate the
# registration check.
# ---------------------------------------------------------------------------

$PwshConfigDeltaCanRegister = {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $ExistingCommands = @(
        Get-Command `
            -Name $Name `
            -All `
            -ErrorAction SilentlyContinue |
            Where-Object {
                $_.CommandType.ToString() -in @(
                    'Alias',
                    'Function',
                    'Cmdlet',
                    'ExternalScript',
                    'Filter',
                    'Configuration'
                )
            }
    )

    if ($ExistingCommands.Count -eq 0) {
        return $true
    }

    foreach ($ExistingCommand in $ExistingCommands) {
        if ($ExistingCommand.CommandType.ToString() -ne 'Function') {
            return $false
        }

        $Definition = $ExistingCommand.ScriptBlock.ToString()

        if (-not $Definition.Contains('pwsh-config:14-delta')) {
            return $false
        }
    }

    return $true
}.GetNewClosure()

$PwshConfigDeltaSkippedCommands = [System.Collections.Generic.List[string]]::new()

# ---------------------------------------------------------------------------
# Enable-DeltaGitPager
# ---------------------------------------------------------------------------

if (& $PwshConfigDeltaCanRegister -Name 'Enable-DeltaGitPager') {
    function Enable-DeltaGitPager {
        <#
        .SYNOPSIS
            Enables Delta as the Git pager for the current session.

        .DESCRIPTION
            Sets the process-scoped GIT_PAGER environment variable to delta.

            The previous value is saved so Disable-DeltaGitPager can restore
            it later.

            Existing non-Delta values are preserved unless -Force is used.

            If GIT_PAGER is already delta but was not configured by this
            module, the command leaves it unchanged and does not claim
            ownership of that setting.

        .PARAMETER Force
            Replaces an existing non-Delta GIT_PAGER value.

            If the module previously enabled Delta but the environment value
            has since changed, -Force treats the current value as the new
            restore value.

        .EXAMPLE
            Enable-DeltaGitPager

        .EXAMPLE
            Enable-DeltaGitPager -Force

        .EXAMPLE
            Enable-DeltaGitPager -WhatIf
        #>

        # pwsh-config:14-delta

        [CmdletBinding(SupportsShouldProcess)]
        param(
            [Parameter()]
            [switch]$Force
        )

        # Resolve both dependencies at invocation time.

        $DeltaCommand = Get-Command `
            -Name 'delta' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $DeltaCommand) {
            throw 'Delta was not found. Install delta and ensure it is available in PATH.'
        }

        $GitCommand = Get-Command `
            -Name 'git' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $GitCommand) {
            throw 'Git was not found. Install Git and ensure it is available in PATH.'
        }

        $ExistingGitPager = [Environment]::GetEnvironmentVariable(
            'GIT_PAGER',
            [EnvironmentVariableTarget]::Process
        )

        $PagerExists = -not [string]::IsNullOrEmpty($ExistingGitPager)

        # Already enabled by this module and unchanged.
        if (
            $script:PwshConfigDeltaState.Enabled -and
            $ExistingGitPager -eq $script:PwshConfigDeltaState.ConfiguredGitPager
        ) {
            Write-Verbose 'Delta is already enabled by this profile for the current session.'
            return
        }

        # Do not claim ownership of a value configured elsewhere.
        if (
            -not $script:PwshConfigDeltaState.Enabled -and
            $PagerExists -and
            $ExistingGitPager -eq 'delta'
        ) {
            Write-Verbose 'GIT_PAGER is already set to delta outside this profile. Nothing to change.'
            return
        }

        # Preserve an existing non-Delta value unless explicitly overridden.
        if ($PagerExists -and -not $Force) {
            Write-Warning (
                "GIT_PAGER is already configured as '$ExistingGitPager'. " +
                'Use -Force to replace it for this session.'
            )

            return
        }

        if (-not $PSCmdlet.ShouldProcess(
            'Process-scoped GIT_PAGER',
            'Enable Delta as the Git pager'
        )) {
            return
        }

        # Save the current value as the restore point.
        # This also updates the restore point when -Force is used after
        # another tool has changed GIT_PAGER.

        $script:PwshConfigDeltaState.PreviousGitPager = $ExistingGitPager
        $script:PwshConfigDeltaState.PreviousGitPagerExists = $PagerExists
        $script:PwshConfigDeltaState.ConfiguredGitPager = 'delta'

        [Environment]::SetEnvironmentVariable(
            'GIT_PAGER',
            'delta',
            [EnvironmentVariableTarget]::Process
        )

        $script:PwshConfigDeltaState.Enabled = $true

        Write-Verbose 'Delta enabled as the Git pager for this session.'
    }
}
else {
    $PwshConfigDeltaSkippedCommands.Add('Enable-DeltaGitPager')
}

# ---------------------------------------------------------------------------
# Disable-DeltaGitPager
# ---------------------------------------------------------------------------

if (& $PwshConfigDeltaCanRegister -Name 'Disable-DeltaGitPager') {
    function Disable-DeltaGitPager {
        <#
        .SYNOPSIS
            Restores the previous Git pager setting.

        .DESCRIPTION
            Restores the process-scoped GIT_PAGER value saved by
            Enable-DeltaGitPager.

            If GIT_PAGER has changed since Delta was enabled, the current
            value is preserved and the saved restore state is cleared.

            This command does not require Git or Delta to remain installed.

        .EXAMPLE
            Disable-DeltaGitPager

        .EXAMPLE
            Disable-DeltaGitPager -WhatIf
        #>

        # pwsh-config:14-delta

        [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
        param()

        if (-not $script:PwshConfigDeltaState.Enabled) {
            Write-Verbose 'Delta is not enabled by this profile.'
            return
        }

        $CurrentGitPager = [Environment]::GetEnvironmentVariable(
            'GIT_PAGER',
            [EnvironmentVariableTarget]::Process
        )

        # Another tool changed the value after this module enabled Delta.
        # Do not overwrite that newer value.

        if (
            $CurrentGitPager -ne
            $script:PwshConfigDeltaState.ConfiguredGitPager
        ) {
            if (-not $PSCmdlet.ShouldProcess(
                'Delta integration state',
                'Clear the saved restore state without changing GIT_PAGER'
            )) {
                return
            }

            Write-Warning (
                'GIT_PAGER changed after Delta was enabled. ' +
                'The current value will be preserved.'
            )

            $script:PwshConfigDeltaState.Enabled = $false
            $script:PwshConfigDeltaState.PreviousGitPager = $null
            $script:PwshConfigDeltaState.PreviousGitPagerExists = $false
            $script:PwshConfigDeltaState.ConfiguredGitPager = $null

            return
        }

        if (-not $PSCmdlet.ShouldProcess(
            'Process-scoped GIT_PAGER',
            'Restore the previous Git pager setting'
        )) {
            return
        }

        $RestoreValue = if (
            $script:PwshConfigDeltaState.PreviousGitPagerExists
        ) {
            $script:PwshConfigDeltaState.PreviousGitPager
        }
        else {
            $null
        }

        [Environment]::SetEnvironmentVariable(
            'GIT_PAGER',
            $RestoreValue,
            [EnvironmentVariableTarget]::Process
        )

        $script:PwshConfigDeltaState.Enabled = $false
        $script:PwshConfigDeltaState.PreviousGitPager = $null
        $script:PwshConfigDeltaState.PreviousGitPagerExists = $false
        $script:PwshConfigDeltaState.ConfiguredGitPager = $null

        Write-Verbose 'Previous Git pager restored.'
    }
}
else {
    $PwshConfigDeltaSkippedCommands.Add('Disable-DeltaGitPager')
}

# ---------------------------------------------------------------------------
# Get-DeltaStatus
# ---------------------------------------------------------------------------

if (& $PwshConfigDeltaCanRegister -Name 'Get-DeltaStatus') {
    function Get-DeltaStatus {
        <#
        .SYNOPSIS
            Reports Delta availability and Git pager integration state.

        .DESCRIPTION
            Returns a structured object containing dependency availability,
            executable paths, the current GIT_PAGER value, and ownership state.

            The result can be piped to Format-List, Format-Table, or
            ConvertTo-Json.

        .OUTPUTS
            PSCustomObject with:
                GitAvailable
                GitPath
                DeltaAvailable
                DeltaPath
                Integration
                GitPager

        .EXAMPLE
            Get-DeltaStatus

        .EXAMPLE
            Get-DeltaStatus | Format-List

        .EXAMPLE
            Get-DeltaStatus | ConvertTo-Json -Depth 3
        #>

        # pwsh-config:14-delta

        [CmdletBinding()]
        [OutputType([PSCustomObject])]
        param()

        $DeltaCommand = Get-Command `
            -Name 'delta' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        $GitCommand = Get-Command `
            -Name 'git' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        $DeltaPath = if ($null -ne $DeltaCommand) {
            if (-not [string]::IsNullOrWhiteSpace($DeltaCommand.Source)) {
                $DeltaCommand.Source
            }
            else {
                $DeltaCommand.Definition
            }
        }
        else {
            $null
        }

        $GitPath = if ($null -ne $GitCommand) {
            if (-not [string]::IsNullOrWhiteSpace($GitCommand.Source)) {
                $GitCommand.Source
            }
            else {
                $GitCommand.Definition
            }
        }
        else {
            $null
        }

        $CurrentGitPager = [Environment]::GetEnvironmentVariable(
            'GIT_PAGER',
            [EnvironmentVariableTarget]::Process
        )

        $Integration = if (
            $script:PwshConfigDeltaState.Enabled -and
            $CurrentGitPager -eq $script:PwshConfigDeltaState.ConfiguredGitPager
        ) {
            'Enabled by profile'
        }
        elseif ($script:PwshConfigDeltaState.Enabled) {
            'Changed after enable'
        }
        elseif ($CurrentGitPager -eq 'delta') {
            'Delta configured externally'
        }
        else {
            'Not enabled by profile'
        }

        [PSCustomObject]@{
            GitAvailable   = [bool]$GitPath
            GitPath        = $GitPath
            DeltaAvailable = [bool]$DeltaPath
            DeltaPath      = $DeltaPath
            Integration    = $Integration
            GitPager       = if ([string]::IsNullOrEmpty($CurrentGitPager)) {
                $null
            }
            else {
                $CurrentGitPager
            }
        }
    }
}
else {
    $PwshConfigDeltaSkippedCommands.Add('Get-DeltaStatus')
}

# ---------------------------------------------------------------------------
# Load-time diagnostics
# ---------------------------------------------------------------------------

if ($PwshConfigDeltaSkippedCommands.Count -gt 0) {
    Write-PwshConfigDiagnostic `
        -Module '14-delta' `
        -Status 'Skipped' `
        -Message (
            'Existing commands were preserved: ' +
            ($PwshConfigDeltaSkippedCommands -join ', ')
        )
}

Write-PwshConfigDiagnostic `
    -Module '14-delta' `
    -Status 'Loaded' `
    -Message 'Delta Git pager integration registered.'

# ---------------------------------------------------------------------------
# Cleanup
#
# Keep PwshConfigDeltaState because it is runtime state.
# Remove only temporary registration and diagnostic variables.
# ---------------------------------------------------------------------------

Remove-Variable -Name @(
    'PwshConfigDeltaMarker',
    'PwshConfigDeltaModule',
    'PwshConfigDeltaDiagnosticCommand',
    'PwshConfigDeltaCanRegister',
    'PwshConfigDeltaSkippedCommands',
    'PwshConfigDeltaStateVariable',
    'ExistingState',
    'RequiredStateProperties',
    'StateIsValid'
) -ErrorAction SilentlyContinue

if ($PwshConfigDeltaDiagnosticShimCreated) {
    Remove-Item `
        -Path 'Function:\Write-PwshConfigDiagnostic' `

#Requires -Version 7.0

<#
.SYNOPSIS
    Provides optional Git pager integration with Delta.

.DESCRIPTION
    Integrates Delta with Git through process-scoped environment
    configuration.

    Delta and Git are optional external dependencies. This module:
      - Registers its commands even when Delta or Git is unavailable.
      - Checks dependencies when commands are invoked.
      - Preserves existing user commands, aliases, and cmdlets.
      - Supports Windows, Linux, and macOS.
      - Does not install or update external tools.
      - Does not modify persistent Git configuration.
      - Does not modify persistent environment variables.
      - Never overrides an existing non-Delta GIT_PAGER without -Force.
      - Provides explicit commands to enable and disable Delta.
      - Preserves its session state when the profile is re-sourced.

    Commands:
      Enable-DeltaGitPager    Enables Delta as the Git pager.
      Disable-DeltaGitPager   Restores the previous GIT_PAGER value.
      Get-DeltaStatus         Reports dependency and integration status.

.NOTES
    Load order: module 14 of the shared profile runtime.

    This file must be dot-sourced from the top-level profile. Sourcing it
    inside a function or child scope can discard its functions and state
    when that scope ends.

    Scope:
      Only the process-scoped GIT_PAGER environment variable is modified.
      User-scoped and machine-scoped environment values are never changed.

    State:
      Enable records the process-scoped GIT_PAGER value before changing it.
      Disable restores that value only when GIT_PAGER still contains the
      value configured by this module.

      If another tool changes GIT_PAGER after Enable, Disable preserves the
      newer value and clears the saved restore state.

    Git pager precedence:
      A pager.<command> setting can override the general pager setting.
      GIT_PAGER takes precedence over core.pager.
      Git configuration is never modified by this module.

    Delta appearance and behavior are controlled by Delta's own
    configuration. This module does not modify that configuration.

    Runtime messages use Write-Verbose and Write-Warning. The shared
    diagnostics helper is used only during module loading.

    Native executables are ignored when checking whether a PowerShell
    command name is free. User customizations loaded after this module
    can override these functions by redefining them.
#>

# ---------------------------------------------------------------------------
# Diagnostics integration
#
# Use the shared diagnostics function when available.
# Do not create global diagnostic functions or temporary shims.
# ---------------------------------------------------------------------------

$PwshConfigDeltaDiagnosticCommand = Get-Command `
    -Name 'Write-PwshConfigDiagnostic' `
    -CommandType Function `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

# ---------------------------------------------------------------------------
# Session state
#
# This state intentionally survives profile re-sourcing.
#
# Enabled:
#   Whether this module currently owns an active Delta configuration.
#
# PreviousGitPager:
#   The value captured before this module enabled Delta.
#
# PreviousGitPagerExists:
#   Whether a previous non-empty process value existed.
#
# ConfiguredGitPager:
#   The value configured by this module.
#
# State is kept in the script scope because this file is dot-sourced from
# the top-level profile.
# ---------------------------------------------------------------------------

$PwshConfigDeltaStateVariable = Get-Variable `
    -Name 'PwshConfigDeltaState' `
    -Scope Script `
    -ErrorAction SilentlyContinue

if ($null -eq $PwshConfigDeltaStateVariable) {
    $script:PwshConfigDeltaState = [pscustomobject]@{
        Enabled                = $false
        PreviousGitPager       = $null
        PreviousGitPagerExists = $false
        ConfiguredGitPager     = $null
    }
}
else {
    $ExistingState = $PwshConfigDeltaStateVariable.Value

    $RequiredStateProperties = @(
        'Enabled',
        'PreviousGitPager',
        'PreviousGitPagerExists',
        'ConfiguredGitPager'
    )

    $StateIsValid = $null -ne $ExistingState

    if ($StateIsValid) {
        foreach ($PropertyName in $RequiredStateProperties) {
            if ($null -eq $ExistingState.PSObject.Properties[$PropertyName]) {
                $StateIsValid = $false
                break
            }
        }
    }

    if (-not $StateIsValid) {
        Write-Warning (
            'The existing Delta integration state is invalid. ' +
            'A new state object will be created.'
        )

        $script:PwshConfigDeltaState = [pscustomobject]@{
            Enabled                = $false
            PreviousGitPager       = $null
            PreviousGitPagerExists = $false
            ConfiguredGitPager     = $null
        }
    }
}

# ---------------------------------------------------------------------------
# Command registration
#
# Preserve existing aliases, functions, cmdlets, scripts, and filters.
# Replace only functions carrying this module's ownership marker.
#
# The marker is captured in a closure so cleanup cannot invalidate the
# registration check.
# ---------------------------------------------------------------------------

$PwshConfigDeltaCanRegister = {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $ExistingCommands = @(
        Get-Command `
            -Name $Name `
            -All `
            -ErrorAction SilentlyContinue |
            Where-Object {
                $_.CommandType.ToString() -in @(
                    'Alias',
                    'Function',
                    'Cmdlet',
                    'ExternalScript',
                    'Filter',
                    'Configuration'
                )
            }
    )

    if ($ExistingCommands.Count -eq 0) {
        return $true
    }

    foreach ($ExistingCommand in $ExistingCommands) {
        if ($ExistingCommand.CommandType.ToString() -ne 'Function') {
            return $false
        }

        $Definition = $ExistingCommand.ScriptBlock.ToString()

        if (-not $Definition.Contains('pwsh-config:14-delta')) {
            return $false
        }
    }

    return $true
}.GetNewClosure()

$PwshConfigDeltaSkippedCommands = [System.Collections.Generic.List[string]]::new()

# ---------------------------------------------------------------------------
# Enable-DeltaGitPager
# ---------------------------------------------------------------------------

if (& $PwshConfigDeltaCanRegister -Name 'Enable-DeltaGitPager') {
    function Enable-DeltaGitPager {
        <#
        .SYNOPSIS
            Enables Delta as the Git pager for the current session.

        .DESCRIPTION
            Sets the process-scoped GIT_PAGER environment variable to delta.

            The previous value is saved so Disable-DeltaGitPager can restore
            it later.

            Existing non-Delta values are preserved unless -Force is used.

            If GIT_PAGER is already delta but was not configured by this
            module, the command leaves it unchanged and does not claim
            ownership of that setting.

        .PARAMETER Force
            Replaces an existing non-Delta GIT_PAGER value.

            If the module previously enabled Delta but the environment value
            has since changed, -Force treats the current value as the new
            restore value.

        .EXAMPLE
            Enable-DeltaGitPager

        .EXAMPLE
            Enable-DeltaGitPager -Force

        .EXAMPLE
            Enable-DeltaGitPager -WhatIf
        #>

        # pwsh-config:14-delta

        [CmdletBinding(SupportsShouldProcess)]
        param(
            [Parameter()]
            [switch]$Force
        )

        $DeltaCommand = Get-Command `
            -Name 'delta' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $DeltaCommand) {
            throw 'Delta was not found. Install delta and ensure it is available in PATH.'
        }

        $GitCommand = Get-Command `
            -Name 'git' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $GitCommand) {
            throw 'Git was not found. Install Git and ensure it is available in PATH.'
        }

        $ExistingGitPager = [Environment]::GetEnvironmentVariable(
            'GIT_PAGER',
            [EnvironmentVariableTarget]::Process
        )

        $PagerExists = -not [string]::IsNullOrEmpty($ExistingGitPager)

        if (
            $script:PwshConfigDeltaState.Enabled -and
            $ExistingGitPager -eq $script:PwshConfigDeltaState.ConfiguredGitPager
        ) {
            Write-Verbose 'Delta is already enabled by this profile for the current session.'
            return
        }

        if (
            -not $script:PwshConfigDeltaState.Enabled -and
            $PagerExists -and
            $ExistingGitPager -eq 'delta'
        ) {
            Write-Verbose 'GIT_PAGER is already set to delta outside this profile. Nothing to change.'
            return
        }

        if ($PagerExists -and -not $Force) {
            Write-Warning (
                "GIT_PAGER is already configured as '$ExistingGitPager'. " +
                'Use -Force to replace it for this session.'
            )

            return
        }

        if (-not $PSCmdlet.ShouldProcess(
            'Process-scoped GIT_PAGER',
            'Enable Delta as the Git pager'
        )) {
            return
        }

        $script:PwshConfigDeltaState.PreviousGitPager = $ExistingGitPager
        $script:PwshConfigDeltaState.PreviousGitPagerExists = $PagerExists
        $script:PwshConfigDeltaState.ConfiguredGitPager = 'delta'

        [Environment]::SetEnvironmentVariable(
            'GIT_PAGER',
            'delta',
            [EnvironmentVariableTarget]::Process
        )

        $script:PwshConfigDeltaState.Enabled = $true

        Write-Verbose 'Delta enabled as the Git pager for this session.'
    }
}
else {
    $PwshConfigDeltaSkippedCommands.Add('Enable-DeltaGitPager')
}

# ---------------------------------------------------------------------------
# Disable-DeltaGitPager
# ---------------------------------------------------------------------------

if (& $PwshConfigDeltaCanRegister -Name 'Disable-DeltaGitPager') {
    function Disable-DeltaGitPager {
        <#
        .SYNOPSIS
            Restores the previous Git pager setting.

        .DESCRIPTION
            Restores the process-scoped GIT_PAGER value saved by
            Enable-DeltaGitPager.

            If GIT_PAGER has changed since Delta was enabled, the current
            value is preserved and the saved restore state is cleared.

            This command does not require Git or Delta to remain installed.

        .EXAMPLE
            Disable-DeltaGitPager

        .EXAMPLE
            Disable-DeltaGitPager -WhatIf
        #>

        # pwsh-config:14-delta

        [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
        param()

        if (-not $script:PwshConfigDeltaState.Enabled) {
            Write-Verbose 'Delta is not enabled by this profile.'
            return
        }

        $CurrentGitPager = [Environment]::GetEnvironmentVariable(
            'GIT_PAGER',
            [EnvironmentVariableTarget]::Process
        )

        if (
            $CurrentGitPager -ne
            $script:PwshConfigDeltaState.ConfiguredGitPager
        ) {
            if (-not $PSCmdlet.ShouldProcess(
                'Delta integration state',
                'Clear the saved restore state without changing GIT_PAGER'
            )) {
                return
            }

            Write-Warning (
                'GIT_PAGER changed after Delta was enabled. ' +
                'The current value will be preserved.'
            )

            $script:PwshConfigDeltaState.Enabled = $false
            $script:PwshConfigDeltaState.PreviousGitPager = $null
            $script:PwshConfigDeltaState.PreviousGitPagerExists = $false
            $script:PwshConfigDeltaState.ConfiguredGitPager = $null

            return
        }

        if (-not $PSCmdlet.ShouldProcess(
            'Process-scoped GIT_PAGER',
            'Restore the previous Git pager setting'
        )) {
            return
        }

        $RestoreValue = if (
            $script:PwshConfigDeltaState.PreviousGitPagerExists
        ) {
            $script:PwshConfigDeltaState.PreviousGitPager
        }
        else {
            $null
        }

        [Environment]::SetEnvironmentVariable(
            'GIT_PAGER',
            $RestoreValue,
            [EnvironmentVariableTarget]::Process
        )

        $script:PwshConfigDeltaState.Enabled = $false
        $script:PwshConfigDeltaState.PreviousGitPager = $null
        $script:PwshConfigDeltaState.PreviousGitPagerExists = $false
        $script:PwshConfigDeltaState.ConfiguredGitPager = $null

        Write-Verbose 'Previous Git pager restored.'
    }
}
else {
    $PwshConfigDeltaSkippedCommands.Add('Disable-DeltaGitPager')
}

# ---------------------------------------------------------------------------
# Get-DeltaStatus
# ---------------------------------------------------------------------------

if (& $PwshConfigDeltaCanRegister -Name 'Get-DeltaStatus') {
    function Get-DeltaStatus {
        <#
        .SYNOPSIS
            Reports Delta availability and Git pager integration state.

        .DESCRIPTION
            Returns a structured object containing dependency availability,
            executable paths, the current GIT_PAGER value, and ownership state.

            The result can be piped to Format-List, Format-Table, or
            ConvertTo-Json.

        .OUTPUTS
            PSCustomObject with:
                GitAvailable
                GitPath
                DeltaAvailable
                DeltaPath
                Integration
                GitPager

        .EXAMPLE
            Get-DeltaStatus

        .EXAMPLE
            Get-DeltaStatus | Format-List

        .EXAMPLE
            Get-DeltaStatus | ConvertTo-Json -Depth 3
        #>

        # pwsh-config:14-delta

        [CmdletBinding()]
        [OutputType([PSCustomObject])]
        param()

        $DeltaCommand = Get-Command `
            -Name 'delta' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        $GitCommand = Get-Command `
            -Name 'git' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        $DeltaPath = if ($null -ne $DeltaCommand) {
            if (-not [string]::IsNullOrWhiteSpace($DeltaCommand.Source)) {
                $DeltaCommand.Source
            }
            else {
                $DeltaCommand.Definition
            }
        }
        else {
            $null
        }

        $GitPath = if ($null -ne $GitCommand) {
            if (-not [string]::IsNullOrWhiteSpace($GitCommand.Source)) {
                $GitCommand.Source
            }
            else {
                $GitCommand.Definition
            }
        }
        else {
            $null
        }

        $CurrentGitPager = [Environment]::GetEnvironmentVariable(
            'GIT_PAGER',
            [EnvironmentVariableTarget]::Process
        )

        $Integration = if (
            $script:PwshConfigDeltaState.Enabled -and
            $CurrentGitPager -eq $script:PwshConfigDeltaState.ConfiguredGitPager
        ) {
            'Enabled by profile'
        }
        elseif ($script:PwshConfigDeltaState.Enabled) {
            'Changed after enable'
        }
        elseif ($CurrentGitPager -eq 'delta') {
            'Delta configured externally'
        }
        else {
            'Not enabled by profile'
        }

        [PSCustomObject]@{
            GitAvailable   = [bool]$GitPath
            GitPath        = $GitPath
            DeltaAvailable = [bool]$DeltaPath
            DeltaPath      = $DeltaPath
            Integration    = $Integration
            GitPager       = if ([string]::IsNullOrEmpty($CurrentGitPager)) {
                $null
            }
            else {
                $CurrentGitPager
            }
        }
    }
}
else {
    $PwshConfigDeltaSkippedCommands.Add('Get-DeltaStatus')
}

# ---------------------------------------------------------------------------
# Load-time diagnostics
# ---------------------------------------------------------------------------

$DeltaDiagnosticMessage = if ($PwshConfigDeltaSkippedCommands.Count -gt 0) {
    'Existing commands were preserved: ' +
    ($PwshConfigDeltaSkippedCommands -join ', ')
}
else {
    $null
}

if ($null -ne $PwshConfigDeltaDiagnosticCommand) {
    if ($null -ne $DeltaDiagnosticMessage) {
        Write-PwshConfigDiagnostic `
            -Module '14-delta' `
            -Status 'Skipped' `
            -Message $DeltaDiagnosticMessage
    }

    Write-PwshConfigDiagnostic `
        -Module '14-delta' `
        -Status 'Loaded' `
        -Message 'Delta Git pager integration registered.'
}
else {
    if ($null -ne $DeltaDiagnosticMessage) {
        Write-Verbose "pwsh-config [14-delta] Skipped: $DeltaDiagnosticMessage"
    }

    Write-Verbose 'pwsh-config [14-delta] Loaded: Delta Git pager integration registered.'
}

# ---------------------------------------------------------------------------
# Cleanup
#
# Keep PwshConfigDeltaState because it is runtime state.
# Remove only temporary registration and diagnostic variables.
# ---------------------------------------------------------------------------

Remove-Variable -Name @(
    'PwshConfigDeltaDiagnosticCommand',
    'PwshConfigDeltaCanRegister',
    'PwshConfigDeltaSkippedCommands',
    'PwshConfigDeltaStateVariable',
    'ExistingState',
    'RequiredStateProperties',
    'StateIsValid',
    'PropertyName',
    'DeltaDiagnosticMessage'
) -ErrorAction SilentlyContinue
        -ErrorAction
}

Remove-Variable `
    -Name 'PwshConfigDeltaDiagnosticShimCreated' `
    -ErrorAction SilentlyContinue
