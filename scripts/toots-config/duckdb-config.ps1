# ============================================================
# DuckDB Yazi Plugin - Manual Installation
# Windows | PowerShell 7+
# ============================================================
#
# Responsibilities:
#   - Download the official DuckDB Yazi plugin main.lua
#   - Install it into the active Yazi configuration
#   - Verify the installed plugin file
#
# Destination:
#   $env:YAZI_CONFIG_HOME\plugins\duckdb.yazi\main.lua
#
# No DuckDB installation.
# No ya pack.
# No package installation.
# No .duckdbrc deployment.
# No hardcoded absolute paths.
# ============================================================

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'


# ============================================================
# 00. Configuration
# ============================================================

$PluginName = 'duckdb.yazi'

$PluginSource = 'https://raw.githubusercontent.com/wylie102/duckdb.yazi/main/main.lua'


# ============================================================
# 01. Resolve Yazi Configuration
# ============================================================

if ([string]::IsNullOrWhiteSpace($env:YAZI_CONFIG_HOME)) {
    throw @'
YAZI_CONFIG_HOME is not set.

Set YAZI_CONFIG_HOME to your active Yazi configuration directory,
then run this script again.
'@
}

$YaziConfigHome = $env:YAZI_CONFIG_HOME

$PluginDirectory = Join-Path `
    -Path $YaziConfigHome `
    -ChildPath 'plugins'

$DuckDBPluginDirectory = Join-Path `
    -Path $PluginDirectory `
    -ChildPath $PluginName

$DuckDBPluginFile = Join-Path `
    -Path $DuckDBPluginDirectory `
    -ChildPath 'main.lua'


# ============================================================
# 02. Prepare Temporary Download
# ============================================================

$TemporaryFile = Join-Path `
    -Path $env:TEMP `
    -ChildPath "duckdb-yazi-$([guid]::NewGuid().ToString('N')).lua"


# ============================================================
# 03. Download Official Plugin Source
# ============================================================

try {
    Write-Host 'Downloading official DuckDB Yazi plugin...' -ForegroundColor Cyan

    Invoke-WebRequest `
        -Uri $PluginSource `
        -OutFile $TemporaryFile `
        -ErrorAction Stop

    if (
        -not (Test-Path -LiteralPath $TemporaryFile -PathType Leaf) -or
        (Get-Item -LiteralPath $TemporaryFile).Length -eq 0
    ) {
        throw 'The downloaded DuckDB plugin source is empty or unavailable.'
    }


    # ========================================================
    # 04. Validate Plugin Source
    # ========================================================

    $PluginContent = Get-Content `
        -LiteralPath $TemporaryFile `
        -Raw `
        -Encoding UTF8

    if (
        $PluginContent -notmatch 'DuckDB Plugin for Yazi' -or
        $PluginContent -notmatch 'function M:setup' -or
        $PluginContent -notmatch 'return M'
    ) {
        throw 'The downloaded file does not appear to be the expected DuckDB Yazi plugin.'
    }


    # ========================================================
    # 05. Create Plugin Directory
    # ========================================================

    New-Item `
        -ItemType Directory `
        -Path $DuckDBPluginDirectory `
        -Force |
        Out-Null


    # ========================================================
    # 06. Install main.lua
    # ========================================================

    Move-Item `
        -LiteralPath $TemporaryFile `
        -Destination $DuckDBPluginFile `
        -Force


    # ========================================================
    # 07. Verify Installation
    # ========================================================

    if (
        -not (Test-Path -LiteralPath $DuckDBPluginFile -PathType Leaf) -or
        (Get-Item -LiteralPath $DuckDBPluginFile).Length -eq 0
    ) {
        throw 'DuckDB Yazi plugin installation failed.'
    }

    Write-Host ''
    Write-Host 'DuckDB Yazi plugin installed successfully.' -ForegroundColor Green
    Write-Host ''
    Write-Host "Source:      $PluginSource"
    Write-Host "Destination: $DuckDBPluginFile"
}
finally {
    if (Test-Path -LiteralPath $TemporaryFile -PathType Leaf) {
        Remove-Item `
            -LiteralPath $TemporaryFile `
            -Force
    }
}

