#Requires -Version 7.0

<#
.SYNOPSIS
Install and configure BAT on Windows.

.DESCRIPTION
Installs BAT through WinGet when necessary.

Creates the personal BAT configuration at:
$HOME\.config\bat\config

Installs the Catppuccin Mocha theme and rebuilds BAT's theme cache.

Configures:
BAT_CONFIG_PATH
BAT_CONFIG_DIR

Run:
.\bat-setup.ps1
#>

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Paths and package
# ---------------------------------------------------------------------------

$PackageId = 'sharkdp.bat'

$BatConfigDirectory = Join-Path $HOME '.config\bat'
$BatConfigPath = Join-Path $BatConfigDirectory 'config'
$BatThemesDirectory = Join-Path $BatConfigDirectory 'themes'

$BatThemeName = 'Catppuccin Mocha'
$BatThemeFile = Join-Path $BatThemesDirectory 'Catppuccin Mocha.tmTheme'

$BatThemeUrl = 'https://raw.githubusercontent.com/catppuccin/bat/main/themes/Catppuccin%20Mocha.tmTheme'

# ---------------------------------------------------------------------------
# Personal BAT configuration
# ---------------------------------------------------------------------------

$ConfigContent = @'
# =======================================================
# bat configuration file for Windows
# Repository: https://github.com/sharkdp/bat
# Documentation: https://github.com/sharkdp/bat#configuration-file
# Theme: Catppuccin Mocha
# =======================================================

# ──────────────────────────────────────────────────────
# Core Behavior
# ──────────────────────────────────────────────────────
--paging=auto
--color=auto

# ──────────────────────────────────────────────────────
# Git Integration
# ──────────────────────────────────────────────────────
--diff-context=3

# ──────────────────────────────────────────────────────
# Display Style
# ──────────────────────────────────────────────────────
--style=numbers,changes,header,grid
--wrap=auto

# ──────────────────────────────────────────────────────
# Theme
# ──────────────────────────────────────────────────────
--theme="Catppuccin Mocha"

# ──────────────────────────────────────────────────────
# Syntax Mapping
# ──────────────────────────────────────────────────────
--map-syntax=".ignore:Gitignore"
--map-syntax="*.conf:INI"
--map-syntax="*.env:INI"
--map-syntax="Dockerfile*:Dockerfile"
--map-syntax="Jenkinsfile*:Groovy"
--map-syntax="Makefile:Makefile"
--map-syntax="*.mk:Makefile"
'@

# ---------------------------------------------------------------------------
# Command detection
# ---------------------------------------------------------------------------

function Get-BatExecutable {
    foreach ($Name in @('bat', 'batcat')) {
        $Command = Get-Command -Name $Name `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -ne $Command) {
            return $Command.Source
        }
    }

    return $null
}

function Test-WinGetAvailable {
    $Command = Get-Command -Name 'winget' `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    return $null -ne $Command
}

# ---------------------------------------------------------------------------
# Configure BAT environment variables
# ---------------------------------------------------------------------------

function Set-BatEnvironment {
    $EnvironmentSettings = @{
        BAT_CONFIG_PATH = $BatConfigPath
        BAT_CONFIG_DIR  = $BatConfigDirectory
    }

    foreach ($Name in $EnvironmentSettings.Keys) {
        $Value = $EnvironmentSettings[$Name]

        Set-Item -Path "Env:$Name" -Value $Value

        [Environment]::SetEnvironmentVariable(
            $Name,
            $Value,
            [EnvironmentVariableTarget]::User
        )
    }

    Microsoft.PowerShell.Utility\Write-Host `
        'BAT environment variables configured.'
}

# ---------------------------------------------------------------------------
# Write personal BAT configuration
# ---------------------------------------------------------------------------

function Set-BatConfiguration {
    $null = New-Item -ItemType Directory `
        -Path $BatConfigDirectory `
        -Force

    $ExistingContent = $null

    if (Test-Path -LiteralPath $BatConfigPath -PathType Leaf) {
        $ExistingContent = Get-Content `
            -LiteralPath $BatConfigPath `
            -Raw
    }

    if ($ExistingContent -and
        $ExistingContent.TrimEnd() -eq $ConfigContent.TrimEnd()) {
        Microsoft.PowerShell.Utility\Write-Host `
            'Personal BAT configuration is up to date.'

        return
    }

    Set-Content -LiteralPath $BatConfigPath `
        -Value $ConfigContent `
        -Encoding utf8

    Microsoft.PowerShell.Utility\Write-Host `
        'Personal BAT configuration updated.'
}

# ---------------------------------------------------------------------------
# Install BAT when missing
# ---------------------------------------------------------------------------

function Install-Bat {
    if (Get-BatExecutable) {
        Microsoft.PowerShell.Utility\Write-Host `
            'BAT is already installed. Skipping installation.'

        return
    }

    if (-not (Test-WinGetAvailable)) {
        throw 'WinGet was not found. Install or repair WinGet first.'
    }

    Microsoft.PowerShell.Utility\Write-Host `
        'Installing BAT through WinGet...'

    & winget install `
        --id $PackageId `
        --exact `
        --source winget `
        --accept-source-agreements `
        --accept-package-agreements `
        --disable-interactivity

    if ($LASTEXITCODE -ne 0) {
        throw "WinGet failed to install BAT. Exit code: $LASTEXITCODE"
    }
}

# ---------------------------------------------------------------------------
# Install Catppuccin Mocha theme
# ---------------------------------------------------------------------------

function Install-BatTheme {
    $null = New-Item -ItemType Directory `
        -Path $BatThemesDirectory `
        -Force

    Microsoft.PowerShell.Utility\Write-Host `
        'Installing Catppuccin Mocha theme...'

    $TemporaryThemePath = Join-Path $BatThemesDirectory `
        'Catppuccin Mocha.tmTheme.download'

    try {
        Invoke-WebRequest `
            -Uri $BatThemeUrl `
            -OutFile $TemporaryThemePath

        if (-not (Test-Path -LiteralPath $TemporaryThemePath -PathType Leaf)) {
            throw 'Theme download did not create the expected file.'
        }

        $ThemeFile = Get-Item -LiteralPath $TemporaryThemePath

        if ($ThemeFile.Length -lt 1000) {
            throw 'Downloaded theme file is unexpectedly small.'
        }

        Move-Item -LiteralPath $TemporaryThemePath `
            -Destination $BatThemeFile `
            -Force

        Microsoft.PowerShell.Utility\Write-Host `
            'Catppuccin Mocha theme installed.'
    }
    finally {
        if (Test-Path -LiteralPath $TemporaryThemePath) {
            Remove-Item -LiteralPath $TemporaryThemePath `
                -Force `
                -ErrorAction SilentlyContinue
        }
    }
}

# ---------------------------------------------------------------------------
# Rebuild and verify BAT theme cache
# ---------------------------------------------------------------------------

function Build-BatThemeCache {
    param(
        [Parameter(Mandatory)]
        [string] $BatExecutable
    )

    Microsoft.PowerShell.Utility\Write-Host `
        'Rebuilding BAT theme cache...'

    & $BatExecutable cache --build

    if ($LASTEXITCODE -ne 0) {
        throw "BAT theme cache build failed. Exit code: $LASTEXITCODE"
    }

    $AvailableThemes = & $BatExecutable --list-themes

    if ($LASTEXITCODE -ne 0) {
        throw 'Could not retrieve BAT theme list.'
    }

    $ThemeFound = $false

    foreach ($Line in $AvailableThemes) {
        if ([string]$Line -match '^\s*Catppuccin Mocha\s*$') {
            $ThemeFound = $true
            break
        }
    }

    if (-not $ThemeFound) {
        throw "Theme '$BatThemeName' was not found after rebuilding the cache."
    }

    Microsoft.PowerShell.Utility\Write-Host `
        'Catppuccin Mocha theme verified.'
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

if (-not $IsWindows) {
    throw 'This script is intended for Windows.'
}

Set-BatEnvironment
Set-BatConfiguration

Install-Bat

$BatExecutable = Get-BatExecutable

if (-not $BatExecutable) {
    Microsoft.PowerShell.Utility\Write-Warning `
        'BAT is not available in the current PATH.'

    Microsoft.PowerShell.Utility\Write-Warning `
        'Open a new PowerShell session and run this script again.'

    return
}

Install-BatTheme
Build-BatThemeCache -BatExecutable $BatExecutable

Microsoft.PowerShell.Utility\Write-Host ''
Microsoft.PowerShell.Utility\Write-Host 'BAT executable:'
Microsoft.PowerShell.Utility\Write-Host $BatExecutable

& $BatExecutable --version

if ($LASTEXITCODE -ne 0) {
    throw 'BAT version verification failed.'
}

Microsoft.PowerShell.Utility\Write-Host ''
Microsoft.PowerShell.Utility\Write-Host 'BAT setup completed.'
Microsoft.PowerShell.Utility\Write-Host "Config: $BatConfigPath"
Microsoft.PowerShell.Utility\Write-Host "Theme: $BatThemeName"

