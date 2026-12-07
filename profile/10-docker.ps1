
#Requires -Version 7.0

<#
.SYNOPSIS
    Defines convenient Docker commands for the PowerShell profile.

.DESCRIPTION
    Provides shortcuts for Docker and Docker Compose operations.

    Commands are registered only when the Docker CLI is available.

    Design principles:
      - Keep Docker functionality separate from Git.
      - Preserve existing PowerShell commands and aliases.
      - Forward arguments directly to the Docker CLI.
      - Avoid Docker installation or daemon startup during profile loading.
      - Require explicit confirmation for Docker system cleanup.
#>

Set-StrictMode -Version Latest

# ---------------------------------------------------------------------------
# Docker availability
# ---------------------------------------------------------------------------

if (-not (Test-ProfileCommand -Name 'docker')) {
    Write-Verbose 'Docker CLI was not found. Docker profile commands were not loaded.'
    return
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
        [ValidateNotNullOrEmpty()]
        [scriptblock]$ScriptBlock
    )

    if (Get-Command -Name $Name -ErrorAction SilentlyContinue) {
        Write-Verbose "Command '$Name' already exists. Docker function was not registered."
        return
    }

    Set-Item -Path "Function:Global:$Name" -Value $ScriptBlock
}

# ---------------------------------------------------------------------------
# Docker aliases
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
        [string[]]$Arguments
    )

    & docker compose @Arguments
}

# ---------------------------------------------------------------------------
# Containers
# ---------------------------------------------------------------------------

Register-ProfileDockerFunction -Name 'dps' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Arguments
    )

    & docker ps @Arguments
}

Register-ProfileDockerFunction -Name 'dpsa' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Arguments
    )

    & docker ps --all @Arguments
}

Register-ProfileDockerFunction -Name 'dlog' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Arguments
    )

    & docker logs @Arguments
}

Register-ProfileDockerFunction -Name 'dexec' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]$Container,

        [Parameter(Position = 1)]
        [string[]]$Command = @('/bin/sh')
    )

    & docker exec --interactive --tty $Container @Command
}

Register-ProfileDockerFunction -Name 'dstart' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromRemainingArguments)]
        [string[]]$Container
    )

    & docker start @Container
}

Register-ProfileDockerFunction -Name 'dstop' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromRemainingArguments)]
        [string[]]$Container
    )

    & docker stop @Container
}

Register-ProfileDockerFunction -Name 'drestart' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromRemainingArguments)]
        [string[]]$Container
    )

    & docker restart @Container
}

# ---------------------------------------------------------------------------
# Images
# ---------------------------------------------------------------------------

Register-ProfileDockerFunction -Name 'di' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Arguments
    )

    & docker images @Arguments
}

# ---------------------------------------------------------------------------
# Docker system
# ---------------------------------------------------------------------------

Register-ProfileDockerFunction -Name 'dclean' -ScriptBlock {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param()

    if ($PSCmdlet.ShouldProcess(
        'Docker system',
        'Remove unused containers, networks, images and build cache'
    )) {
        & docker system prune

        if ($LASTEXITCODE -ne 0) {
            Write-Warning "Docker cleanup failed with exit code $LASTEXITCODE."
        }
    }
}
