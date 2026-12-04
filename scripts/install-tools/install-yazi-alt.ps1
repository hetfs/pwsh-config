# ============================================================
# Yazi Alternate Configuration - Clean Package Installation
# Windows | PowerShell 7+
# ============================================================
#
# Responsibilities:
#   1. Force YAZI_CONFIG_HOME to yazi-alt
#   2. Clean existing yazi-alt package installation
#   3. Install Yazi plugins and Catppuccin Mocha
#   4. Install custom local plugins
#   5. Install DuckDB Yazi plugin
#   6. Verify installation
#
# Network resilience:
#   - Use Git HTTP/1.1 for this process only
#   - Retry failed package installations
#   - Restore temporary Git environment settings
#
# Manual plugins:
#   - smart-tab.yazi
#   - smart-switch.yazi
#   - parent-arrow.yazi
#   - confirm-quit.yazi
#
# IMPORTANT:
#   This script always targets:
#     %USERPROFILE%\.config\yazi-alt
#
#   It does not use or create:
#     %AppData%\yazi
#
#   The plugins, flavors, and package.toml inside yazi-alt
#   are removed before reinstalling.
#
# DuckDB:
#   - Downloads the official DuckDB Yazi plugin source
#   - Does not install DuckDB itself
#   - Does not use ya pack
#   - Does not install a Yazi package
#   - Does not deploy .duckdbrc
# ============================================================

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

# ============================================================
# 00. Configuration
# ============================================================

if ([string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
    throw 'USERPROFILE is not defined.'
}

# Always use the alternate configuration.
# Do not inherit an existing YAZI_CONFIG_HOME value.

$YaziConfigHome = Join-Path $env:USERPROFILE '.config\yazi-alt'

$PluginPath  = Join-Path $YaziConfigHome 'plugins'
$FlavorPath  = Join-Path $YaziConfigHome 'flavors'
$PackageFile = Join-Path $YaziConfigHome 'package.toml'

$DuckDBPluginName = 'duckdb.yazi'

$DuckDBPluginSource = 'https://raw.githubusercontent.com/wylie102/duckdb.yazi/main/main.lua'

$CustomShellSource = 'https://raw.githubusercontent.com/AnirudhG07/custom-shell.yazi/main/main.lua'

# ============================================================
# 01. Validate Yazi CLI
# ============================================================

$YaCommand = Get-Command ya.exe -CommandType Application -ErrorAction SilentlyContinue

if (-not $YaCommand) {
    $YaCommand = Get-Command ya -CommandType Application -ErrorAction SilentlyContinue
}

if (-not $YaCommand) {
    throw 'Yazi CLI (ya.exe) was not found. Install Yazi and ensure it is available in PATH.'
}

$YaPath = $YaCommand.Source

Write-Host "Yazi CLI: $YaPath" -ForegroundColor Cyan

# ============================================================
# 02. Configure Alternate Yazi Environment
# ============================================================

# Create only the alternate configuration directory.

New-Item `
    -ItemType Directory `
    -Path $YaziConfigHome `
    -Force |
    Out-Null

# Set for the current PowerShell process.
# All subsequent ya commands use yazi-alt.

$env:YAZI_CONFIG_HOME = $YaziConfigHome

# Persist for future sessions.

[Environment]::SetEnvironmentVariable(
    'YAZI_CONFIG_HOME',
    $YaziConfigHome,
    [EnvironmentVariableTarget]::User
)

Write-Host "Yazi configuration: $YaziConfigHome" -ForegroundColor Cyan

# ============================================================
# 03. Clean Existing Alternate Package Installation
# ============================================================

Write-Host "`nRemoving existing yazi-alt package installation..." -ForegroundColor Yellow

foreach ($Path in @(
    $PluginPath
    $FlavorPath
    $PackageFile
)) {
    if (Test-Path -LiteralPath $Path) {
        Remove-Item `
            -LiteralPath $Path `
            -Recurse `
            -Force

        Write-Host "Removed: $Path" -ForegroundColor DarkYellow
    }
}

# Recreate the package directories.

New-Item `
    -ItemType Directory `
    -Path $PluginPath `
    -Force |
    Out-Null

New-Item `
    -ItemType Directory `
    -Path $FlavorPath `
    -Force |
    Out-Null

# ============================================================
# 04. Package Installation Helper
# ============================================================

function Install-YaPackage {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Package,

        [ValidateRange(1, 10)]
        [int] $MaxAttempts = 4
    )

    Write-Host "`nInstalling package: $Package" -ForegroundColor Cyan

    $ExitCode = 1

    for ($Attempt = 1; $Attempt -le $MaxAttempts; $Attempt++) {
        Write-Host "Attempt $Attempt of $MaxAttempts..." -ForegroundColor DarkGray

        try {
            & $YaPath pkg add $Package

            $ExitCode = $LASTEXITCODE
        }
        catch {
            $ExitCode = if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) {
                $LASTEXITCODE
            }
            else {
                1
            }

            Write-Warning "Package command raised an error: $($_.Exception.Message)"
        }

        if ($ExitCode -eq 0) {
            Write-Host "Installed: $Package" -ForegroundColor Green
            return
        }

        if ($Attempt -lt $MaxAttempts) {
            $DelaySeconds = [int](
                [Math]::Min(
                    3 * [Math]::Pow(2, $Attempt - 1),
                    20
                )
            )

            Write-Warning (
                "Package installation failed (exit code {0}). Retrying in {1} seconds..." -f
                $ExitCode,
                $DelaySeconds
            )

            Start-Sleep -Seconds $DelaySeconds
        }
    }

    throw "Failed to install package '$Package' after $MaxAttempts attempts (exit code $ExitCode)."
}

# ============================================================
# 05. Plugin Packages
# ============================================================

$Plugins = @(
    'yazi-rs/plugins:git'
    'Rolv-Apneseth/starship'
    'yazi-rs/plugins:chmod'
    'yazi-rs/plugins:diff'
    'yazi-rs/plugins:full-border'
    'yazi-rs/plugins:mount'
    'yazi-rs/plugins:smart-enter'
    'yazi-rs/plugins:smart-paste'
    'AleMenon/exiftool'
    'goon/omni-trash'
    'Sonico98/exifaudio'
    'yazi-rs/plugins:vcs-files'
    'yazi-rs/plugins:toggle-pane'
    'yazi-rs/plugins:piper'
    'yazi-rs/plugins:types'
    'TKperson/yazip'
    'yazi-rs/plugins:zoom'
    'yazi-rs/plugins:rclone'
    'yazi-rs/plugins:compress'
    'XYenon/yafg'
    'ownself/search-leave'
)

# confirm-quit.yazi is intentionally excluded.
# It is installed manually below.

# ============================================================
# 06. Install Plugins and Flavor
#     Git HTTP/1.1 is temporary and process-scoped.
# ============================================================

$GitConfigCountOriginal = [Environment]::GetEnvironmentVariable(
    'GIT_CONFIG_COUNT',
    [EnvironmentVariableTarget]::Process
)

$GitConfigCount = 0

if (-not [string]::IsNullOrWhiteSpace($GitConfigCountOriginal)) {
    if (-not [int]::TryParse($GitConfigCountOriginal, [ref]$GitConfigCount)) {
        throw "GIT_CONFIG_COUNT has an invalid value: '$GitConfigCountOriginal'."
    }

    if ($GitConfigCount -lt 0) {
        throw 'GIT_CONFIG_COUNT cannot be negative.'
    }
}

$GitConfigKeyName   = "GIT_CONFIG_KEY_$GitConfigCount"
$GitConfigValueName = "GIT_CONFIG_VALUE_$GitConfigCount"

$GitConfigKeyOriginal = [Environment]::GetEnvironmentVariable(
    $GitConfigKeyName,
    [EnvironmentVariableTarget]::Process
)

$GitConfigValueOriginal = [Environment]::GetEnvironmentVariable(
    $GitConfigValueName,
    [EnvironmentVariableTarget]::Process
)

try {
    [Environment]::SetEnvironmentVariable(
        $GitConfigKeyName,
        'http.version',
        [EnvironmentVariableTarget]::Process
    )

    [Environment]::SetEnvironmentVariable(
        $GitConfigValueName,
        'HTTP/1.1',
        [EnvironmentVariableTarget]::Process
    )

    [Environment]::SetEnvironmentVariable(
        'GIT_CONFIG_COUNT',
        [string]($GitConfigCount + 1),
        [EnvironmentVariableTarget]::Process
    )

    Write-Host "`nInstalling Yazi plugins..." -ForegroundColor Cyan

    foreach ($Plugin in $Plugins) {
        Install-YaPackage -Package $Plugin
    }

    # --------------------------------------------------------
    # 06.1. Install Catppuccin Mocha
    # --------------------------------------------------------

    $Flavor = 'yazi-rs/flavors:catppuccin-mocha'

    Write-Host "`nInstalling Catppuccin Mocha..." -ForegroundColor Cyan

    Install-YaPackage -Package $Flavor
}
finally {
    [Environment]::SetEnvironmentVariable(
        $GitConfigKeyName,
        $GitConfigKeyOriginal,
        [EnvironmentVariableTarget]::Process
    )

    [Environment]::SetEnvironmentVariable(
        $GitConfigValueName,
        $GitConfigValueOriginal,
        [EnvironmentVariableTarget]::Process
    )

    [Environment]::SetEnvironmentVariable(
        'GIT_CONFIG_COUNT',
        $GitConfigCountOriginal,
        [EnvironmentVariableTarget]::Process
    )
}

# ============================================================
# 07. Custom Shell Plugin
# ============================================================

Write-Host "`nInstalling custom-shell plugin..." -ForegroundColor Cyan

$CustomShellPath = Join-Path $PluginPath 'custom-shell.yazi'
$CustomShellFile = Join-Path $CustomShellPath 'main.lua'

New-Item `
    -ItemType Directory `
    -Path $CustomShellPath `
    -Force |
    Out-Null

$TemporaryFile = Join-Path `
    ([System.IO.Path]::GetTempPath()) `
    "yazi-custom-shell-$([guid]::NewGuid().ToString('N')).lua"

try {
    Invoke-WebRequest `
        -Uri $CustomShellSource `
        -OutFile $TemporaryFile `
        -ErrorAction Stop

    if (
        -not (Test-Path -LiteralPath $TemporaryFile -PathType Leaf) -or
        (Get-Item -LiteralPath $TemporaryFile).Length -eq 0
    ) {
        throw 'The custom-shell download was empty or unavailable.'
    }

    Move-Item `
        -LiteralPath $TemporaryFile `
        -Destination $CustomShellFile `
        -Force
}
finally {
    if (Test-Path -LiteralPath $TemporaryFile) {
        Remove-Item -LiteralPath $TemporaryFile -Force
    }
}

Write-Host "Installed: $CustomShellFile" -ForegroundColor Green

# ============================================================
# 08. Folder Rules Plugin
# ============================================================

$FolderRulesPath = Join-Path $PluginPath 'folder-rules.yazi'
$FolderRulesFile = Join-Path $FolderRulesPath 'main.lua'

New-Item `
    -ItemType Directory `
    -Path $FolderRulesPath `
    -Force |
    Out-Null

@'
local function setup()
    ps.sub("ind-sort", function(opt)
        local cwd = cx.active.current.cwd

        if cwd:ends_with("Downloads") then
            opt.by, opt.reverse, opt.dir_first = "mtime", true, false
        else
            opt.by, opt.reverse, opt.dir_first = "natural", false, true
        end

        return opt
    end)
end

return {
    setup = setup,
}
'@ | Set-Content -LiteralPath $FolderRulesFile -Encoding utf8

Write-Host "Created: $FolderRulesFile" -ForegroundColor Green

# ============================================================
# 09. Smart Tab Plugin
# ============================================================

$SmartTabPath = Join-Path $PluginPath 'smart-tab.yazi'
$SmartTabFile = Join-Path $SmartTabPath 'main.lua'

New-Item `
    -ItemType Directory `
    -Path $SmartTabPath `
    -Force |
    Out-Null

@'
--- @sync entry

return {
    entry = function()
        local h = cx.active.current.hovered

        ya.emit(
            "tab_create",
            h and h.cha.is_dir and { h.url } or { current = true }
        )
    end,
}
'@ | Set-Content -LiteralPath $SmartTabFile -Encoding utf8

Write-Host "Created: $SmartTabFile" -ForegroundColor Green

# ============================================================
# 10. Smart Switch Plugin
# ============================================================

$SmartSwitchPath = Join-Path $PluginPath 'smart-switch.yazi'
$SmartSwitchFile = Join-Path $SmartSwitchPath 'main.lua'

New-Item `
    -ItemType Directory `
    -Path $SmartSwitchPath `
    -Force |
    Out-Null

@'
--- @sync entry

local function entry(_, job)
    local target = tonumber(job.args[1])

    if not target or target < 1 then
        return
    end

    local current = cx.active.current

    for _ = #cx.tabs + 1, target do
        ya.emit("tab_create", { current.cwd })

        if current.hovered then
            ya.emit("reveal", { current.hovered.url })
        end
    end

    ya.emit("tab_switch", { target })
end

return {
    entry = entry,
}
'@ | Set-Content -LiteralPath $SmartSwitchFile -Encoding utf8

Write-Host "Created: $SmartSwitchFile" -ForegroundColor Green

# ============================================================
# 11. Parent Arrow Plugin
# ============================================================

$ParentArrowPath = Join-Path $PluginPath 'parent-arrow.yazi'
$ParentArrowFile = Join-Path $ParentArrowPath 'main.lua'

New-Item `
    -ItemType Directory `
    -Path $ParentArrowPath `
    -Force |
    Out-Null

@'
--- @sync entry

local function entry(_, job)
    local parent = cx.active.parent

    if not parent then
        return
    end

    local offset = tonumber(job.args[1]) or 0
    local target = parent.files[parent.cursor + 1 + offset]

    if target and target.cha.is_dir then
        ya.emit("cd", { target.url })
    end
end

return {
    entry = entry,
}
'@ | Set-Content -LiteralPath $ParentArrowFile -Encoding utf8

Write-Host "Created: $ParentArrowFile" -ForegroundColor Green

# ============================================================
# 12. Confirm Quit Plugin
#     Manual installation - not a Yazi package
# ============================================================

$ConfirmQuitPath = Join-Path $PluginPath 'confirm-quit.yazi'
$ConfirmQuitFile = Join-Path $ConfirmQuitPath 'main.lua'

New-Item `
    -ItemType Directory `
    -Path $ConfirmQuitPath `
    -Force |
    Out-Null

@'
local count = ya.sync(function()
    return #cx.tabs
end)

local function entry()
    if count() < 2 then
        return ya.emit("quit", {})
    end

    local yes = ya.confirm {
        pos = { "center", w = 62, h = 10 },
        title = "Quit?",
        body = ui.Text(
            "There are multiple tabs open. Are you sure you want to quit?"
        ):wrap(ui.Wrap.YES),
    }

    if yes then
        ya.emit("quit", {})
    end
end

return {
    entry = entry,
}
'@ | Set-Content -LiteralPath $ConfirmQuitFile -Encoding utf8

Write-Host "Created: $ConfirmQuitFile" -ForegroundColor Green

# ============================================================
# 13. DuckDB Yazi Plugin - Manual Installation
# ============================================================

Write-Host "`nInstalling DuckDB Yazi plugin..." -ForegroundColor Cyan

$DuckDBPluginDirectory = Join-Path $PluginPath $DuckDBPluginName
$DuckDBPluginFile = Join-Path $DuckDBPluginDirectory 'main.lua'

$DuckDBTemporaryFile = Join-Path `
    ([System.IO.Path]::GetTempPath()) `
    "duckdb-yazi-$([guid]::NewGuid().ToString('N')).lua"

try {
    Invoke-WebRequest `
        -Uri $DuckDBPluginSource `
        -OutFile $DuckDBTemporaryFile `
        -ErrorAction Stop

    if (
        -not (Test-Path -LiteralPath $DuckDBTemporaryFile -PathType Leaf) -or
        (Get-Item -LiteralPath $DuckDBTemporaryFile).Length -eq 0
    ) {
        throw 'The downloaded DuckDB plugin source is empty or unavailable.'
    }

    $DuckDBPluginContent = Get-Content `
        -LiteralPath $DuckDBTemporaryFile `
        -Raw `
        -Encoding UTF8

    if (
        $DuckDBPluginContent -notmatch 'DuckDB Plugin for Yazi' -or
        $DuckDBPluginContent -notmatch 'function M:setup' -or
        $DuckDBPluginContent -notmatch 'return M'
    ) {
        throw 'The downloaded file does not appear to be the expected DuckDB Yazi plugin.'
    }

    New-Item `
        -ItemType Directory `
        -Path $DuckDBPluginDirectory `
        -Force |
        Out-Null

    Move-Item `
        -LiteralPath $DuckDBTemporaryFile `
        -Destination $DuckDBPluginFile `
        -Force

    if (
        -not (Test-Path -LiteralPath $DuckDBPluginFile -PathType Leaf) -or
        (Get-Item -LiteralPath $DuckDBPluginFile).Length -eq 0
    ) {
        throw 'DuckDB Yazi plugin installation failed.'
    }

    Write-Host 'DuckDB Yazi plugin installed successfully.' -ForegroundColor Green
    Write-Host "Source:      $DuckDBPluginSource"
    Write-Host "Destination: $DuckDBPluginFile"
}
finally {
    if (Test-Path -LiteralPath $DuckDBTemporaryFile -PathType Leaf) {
        Remove-Item `
            -LiteralPath $DuckDBTemporaryFile `
            -Force
    }
}

# ============================================================
# 14. Verify Package Installation
# ============================================================

Write-Host "`nInstalled packages:" -ForegroundColor Cyan

& $YaPath pkg list

if ($LASTEXITCODE -ne 0) {
    throw 'Unable to list Yazi packages.'
}

# ============================================================
# 15. Verify Plugin Directories
# ============================================================

Write-Host "`nPlugin directories:" -ForegroundColor Cyan

if (Test-Path -LiteralPath $PluginPath) {
    Get-ChildItem -LiteralPath $PluginPath -Directory |
        Sort-Object Name |
        Select-Object -ExpandProperty Name
}

Write-Host "`nFlavor directories:" -ForegroundColor Cyan

if (Test-Path -LiteralPath $FlavorPath) {
    Get-ChildItem -LiteralPath $FlavorPath -Directory |
        Sort-Object Name |
        Select-Object -ExpandProperty Name
}

# ============================================================
# 16. Verify Custom Plugin Files
# ============================================================

$RequiredFiles = @(
    $CustomShellFile
    $FolderRulesFile
    $SmartTabFile
    $SmartSwitchFile
    $ParentArrowFile
    $ConfirmQuitFile
    $DuckDBPluginFile
)

foreach ($File in $RequiredFiles) {
    if (-not (Test-Path -LiteralPath $File -PathType Leaf)) {
        throw "Required plugin file is missing: $File"
    }

    if ((Get-Item -LiteralPath $File).Length -eq 0) {
        throw "Required plugin file is empty: $File"
    }
}

Write-Host "`nVerified custom plugin files:" -ForegroundColor Cyan

foreach ($File in $RequiredFiles) {
    Write-Host "  $File" -ForegroundColor DarkGray
}

# ============================================================
# 17. Complete
# ============================================================
Write-Host "`nClean Yazi package installation completed." -ForegroundColor Green
Write-Host "Configuration: $YaziConfigHome" -ForegroundColor Cyan
