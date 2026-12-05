# ============================================================
# Yazi and Optional Dependencies Installation
# Windows | PowerShell 7+
# ============================================================
#
# Install Yazi and its recommended optional dependencies with
# WinGet, then launch the DuckDB CLI installer.
#
# Existing packages are detected and treated as installed.
# Optional dependency failures produce warnings and continue.
#
# DuckDB documentation:
# https://duckdb.org/docs/2.0/installation?platform=windows&environment=cli
# ============================================================

$ErrorActionPreference = 'Stop'

# ============================================================
# 01. Validate WinGet
# ============================================================

$WinGetCommand = Get-Command winget.exe -ErrorAction SilentlyContinue

if (-not $WinGetCommand) {
    throw 'WinGet was not found. Install or update App Installer, then rerun this script.'
}

$WinGetPath = $WinGetCommand.Source

# ============================================================
# 02. Package Detection
# ============================================================

function Test-WinGetPackageInstalled {
    param(
        [Parameter(Mandatory)]
        [string] $PackageId
    )

    $ListOutput = & $WinGetPath list `
        --id $PackageId `
        --exact `
        --disable-interactivity 2>&1 | Out-String

    # Match the package ID in the WinGet list output.
    # This avoids relying only on the install command's exit code.
    $EscapedPackageId = [regex]::Escape($PackageId)

    return $ListOutput -match "(?i)\b$EscapedPackageId\b"
}

# ============================================================
# 03. Install or Verify a WinGet Package
# ============================================================

function Install-WinGetPackage {
    param(
        [Parameter(Mandatory)]
        [string] $PackageId,

        [switch] $Required
    )

    Write-Host "`nChecking $PackageId..." -ForegroundColor Cyan

    if (Test-WinGetPackageInstalled -PackageId $PackageId) {
        Write-Host "$PackageId is already installed. Skipping." -ForegroundColor Green
        return
    }

    Write-Host "Installing $PackageId..." -ForegroundColor Cyan

    & $WinGetPath install `
        --id $PackageId `
        --exact `
        --source winget `
        --accept-source-agreements `
        --accept-package-agreements `
        --disable-interactivity

    $InstallExitCode = $LASTEXITCODE

    if ($InstallExitCode -eq 0) {
        Write-Host "$PackageId installed successfully." -ForegroundColor Green
        return
    }

    # WinGet may return a non-zero code when a package is already
    # installed and no newer version is available.
    if (Test-WinGetPackageInstalled -PackageId $PackageId) {
        Write-Host "$PackageId is installed. WinGet reported exit code $InstallExitCode, but the package is present." -ForegroundColor Green
        return
    }

    $Message = "Installation failed for $PackageId (exit code $InstallExitCode)."

    if ($Required) {
        throw $Message
    }

    Write-Warning "$Message Continuing with the remaining packages."
}

# ============================================================
# 04. Install Yazi
# ============================================================

Write-Host "`nInstalling or verifying Yazi..." -ForegroundColor Cyan

Install-WinGetPackage -PackageId 'sxyazi.yazi' -Required

# ============================================================
# 05. Install Optional Dependencies
# ============================================================

$Packages = @(
    'Gyan.FFmpeg'
    '7zip.7zip'
    'jqlang.jq'
    'oschwartz10612.Poppler'
    'sharkdp.fd'
    'BurntSushi.ripgrep.MSVC'
    'junegunn.fzf'
    'ajeetdsouza.zoxide'
    'linebender.resvg'
    'ImageMagick.ImageMagick'
    'OliverBetz.ExifTool'
)

foreach ($PackageId in $Packages) {
    Install-WinGetPackage -PackageId $PackageId
}

foreach ($PackageId in $Packages) {
    Install-WinGetPackage -PackageId $PackageId
}

# ============================================================
# 06. Launch DuckDB CLI Installer
# ============================================================

Write-Host "`nStarting the DuckDB CLI installer..." -ForegroundColor Cyan

$PowerShellCommand = Get-Command pwsh.exe -ErrorAction SilentlyContinue

if (-not $PowerShellCommand) {
    Write-Warning 'PowerShell 7 (pwsh.exe) was not found. DuckDB installer was not launched.'
}
else {
    $DuckDBCommand = 'irm https://install.duckdb.org/install.ps1 | iex'

    # Encode the command to avoid quoting and pipeline parsing issues
    # when launching a separate PowerShell process.
    $EncodedCommand = [Convert]::ToBase64String(
        [Text.Encoding]::Unicode.GetBytes($DuckDBCommand)
    )

    Start-Process -FilePath $PowerShellCommand.Source -ArgumentList @(
        '-NoExit'
        '-ExecutionPolicy'
        'Bypass'
        '-EncodedCommand'
        $EncodedCommand
    )

    Write-Host 'DuckDB installer launched in a separate PowerShell 7 window.' -ForegroundColor Green
}

# ============================================================
# 07. Complete
# ============================================================

Write-Host "`nYazi and dependency checks completed." -ForegroundColor Green

