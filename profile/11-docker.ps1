#Requires -Version 7.0

<#
.SYNOPSIS
Defines convenient Docker commands for the PowerShell profile.

.DESCRIPTION
Provides optional shortcuts for Docker and Docker Compose operations.

Shortcuts are registered even when Docker is unavailable. The Docker
executable is resolved at invocation time, allowing Docker to be
installed or added to PATH without reloading the profile.

Design principles:
  - Keep Docker integration independent from Git.
  - Preserve existing user commands, aliases, and cmdlets.
  - Forward native arguments without PowerShell parameter interpretation.
  - Avoid Docker installation or daemon startup during profile loading.
  - Require confirmation for destructive Docker cleanup.
  - Support -WhatIf and -Confirm on dclean.
  - Replace this module's own functions when the profile is re-sourced.
  - Avoid dynamically generated PowerShell source strings.
  - Preserve native output and exit-code behavior.

SHORTCUTS

  d          docker
  dc         docker compose
  dps        docker ps
  dpsa       docker ps --all
  dlog       docker logs
  dexec      docker exec --interactive --tty
  dstart     docker start
  dstop      docker stop
  drestart   docker restart
  di         docker images
  dclean     docker system prune --all --force

.NOTES
Load order:
Module 11 of the shared profile runtime.

Does not require 00-core.ps1. The diagnostics helper is shimmed when
unavailable.

This file must be dot-sourced from the top-level profile:

    . ./11-docker.ps1

Functions are registered in the caller's scope.

Docker availability is checked when a shortcut is invoked, not during
profile initialization.

Native executables are ignored when checking shortcut-name collisions.
Therefore, dc intentionally shadows the Unix desk calculator when
registered. Use the calculator executable directly when needed.

Docker Compose uses the Docker CLI plugin:

    docker compose

The legacy standalone docker-compose executable is not used.

Existing user customizations loaded after this module can override
any shortcut.

#>

---------------------------------------------------------------------------

Diagnostics integration

---------------------------------------------------------------------------

$PwshConfigDockerDiagnosticShimCreated = $false

Prefer the shared diagnostics implementation from 00-core.ps1.

Provide a temporary fallback when no command with this name exists.

if (-not (Get-Command -Name 'Write-PwshConfigDiagnostic' -ErrorAction SilentlyContinue)) {

function Write-PwshConfigDiagnostic {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Module,

        [Parameter(Mandatory)]
        [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
        [string]$Status,

        [Parameter()]
        [AllowEmptyString()]
        [string]$Message
    )

    $DiagnosticPrefix = "pwsh-config [$Module] $Status"

    if ([string]::IsNullOrWhiteSpace($Message)) {
        Write-Verbose $DiagnosticPrefix
    }
    else {
        Write-Verbose "${DiagnosticPrefix}: $Message"
    }
}

$PwshConfigDockerDiagnosticShimCreated = $true

}

---------------------------------------------------------------------------

Internal Docker executable resolver

---------------------------------------------------------------------------

The resolver is captured by the registered shortcuts.

Docker is resolved at invocation time so changes to PATH and Docker

installation state are reflected without reloading the profile.

Only Application commands are accepted. User-defined aliases and

functions named docker cannot redirect these shortcuts.

$PwshConfigDockerInvoker = {

[CmdletBinding()]
param(
    [Parameter()]
    [AllowEmptyCollection()]
    [string[]]$DockerArguments = @()
)

$PwshConfigDockerCommand = Get-Command `
    -Name 'docker' `
    -CommandType Application `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if (-not $PwshConfigDockerCommand) {
    throw 'Docker CLI was not found. Install Docker and ensure it is available in PATH.'
}

& $PwshConfigDockerCommand.Source @DockerArguments

}.GetNewClosure()

---------------------------------------------------------------------------

Registration support

---------------------------------------------------------------------------

$PwshConfigDockerMarker = 'pwsh-config:11-docker'

$PwshConfigDockerSkipped = [System.Collections.Generic.List[string]]::new()

A command name is available when:

- No Alias, Function, or Cmdlet owns the name.

- An existing Function belongs to this module.

Native applications are intentionally ignored.

The ownership marker allows safe replacement when the profile is

dot-sourced repeatedly.

$PwshConfigDockerNameFree = {

param(
    [Parameter(Mandatory)]
    [string]$CommandName
)

$PwshConfigDockerExistingCommand = Get-Command `
    -Name $CommandName `
    -CommandType Alias, Function, Cmdlet `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if (-not $PwshConfigDockerExistingCommand) {
    return $true
}

if ($PwshConfigDockerExistingCommand.CommandType -eq 'Function') {

    $PwshConfigDockerExistingDefinition = $PwshConfigDockerExistingCommand.ScriptBlock.ToString()

    if ($PwshConfigDockerExistingDefinition.Contains($PwshConfigDockerMarker)) {
        return $true
    }
}

return $false

}.GetNewClosure()

---------------------------------------------------------------------------

Pass-through shortcuts

---------------------------------------------------------------------------

Plain functions are intentional.

Do not add CmdletBinding to these wrappers.

Advanced functions can interpret native flags such as -Debug and -Verbose

before they reach the Docker executable.

$args preserves the caller's positional arguments.

Name = arguments prepended to caller-supplied arguments.

$PwshConfigDockerShortcuts = [ordered]@{
d        = @()
dc       = @('compose')
dps      = @('ps')
dpsa     = @('ps', '--all')
dlog     = @('logs')
dstart   = @('start')
dstop    = @('stop')
drestart = @('restart')
di       = @('images')
}

foreach ($PwshConfigDockerShortcutName in $PwshConfigDockerShortcuts.Keys) {

if (-not (& $PwshConfigDockerNameFree $PwshConfigDockerShortcutName)) {

    $PwshConfigDockerSkipped.Add($PwshConfigDockerShortcutName)
    continue
}

$PwshConfigDockerPrefix = [string[]]$PwshConfigDockerShortcuts[$PwshConfigDockerShortcutName]

# Capture the fixed arguments and executable resolver.
# The generated function does not require source-code interpolation.

$PwshConfigDockerShortcutBody = {

    # pwsh-config:11-docker

    $PwshConfigDockerArguments = @($PwshConfigDockerPrefix) + @($args)

    & $PwshConfigDockerInvoker -DockerArguments $PwshConfigDockerArguments

}.GetNewClosure()

Set-Item `
    -Path "Function:\$PwshConfigDockerShortcutName" `
    -Value $PwshConfigDockerShortcutBody `
    -Force

}

---------------------------------------------------------------------------

dexec

---------------------------------------------------------------------------

Usage:

dexec <container> <command> [args...]

dexec mycontainer bash

dexec mycontainer sh

dexec --workdir /app mycontainer ls -la

Docker exec options can precede the container name.

A container and command are required.

This is intentionally a plain function to preserve native arguments.

if (& $PwshConfigDockerNameFree 'dexec') {

$PwshConfigDockerExecBody = {

    # pwsh-config:11-docker

    if ($args.Count -lt 2) {

        throw 'Usage: dexec [docker exec options] <container> <command> [args...]'
    }

    $PwshConfigDockerArguments = @(
        'exec',
        '--interactive',
        '--tty'
    ) + @($args)

    & $PwshConfigDockerInvoker -DockerArguments $PwshConfigDockerArguments

}.GetNewClosure()

Set-Item `
    -Path 'Function:\dexec' `
    -Value $PwshConfigDockerExecBody `
    -Force

}
else {

$PwshConfigDockerSkipped.Add('dexec')

}

---------------------------------------------------------------------------

dclean

---------------------------------------------------------------------------

Usage:

dclean

dclean -WhatIf

dclean -Confirm

dclean -Confirm:$false

Removes:

- Stopped containers

- Unused networks

- All unused images

- Build cache

Does not remove volumes.

ConfirmImpact = High ensures that PowerShell prompts by default when

$ConfirmPreference is set to its standard High value.

Docker --force suppresses Docker's own confirmation prompt.

PowerShell ShouldProcess remains responsible for user confirmation.

if (& $PwshConfigDockerNameFree 'dclean') {

$PwshConfigDockerCleanBody = {

    <#
    .SYNOPSIS
        Removes unused Docker resources after confirmation.

    .DESCRIPTION
        Executes docker system prune --all --force.

        Supports PowerShell confirmation and WhatIf semantics.

        Volumes are not removed.
    #>

    # pwsh-config:11-docker

    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param()

    # Resolve Docker before prompting.
    # This prevents confirmation requests when Docker is unavailable.

    $PwshConfigDockerCommand = Get-Command `
        -Name 'docker' `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if (-not $PwshConfigDockerCommand) {

        throw 'Docker CLI was not found. Install Docker and ensure it is available in PATH.'
    }

    $PwshConfigDockerAction = 'Remove all unused containers, networks, images, and build cache'

    if (
        $PSCmdlet.ShouldProcess(
            'Docker system',
            $PwshConfigDockerAction
        )
    ) {

        & $PwshConfigDockerCommand.Source `
            system `
            prune `
            --all `
            --force
    }

}.GetNewClosure()

Set-Item `
    -Path 'Function:\dclean' `
    -Value $PwshConfigDockerCleanBody `
    -Force

}
else {

$PwshConfigDockerSkipped.Add('dclean')

}

---------------------------------------------------------------------------

Diagnostics

---------------------------------------------------------------------------

if ($PwshConfigDockerSkipped.Count -gt 0) {

Write-PwshConfigDiagnostic -Module '11-docker' -Status 'Info' `
    -Message "Shortcuts preserved because their names are already in use: $($PwshConfigDockerSkipped -join ', ')."

}

$PwshConfigDockerRegisteredCount = (
$PwshConfigDockerShortcuts.Count +
2 -
$PwshConfigDockerSkipped.Count
)

Write-PwshConfigDiagnostic -Module '11-docker' -Status 'Loaded' `
-Message "$PwshConfigDockerRegisteredCount Docker shortcuts registered. Docker availability will be checked when invoked."

---------------------------------------------------------------------------

Cleanup

---------------------------------------------------------------------------

Registered functions retain their own closure state.

Remove temporary initialization variables without touching the

registered functions or the user's existing environment.

Remove-Variable -Name @(
'PwshConfigDockerMarker',
'PwshConfigDockerSkipped',
'PwshConfigDockerNameFree',
'PwshConfigDockerShortcuts',
'PwshConfigDockerShortcutName',
'PwshConfigDockerPrefix',
'PwshConfigDockerShortcutBody',
'PwshConfigDockerExecBody',
'PwshConfigDockerCleanBody',
'PwshConfigDockerRegisteredCount'
) -ErrorAction SilentlyContinue

if ($PwshConfigDockerDiagnosticShimCreated) {

Remove-Item `
    -Path 'Function:\Write-PwshConfigDiagnostic' `
    -ErrorAction SilentlyContinue

}

Remove-Variable "-Name 'PwshConfigDockerDiagnosticShimCreated'"
-ErrorAction SilentlyContinue
