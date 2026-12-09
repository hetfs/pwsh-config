#Requires -Version 7.0

<#
.SYNOPSIS
    Installs and configures Bottom (btm) across Windows, macOS, and Linux.

.DESCRIPTION
    Detects the operating system and available package manager.
    Installs Bottom when it is missing.
    Optionally updates an existing installation.
    Deploys a Catppuccin Mocha configuration.
    Creates a timestamped backup before replacing existing configuration.

.PARAMETER SkipInstall
    Configures Bottom without installing it.

.PARAMETER Update
    Updates Bottom when it is already installed.

.PARAMETER Launch
    Launches Bottom after installation and configuration.

.EXAMPLE
    pwsh -File ./install.ps1

.EXAMPLE
    pwsh -File ./install.ps1 -Update

.EXAMPLE
    pwsh -File ./install.ps1 -SkipInstall -Launch
#>

[CmdletBinding()]
param(
    [switch]$SkipInstall,
    [switch]$Update,
    [switch]$Launch
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

$script:PackageId = 'Clement.bottom'
$script:Executable = 'btm'

# winget exit code for "no applicable update" (0x8A15002B)
$script:WingetNoUpdate = -1978335189

$script:ConfigContent = @'
# Bottom configuration
# HETFS LTD | Catppuccin Mocha

[flags]
rate = "1s"
temperature_type = "c"
group_processes = true
process_command = true

[cpu]
default = "average"

[styles.tables]
headers = { color = "#cba6f7", bold = true }

[styles.graphs]
graph_color = "#89b4fa"
legend_text = { color = "#bac2de" }

[styles.widgets]
border_color = "#45475a"
selected_border_color = "#cba6f7"
widget_title = { color = "#cba6f7" }
text = { color = "#cdd6f4" }
selected_text = { color = "#1e1e2e", bg_color = "#cba6f7" }
disabled_text = { color = "#6c7086" }

[[row]]
ratio = 30

[[row.child]]
type = "cpu"

[[row]]
ratio = 40

[[row.child]]
ratio = 4
type = "mem"

[[row.child]]
ratio = 3

[[row.child.child]]
type = "temp"

[[row.child.child]]
type = "disk"

[[row]]
ratio = 30

[[row.child]]
type = "net"

[[row.child]]
type = "proc"
default = true
'@

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

function Write-Status {
    param([Parameter(Mandatory)][string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor Cyan
}

function Write-Success {
    param([Parameter(Mandatory)][string]$Message)
    Write-Host "[OK]   $Message" -ForegroundColor Green
}

function Write-WarningMessage {
    param([Parameter(Mandatory)][string]$Message)
    Write-Host "[WARN] $Message" -ForegroundColor Yellow
}

function Invoke-NativeCommand {
    param(
        [Parameter(Mandatory)]
        [string]$Command,

        [string[]]$Arguments = @(),

        [int[]]$AllowedExitCodes = @(0)
    )

    if (-not (Get-Command $Command -ErrorAction SilentlyContinue)) {
        throw "Required command not found: $Command"
    }

    & $Command @Arguments

    if ($LASTEXITCODE -notin $AllowedExitCodes) {
        throw "Command failed with exit code ${LASTEXITCODE}: $Command"
    }
}

function Invoke-WithSudo {
    param(
        [Parameter(Mandatory)]
        [string]$Command,

        [string[]]$Arguments = @()
    )

    # Already root (containers, CI): run directly.
    if ((& id -u) -eq '0') {
        Invoke-NativeCommand -Command $Command -Arguments $Arguments
        return
    }

    if (Get-Command sudo -ErrorAction SilentlyContinue) {
        Invoke-NativeCommand -Command 'sudo' -Arguments (@($Command) + $Arguments)
        return
    }

    if (Test-Path '/usr/bin/pkexec') {
        Invoke-NativeCommand -Command 'pkexec' -Arguments (@($Command) + $Arguments)
        return
    }

    throw "Administrative privileges are required to run $Command."
}

function Update-SessionPath {
    if ($IsWindows) {
        $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
        $user = [Environment]::GetEnvironmentVariable('Path', 'User')
        $env:Path = (@($machine, $user) | Where-Object { $_ }) -join ';'
    }
}

# ---------------------------------------------------------------------------
# Platform detection
# ---------------------------------------------------------------------------

function Get-Platform {
    if ($IsWindows) { return 'Windows' }
    if ($IsMacOS)   { return 'macOS' }
    if ($IsLinux)   { return 'Linux' }

    throw 'Unsupported operating system.'
}

# ---------------------------------------------------------------------------
# Installation
# ---------------------------------------------------------------------------

function Install-Bottom {
    $platform = Get-Platform

    Write-Status "Detected platform: $platform"

    $existing = Get-Command $script:Executable -ErrorAction SilentlyContinue

    if ($existing -and -not $Update) {
        Write-Success 'Bottom is already installed.'
        return
    }

    if ($SkipInstall) {
        if (-not $existing) {
            throw 'Bottom is not installed. Remove -SkipInstall to install it.'
        }

        return
    }

    if ($existing) {
        Write-Status 'Updating Bottom...'
    }
    else {
        Write-Status 'Installing Bottom...'
    }

    switch ($platform) {
        'Windows' {
            if (Get-Command winget -ErrorAction SilentlyContinue) {
                $operation = if ($existing) { 'upgrade' } else { 'install' }

                Invoke-NativeCommand -Command 'winget' -Arguments @(
                    $operation,
                    '--id', $script:PackageId,
                    '--exact',
                    '--accept-package-agreements',
                    '--accept-source-agreements'
                ) -AllowedExitCodes @(0, $script:WingetNoUpdate)
            }
            elseif (Get-Command scoop -ErrorAction SilentlyContinue) {
                $operation = if ($existing) { 'update' } else { 'in
