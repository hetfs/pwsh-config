#Requires -Version 7.0

# =======================================================
# PowerShell eza Setup with Catppuccin Mocha Theme
# Author: Fredaw Lomdo
# Repository: https://github.com/hetfs/pwsh-config
# Windows-first, CI-friendly, idempotent
# =======================================================

[CmdletBinding(SupportsShouldProcess)]
param(
    # Install eza if missing, but do not upgrade by default.
    [switch]$Upgrade,

    # Download the latest Catppuccin theme even if one exists.
    [switch]$RefreshTheme,

    # Do not install eza.
    [switch]$SkipInstall,

    # Do not modify the PowerShell profile.
    [switch]$SkipProfile
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# -------------------------------------------------------
# Configuration
# -------------------------------------------------------

$script:EzaPackageId = 'eza-community.eza'

$script:EzaThemeUrl = (
    'https://raw.githubusercontent.com/eza-community/eza-themes/' +
    'main/themes/catppuccin-mocha.yml'
)

$script:EzaConfigDirectory = Join-Path $HOME '.config\eza'
$script:EzaThemeFile = Join-Path $script:EzaConfigDirectory 'theme.yml'

$script:EzaProfileStart = '# >>> eza Catppuccin configuration >>>'
$script:EzaProfileEnd   = '# <<< eza Catppuccin configuration <<<'

# -------------------------------------------------------
# UI Helpers
# -------------------------------------------------------

$script:Colors = @{
    Info    = 'Cyan'
    Success = 'Green'
    Warning = 'Yellow'
    Error   = 'Red'
}

$script:Icons = @{
    Info    = '•'
    Success = '✓'
    Warning = '⚠'
    Error   = '✗'
}

function Write-Status {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message,

        [ValidateSet('Info', 'Success', 'Warning', 'Error')]
        [string]$Type = 'Info'
    )

    Write-Host "$($script:Icons[$Type]) $Message" `
        -ForegroundColor $script:Colors[$Type]
}

function Test-Command {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    return $null -ne (
        Get-Command -Name $Name -ErrorAction SilentlyContinue
    )
}

function Refresh-ProcessPath {
    [CmdletBinding()]
    param()

    $machinePath = [Environment]::GetEnvironmentVariable(
        'Path',
        [EnvironmentVariableTarget]::Machine
    )

    $userPath = [Environment]::GetEnvironmentVariable(
        'Path',
        [EnvironmentVariableTarget]::User
    )

    $combinedPath = @(
        $machinePath
        $userPath
    ) -join ';'

    $env:Path = (
        $combinedPath -split ';' |
        Where-Object { $_ -and (Test-Path -LiteralPath $_) } |
        Select-Object -Unique
    ) -join ';'
}

# -------------------------------------------------------
# Install / Upgrade eza
# -------------------------------------------------------

function Install-Eza {
    [CmdletBinding()]
    param()

    if (-not (Test-Command -Name 'winget')) {
        throw @"
WinGet was not found.

Install eza manually from:
https://github.com/eza-community/eza
"@
    }

    $arguments = @(
        'install'
        '--id', $script:EzaPackageId
        '--exact'
        '--source', 'winget'
        '--silent'
        '--accept-package-agreements'
        '--accept-source-agreements'
    )

    if ($PSCmdlet.ShouldProcess('eza', 'Install with WinGet')) {
        Write-Status 'Installing eza with WinGet...' -Type Info

        & winget @arguments

        if ($LASTEXITCODE -ne 0) {
            throw "WinGet failed to install eza. Exit code: $LASTEXITCODE"
        }

        Refresh-ProcessPath

        Write-Status 'eza installation completed' -Type Success
    }
}

function Update-Eza {
    [CmdletBinding()]
    param()

    if (-not (Test-Command -Name 'winget')) {
        throw 'WinGet is required to upgrade eza.'
    }

    $arguments = @(
        'upgrade'
        '--id', $script:EzaPackageId
        '--exact'
        '--source', 'winget'
        '--silent'
        '--accept-package-agreements'
        '--accept-source-agreements'
    )

    if ($PSCmdlet.ShouldProcess('eza', 'Upgrade with WinGet')) {
        Write-Status 'Checking for eza updates...' -Type Info

        & winget @arguments

        if ($LASTEXITCODE -ne 0) {
            throw "WinGet failed to upgrade eza. Exit code: $LASTEXITCODE"
        }

        Refresh-ProcessPath

        Write-Status 'eza upgrade check completed' -Type Success
    }
}

# -------------------------------------------------------
# Configuration Directory
# -------------------------------------------------------

function Initialize-EzaConfigDirectory {
    [CmdletBinding()]
    param()

    if (
        -not (Test-Path -LiteralPath $script:EzaConfigDirectory -PathType Container)
    ) {
        if ($PSCmdlet.ShouldProcess(
            $script:EzaConfigDirectory,
            'Create eza configuration directory'
        )) {
            New-Item `
                -ItemType Directory `
                -Path $script:EzaConfigDirectory `
                -Force |
                Out-Null

            Write-Status "Created $script:EzaConfigDirectory" -Type Success
        }
    }
}

# -------------------------------------------------------
# Catppuccin Mocha Theme
# -------------------------------------------------------

function Test-EzaThemeFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return $false
    }

    $content = Get-Content -LiteralPath $Path -Raw

    if ([string]::IsNullOrWhiteSpace($content)) {
        return $false
    }

    return (
        $content -match '(?m)^filekinds:' -and
        $content -match '(?m)^\s+directory:'
    )
}

function Install-EzaTheme {
    [CmdletBinding()]
    param()

    Initialize-EzaConfigDirectory

    $themeExists = Test-EzaThemeFile -Path $script:EzaThemeFile

    if ($themeExists -and -not $RefreshTheme) {
        Write-Status 'Catppuccin Mocha theme already exists' -Type Info
        return
    }

    $temporaryFile = Join-Path `
        $script:EzaConfigDirectory `
        "$([guid]::NewGuid().ToString('N')).tmp"

    if (-not $PSCmdlet.ShouldProcess(
        $script:EzaThemeFile,
        'Download Catppuccin Mocha theme'
    )) {
        return
    }

    try {
        Write-Status 'Downloading Catppuccin Mocha theme...' -Type Info

        Invoke-WebRequest `
            -Uri $script:EzaThemeUrl `
            -OutFile $temporaryFile `
            -ErrorAction Stop

        if (-not (Test-EzaThemeFile -Path $temporaryFile)) {
            throw 'Downloaded theme file is invalid or incomplete.'
        }

        Move-Item `
            -LiteralPath $temporaryFile `
            -Destination $script:EzaThemeFile `
            -Force

        Write-Status "Theme installed: $script:EzaThemeFile" -Type Success
    }
    catch {
        Remove-Item `
            -LiteralPath $temporaryFile `
            -Force `
            -ErrorAction SilentlyContinue

        throw "Theme installation failed: $($_.Exception.Message)"
    }
}

# -------------------------------------------------------
# PowerShell Profile
# -------------------------------------------------------

function Configure-EzaProfile {
    [CmdletBinding()]
    param()

    if (-not $PROFILE) {
        throw 'The current PowerShell profile path is unavailable.'
    }

    $profileDirectory = Split-Path -Parent $PROFILE

    if (
        -not (Test-Path -LiteralPath $profileDirectory -PathType Container)
    ) {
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

    $profileContent = Get-Content -LiteralPath $PROFILE -Raw

    if ($null -eq $profileContent) {
        $profileContent = ''
    }

    $startIndex = $profileContent.IndexOf(
        $script:EzaProfileStart,
        [StringComparison]::Ordinal
    )

    $endIndex = $profileContent.IndexOf(
        $script:EzaProfileEnd,
        [StringComparison]::Ordinal
    )

    if (($startIndex -ge 0) -xor ($endIndex -ge 0)) {
        throw 'The eza profile block has incomplete markers. Please inspect the profile.'
    }

    if ($startIndex -ge 0 -and $endIndex -lt $startIndex) {
        throw 'The eza profile markers are in the wrong order.'
    }

    $ezaProfileBlock = @'
# >>> eza Catppuccin configuration >>>

# eza configuration and theme directory
$env:EZA_CONFIG_DIR = "$HOME\.config\eza"

# eza theme files take precedence over these legacy color variables.
Remove-Item Env:LS_COLORS -ErrorAction SilentlyContinue
Remove-Item Env:EZA_COLORS -ErrorAction SilentlyContinue

if (Get-Command eza -ErrorAction SilentlyContinue) {

    # Remove PowerShell's built-in ls alias so the function can take effect.
    Remove-Item Alias:ls -Force -ErrorAction SilentlyContinue

    function ls {
        eza --icons @args
    }

    function ll {
        eza -lh --git --icons @args
    }

    function la {
        eza -lah --git --icons @args
    }

    function lt {
        eza --tree --level=2 --icons @args
    }

    function treeg {
        eza --tree --git --icons @args
    }

    function llt {
        eza -lh --git --icons --sort=modified @args
    }

    function lls {
        eza -lh --git --icons --sort=size @args
    }

    function lsd {
        eza -D --icons @args
    }

    function eza-info {
        eza --version
        Write-Host "Theme: $env:EZA_CONFIG_DIR\theme.yml"
    }

    function eza-test {
        eza -lh --git --icons --header @args
    }
}

# <<< eza Catppuccin configuration <<<
'@

    if ($startIndex -ge 0) {
        $blockEndIndex = $endIndex + $script:EzaProfileEnd.Length

        $beforeBlock = $profileContent.Substring(0, $startIndex)
        $afterBlock = $profileContent.Substring($blockEndIndex)

        $profileContent = (
            $beforeBlock +
            $ezaProfileBlock +
            $afterBlock
        )

        Write-Status 'Updated existing eza profile block' -Type Success
    }
    else {
        if (
            $profileContent.Length -gt 0 -and
            -not $profileContent.EndsWith("`n")
        ) {
            $profileContent += [Environment]::NewLine
        }

        $profileContent += (
            [Environment]::NewLine +
            $ezaProfileBlock +
            [Environment]::NewLine
        )

        Write-Status 'Added eza configuration to profile' -Type Success
    }

    if ($PSCmdlet.ShouldProcess($PROFILE, 'Update PowerShell profile')) {
        Set-Content `
            -LiteralPath $PROFILE `
            -Value $profileContent `
            -Encoding utf8
    }
}

# -------------------------------------------------------
# Verification
# -------------------------------------------------------

function Test-EzaInstallation {
    [CmdletBinding()]
    param()

    if (-not (Test-Command -Name 'eza')) {
        throw @"
eza is not available in the current session.

Restart PowerShell to refresh PATH, or install eza manually.
"@
    }

    Write-Status 'Verifying eza...' -Type Info

    eza --version

    if ($LASTEXITCODE -ne 0) {
        throw "eza verification failed. Exit code: $LASTEXITCODE"
    }

    Write-Status 'eza is operational' -Type Success
}

# -------------------------------------------------------
# Execution
# -------------------------------------------------------

Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ' PowerShell eza + Catppuccin Mocha Setup' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ''

try {
    if (-not (Test-Command -Name 'eza')) {
        if ($SkipInstall) {
            throw 'eza is missing and -SkipInstall was specified.'
        }

        Install-Eza
    }
    elseif ($Upgrade) {
        Update-Eza
    }
    else {
        Write-Status 'eza is already installed' -Type Success
    }

    if (-not $SkipInstall -or (Test-Command -Name 'eza')) {
        Install-EzaTheme
    }

    if (-not $SkipProfile) {
        Configure-EzaProfile
    }
    else {
        Write-Status 'Skipping PowerShell profile configuration' -Type Warning
    }

    Test-EzaInstallation

    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Status 'EZA SETUP COMPLETE' -Type Success
    Write-Host '============================================================' -ForegroundColor Cyan

    Write-Host ''
    Write-Host 'Profile commands:' -ForegroundColor Magenta
    Write-Host '  ls, ll, la, lt, llt, lls, lsd, treeg'
    Write-Host '  eza-info, eza-test'

    Write-Host ''
    Write-Status 'Reload your profile with: . $PROFILE' -Type Info
}
catch {
    Write-Status $_.Exception.Message -Type Error
    exit 1
}

