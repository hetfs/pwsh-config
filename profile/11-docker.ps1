#Requires -Version 7.0

<#
.SYNOPSIS
    Defines convenient Docker commands for the PowerShell profile.

.DESCRIPTION
    Provides shortcuts for Docker and Docker Compose operations.

    Shortcuts are registered even when Docker is unavailable.
    Docker availability is checked when a shortcut is invoked.

    Design principles:
      - Keep Docker functionality separate from Git.
      - Preserve existing PowerShell commands and aliases.
      - Forward arguments directly to the Docker CLI.
      - Avoid Docker installation or daemon startup during profile loading.
      - Require confirmation for Docker system cleanup.
      - Do not modify global PowerShell settings.
      - Keep the profile module portable across Windows, Linux, and macOS.
#>

# ---------------------------------------------------------------------------
# Internal Docker invocation helper
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'Invoke-PwshConfigDockerCommand' -ErrorAction SilentlyContinue)) {
    function global:Invoke-PwshConfigDockerCommand {
        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [AllowEmptyCollection()]
            [string[]]$Arguments
        )

        # Request an external application specifically so an alias or function
        # named 'docker' cannot redirect these profile shortcuts.
        $DockerCommand = Get-Command `
            -Name 'docker' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if (-not $DockerCommand) {
            Write-Warning 'Docker CLI was not found. Install Docker and ensure it is available in PATH.'
            return
        }

        try {
            $DockerPath = $DockerCommand.Source

            if ([string]::IsNullOrWhiteSpace($DockerPath)) {
                & $DockerCommand @Arguments
            }
            else {
                & $DockerPath @Arguments
            }
        }
        catch {
            Write-Warning ('Unable to invoke Docker: ' + $_.Exception.Message)
        }
    }
}

# ---------------------------------------------------------------------------
# Internal command registration helper
# ---------------------------------------------------------------------------

function Register-ProfileDockerFunction {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [scriptblock]$ScriptBlock
    )

    if (Get-Command -Name $Name -ErrorAction SilentlyContinue) {
        Write-Verbose "Command '$Name' already exists. Docker function was not registered."
        return
    }

    Set-Item -Path "Function:Global:$Name" -Value $ScriptBlock
}

# ---------------------------------------------------------------------------
# Docker alias
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'd' -ErrorAction SilentlyContinue)) {
    Set-Alias -Name 'd' -Value 'docker' -Scope Global
}

# ---------------------------------------------------------------------------
# Docker Compose
# ---------------------------------------------------------------------------

Register-ProfileDockerFunction -Name 'dc' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [AllowEmptyCollection()]
        [string[]]$Arguments
    )

    Invoke-PwshConfigDockerCommand compose @Arguments
}

# ---------------------------------------------------------------------------
# Containers
# ---------------------------------------------------------------------------

Register-ProfileDockerFunction -Name 'dps' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [AllowEmptyCollection()]
        [string[]]$Arguments
    )

    Invoke-PwshConfigDockerCommand ps @Arguments
}

Register-ProfileDockerFunction -Name 'dpsa' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [AllowEmptyCollection()]
        [string[]]$Arguments
    )

    Invoke-PwshConfigDockerCommand ps --all @Arguments
}

Register-ProfileDockerFunction -Name 'dlog' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [AllowEmptyCollection()]
        [string[]]$Arguments
    )

    Invoke-PwshConfigDockerCommand logs @Arguments
}

Register-ProfileDockerFunction -Name 'dexec' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]$Container,

        [Parameter(Mandatory, Position = 1, ValueFromRemainingArguments)]
        [ValidateNotNullOrEmpty()]
        [string[]]$Command
    )

    Invoke-PwshConfigDockerCommand exec --interactive --tty $Container @Command
}

Register-ProfileDockerFunction -Name 'dstart' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromRemainingArguments)]
        [ValidateNotNullOrEmpty()]
        [string[]]$Container
    )

    Invoke-PwshConfigDockerCommand start @Container
}

Register-ProfileDockerFunction -Name 'dstop' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromRemainingArguments)]
        [ValidateNotNullOrEmpty()]
        [string[]]$Container
    )

    Invoke-PwshConfigDockerCommand stop @Container
}

Register-ProfileDockerFunction -Name 'drestart' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromRemainingArguments)]
        [ValidateNotNullOrEmpty()]
        [string[]]$Container
    )

    Invoke-PwshConfigDockerCommand restart @Container
}

# ---------------------------------------------------------------------------
# Images
# ---------------------------------------------------------------------------

Register-ProfileDockerFunction -Name 'di' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [AllowEmptyCollection()]
        [string[]]$Arguments
    )

    Invoke-PwshConfigDockerCommand images @Arguments
}

# ---------------------------------------------------------------------------
# Docker system cleanup
# ---------------------------------------------------------------------------

Register-ProfileDockerFunction -Name 'dclean' -ScriptBlock {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param()

    $Target = 'Docker system'
    $Action = 'Remove unused containers, networks, images and build cache'

    if ($PSCmdlet.ShouldProcess($Target, $Action)) {
        Invoke-PwshConfigDockerCommand system prune --force
    }
}

# ---------------------------------------------------------------------------
# Cleanup registration helper
# ---------------------------------------------------------------------------

Remove-Item -Path 'Function:\Register-ProfileDockerFunction' -ErrorAction SilentlyContinue

