#Requires -Version 7.0
#Requires -PSEdition Core

<#
.SYNOPSIS
    Installs and configures Bottom using WinGet on Windows.

.DESCRIPTION
    Installs Bottom when it is missing.
    Optionally updates an existing installation.
    Deploys a Catppuccin Mocha configuration.
    Creates a timestamped backup before replacing existing configuration.

.PARAMETER SkipInstall
    Configures Bottom without installing or updating it.

.PARAMETER Update
    Updates Bottom when it is already installed.

.PARAMETER Launch
    Launches Bottom after installation and configuration.

.EXAMPLE
    pwsh -File ./bottom-setup.ps1

.EXAMPLE
    pwsh -File ./bottom-setup.ps1 -Update

.EXAMPLE
    pwsh -File ./bottom-setup.ps1 -SkipInstall -Launch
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

# WinGet exit code for "no applicable update" (0x8A15002B).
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
# Output helpers
# ---------------------------------------------------------------------------

function Write-Status {
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    Write-Host "[INFO] $Message" -ForegroundColor Cyan
}

function Write-Success {
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    Write-Host "[OK]   $Message" -ForegroundColor Green
}

function Write-WarningMessage {
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    Write-Host "[WARN] $Message" -ForegroundColor Yellow
}

# ---------------------------------------------------------------------------
# WinGet
# ---------------------------------------------------------------------------

function Get-WinGetCommand {
    $WinGet = Get-Command winget -ErrorAction SilentlyContinue

    if (-not $WinGet) {
        throw 'WinGet is not available. Install or update App Installer from the Microsoft Store.'
    }

    return $WinGet
}

function Invoke-WinGet {
    param(
        [Parameter(Mandatory)]
        [string[]]$Arguments,

        [int[]]$AllowedExitCodes = @(0)
    )

    $WinGet = Get-WinGetCommand

    Write-Status "Running: winget $($Arguments -join ' ')"

    & $WinGet.Source @Arguments

    $ExitCode = $LASTEXITCODE

    if ($ExitCode -notin $AllowedExitCodes) {
        throw "WinGet failed with exit code $ExitCode."
    }
}

# ---------------------------------------------------------------------------
# Environment
# ---------------------------------------------------------------------------

function Update-SessionPath {
    $MachinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $UserPath = [Environment]::GetEnvironmentVariable('Path', 'User')

    $PathEntries = [System.Collections.Generic.List[string]]::new()

    $KnownPaths = [System.Collections.Generic.HashSet[string]]::new(
        [System.StringComparer]::OrdinalIgnoreCase
    )

    foreach ($Entry in @(
        $env:Path -split ';'
        $MachinePath -split ';'
        $UserPath -split ';'
    )) {
        if ([string]::IsNullOrWhiteSpace($Entry)) {
            continue
        }

        $NormalizedEntry = $Entry.Trim()

        if ($KnownPaths.Add($NormalizedEntry)) {
            $PathEntries.Add($NormalizedEntry)
        }
    }

    $env:Path = $PathEntries -join ';'
}

function Get-BottomConfigDirectory {
    $BaseDirectory = $env:APPDATA

    if ([string]::IsNullOrWhiteSpace($BaseDirectory)) {
        $BaseDirectory = Join-Path $HOME 'AppData\Roaming'
    }

    return Join-Path $BaseDirectory 'bottom'
}

# ---------------------------------------------------------------------------
# Installation
# ---------------------------------------------------------------------------

function Install-Bottom {
    $WinGet = Get-WinGetCommand

    $Existing = Get-Command $script:Executable -ErrorAction SilentlyContinue

    if ($Existing -and -not $Update) {
        Write-Success 'Bottom is already installed.'
        return
    }

    if ($SkipInstall) {
        if (-not $Existing) {
            throw 'Bottom is not installed. Remove -SkipInstall to install it.'
        }

        Write-Status 'Installation skipped.'
        return
    }

    if ($Existing) {
        Write-Status 'Updating Bottom...'

        $Operation = 'upgrade'
    }
    else {
        Write-Status 'Installing Bottom...'

        $Operation = 'install'
    }

    Invoke-WinGet -Arguments @(
        $Operation,
        '--id', $script:PackageId,
        '--exact',
        '--accept-package-agreements',
        '--accept-source-agreements'
    ) -AllowedExitCodes @(
        0,
        $script:WingetNoUpdate
    )

    Update-SessionPath

    $InstalledCommand = Get-Command $script:Executable -ErrorAction SilentlyContinue

    if (-not $InstalledCommand) {
        throw 'WinGet completed, but btm is not available in the current session PATH. Restart PowerShell and verify the installation.'
    }

    Write-Success 'Bottom installation verified.'
}

# ---------------------------------------------------------------------------
# Configuration deployment
# ---------------------------------------------------------------------------

function Set-BottomConfig {
    $ConfigDirectory = Get-BottomConfigDirectory
    $ConfigPath = Join-Path $ConfigDirectory 'bottom.toml'

    if (-not (Test-Path -LiteralPath $ConfigDirectory -PathType Container)) {
        New-Item -ItemType Directory -Path $ConfigDirectory -Force |
            Out-Null
    }

    if (Test-Path -LiteralPath $ConfigPath -PathType Leaf) {
        $ExistingContent = Get-Content -LiteralPath $ConfigPath -Raw

        if ($ExistingContent -ceq $script:ConfigContent) {
            Write-Success 'Bottom configuration is already up to date.'
            return
        }

        $Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $BackupPath = "$ConfigPath.backup-$Timestamp"
        $Suffix = 1

        while (Test-Path -LiteralPath $BackupPath) {
            $BackupPath = "$ConfigPath.backup-$Timestamp-$Suffix"
            $Suffix++
        }

        Copy-Item -LiteralPath $ConfigPath -Destination $BackupPath

        Write-Success "Existing configuration backed up: $BackupPath"
    }

    $Encoding = [System.Text.UTF8Encoding]::new($false)

    [System.IO.File]::WriteAllText(
        $ConfigPath,
        $script:ConfigContent,
        $Encoding
    )

    Write-Success "Bottom configuration deployed: $ConfigPath"
}

# ---------------------------------------------------------------------------
# Launch
# ---------------------------------------------------------------------------

function Start-Bottom {
    $Command = Get-Command $script:Executable -ErrorAction SilentlyContinue

    if (-not $Command) {
        throw 'Cannot launch Bottom because btm is not available.'
    }

    Write-Status 'Launching Bottom...'

    & $Command.Source

    $ExitCode = $LASTEXITCODE

    if ($ExitCode -ne 0) {
        throw "Bottom exited with code $ExitCode."
    }
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

try {
    Install-Bottom

    Set-BottomConfig

    if ($Launch) {
        Start-Bottom
    }

    Write-Success 'Bottom setup completed.'
}
catch {
    Write-Error "Bottom setup failed: $($_.Exception.Message)"
    exit 1
}
