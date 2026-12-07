#Requires -Version 7.0

<#
.SYNOPSIS
    Provides optional Git pager integration with Delta.

.DESCRIPTION
    Integrates Delta with Git through process-scoped environment
    configuration.

    Delta and Git are optional external dependencies. This module:
      - Registers its commands even when Delta or Git is unavailable.
      - Checks dependencies when a command is invoked.
      - Preserves existing PowerShell commands.
      - Does not install or update external tools.
      - Does not modify persistent Git configuration.
      - Does not modify persistent environment variables.
      - Does not override an existing GIT_PAGER automatically.
      - Provides explicit commands to enable and disable Delta.
#>

# ---------------------------------------------------------------------------
# Dependency helpers
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'Get-PwshConfigDeltaCommand' -ErrorAction SilentlyContinue)) {
    function global:Get-PwshConfigDeltaCommand {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory, Position = 0)]
            [ValidateSet('delta', 'git')]
            [string] $Name
        )

        $Command = Get-Command `
            -Name $Name `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -ne $Command -and -not [string]::IsNullOrWhiteSpace($Command.Source)) {
            return $Command.Source
        }

        return $null
    }
}

if (-not (Get-Command -Name 'Test-PwshConfigDeltaAvailable' -ErrorAction SilentlyContinue)) {
    function global:Test-PwshConfigDeltaAvailable {
        [CmdletBinding()]
        param()

        return (
            $null -ne (Get-PwshConfigDeltaCommand -Name 'delta') -and
            $null -ne (Get-PwshConfigDeltaCommand -Name 'git')
        )
    }
}

# ---------------------------------------------------------------------------
# Session state
# ---------------------------------------------------------------------------

if (-not (Get-Variable -Name 'PwshConfigDeltaState' -Scope Global -ErrorAction SilentlyContinue)) {
    $global:PwshConfigDeltaState = [pscustomobject]@{
        Enabled                 = $false
        PreviousGitPager        = $null
        PreviousGitPagerExists  = $false
        ConfiguredGitPager      = $null
    }
}

# ---------------------------------------------------------------------------
# Command registration helper
# ---------------------------------------------------------------------------

function Register-PwshConfigDeltaFunction {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string] $Name,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [scriptblock] $ScriptBlock
    )

    if (Get-Command -Name $Name -ErrorAction SilentlyContinue) {
        Write-Verbose "Command '$Name' already exists. Delta function was not registered."
        return
    }

    Set-Item -Path "Function:Global:$Name" -Value $ScriptBlock
}

# ---------------------------------------------------------------------------
# Enable Delta Git pager
# ---------------------------------------------------------------------------

Register-PwshConfigDeltaFunction -Name 'Enable-DeltaGitPager' -ScriptBlock {
    <#
    .SYNOPSIS
        Enables Delta as the Git pager for this session.

    .DESCRIPTION
        Sets GIT_PAGER to delta for the current PowerShell process and its
        child processes. The previous process environment value is restored
        by Disable-DeltaGitPager.

        An existing non-Delta GIT_PAGER is preserved unless -Force is used.

    .PARAMETER Force
        Overrides an existing GIT_PAGER setting.

    .EXAMPLE
        Enable-DeltaGitPager

    .EXAMPLE
        Enable-DeltaGitPager -Force
    #>

    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter()]
        [switch] $Force
    )

    $DeltaPath = Get-PwshConfigDeltaCommand -Name 'delta'
    $GitPath = Get-PwshConfigDeltaCommand -Name 'git'

    if (-not $DeltaPath) {
        Write-Error 'Delta was not found. Install delta and ensure it is available in PATH.'
        return
    }

    if (-not $GitPath) {
        Write-Error 'Git was not found. Install Git and ensure it is available in PATH.'
        return
    }

    if ($global:PwshConfigDeltaState.Enabled) {
        Write-Verbose 'Delta is already enabled by this profile for the current session.'
        return
    }

    $ProcessEnvironment = [Environment]::GetEnvironmentVariables(
        [EnvironmentVariableTarget]::Process
    )
    $PagerExists = $ProcessEnvironment.Contains('GIT_PAGER')
    $ExistingGitPager = if ($PagerExists) {
        [string]$ProcessEnvironment['GIT_PAGER']
    }
    else {
        $null
    }

    if (
        $PagerExists -and
        -not [string]::IsNullOrWhiteSpace($ExistingGitPager) -and
        $ExistingGitPager -ne 'delta' -and
        -not $Force
    ) {
        Write-Warning (
            "GIT_PAGER is already configured as '$ExistingGitPager'. " +
            'Use -Force to replace it for this session.'
        )
        return
    }

    if ($PSCmdlet.ShouldProcess(
        'Current PowerShell session',
        'Enable Delta as the Git pager'
    )) {
        $global:PwshConfigDeltaState.PreviousGitPager = $ExistingGitPager
        $global:PwshConfigDeltaState.PreviousGitPagerExists = $PagerExists
        $global:PwshConfigDeltaState.ConfiguredGitPager = 'delta'

        [Environment]::SetEnvironmentVariable(
            'GIT_PAGER',
            'delta',
            [EnvironmentVariableTarget]::Process
        )

        $global:PwshConfigDeltaState.Enabled = $true
        Write-Verbose 'Delta is enabled as the Git pager for this session.'
    }
}

# ---------------------------------------------------------------------------
# Disable Delta Git pager
# ---------------------------------------------------------------------------

Register-PwshConfigDeltaFunction -Name 'Disable-DeltaGitPager' -ScriptBlock {
    <#
    .SYNOPSIS
        Restores the previous Git pager setting.

    .DESCRIPTION
        Restores the process-scoped GIT_PAGER value saved by
        Enable-DeltaGitPager. If another command changed GIT_PAGER after
        Delta was enabled, this function leaves that newer value untouched.
    #>

    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
    param()

    if (-not $global:PwshConfigDeltaState.Enabled) {
        Write-Verbose 'Delta is not enabled by this profile.'
        return
    }

    $CurrentGitPager = [Environment]::GetEnvironmentVariable(
        'GIT_PAGER',
        [EnvironmentVariableTarget]::Process
    )

    if ($CurrentGitPager -ne $global:PwshConfigDeltaState.ConfiguredGitPager) {
        Write-Warning (
            'GIT_PAGER changed after Delta was enabled. The current value ' +
            'will be preserved rather than overwritten.'
        )

        if ($PSCmdlet.ShouldProcess(
            'Delta integration state',
            'Clear the saved restore state without changing GIT_PAGER'
        )) {
            $global:PwshConfigDeltaState.Enabled = $false
            $global:PwshConfigDeltaState.PreviousGitPager = $null
            $global:PwshConfigDeltaState.PreviousGitPagerExists = $false
            $global:PwshConfigDeltaState.ConfiguredGitPager = $null
        }

        return
    }

    if ($PSCmdlet.ShouldProcess(
        'Current PowerShell session',
        'Restore the previous Git pager setting'
    )) {
        if ($global:PwshConfigDeltaState.PreviousGitPagerExists) {
            [Environment]::SetEnvironmentVariable(
                'GIT_PAGER',
                $global:PwshConfigDeltaState.PreviousGitPager,
                [EnvironmentVariableTarget]::Process
            )
        }
        else {
            [Environment]::SetEnvironmentVariable(
                'GIT_PAGER',
                $null,
                [EnvironmentVariableTarget]::Process
            )
        }

        $global:PwshConfigDeltaState.Enabled = $false
        $global:PwshConfigDeltaState.PreviousGitPager = $null
        $global:PwshConfigDeltaState.PreviousGitPagerExists = $false
        $global:PwshConfigDeltaState.ConfiguredGitPager = $null

        Write-Verbose 'The previous process-scoped Git pager setting was restored.'
    }
}

# ---------------------------------------------------------------------------
# Delta status
# ---------------------------------------------------------------------------

Register-PwshConfigDeltaFunction -Name 'Get-DeltaStatus' -ScriptBlock {
    <#
    .SYNOPSIS
        Displays Delta and Git pager integration status.

    .DESCRIPTION
        Reports availability, executable paths, profile activation state,
        and the current process-scoped GIT_PAGER value.
    #>

    [CmdletBinding()]
    param()

    $DeltaPath = Get-PwshConfigDeltaCommand -Name 'delta'
    $GitPath = Get-PwshConfigDeltaCommand -Name 'git'

    $CurrentGitPager = [Environment]::GetEnvironmentVariable(
        'GIT_PAGER',
        [EnvironmentVariableTarget]::Process
    )

    $Integration = if ($global:PwshConfigDeltaState.Enabled) {
        'Enabled by profile'
    }
    elseif ($CurrentGitPager -eq 'delta') {
        'Delta configured externally'
    }
    else {
        'Not enabled by profile'
    }

    [pscustomobject]@{
        GitAvailable   = [bool]$GitPath
        GitPath        = $GitPath
        DeltaAvailable = [bool]$DeltaPath
        DeltaPath      = $DeltaPath
        Integration    = $Integration
        GitPager       = if ([string]::IsNullOrWhiteSpace($CurrentGitPager)) {
            '(Git default)'
        }
        else {
            $CurrentGitPager
        }
    }
}

# ---------------------------------------------------------------------------
# Cleanup registration helper
# ---------------------------------------------------------------------------

Remove-Item `
    -Path 'Function:\Register-PwshConfigDeltaFunction' `
    -ErrorAction SilentlyContinue
