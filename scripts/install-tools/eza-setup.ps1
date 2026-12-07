# scripts/install-tools/setup-eza.ps1
# Install eza with WinGet and configure a Catppuccin theme.
# PowerShell 7+ / Windows
#
# Examples:
#   .\scripts\install-tools\setup-eza.ps1
#   .\scripts\install-tools\setup-eza.ps1 -Flavor macchiato
#   .\scripts\install-tools\setup-eza.ps1 -Upgrade
#   .\scripts\install-tools\setup-eza.ps1 -Force
#   .\scripts\install-tools\setup-eza.ps1 -Flavor macchiato -Force
#   .\scripts\install-tools\setup-eza.ps1 -WhatIf

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [ValidateSet('latte', 'frappe', 'macchiato', 'mocha')]
    [string] $Flavor = 'mocha',

    [switch] $Upgrade,

    [switch] $Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

$PackageId = 'eza-community.eza'

$ThemeName = "catppuccin-$Flavor"
$ThemeUri = "https://raw.githubusercontent.com/eza-community/eza-themes/main/themes/$ThemeName.yml"

$ConfigDirectory = Join-Path $HOME '.config\eza'
$ThemePath = Join-Path $ConfigDirectory 'theme.yml'

# WinGet exit code 0x8A15002B:
# No applicable upgrade was found.
$WinGetNoUpgradeExitCode = -1978335189

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

function Test-CommandAvailable {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Name
    )

    return [bool](
        Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1
    )
}

function Test-WinGetPackageInstalled {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Id
    )

    $Output = & winget list --id $Id --exact --accept-source-agreements 2>&1
    $ExitCode = $LASTEXITCODE

    if ($ExitCode -ne 0) {
        return $false
    }

    $OutputText = $Output -join "`n"

    return $OutputText -match [regex]::Escape($Id)
}

function Install-EzaTheme {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Uri,

        [Parameter(Mandatory)]
        [string] $Destination,

        [Parameter(Mandatory)]
        [string] $Name
    )

    $DestinationDirectory = Split-Path -Path $Destination -Parent

    $DownloadPath = Join-Path ([System.IO.Path]::GetTempPath()) (
        'eza-theme-{0}.yml' -f [guid]::NewGuid().ToString('N')
    )

    try {
        Write-Host "Downloading $Name..."

        Invoke-WebRequest -Uri $Uri -OutFile $DownloadPath

        if (-not (Test-Path -LiteralPath $DownloadPath -PathType Leaf)) {
            throw 'The downloaded theme file was not created.'
        }

        if ((Get-Item -LiteralPath $DownloadPath).Length -eq 0) {
            throw 'The downloaded theme file is empty.'
        }

        $ThemeContent = Get-Content -LiteralPath $DownloadPath -Raw

        if ($ThemeContent -notmatch '(?m)^filekinds:') {
            throw 'The downloaded file does not appear to be a valid eza theme.'
        }

        if (-not (Test-Path -LiteralPath $DestinationDirectory -PathType Container)) {
            New-Item -ItemType Directory -Path $DestinationDirectory -Force |
                Out-Null
        }

        if (Test-Path -LiteralPath $Destination -PathType Leaf) {
            Move-Item -LiteralPath $DownloadPath -Destination $Destination -Force
        }
        else {
            Move-Item -LiteralPath $DownloadPath -Destination $Destination
        }

        Write-Host "Installed theme: $Name"
    }
    finally {
        Remove-Item -LiteralPath $DownloadPath -Force -ErrorAction SilentlyContinue
    }
}

# ---------------------------------------------------------------------------
# Prerequisites
# ---------------------------------------------------------------------------

if ($PSVersionTable.PSVersion.Major -lt 7) {
    throw 'This script requires PowerShell 7 or later.'
}

if (-not (Test-CommandAvailable -Name 'winget')) {
    throw 'WinGet was not found. Install or update App Installer, then retry.'
}

# ---------------------------------------------------------------------------
# Install or upgrade eza
# ---------------------------------------------------------------------------

$PackageInstalled = Test-WinGetPackageInstalled -Id $PackageId

if (-not $PackageInstalled) {
    if ($PSCmdlet.ShouldProcess($PackageId, 'Install eza with WinGet')) {
        & winget install --exact --id $PackageId `
            --accept-package-agreements `
            --accept-source-agreements

        $WinGetExitCode = $LASTEXITCODE

        if ($WinGetExitCode -ne 0) {
            throw "WinGet failed to install $PackageId (exit code $WinGetExitCode)."
        }

        Write-Host 'eza installation completed.'
    }
}
elseif ($Upgrade) {
    if ($PSCmdlet.ShouldProcess($PackageId, 'Upgrade eza with WinGet')) {
        & winget upgrade --exact --id $PackageId `
            --accept-package-agreements `
            --accept-source-agreements

        $WinGetExitCode = $LASTEXITCODE

        if ($WinGetExitCode -eq 0) {
            Write-Host 'eza upgrade completed.'
        }
        elseif ($WinGetExitCode -eq $WinGetNoUpgradeExitCode) {
            Write-Host 'eza is already up to date. No upgrade is available.'
        }
        else {
            throw "WinGet failed to upgrade $PackageId (exit code $WinGetExitCode)."
        }
    }
}
else {
    Write-Host 'eza is already installed through WinGet. Skipping installation.'
    Write-Host 'Use -Upgrade to check for and install an available update.'
}

# ---------------------------------------------------------------------------
# Catppuccin theme
# ---------------------------------------------------------------------------

if (Test-Path -LiteralPath $ThemePath -PathType Leaf) {
    if (-not $Force) {
        Write-Host "Existing theme preserved: $ThemePath"
        Write-Host 'Use -Force to replace it with the selected Catppuccin theme.'
    }
    elseif ($PSCmdlet.ShouldProcess($ThemePath, "Replace with $ThemeName")) {
        Install-EzaTheme -Uri $ThemeUri -Destination $ThemePath -Name $ThemeName
    }
}
else {
    if ($PSCmdlet.ShouldProcess($ThemePath, "Install $ThemeName")) {
        Install-EzaTheme -Uri $ThemeUri -Destination $ThemePath -Name $ThemeName
    }
}

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------

Write-Host ''
Write-Host 'eza setup finished.'
Write-Host "Selected theme: $ThemeName"
Write-Host "Config folder:  $ConfigDirectory"
Write-Host "Theme file:     $ThemePath"
Write-Host ''
Write-Host 'The profile module sets EZA_CONFIG_DIR for future PowerShell sessions.'
Write-Host 'Reload your profile or open a new PowerShell session to use the theme.'
