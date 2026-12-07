#Requires -Version 7.0

<#
.SYNOPSIS
    Provides optional Git pager integration with Delta.

.DESCRIPTION
    Integrates Delta with Git through session-scoped environment
    configuration.

    Delta is an optional external dependency. This module:
      - Detects Delta and Git as external applications.
      - Preserves existing PowerShell commands.
      - Does not install or update external tools.
      - Does not modify persistent Git configuration.
      - Does not modify persistent environment variables.
      - Does not override an existing GIT_PAGER automatically.
      - Provides explicit commands to enable and disable Delta.

.COMMANDS
    Enable-DeltaGitPager
        Enables Delta as the Git pager for the current session.

    Disable-DeltaGitPager
        Restores the previous GIT_PAGER setting.

    Get-DeltaStatus
        Displays Delta and Git pager integration status.

.EXAMPLE
    Get-DeltaStatus

.EXAMPLE
    Enable-DeltaGitPager

.EXAMPLE
    Disable-DeltaGitPager

.EXAMPLE
    Enable-DeltaGitPager -Force
#>

# ============================================================
# Dependency Detection
# ============================================================

$DeltaExecutable = Get-Command -Name 'delta' `
    -CommandType Application `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

$GitExecutable = Get-Command -Name 'git' `
    -CommandType Application `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if (-not $DeltaExecutable -or -not $GitExecutable) {
    Write-Verbose 'Delta or Git is unavailable. Skipping Delta integration.'
    return
}

# ============================================================
# Integration State
# ============================================================

if (-not (Get-Variable -Name 'PwshConfigDeltaState' -Scope Script -ErrorAction SilentlyContinue)) {
    $script:PwshConfigDeltaState = [pscustomobject]@{
        Enabled             = $false
        PreviousGitPager    = $null
        PreviousPagerExists = $false
        ConfiguredGitPager  = $null
    }
}

# ============================================================
# Enable Delta Git Pager
# ============================================================

if (-not (Get-Command -Name 'Enable-DeltaGitPager' -ErrorAction SilentlyContinue)) {
    function Enable-DeltaGitPager {
        <#
        .SYNOPSIS
            Enables Delta as the Git pager for this session.

        .DESCRIPTION
            Sets GIT_PAGER to delta for the current PowerShell
            process and its child processes.

            The previous GIT_PAGER value is preserved and can
            be restored with Disable-DeltaGitPager.

            Existing GIT_PAGER settings are not overridden
            unless -Force is specified.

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
            [switch]$Force
        )

        $Delta = Get-Command -Name 'delta' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        $Git = Get-Command -Name 'git' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if (-not $Delta) {
            Write-Error 'Delta is not installed or is not available on PATH.'
            return
        }

        if (-not $Git) {
            Write-Error 'Git is not installed or is not available on PATH.'
            return
        }

        if ($script:PwshConfigDeltaState.Enabled) {
            Write-Verbose 'Delta is already enabled for this session.'
            return
        }

        $ExistingGitPager = [Environment]::GetEnvironmentVariable(
            'GIT_PAGER',
            [EnvironmentVariableTarget]::Process
        )

        if (
            -not [string]::IsNullOrWhiteSpace($ExistingGitPager) -and
            -not $Force
        ) {
            Write-Warning (
                "GIT_PAGER is already configured as '$ExistingGitPager'. " +
                'Use -Force to replace it.'
            )
            return
        }

        if ($PSCmdlet.ShouldProcess(
            'Current PowerShell session',
            'Enable Delta as the Git pager'
        )) {
            $script:PwshConfigDeltaState.PreviousPagerExists =
                $null -ne $ExistingGitPager

            $script:PwshConfigDeltaState.PreviousGitPager =
                $ExistingGitPager

            $script:PwshConfigDeltaState.ConfiguredGitPager = 'delta'

            [Environment]::SetEnvironmentVariable(
                'GIT_PAGER',
                'delta',
                [EnvironmentVariableTarget]::Process
            )

            $script:PwshConfigDeltaState.Enabled = $true

            Write-Verbose 'Delta is now enabled as the Git pager.'
        }
    }
}

# ============================================================
# Disable Delta Git Pager
# ============================================================

if (-not (Get-Command -Name 'Disable-DeltaGitPager' -ErrorAction SilentlyContinue)) {
    function Disable-DeltaGitPager {
        <#
        .SYNOPSIS
            Restores the previous Git pager setting.

        .DESCRIPTION
            Restores the GIT_PAGER value that existed before
            Enable-DeltaGitPager was called.

            Only the current PowerShell process environment
            is modified.

        .EXAMPLE
            Disable-DeltaGitPager
        #>

        [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
        param()

        if (-not $script:PwshConfigDeltaState.Enabled) {
            Write-Verbose 'Delta is not enabled by this profile.'
            return
        }

        if ($PSCmdlet.ShouldProcess(
            'Current PowerShell session',
            'Restore the previous Git pager setting'
        )) {
            [Environment]::SetEnvironmentVariable(
                'GIT_PAGER',
                $script:PwshConfigDeltaState.PreviousGitPager,
                [EnvironmentVariableTarget]::Process
            )

            $script:PwshConfigDeltaState.Enabled = $false
            $script:PwshConfigDeltaState.PreviousGitPager = $null
            $script:PwshConfigDeltaState.PreviousPagerExists = $false
            $script:PwshConfigDeltaState.ConfiguredGitPager = $null

            Write-Verbose 'The previous Git pager setting was restored.'
        }
    }
}

# ============================================================
# Delta Status
# ============================================================

if (-not (Get-Command -Name 'Get-DeltaStatus' -ErrorAction SilentlyContinue)) {
    function Get-DeltaStatus {
        <#
        .SYNOPSIS
            Displays Delta and Git pager integration status.

        .DESCRIPTION
            Reports whether Git and Delta are available,
            whether this profile enabled Delta, and the
            current GIT_PAGER environment setting.

        .EXAMPLE
            Get-DeltaStatus
        #>

        [CmdletBinding()]
        param()

        $Delta = Get-Command -Name 'delta' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        $Git = Get-Command -Name 'git' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        $CurrentGitPager = [Environment]::GetEnvironmentVariable(
            'GIT_PAGER',
            [EnvironmentVariableTarget]::Process
        )

        [pscustomobject]@{
            GitAvailable    = [bool]$Git
            GitPath         = if ($Git) { $Git.Path } else { $null }
            DeltaAvailable  = [bool]$Delta
            DeltaPath       = if ($Delta) { $Delta.Path } else { $null }
            Integration     = if ($script:PwshConfigDeltaState.Enabled) {
                'Enabled by profile'
            }
            elseif ($CurrentGitPager -eq 'delta') {
                'Delta configured externally'
            }
            else {
                'Not enabled by profile'
            }
            GitPager        = if ($CurrentGitPager) {
                $CurrentGitPager
            }
            else {
                '(Git default)'
            }
        }
    }
}

# ============================================================
# Cleanup
# ============================================================

Remove-Variable -Name DeltaExecutable, GitExecutable `
    -ErrorAction SilentlyContinue
