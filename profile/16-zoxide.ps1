#Requires -Version 7.0

<#
.SYNOPSIS
    Configures the optional zoxide PowerShell integration.

.DESCRIPTION
    Initializes zoxide's official PowerShell integration and adds optional
    helper commands for managing the zoxide database.

    This file is a profile module, not an installer. It does not modify
    $PROFILE, create backups, or install zoxide. If zoxide is unavailable,
    profile loading continues without output.

.NOTES
    Install zoxide separately. The integration becomes available when this
    module is loaded by the PowerShell profile.
#>

# ------------------------------------------------------------
# Dependency detection
# ------------------------------------------------------------

$ZoxideApplication = Get-Command -Name 'zoxide' -CommandType Application `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if ($null -eq $ZoxideApplication) {
    return
}

# Preserve any existing navigation commands. The official integration defines
# both z and zi, so skip initialization if either command name is occupied.
if (
    $null -ne (Get-Command -Name 'z' -ErrorAction SilentlyContinue) -or
    $null -ne (Get-Command -Name 'zi' -ErrorAction SilentlyContinue)
) {
    Write-Verbose 'pwsh-config: zoxide integration skipped because z or zi already exists.'
    return
}

# ------------------------------------------------------------
# Official zoxide integration
# ------------------------------------------------------------

try {
    $ZoxideInitialization = @(
        & $ZoxideApplication.Source init powershell 2>$null
    )
    $ZoxideInitializationExitCode = $LASTEXITCODE

    if (
        $ZoxideInitializationExitCode -ne 0 -or
        $ZoxideInitialization.Count -eq 0
    ) {
        Write-Verbose 'pwsh-config: zoxide did not provide its PowerShell initialization script.'
        return
    }

    $ZoxideInitializationScript = $ZoxideInitialization -join [Environment]::NewLine

    if ([string]::IsNullOrWhiteSpace($ZoxideInitializationScript)) {
        Write-Verbose 'pwsh-config: zoxide returned an empty initialization script.'
        return
    }

    # zoxide's generated code defines z/zi and registers its directory
    # tracking hook. Execute in the profile scope so the commands persist.
    Invoke-Expression $ZoxideInitializationScript
}
catch {
    Write-Verbose "pwsh-config: zoxide initialization failed: $($_.Exception.Message)"
    return
}

# ------------------------------------------------------------
# Namespaced invocation helper
# ------------------------------------------------------------

if ($null -eq (Get-Command -Name 'Invoke-PwshConfigZoxide' -CommandType Function -ErrorAction SilentlyContinue)) {
    Set-Item -Path 'Function:global:Invoke-PwshConfigZoxide' -Value {
        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [string[]]$Arguments
        )

        $application = Get-Command -Name 'zoxide' -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $application) {
            Write-Error 'zoxide is not available in PATH.'
            return
        }

        & $application.Source @Arguments
    }
}

# ------------------------------------------------------------
# Optional database helpers
# ------------------------------------------------------------

if (-not (Get-Command -Name 'za' -ErrorAction SilentlyContinue)) {
    Set-Item -Path 'Function:global:za' -Value {
        [CmdletBinding()]
        param(
            [Parameter(Position = 0)]
            [string]$Path = (Get-Location).Path
        )

        Invoke-PwshConfigZoxide add $Path

        if ($LASTEXITCODE -ne 0) {
            Write-Error "zoxide could not add directory: $Path"
        }
    }
}

if (-not (Get-Command -Name 'zq' -ErrorAction SilentlyContinue)) {
    Set-Item -Path 'Function:global:zq' -Value {
        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [string[]]$Arguments
        )

        Invoke-PwshConfigZoxide query @Arguments

        if ($LASTEXITCODE -ne 0) {
            Write-Error 'zoxide query failed.'
        }
    }
}

if (-not (Get-Command -Name 'zl' -ErrorAction SilentlyContinue)) {
    Set-Item -Path 'Function:global:zl' -Value {
        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [string[]]$Arguments
        )

        Invoke-PwshConfigZoxide query --list @Arguments

        if ($LASTEXITCODE -ne 0) {
            Write-Error 'zoxide list query failed.'
        }
    }
}

if (-not (Get-Command -Name 'zr' -ErrorAction SilentlyContinue)) {
    Set-Item -Path 'Function:global:zr' -Value {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory, Position = 0)]
            [string]$Path
        )

        Invoke-PwshConfigZoxide remove $Path

        if ($LASTEXITCODE -ne 0) {
            Write-Error "zoxide could not remove directory: $Path"
        }
    }
}

if (-not (Get-Command -Name 'zc' -ErrorAction SilentlyContinue)) {
    Set-Item -Path 'Function:global:zc' -Value {
        [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
        param()

        if (-not $PSCmdlet.ShouldProcess(
            'All directories in the zoxide database',
            'Remove'
        )) {
            return
        }

        $directories = @(Invoke-PwshConfigZoxide query --list)

        if ($LASTEXITCODE -ne 0) {
            Write-Error 'Unable to read the zoxide database.'
            return
        }

        foreach ($directory in $directories) {
            if (-not [string]::IsNullOrWhiteSpace($directory)) {
                Invoke-PwshConfigZoxide remove $directory

                if ($LASTEXITCODE -ne 0) {
                    Write-Warning "Could not remove zoxide entry: $directory"
                }
            }
        }

        Write-Verbose 'zoxide database entries cleared.'
    }
}
