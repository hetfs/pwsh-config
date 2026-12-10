#Requires -Version 7.0
#Requires -PSEdition Core

<#
.SYNOPSIS
    Installs, configures, and optionally reinstalls Fastfetch using WinGet.

.DESCRIPTION
    Windows-only, idempotent Fastfetch installation workflow.

    Responsibilities:
      - Verify that WinGet is available when installation is required.
      - Install Fastfetch when it is missing.
      - Optionally uninstall and reinstall Fastfetch.
      - Deploy the repository Fastfetch configuration.
      - Back up existing configuration before replacement.
      - Verify configuration deployment using SHA-256.
      - Preserve unrelated files in the configuration directory.

    Configuration source:
      config/fastfetch/config.jsonc

    Configuration destination:
      $HOME/.config/fastfetch/config.jsonc

    XDG_CONFIG_HOME takes precedence when defined.

.PARAMETER SkipInstall
    Skip application installation.

.PARAMETER SkipConfigure
    Skip configuration deployment.

.PARAMETER Reinstall
    Uninstall the existing package via WinGet, then install it again.

.PARAMETER ConfigPath
    Override the repository configuration source.

.EXAMPLE
    ./scripts/install-fastfetch.ps1

.EXAMPLE
    ./scripts/install-fastfetch.ps1 -Reinstall

.EXAMPLE
    ./scripts/install-fastfetch.ps1 -SkipInstall

.EXAMPLE
    ./scripts/install-fastfetch.ps1 -SkipConfigure

.EXAMPLE
    ./scripts/install-fastfetch.ps1 -WhatIf

.NOTES
    Requires Windows and PowerShell 7.0 or newer.
    Requires WinGet (App Installer) when installation is required.

    Repository:
      https://github.com/hetfs/pwsh-config

    Fastfetch:
      https://github.com/fastfetch-cli/fastfetch
#>

[CmdletBinding(
    SupportsShouldProcess = $true,
    ConfirmImpact = 'Medium'
)]
param(
    [switch]$SkipInstall,

    [switch]$SkipConfigure,

    [switch]$Reinstall,

    [ValidateNotNullOrEmpty()]
    [string]$ConfigPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Platform validation
# ---------------------------------------------------------------------------

if (-not $IsWindows) {
    throw 'This script supports Windows only.'
}

if ($SkipInstall -and $Reinstall) {
    throw 'The -SkipInstall and -Reinstall parameters cannot be used together.'
}

# ---------------------------------------------------------------------------
# Script metadata
# ---------------------------------------------------------------------------

$script:ToolName = 'Fastfetch'
$script:RepositoryRoot = Split-Path $PSScriptRoot -Parent
$script:FastfetchPackage = 'Fastfetch-cli.Fastfetch'

$script:DefaultConfigPath = Join-Path `
    $script:RepositoryRoot `
    'config/fastfetch/config.jsonc'

$script:ConfigRoot = if (
    -not [string]::IsNullOrWhiteSpace($env:XDG_CONFIG_HOME)
) {
    $env:XDG_CONFIG_HOME
}
else {
    Join-Path $HOME '.config'
}

$script:ConfigDirectory = Join-Path $script:ConfigRoot 'fastfetch'

$script:ConfigDestination = Join-Path `
    $script:ConfigDirectory `
    'config.jsonc'

# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------

function Write-InstallMessage {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message,

        [ValidateSet('Info', 'Success', 'Warning', 'Error')]
        [string]$Level = 'Info'
    )

    $Color = switch ($Level) {
        'Success' { 'Green' }
        'Warning' { 'Yellow' }
        'Error'   { 'Red' }
        default   { 'Cyan' }
    }

    Write-Host "[$script:ToolName] $Message" -ForegroundColor $Color
}

# ---------------------------------------------------------------------------
# Executable discovery
# ---------------------------------------------------------------------------

function Get-Application {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    Get-Command `
        -Name $Name `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

function Invoke-NativeCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Command,

        [string[]]$Arguments = @()
    )

    $Application = Get-Application -Name $Command

    if (-not $Application) {
        throw "Required executable '$Command' was not found."
    }

    Write-Verbose (
        'Executing: {0} {1}' -f
        $Application.Source,
        ($Arguments -join ' ')
    )

    & $Application.Source @Arguments

    $ExitCode = $LASTEXITCODE

    if ($null -eq $ExitCode -or $ExitCode -ne 0) {
        throw "Command '$Command' failed with exit code $ExitCode."
    }
}

# ---------------------------------------------------------------------------
# WinGet validation
# ---------------------------------------------------------------------------

function Assert-WinGetAvailable {
    [CmdletBinding()]
    param()

    if (-not (Get-Application -Name 'winget')) {
        throw (
            'WinGet was not found in PATH. Install App Installer from the ' +
            'Microsoft Store, or install Fastfetch manually.'
        )
    }
}

# ---------------------------------------------------------------------------
# WinGet arguments
# ---------------------------------------------------------------------------

function Get-WinGetArguments {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Install', 'Uninstall')]
        [string]$Operation
    )

    $Id = $script:FastfetchPackage

    if ($Operation -eq 'Install') {
        return @(
            'install',
            '--id', $Id,
            '--exact',
            '--accept-package-agreements',
            '--accept-source-agreements',
            '--disable-interactivity'
        )
    }

    return @(
        'uninstall',
        '--id', $Id,
        '--exact',
        '--disable-interactivity'
    )
}

# ---------------------------------------------------------------------------
# WinGet invocation
# ---------------------------------------------------------------------------

function Invoke-WinGet {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Install', 'Uninstall')]
        [string]$Operation
    )

    $Arguments = @(Get-WinGetArguments -Operation $Operation)

    Invoke-NativeCommand -Command 'winget' -Arguments $Arguments
}

# ---------------------------------------------------------------------------
# Application installation
# ---------------------------------------------------------------------------

function Install-Fastfetch {
    [CmdletBinding()]
    param()

    $Existing = Get-Application -Name 'fastfetch'

    if ($Existing -and -not $Reinstall) {
        Write-InstallMessage `
            -Message "Fastfetch is already available: $($Existing.Source)" `
            -Level Success

        return 'AlreadyInstalled'
    }

    Assert-WinGetAvailable

    if ($Existing -and $Reinstall) {
        $Target = "winget: $($script:FastfetchPackage)"

        if ($PSCmdlet.ShouldProcess(
            $Target,
            'Uninstall existing Fastfetch package'
        )) {
            Write-InstallMessage `
                -Message 'Removing existing Fastfetch installation...'

            Invoke-WinGet -Operation Uninstall
        }
        else {
            return 'ReinstallSkipped'
        }
    }

    $Target = "winget: $($script:FastfetchPackage)"

    if (-not $PSCmdlet.ShouldProcess($Target, 'Install Fastfetch')) {
        return 'InstallSkipped'
    }

    Write-InstallMessage -Message 'Installing Fastfetch using WinGet...'

    Invoke-WinGet -Operation Install

    # Allow time for the installed executable to become available.
    $Installed = $null

    for ($Attempt = 0; $Attempt -lt 10; $Attempt++) {
        $Installed = Get-Application -Name 'fastfetch'

        if ($Installed) {
            break
        }

        Start-Sleep -Milliseconds 500
    }

    if (-not $Installed) {
        throw (
            'WinGet completed, but Fastfetch is not available in PATH. ' +
            'Restart the terminal and verify the installation.'
        )
    }

    Write-InstallMessage `
        -Message "Installed: $($Installed.Source)" `
        -Level Success

    return 'Installed'
}

# ---------------------------------------------------------------------------
# Configuration source
# ---------------------------------------------------------------------------

function Get-ConfigurationSource {
    [CmdletBinding()]
    param()

    $Source = if ($ConfigPath) {
        $ConfigPath
    }
    else {
        $script:DefaultConfigPath
    }

    if (-not [IO.Path]::IsPathRooted($Source)) {
        $Source = Join-Path $script:RepositoryRoot $Source
    }

    if (-not (Test-Path -LiteralPath $Source -PathType Leaf)) {
        throw "Configuration source does not exist: $Source"
    }

    return (Resolve-Path -LiteralPath $Source).Path
}

# ---------------------------------------------------------------------------
# Configuration backup
# ---------------------------------------------------------------------------

function Backup-FastfetchConfiguration {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
    $BackupPath = "$Path.backup-$Timestamp"
    $Suffix = 1

    while (Test-Path -LiteralPath $BackupPath) {
        $BackupPath = "$Path.backup-$Timestamp-$Suffix"
        $Suffix++
    }

    Copy-Item `
        -LiteralPath $Path `
        -Destination $BackupPath `
        -ErrorAction Stop

    $OriginalHash = (Get-FileHash `
        -LiteralPath $Path `
        -Algorithm SHA256).Hash

    $BackupHash = (Get-FileHash `
        -LiteralPath $BackupPath `
        -Algorithm SHA256).Hash

    if ($OriginalHash -ne $BackupHash) {
        throw "Configuration backup verification failed: $BackupPath"
    }

    Write-InstallMessage `
        -Message "Backup created: $BackupPath" `
        -Level Success

    return $BackupPath
}

# ---------------------------------------------------------------------------
# Configuration deployment
# ---------------------------------------------------------------------------

function Set-FastfetchConfiguration {
    [CmdletBinding()]
    param()

    $Source = Get-ConfigurationSource
    $Destination = $script:ConfigDestination

    if (Test-Path -LiteralPath $Destination -PathType Container) {
        throw (
            'Configuration destination is a directory, not a file: ' +
            $Destination
        )
    }

    $SourceHash = (Get-FileHash `
        -LiteralPath $Source `
        -Algorithm SHA256).Hash

    $DestinationExists = Test-Path `
        -LiteralPath $Destination `
        -PathType Leaf

    if ($DestinationExists) {
        $DestinationHash = (Get-FileHash `
            -LiteralPath $Destination `
            -Algorithm SHA256).Hash

        if ($SourceHash -eq $DestinationHash) {
            Write-InstallMessage `
                -Message 'Configuration is already up to date.' `
                -Level Success

            return 'Unchanged'
        }
    }

    $Action = if ($DestinationExists) {
        'Back up and replace existing Fastfetch configuration'
    }
    else {
        'Create Fastfetch configuration'
    }

    if (-not $PSCmdlet.ShouldProcess($Destination, $Action)) {
        return 'DeploymentSkipped'
    }

    if (-not (Test-Path -LiteralPath $script:ConfigDirectory -PathType Container)) {
        New-Item `
            -Path $script:ConfigDirectory `
            -ItemType Directory `
            -Force |
            Out-Null
    }

    if ($DestinationExists) {
        Backup-FastfetchConfiguration -Path $Destination | Out-Null
    }

    $TemporaryPath = Join-Path `
        $script:ConfigDirectory `
        ".config-$([guid]::NewGuid().ToString('N')).tmp"

    try {
        Copy-Item `
            -LiteralPath $Source `
            -Destination $TemporaryPath `
            -ErrorAction Stop

        $TemporaryHash = (Get-FileHash `
            -LiteralPath $TemporaryPath `
            -Algorithm SHA256).Hash

        if ($TemporaryHash -ne $SourceHash) {
            throw 'Temporary configuration verification failed.'
        }

        Move-Item `
            -LiteralPath $TemporaryPath `
            -Destination $Destination `
            -Force `
            -ErrorAction Stop

        $DeployedHash = (Get-FileHash `
            -LiteralPath $Destination `
            -Algorithm SHA256).Hash

        if ($DeployedHash -ne $SourceHash) {
            throw 'Deployed configuration verification failed.'
        }
    }
    finally {
        if (Test-Path -LiteralPath $TemporaryPath) {
            Remove-Item -LiteralPath $TemporaryPath -Force
        }
    }

    Write-InstallMessage `
        -Message "Configuration installed: $Destination" `
        -Level Success

    return 'Configured'
}

# ---------------------------------------------------------------------------
# Version detection
# ---------------------------------------------------------------------------

function Get-FastfetchVersion {
    [CmdletBinding()]
    param()

    $Application = Get-Application -Name 'fastfetch'

    if (-not $Application) {
        return 'Not installed'
    }

    $Output = & $Application.Source --version 2>&1
    $ExitCode = $LASTEXITCODE

    if ($null -eq $ExitCode -or $ExitCode -ne 0) {
        return 'Unable to determine version'
    }

    return ($Output | Out-String).Trim()
}

# ---------------------------------------------------------------------------
# Main execution
# ---------------------------------------------------------------------------

$InstallationStatus = 'Skipped'
$ConfigurationStatus = 'Skipped'

try {
    Write-Host ''

    Write-InstallMessage -Message 'Starting setup on Windows.'

    if (-not $SkipInstall) {
        $InstallationStatus = Install-Fastfetch
    }

    if (-not $SkipConfigure) {
        $ConfigurationStatus = Set-FastfetchConfiguration
    }

    $Application = Get-Application -Name 'fastfetch'
    $Version = Get-FastfetchVersion

    Write-Host ''

    Write-InstallMessage -Message 'Setup summary'

    $Result = [PSCustomObject]@{
        Platform = 'Windows'
        Installation = $InstallationStatus
        Configuration = $ConfigurationStatus
        FastfetchAvailable = [bool]$Application
        Version = $Version
        ConfigurationSource = if ($SkipConfigure) {
            $null
        }
        else {
            Get-ConfigurationSource
        }
        ConfigurationTarget = if ($SkipConfigure) {
            $null
        }
        else {
            $script:ConfigDestination
        }
    }

    $Result | Format-List

    if ($Application -and -not $SkipConfigure) {
        Write-InstallMessage `
            -Message 'Run fastfetch to display your system information.' `
            -Level Success
    }
}
catch {
    Write-InstallMessage `
        -Message $_.Exception.Message `
        -Level Error

    Write-Verbose $_.ScriptStackTrace

    exit 1
}
