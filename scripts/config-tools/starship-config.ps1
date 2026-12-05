#Requires -Version 7.0

# =======================================================
# PowerShell Starship Setup with Safe Update
# Author: Fredaw Lomdo
# Repository: https://github.com/hetfs/pwsh-config
# Windows-first, CI-friendly, idempotent
# =======================================================

[CmdletBinding(SupportsShouldProcess)]
param(
    # Back up and replace an existing customized Starship config.
    [switch]$UpdateExisting,

    # Do not modify the PowerShell profile.
    [switch]$SkipProfile
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# -------------------------------------------------------
# Paths
# -------------------------------------------------------

$script:ConfigDir  = Join-Path $HOME '.config\starship'
$script:ConfigFile = Join-Path $script:ConfigDir 'starship.toml'
$script:BackupDir  = Join-Path $script:ConfigDir 'backups'

# -------------------------------------------------------
# Profile markers
# -------------------------------------------------------

$script:ProfileStart = '# >>> STARSHIP CONFIGURATION >>>'
$script:ProfileEnd   = '# <<< STARSHIP CONFIGURATION <<<'

# -------------------------------------------------------
# UI Helpers
# -------------------------------------------------------

function Write-Status {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message,

        [ValidateSet('Info', 'Success', 'Warning', 'Error')]
        [string]$Type = 'Info'
    )

    $colors = @{
        Info    = 'Cyan'
        Success = 'Green'
        Warning = 'Yellow'
        Error   = 'Red'
    }

    $icons = @{
        Info    = '•'
        Success = '✓'
        Warning = '⚠'
        Error   = '✗'
    }

    Write-Host "$($icons[$Type]) $Message" `
        -ForegroundColor $colors[$Type]
}

function Get-StringHash {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Content
    )

    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Content)
    $sha256 = [System.Security.Cryptography.SHA256]::Create()

    try {
        $hashBytes = $sha256.ComputeHash($bytes)
        return [System.Convert]::ToHexString($hashBytes)
    }
    finally {
        $sha256.Dispose()
    }
}

function New-ConfigBackup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$SourcePath
    )

    if (-not (Test-Path -LiteralPath $script:BackupDir -PathType Container)) {
        New-Item `
            -ItemType Directory `
            -Path $script:BackupDir `
            -Force |
            Out-Null
    }

    $timestamp = Get-Date -Format 'yyyyMMdd_HHmmss_fff'

    $backupPath = Join-Path `
        $script:BackupDir `
        "starship.toml.$timestamp.bak"

    # Avoid overwriting a backup if multiple runs occur rapidly.
    $counter = 1

    while (Test-Path -LiteralPath $backupPath) {
        $backupPath = Join-Path `
            $script:BackupDir `
            "starship.toml.$timestamp.$counter.bak"

        $counter++
    }

    Copy-Item `
        -LiteralPath $SourcePath `
        -Destination $backupPath

    return $backupPath
}

# -------------------------------------------------------
# Default TOML Template
# -------------------------------------------------------

$script:DefaultTOML = @'
"$schema" = "https://starship.rs/config-schema.json"

format = """
[](fg:surface0)\
$os\
$username\
$shell\
[](fg:surface0 bg:peach)\
$directory\
[](fg:peach bg:green)\
$git_branch\
$git_status\
[](fg:green bg:teal)\
$c\
$cpp\
$lua\
$rust\
$golang\
$nodejs\
$php\
$java\
$kotlin\
$haskell\
$python\
[](fg:teal bg:blue)\
$docker_context\
[](fg:blue bg:mauve)\
$time\
[](fg:mauve)\
$line_break\
$character"""

# ---------------------------------------------------------------------------
# Catppuccin Mocha palette
# ---------------------------------------------------------------------------

palette = 'catppuccin_mocha'

[palettes.catppuccin_mocha]
rosewater = '#f5e0dc'
flamingo = '#f2cdcd'
pink = '#f5c2e7'
mauve = '#cba6f7'
red = '#f38ba8'
maroon = '#eba0ac'
peach = '#fab387'
yellow = '#f9e2af'
green = '#a6e3a1'
teal = '#94e2d5'
sky = '#89dceb'
sapphire = '#74c7ec'
blue = '#89b4fa'
lavender = '#b4befe'
text = '#cdd6f4'
subtext1 = '#bac2de'
subtext0 = '#a6adc8'
overlay2 = '#9399b2'
overlay1 = '#7f849c'
overlay0 = '#6c7086'
surface2 = '#585b70'
surface1 = '#45475a'
surface0 = '#313244'
base = '#1e1e2e'
mantle = '#181825'
crust = '#11111b'

# ---------------------------------------------------------------------------
# Operating system
# ---------------------------------------------------------------------------

[os]
disabled = false
style = 'bg:surface0 fg:text'
format = '[$symbol]($style)'

[os.symbols]
Windows = '󰍲'
Linux = '󰌽'
Macos = ''

# ---------------------------------------------------------------------------
# Username
# ---------------------------------------------------------------------------

[username]
disabled = false
show_always = true
style_user = 'bg:surface0 fg:text'
style_root = 'bg:surface0 fg:red'
format = '[ $user ]($style)'

# ---------------------------------------------------------------------------
# Shell indicator
# ---------------------------------------------------------------------------

[shell]
disabled = false
powershell_indicator = ' powershell'
pwsh_indicator = ' pwsh'
unknown_indicator = ''
style = 'bg:surface0 fg:subtext0'
format = '[ $indicator ]($style)'

# ---------------------------------------------------------------------------
# Directory
# ---------------------------------------------------------------------------

[directory]
disabled = false
style = 'fg:mantle bg:peach'
format = '[ $path ]($style)[$read_only]($read_only_style)'
truncation_length = 3
truncation_symbol = '…/'
home_symbol = '~'
read_only = ' 󰌾'
read_only_style = 'fg:red bg:peach'
truncate_to_repo = true

# ---------------------------------------------------------------------------
# Git
# ---------------------------------------------------------------------------

[git_branch]
disabled = false
symbol = ' '
style = 'bg:green'
format = '[[ $symbol$branch ](fg:base bg:green)]($style)'

[git_status]
disabled = false
style = 'bg:green'
format = '[[($all_status$ahead_behind )](fg:base bg:green)]($style)'

# ---------------------------------------------------------------------------
# Programming languages
# ---------------------------------------------------------------------------

[c]
disabled = false
symbol = 'C '
style = 'fg:base bg:teal'
version_format = 'v${raw}'
detect_extensions = ['c', 'h']
detect_files = []
detect_folders = []
commands = [
    ['cc', '--version'],
    ['gcc', '--version'],
    ['clang', '--version']
]
format = '[ $symbol($version) ]($style)'

[cpp]
disabled = false
symbol = 'C++ '
style = 'fg:base bg:teal'
version_format = 'v${raw}'
detect_extensions = [
    'cpp', 'cc', 'cxx', 'c++',
    'hpp', 'hh', 'hxx', 'h++', 'tcc'
]
detect_files = []
detect_folders = []
commands = [
    ['c++', '--version'],
    ['g++', '--version'],
    ['clang++', '--version']
]
format = '[ $symbol($version) ]($style)'

[lua]
disabled = false
symbol = '🌙 '
style = 'fg:base bg:teal'
version_format = 'v${raw}'
detect_extensions = ['lua']
detect_files = [
    '.lua-version',
    '.luarc.json',
    'stylua.toml'
]
detect_folders = ['lua']
format = '[ $symbol($version) ]($style)'

[rust]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[golang]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[nodejs]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[php]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[java]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[kotlin]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[haskell]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

[python]
disabled = false
symbol = ' '
style = 'fg:base bg:teal'
format = '[ $symbol($version) ]($style)'

# ---------------------------------------------------------------------------
# Docker
# ---------------------------------------------------------------------------

[docker_context]
disabled = false
symbol = ' '
style = 'fg:base bg:blue'
format = '[ $symbol$context ]($style)'

# ---------------------------------------------------------------------------
# Time
# ---------------------------------------------------------------------------

[time]
disabled = false
time_format = '%R'
style = 'bg:mauve'
format = '[[  $time ](fg:mantle bg:mauve)]($style)'

# ---------------------------------------------------------------------------
# Prompt character
# ---------------------------------------------------------------------------

[line_break]
disabled = false

[character]
disabled = false
success_symbol = '[➜](bold fg:green) '
error_symbol = '[✗](bold fg:red) '
vimcmd_symbol = '[❮](bold fg:green) '
vimcmd_replace_one_symbol = '[❮](bold fg:mauve) '
vimcmd_replace_symbol = '[❮](bold fg:mauve) '
vimcmd_visual_symbol = '[❮](bold fg:yellow) '
'@

# -------------------------------------------------------
# Ensure directories exist
# -------------------------------------------------------

if ($PSCmdlet.ShouldProcess(
    $script:ConfigDir,
    'Create Starship configuration directory'
)) {
    if (-not (Test-Path -LiteralPath $script:ConfigDir -PathType Container)) {
        New-Item `
            -ItemType Directory `
            -Path $script:ConfigDir `
            -Force |
            Out-Null
    }
}

# -------------------------------------------------------
# Create or safely update starship.toml
# -------------------------------------------------------

$writeConfig = $false

if (-not (Test-Path -LiteralPath $script:ConfigFile -PathType Leaf)) {
    Write-Status 'Starship config does not exist; creating it' -Type Info
    $writeConfig = $true
}
else {
    $existingConfig = Get-Content `
        -LiteralPath $script:ConfigFile `
        -Raw

    $existingHash = Get-StringHash -Content $existingConfig
    $defaultHash = Get-StringHash -Content $script:DefaultTOML

    if ($existingHash -eq $defaultHash) {
        Write-Status 'Starship config is already up-to-date' -Type Success
    }
    elseif ($UpdateExisting) {
        Write-Status 'Existing Starship config will be backed up and updated' -Type Warning
        $writeConfig = $true
    }
    else {
        Write-Status 'Existing Starship config contains custom content; leaving it unchanged' -Type Warning
        Write-Status 'Use -UpdateExisting to back it up and replace it with the default template' -Type Info
    }
}

if ($writeConfig) {
    if ($PSCmdlet.ShouldProcess(
        $script:ConfigFile,
        'Write Starship configuration'
    )) {
        if (Test-Path -LiteralPath $script:ConfigFile -PathType Leaf) {
            $backupPath = New-ConfigBackup -SourcePath $script:ConfigFile

            Write-Status "Existing config backed up to: $backupPath" -Type Warning
        }

        Set-Content `
            -LiteralPath $script:ConfigFile `
            -Value $script:DefaultTOML `
            -Encoding utf8

        Write-Status "Starship config written to: $script:ConfigFile" -Type Success
    }
}

# -------------------------------------------------------
# Set STARSHIP_CONFIG environment variable
# -------------------------------------------------------

if ($PSCmdlet.ShouldProcess(
    'STARSHIP_CONFIG',
    'Set User and Process environment variables'
)) {
    [Environment]::SetEnvironmentVariable(
        'STARSHIP_CONFIG',
        $script:ConfigFile,
        [EnvironmentVariableTarget]::User
    )

    $env:STARSHIP_CONFIG = $script:ConfigFile

    Write-Status 'STARSHIP_CONFIG environment variable configured' -Type Success
}

# -------------------------------------------------------
# PowerShell Profile Initialization
# -------------------------------------------------------

function Configure-StarshipProfile {
    [CmdletBinding()]
    param()

    if (-not $PROFILE) {
        throw 'The current PowerShell profile path is unavailable.'
    }

    $profileDirectory = Split-Path -Parent $PROFILE

    if (-not (Test-Path -LiteralPath $profileDirectory -PathType Container)) {
        New-Item `
            -ItemType Directory `
            -Path $profileDirectory `
            -Force |
            Out-Null
    }

    if (-not (Test-Path -LiteralPath $PROFILE -PathType Leaf)) {
        New-Item `
            -ItemType File `
            -Path $PROFILE `
            -Force |
            Out-Null
    }

    $profileContent = Get-Content `
        -LiteralPath $PROFILE `
        -Raw

    if ($null -eq $profileContent) {
        $profileContent = ''
    }

    $startIndex = $profileContent.IndexOf(
        $script:ProfileStart,
        [StringComparison]::Ordinal
    )

    $endIndex = $profileContent.IndexOf(
        $script:ProfileEnd,
        [StringComparison]::Ordinal
    )

    if (($startIndex -ge 0) -xor ($endIndex -ge 0)) {
        throw 'Starship profile markers are incomplete. Inspect the profile before continuing.'
    }

    if ($startIndex -ge 0 -and $endIndex -lt $startIndex) {
        throw 'Starship profile markers are in the wrong order.'
    }

    if ($startIndex -lt 0 -and $profileContent.Contains('starship init powershell')) {
        throw @"
A Starship initialization command already exists outside the managed block.

The profile was not changed to avoid adding a duplicate initialization.
Move or remove the existing Starship initialization, then run this script again.
"@
    }

    $profileBlock = @'
# >>> STARSHIP CONFIGURATION >>>

if (Get-Command starship -ErrorAction SilentlyContinue) {
    $env:STARSHIP_CONFIG = Join-Path $HOME '.config\starship\starship.toml'
    Invoke-Expression (& starship init powershell)
}

# <<< STARSHIP CONFIGURATION <<<
'@

    if ($startIndex -ge 0) {
        $blockEndIndex = $endIndex + $script:ProfileEnd.Length

        $beforeBlock = $profileContent.Substring(0, $startIndex)
        $afterBlock = $profileContent.Substring($blockEndIndex)

        $newProfileContent = (
            $beforeBlock +
            $profileBlock +
            $afterBlock
        )

        $statusMessage = 'Updated existing Starship profile block'
    }
    else {
        if (
            $profileContent.Length -gt 0 -and
            -not $profileContent.EndsWith("`n")
        ) {
            $profileContent += [Environment]::NewLine
        }

        $newProfileContent = (
            $profileContent +
            [Environment]::NewLine +
            $profileBlock +
            [Environment]::NewLine
        )

        $statusMessage = 'Added Starship initialization to profile'
    }

    if ($newProfileContent -ceq $profileContent) {
        Write-Status 'Starship profile block is already up-to-date' -Type Success
        return
    }

    if ($PSCmdlet.ShouldProcess(
        $PROFILE,
        'Update Starship profile initialization'
    )) {
        Set-Content `
            -LiteralPath $PROFILE `
            -Value $newProfileContent `
            -Encoding utf8

        Write-Status $statusMessage -Type Success
    }
}

if (-not $SkipProfile) {
    Configure-StarshipProfile
}
else {
    Write-Status 'Skipping PowerShell profile configuration' -Type Warning
}

# -------------------------------------------------------
# Completion
# -------------------------------------------------------

Write-Host ''
Write-Status 'Starship setup complete' -Type Success

Write-Host ''
Write-Host 'Configuration file:' -ForegroundColor Cyan
Write-Host "  $script:ConfigFile"

Write-Host ''
Write-Host 'Backup directory:' -ForegroundColor Cyan
Write-Host "  $script:BackupDir"

Write-Host ''
Write-Host 'Reload your PowerShell profile:' -ForegroundColor Yellow
Write-Host '  . $PROFILE'

Write-Host ''
Write-Host 'If Starship is not installed, install it separately and restart PowerShell.' -ForegroundColor Yellow

