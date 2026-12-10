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

SHORTCUTS:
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
Module 11 of the shared profile runtime (10-docker.ps1).

Diagnostics use Write-PwshConfigDiagnostic when available and a local
fallback otherwise.

Dot-source this file from the top-level profile.

Docker availability is checked when a shortcut is invoked, not during
profile initialization.

Native executables are ignored when checking shortcut-name collisions.
Therefore, dc intentionally shadows the Unix desk calculator when
registered.

Docker Compose uses the Docker CLI plugin:
    docker compose

The legacy standalone docker-compose executable is not used.

Existing user customizations loaded after this module can override
any shortcut.

Confirmation:
dclean uses SupportsShouldProcess and ConfirmImpact High.
PowerShell's standard ConfirmPreference is High, so destructive
cleanup requests confirmation by default.
#>

# ---------------------------------------------------------------------------
# Diagnostics
# ---------------------------------------------------------------------------

$PwshConfigDockerDiagnostic = {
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
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($DiagnosticCommand) {
        & $DiagnosticCommand `
            -Module '10-docker' `
            -Status $Status `
            -Message $Message

        return
    }

    # Fallback for isolated execution when the core diagnostic
    # function is unavailable.

    $FullMessage = 'pwsh-config [10-docker] {0}: {1}' -f (
        $Status,
        $Message
    )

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
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Internal Docker executable resolver
# ---------------------------------------------------------------------------

# Resolve Docker at invocation time so changes to PATH and Docker
# installation state are reflected without reloading the profile.
#
# Only Application commands are accepted. User-defined aliases and
# functions named docker cannot redirect these shortcuts.

$PwshConfigDockerInvoker = {
    param(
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

    & $PwshConfigDockerCommand.Path @DockerArguments
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Registration support
# ---------------------------------------------------------------------------

$PwshConfigDockerMarker = 'pwsh-config:10-docker'

$PwshConfigDockerSkipped = [System.Collections.Generic.List[string]]::new()

$PwshConfigDockerRegistrationErrors = [System.Collections.Generic.List[string]]::new()

$PwshConfigDockerRegisteredCount = 0

# A command name is available when:
# - No Alias, Function, or Cmdlet owns the name.
# - An existing Function belongs to this module.
#
# Native applications are intentionally ignored.

$PwshConfigDockerNameFree = {
    param(
        [Parameter(Mandatory)]
        [string]$CommandName
    )

    $PwshConfigDockerExistingCommands = @(
        Get-Command `
            -Name $CommandName `
            -All `
            -ErrorAction SilentlyContinue |
            Where-Object {
                $_.CommandType -in @(
                    'Alias',
                    'Function',
                    'Cmdlet',
                    'ExternalScript',
                    'Filter',
                    'Configuration'
                )
            }
    )

    if ($PwshConfigDockerExistingCommands.Count -eq 0) {
        return $true
    }

    foreach ($PwshConfigDockerExistingCommand in $PwshConfigDockerExistingCommands) {
        if (
            $PwshConfigDockerExistingCommand.CommandType -ne 'Function' -or
            -not (
                [string]$PwshConfigDockerExistingCommand.Definition
            ).Contains($PwshConfigDockerMarker)
        ) {
            return $false
        }
    }

    return $true
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Pass-through shortcuts
# ---------------------------------------------------------------------------

# Plain functions are intentional.
# Do not add CmdletBinding to these wrappers.
#
# Advanced functions can interpret native flags such as -Debug and
# -Verbose before they reach the Docker executable.
#
# $args preserves the caller's positional arguments.
# Fixed arguments are prepended to caller-supplied arguments.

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

    try {
        # Capture fixed arguments and the Docker invoker.
        # No source-code interpolation is required.

        $PwshConfigDockerShortcutBody = {
            # pwsh-config:10-docker

            $PwshConfigDockerArguments = @($PwshConfigDockerPrefix) + @($args)

            & $PwshConfigDockerInvoker -DockerArguments $PwshConfigDockerArguments
        }.GetNewClosure()

        if ($null -eq $PwshConfigDockerShortcutBody) {
            throw 'Unable to create the Docker shortcut closure.'
        }

        Set-Item `
            -Path "Function:\$PwshConfigDockerShortcutName" `
            -Value $PwshConfigDockerShortcutBody `
            -Force `
            -ErrorAction Stop

        $PwshConfigDockerRegisteredCount++
    }
    catch {
        $PwshConfigDockerRegistrationErrors.Add($PwshConfigDockerShortcutName)

        & $PwshConfigDockerDiagnostic `
            -Status 'Warning' `
            -Message (
                "Unable to register Docker shortcut '{0}': {1}" -f
                $PwshConfigDockerShortcutName,
                $_.Exception.Message
            )
    }
}

# ---------------------------------------------------------------------------
# dexec
# ---------------------------------------------------------------------------

# Usage:
#   dexec <container> <command> [args...]
#
# Examples:
#   dexec mycontainer bash
#   dexec mycontainer sh
#   dexec --workdir /app mycontainer ls -la
#
# Docker exec options can precede the container name.
# A container and command are required.
#
# This is intentionally a plain function to preserve native arguments.

if (& $PwshConfigDockerNameFree 'dexec') {
    try {
        $PwshConfigDockerExecBody = {
            # pwsh-config:10-docker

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

        if ($null -eq $PwshConfigDockerExecBody) {
            throw 'Unable to create the dexec shortcut closure.'
        }

        Set-Item `
            -Path 'Function:\dexec' `
            -Value $PwshConfigDockerExecBody `
            -Force `
            -ErrorAction Stop

        $PwshConfigDockerRegisteredCount++
    }
    catch {
        $PwshConfigDockerRegistrationErrors.Add('dexec')

        & $PwshConfigDockerDiagnostic `
            -Status 'Warning' `
            -Message (
                "Unable to register Docker shortcut 'dexec': {0}" -f
                $_.Exception.Message
            )
    }
}
else {
    $PwshConfigDockerSkipped.Add('dexec')
}

# ---------------------------------------------------------------------------
# dclean
# ---------------------------------------------------------------------------

# Usage:
#   dclean
#   dclean -WhatIf
#   dclean -Confirm
#   dclean -Confirm:$false
#
# Removes:
#   - Stopped containers
#   - Unused networks
#   - All unused images
#   - Build cache
#
# Does not remove volumes.
#
# ConfirmImpact High prompts under PowerShell's standard
# ConfirmPreference value of High.
#
# Docker --force suppresses Docker's own confirmation prompt.
# PowerShell ShouldProcess remains responsible for user confirmation.

if (& $PwshConfigDockerNameFree 'dclean') {
    try {
        $PwshConfigDockerCleanBody = {
            <#
            .SYNOPSIS
            Removes unused Docker resources after confirmation.

            .DESCRIPTION
            Executes docker system prune --all --force.

            Supports PowerShell confirmation and WhatIf semantics.
            Volumes are not removed.
            #>

            # pwsh-config:10-docker

            [CmdletBinding(
                SupportsShouldProcess,
                ConfirmImpact = 'High'
            )]
            param()

            $PwshConfigDockerAction = 'Remove all unused containers, networks, images, and build cache'

            # Handle WhatIf before checking Docker availability.
            # This allows dry-run requests without an installed Docker CLI.

            if ($WhatIfPreference) {
                $null = $PSCmdlet.ShouldProcess(
                    'Docker system',
                    $PwshConfigDockerAction
                )

                return
            }

            # Resolve Docker before prompting.
            # This avoids confirmation requests when Docker is unavailable.

            $PwshConfigDockerCommand = Get-Command `
                -Name 'docker' `
                -CommandType Application `
                -ErrorAction SilentlyContinue |
                Select-Object -First 1

            if (-not $PwshConfigDockerCommand) {
                throw 'Docker CLI was not found. Install Docker and ensure it is available in PATH.'
            }

            if (
                $PSCmdlet.ShouldProcess(
                    'Docker system',
                    $PwshConfigDockerAction
                )
            ) {
                & $PwshConfigDockerCommand.Path `
                    system `
                    prune `
                    --all `
                    --force
            }
        }.GetNewClosure()

        if ($null -eq $PwshConfigDockerCleanBody) {
            throw 'Unable to create the dclean shortcut closure.'
        }

        Set-Item `
            -Path 'Function:\dclean' `
            -Value $PwshConfigDockerCleanBody `
            -Force `
            -ErrorAction Stop

        $PwshConfigDockerRegisteredCount++
    }
    catch {
        $PwshConfigDockerRegistrationErrors.Add('dclean')

        & $PwshConfigDockerDiagnostic `
            -Status 'Warning' `
            -Message (
                "Unable to register Docker shortcut 'dclean': {0}" -f
                $_.Exception.Message
            )
    }
}
else {
    $PwshConfigDockerSkipped.Add('dclean')
}

# ---------------------------------------------------------------------------
# Diagnostics
# ---------------------------------------------------------------------------

if ($PwshConfigDockerSkipped.Count -gt 0) {
    & $PwshConfigDockerDiagnostic `
        -Status 'Info' `
        -Message (
            'Shortcuts preserved because their names are already in use: {0}.' -f
            ($PwshConfigDockerSkipped -join ', ')
        )
}

if ($PwshConfigDockerRegistrationErrors.Count -gt 0) {
    & $PwshConfigDockerDiagnostic `
        -Status 'Warning' `
        -Message (
            'Docker shortcut registration failed for: {0}.' -f
            ($PwshConfigDockerRegistrationErrors -join ', ')
        )
}

if ($PwshConfigDockerRegisteredCount -gt 0) {
    & $PwshConfigDockerDiagnostic `
        -Status 'Loaded' `
        -Message (
            '{0} Docker shortcuts registered. Docker availability will be checked when invoked.' -f
            $PwshConfigDockerRegisteredCount
        )
}
else {
    & $PwshConfigDockerDiagnostic `
        -Status 'Skipped' `
        -Message 'No Docker shortcuts were registered. Existing commands were preserved or registration failed.'
}

# ---------------------------------------------------------------------------
# Cleanup
# ---------------------------------------------------------------------------

# Registered functions retain their own closure state.
# Remove temporary initialization variables without touching
# registered functions or the user's existing environment.

Remove-Variable -Name @(
    'PwshConfigDockerMarker',
    'PwshConfigDockerSkipped',
    'PwshConfigDockerRegistrationErrors',
    'PwshConfigDockerNameFree',
    'PwshConfigDockerShortcuts',
    'PwshConfigDockerShortcutName',
    'PwshConfigDockerPrefix',
    'PwshConfigDockerShortcutBody',
    'PwshConfigDockerExecBody',
    'PwshConfigDockerCleanBody',
    'PwshConfigDockerRegisteredCount',
    'PwshConfigDockerDiagnostic',
    'PwshConfigDockerInvoker'
) -ErrorAction SilentlyContinue
