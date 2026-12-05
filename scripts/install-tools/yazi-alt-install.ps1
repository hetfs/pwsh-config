#Requires -Version 7.0

[CmdletBinding()]
param(
    [ValidateRange(1, 10)]
    [int]$PackageMaxAttempts = 4
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# Yazi Alternate Configuration - Clean Package Installation
# Windows | PowerShell 7+
# ============================================================
#
# Responsibilities:
#   1. Configure YAZI_CONFIG_HOME for yazi-alt.
#   2. Remove the existing alternate package installation.
#   3. Install Yazi plugins and Catppuccin Mocha.
#   4. Install standalone and custom Lua plugins.
#   5. Verify packages, plugins, and flavor directories.
#
# DuckDB:
#   - Installs only the Yazi plugin.
#   - DuckDB CLI is configured separately.
#
# Manual plugins:
#   - smart-tab.yazi
#   - smart-switch.yazi
#   - parent-arrow.yazi
#   - confirm-quit.yazi
#
# Configuration:
#   $env:USERPROFILE\.config\yazi-alt
#
# This script does not create or modify:
#   $env:APPDATA\yazi
#
# WARNING:
#   This is a destructive clean installation.
#   Existing plugins, flavors, and package.toml under yazi-alt
#   are deleted without backup.
#
# ============================================================


# ============================================================
# 00. Configuration
# ============================================================

if ([string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
    throw 'USERPROFILE is not defined.'
}

$YaziConfigHome = Join-Path $env:USERPROFILE '.config\yazi-alt'
$PluginPath     = Join-Path $YaziConfigHome 'plugins'
$FlavorPath     = Join-Path $YaziConfigHome 'flavors'
$PackageFile    = Join-Path $YaziConfigHome 'package.toml'

$VscodeGitColorsPath = Join-Path $PluginPath 'vscode-git-colors.yazi'

$CustomShellSource = (
    'https://raw.githubusercontent.com/AnirudhG07/custom-shell.yazi/main/main.lua'
)

$DuckDBPluginPath = Join-Path $PluginPath 'duckdb.yazi'
$DuckDBPluginFile = Join-Path $DuckDBPluginPath 'main.lua'

$GlyphmarkPluginPath = Join-Path $PluginPath 'glyphmark.yazi'
$GlyphmarkPluginFile = Join-Path $GlyphmarkPluginPath 'main.lua'


# ============================================================
# 01. Validate Required Commands
# ============================================================

$YaCommand = Get-Command 'ya.exe' -CommandType Application -ErrorAction SilentlyContinue

if (-not $YaCommand) {
    $YaCommand = Get-Command 'ya' -CommandType Application -ErrorAction SilentlyContinue
}

if (-not $YaCommand) {
    throw 'Yazi CLI was not found. Install Yazi and ensure ya.exe is available in PATH.'
}

$YaPath = $YaCommand.Source

Write-Host "Yazi CLI: $YaPath" -ForegroundColor Cyan

$GitCommand = Get-Command 'git.exe' -CommandType Application -ErrorAction SilentlyContinue

if (-not $GitCommand) {
    $GitCommand = Get-Command 'git' -CommandType Application -ErrorAction SilentlyContinue
}

if (-not $GitCommand) {
    throw 'Git was not found. Install Git for Windows and ensure git.exe is available in PATH.'
}

$GitPath = $GitCommand.Source

Write-Host "Git CLI: $GitPath" -ForegroundColor Cyan


# ============================================================
# 02. Configure Alternate Yazi Environment
# ============================================================

New-Item -ItemType Directory -Path $YaziConfigHome -Force |
    Out-Null

# Override the environment for this process.
$env:YAZI_CONFIG_HOME = $YaziConfigHome

# Persist the alternate configuration path for the current user.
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
        Remove-Item -LiteralPath $Path -Recurse -Force

        Write-Host "Removed: $Path" -ForegroundColor DarkYellow
    }
}

New-Item -ItemType Directory -Path $PluginPath -Force |
    Out-Null

New-Item -ItemType Directory -Path $FlavorPath -Force |
    Out-Null


# ============================================================
# 04. Package Installation Helper
# ============================================================

function Install-YaPackage {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Package,

        [ValidateRange(1, 10)]
        [int]$MaxAttempts = 4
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
            Write-Warning "Package command failed: $($_.Exception.Message)"

            if ($null -ne $LASTEXITCODE) {
                $ExitCode = $LASTEXITCODE
            }
        }

        if ($ExitCode -eq 0) {
            Write-Host "Installed: $Package" -ForegroundColor Green
            return
        }

        if ($Attempt -lt $MaxAttempts) {
            $DelaySeconds = [int][Math]::Min(
                3 * [Math]::Pow(2, $Attempt - 1),
                20
            )

            Write-Warning (
                "Installation failed (exit code $ExitCode). " +
                "Retrying in $DelaySeconds seconds..."
            )

            Start-Sleep -Seconds $DelaySeconds
        }
    }

    throw "Failed to install '$Package' after $MaxAttempts attempts (exit code $ExitCode)."
}


# ============================================================
# 05. VSCode Git Colors Package Repair
#
# Some ya versions may fail to deploy this package because
# the selected plugin directory does not contain LICENSE.
#
# The repair copies the repository-level LICENSE into the
# cached plugin directory, then retries using ya pkg add.
# ============================================================

function Install-VscodeGitColorsPackage {
    [CmdletBinding()]
    param(
        [ValidateRange(1, 10)]
        [int]$MaxAttempts = 4
    )

    $Package = 'ShikherVerma/yazi-plugins:vscode-git-colors'

    $PackageCacheRoot = Join-Path $env:LOCALAPPDATA 'yazi\packages'
    $PluginFolderName = 'vscode-git-colors.yazi'

    Write-Host "`nInstalling package: $Package" -ForegroundColor Cyan

    # First attempt: use the package manager normally.
    $FirstExitCode = 1

    try {
        & $YaPath pkg add $Package
        $FirstExitCode = $LASTEXITCODE
    }
    catch {
        Write-Warning "Initial package deployment failed: $($_.Exception.Message)"

        if ($null -ne $LASTEXITCODE) {
            $FirstExitCode = $LASTEXITCODE
        }
    }

    if ($FirstExitCode -eq 0) {
        Write-Host "Installed: $Package" -ForegroundColor Green
        return
    }

    if (-not (Test-Path -LiteralPath $PackageCacheRoot -PathType Container)) {
        throw (
            "ya pkg failed (exit code $FirstExitCode), and its package cache " +
            "was not found: $PackageCacheRoot"
        )
    }

    $CachedPluginCandidates = @(
        Get-ChildItem `
            -LiteralPath $PackageCacheRoot `
            -Directory `
            -Recurse `
            -Force `
            -ErrorAction SilentlyContinue |
        Where-Object {
            $_.Name -eq $PluginFolderName
        } |
        Sort-Object LastWriteTime -Descending
    )

    $Repaired = $false

    foreach ($CachedPlugin in $CachedPluginCandidates) {
        $CachedRepositoryRoot = $CachedPlugin.Parent.FullName

        $RepositoryLicense = Join-Path $CachedRepositoryRoot 'LICENSE'
        $PluginLicense     = Join-Path $CachedPlugin.FullName 'LICENSE'
        $PluginMain        = Join-Path $CachedPlugin.FullName 'main.lua'

        if (-not (Test-Path -LiteralPath $PluginMain -PathType Leaf)) {
            continue
        }

        if (-not (Test-Path -LiteralPath $RepositoryLicense -PathType Leaf)) {
            continue
        }

        if (-not (Test-Path -LiteralPath $PluginLicense -PathType Leaf)) {
            Copy-Item `
                -LiteralPath $RepositoryLicense `
                -Destination $PluginLicense `
                -Force

            Write-Host (
                "Added missing package LICENSE to cached plugin: " +
                $PluginLicense
            ) -ForegroundColor Yellow
        }

        if (Test-Path -LiteralPath $PluginLicense -PathType Leaf) {
            $Repaired = $true
            break
        }
    }

    if (-not $Repaired) {
        throw @"
ya pkg failed (exit code $FirstExitCode), and the cached repository could not be repaired.

Expected a cached '$PluginFolderName' containing main.lua and its repository-level LICENSE
under: $PackageCacheRoot
"@
    }

    # Retry through the official package manager.
    Install-YaPackage -Package $Package -MaxAttempts $MaxAttempts
}


# ============================================================
# 06. Package Definitions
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
    'yazi-rs/plugins:smart-filter'
    'barbanevosa/linemode-plus'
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
    'ShikherVerma/yazi-plugins:vscode-git-colors'
    'shafayetejaman/sduf'
    'drekunia/detailed'
    'XYenon/clipboard'
    'ourongxing/fast-enter'
    'ENEmyr/center-media'
)

$Flavor = 'yazi-rs/flavors:catppuccin-mocha'

# Validate all package identifiers before installing anything.
foreach ($Package in $Plugins) {
    if (
        $Package -notmatch
        '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+(?::[A-Za-z0-9_.-]+)?$'
    ) {
        throw (
            "Invalid Yazi package identifier: '$Package'. " +
            'Expected owner/repository or owner/repository:subdirectory.'
        )
    }
}


# ============================================================
# 07. Install Packages and Flavor
#
# Temporarily force Git HTTP/1.1 for this process only.
# Existing GIT_CONFIG_COUNT settings are preserved.
# ============================================================

$GitConfigCountOriginal = [Environment]::GetEnvironmentVariable(
    'GIT_CONFIG_COUNT',
    [EnvironmentVariableTarget]::Process
)

$GitConfigCount = 0

if (-not [string]::IsNullOrWhiteSpace($GitConfigCountOriginal)) {
    if (
        -not [int]::TryParse(
            $GitConfigCountOriginal,
            [ref]$GitConfigCount
        )
    ) {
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

    Write-Host "`nInstalling Yazi packages..." -ForegroundColor Cyan

    foreach ($Plugin in $Plugins) {
        if ($Plugin -eq 'ShikherVerma/yazi-plugins:vscode-git-colors') {
            Install-VscodeGitColorsPackage `
                -MaxAttempts $PackageMaxAttempts
        }
        else {
            Install-YaPackage `
                -Package $Plugin `
                -MaxAttempts $PackageMaxAttempts
        }
    }

    Write-Host "`nInstalling Catppuccin Mocha..." -ForegroundColor Cyan

    Install-YaPackage `
        -Package $Flavor `
        -MaxAttempts $PackageMaxAttempts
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
# 08. Standalone Plugin Installation Helper
#
# Downloads only the plugin's main.lua file.
# ============================================================

function Install-StandaloneYaziPlugin {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$PluginName,

        [Parameter(Mandatory)]
        [uri]$SourceUri,

        [Parameter(Mandatory)]
        [string]$PluginDirectory,

        [Parameter(Mandatory)]
        [string]$PluginFile
    )

    Write-Host "`nInstalling standalone plugin: $PluginName" -ForegroundColor Cyan

    New-Item -ItemType Directory -Path $PluginDirectory -Force |
        Out-Null

    $TemporaryFile = Join-Path (
        [IO.Path]::GetTempPath()
    ) "yazi-$PluginName-$([guid]::NewGuid().ToString('N')).lua"

    try {
        Invoke-WebRequest `
            -Uri $SourceUri `
            -OutFile $TemporaryFile `
            -ErrorAction Stop

        if (
            -not (Test-Path -LiteralPath $TemporaryFile -PathType Leaf) -or
            (Get-Item -LiteralPath $TemporaryFile).Length -eq 0
        ) {
            throw "The download for '$PluginName' was empty."
        }

        $DownloadedContent = Get-Content `
            -LiteralPath $TemporaryFile `
            -Raw `
            -ErrorAction Stop

        if (
            [string]::IsNullOrWhiteSpace($DownloadedContent) -or
            $DownloadedContent -match '^\s*<!DOCTYPE html'
        ) {
            throw "The downloaded file for '$PluginName' is not valid Lua source."
        }

        Move-Item `
            -LiteralPath $TemporaryFile `
            -Destination $PluginFile `
            -Force

        if (
            -not (Test-Path -LiteralPath $PluginFile -PathType Leaf) -or
            (Get-Item -LiteralPath $PluginFile).Length -eq 0
        ) {
            throw "Plugin installation failed: $PluginFile"
        }

        Write-Host "Installed: $PluginFile" -ForegroundColor Green
    }
    finally {
        if (Test-Path -LiteralPath $TemporaryFile) {
            Remove-Item -LiteralPath $TemporaryFile -Force
        }
    }
}


# ============================================================
# 09. Custom Shell Plugin
# ============================================================

$CustomShellPath = Join-Path $PluginPath 'custom-shell.yazi'
$CustomShellFile = Join-Path $CustomShellPath 'main.lua'

Install-StandaloneYaziPlugin `
    -PluginName 'custom-shell' `
    -SourceUri $CustomShellSource `
    -PluginDirectory $CustomShellPath `
    -PluginFile $CustomShellFile


# ============================================================
# 10. Folder Rules Plugin
# ============================================================

$FolderRulesPath = Join-Path $PluginPath 'folder-rules.yazi'
$FolderRulesFile = Join-Path $FolderRulesPath 'main.lua'

New-Item -ItemType Directory -Path $FolderRulesPath -Force |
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
# 11. DuckDB and Glyphmark Plugins
#
# Installs only their Yazi plugin files.
# Does not install the DuckDB CLI.
# ============================================================

Install-StandaloneYaziPlugin `
    -PluginName 'duckdb' `
    -SourceUri 'https://raw.githubusercontent.com/wylie102/duckdb.yazi/main/main.lua' `
    -PluginDirectory $DuckDBPluginPath `
    -PluginFile $DuckDBPluginFile

Install-StandaloneYaziPlugin `
    -PluginName 'glyphmark' `
    -SourceUri 'https://raw.githubusercontent.com/WhoSowSee/glyphmark.yazi/main/main.lua' `
    -PluginDirectory $GlyphmarkPluginPath `
    -PluginFile $GlyphmarkPluginFile


# ============================================================
# 12. Smart Tab Plugin
# ============================================================

$SmartTabPath = Join-Path $PluginPath 'smart-tab.yazi'
$SmartTabFile = Join-Path $SmartTabPath 'main.lua'

New-Item -ItemType Directory -Path $SmartTabPath -Force |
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
# 13. Smart Switch Plugin
# ============================================================

$SmartSwitchPath = Join-Path $PluginPath 'smart-switch.yazi'
$SmartSwitchFile = Join-Path $SmartSwitchPath 'main.lua'

New-Item -ItemType Directory -Path $SmartSwitchPath -Force |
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
# 14. Parent Arrow Plugin
# ============================================================

$ParentArrowPath = Join-Path $PluginPath 'parent-arrow.yazi'
$ParentArrowFile = Join-Path $ParentArrowPath 'main.lua'

New-Item -ItemType Directory -Path $ParentArrowPath -Force |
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
# 15. Confirm Quit Plugin
# ============================================================

$ConfirmQuitPath = Join-Path $PluginPath 'confirm-quit.yazi'
$ConfirmQuitFile = Join-Path $ConfirmQuitPath 'main.lua'

New-Item -ItemType Directory -Path $ConfirmQuitPath -Force |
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
# 16. Verify Package Installation
# ============================================================

Write-Host "`nInstalled packages:" -ForegroundColor Cyan

$LASTEXITCODE = 0
& $YaPath pkg list

if ($LASTEXITCODE -ne 0) {
    throw 'Unable to list Yazi packages.'
}


# ============================================================
# 17. Verify Plugin and Flavor Directories
# ============================================================

Write-Host "`nPlugin directories:" -ForegroundColor Cyan

Get-ChildItem -LiteralPath $PluginPath -Directory |
    Sort-Object Name |
    Select-Object -ExpandProperty Name

Write-Host "`nFlavor directories:" -ForegroundColor Cyan

Get-ChildItem -LiteralPath $FlavorPath -Directory |
    Sort-Object Name |
    Select-Object -ExpandProperty Name


# ============================================================
# 18. Verify Required Plugin Files
# ============================================================

$RequiredFiles = @(
    (Join-Path $VscodeGitColorsPath 'main.lua')
    $CustomShellFile
    $FolderRulesFile
    $DuckDBPluginFile
    $GlyphmarkPluginFile
    $SmartTabFile
    $SmartSwitchFile
    $ParentArrowFile
    $ConfirmQuitFile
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
# 19. Complete
# ============================================================

Write-Host "`nClean Yazi package installation completed." -ForegroundColor Green
Write-Host "Configuration: $YaziConfigHome" -ForegroundColor Cyan
Write-Host 'Restart Yazi to load the newly installed plugins.' -ForegroundColor Cyan
