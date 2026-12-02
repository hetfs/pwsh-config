#Requires -Version 7.0

# =======================================================
# Bat + Catppuccin Mocha Setup
# Delta is optional and is not configured as bat's pager.
# Windows-first, CI-safe, idempotent.
# =======================================================

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# -------------------------------------------------------
# Configuration
# -------------------------------------------------------

$script:BatPackageId = 'sharkdp.bat'
$script:BatThemeName = 'Catppuccin Mocha'

$script:BatThemeUrl = (
    'https://raw.githubusercontent.com/catppuccin/bat/main/themes/' +
    'Catppuccin%20Mocha.tmTheme'
)

$script:BatConfigDirectory = Join-Path $env:APPDATA 'bat'
$script:BatConfigFile = Join-Path $script:BatConfigDirectory 'config'
$script:BatThemesDirectory = Join-Path $script:BatConfigDirectory 'themes'

$script:ProfileStartMarker = '# >>> bat Catppuccin configuration >>>'
$script:ProfileEndMarker   = '# <<< bat Catppuccin configuration <<<'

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

    $icon = $script:Icons[$Type]
    $color = $script:Colors[$Type]

    Write-Host "$icon $Message" -ForegroundColor $color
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

function Test-Administrator {
    [CmdletBinding()]
    param()

    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)

    return $principal.IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
    )
}

# -------------------------------------------------------
# Bat Installation
# -------------------------------------------------------

function Install-Bat {
    [CmdletBinding()]
    param()

    if (-not (Test-Command -Name 'winget')) {
        throw @"
winget was not found.

Install bat manually from:
https://github.com/sharkdp/bat/releases
"@
    }

    Write-Status 'Installing bat with WinGet...' -Type Info

    $arguments = @(
        'install'
        '--id', $script:BatPackageId
        '--exact'
        '--source', 'winget'
        '--accept-package-agreements'
        '--accept-source-agreements'
        '--silent'
    )

    & winget @arguments

    if ($LASTEXITCODE -ne 0) {
        throw "WinGet failed to install bat. Exit code: $LASTEXITCODE"
    }

    Write-Status 'bat installation completed' -Type Success
}

function Find-BatExecutable {
    [CmdletBinding()]
    param()

    $command = Get-Command -Name 'bat.exe' -ErrorAction SilentlyContinue

    if ($command) {
        if ($command.Source) {
            return $command.Source
        }

        if ($command.Path) {
            return $command.Path
        }
    }

    # Common WinGet links directory.
    $windowsAppsPath = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps'
    $windowsAppsBat = Join-Path $windowsAppsPath 'bat.exe'

    if (Test-Path -LiteralPath $windowsAppsBat -PathType Leaf) {
        if (
            $env:PATH -notlike "*$windowsAppsPath*"
        ) {
            $env:PATH = "$windowsAppsPath;$env:PATH"
        }

        return $windowsAppsBat
    }

    # Search common WinGet package locations.
    $wingetPackages = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'

    if (Test-Path -LiteralPath $wingetPackages -PathType Container) {
        $batPackage = Get-ChildItem `
            -LiteralPath $wingetPackages `
            -Directory `
            -Filter 'sharkdp.bat_*' `
            -ErrorAction SilentlyContinue |
            Sort-Object -Property Name -Descending |
            Select-Object -First 1

        if ($batPackage) {
            $batExecutable = Get-ChildItem `
                -LiteralPath $batPackage.FullName `
                -Filter 'bat.exe' `
                -File `
                -Recurse `
                -ErrorAction SilentlyContinue |
                Select-Object -First 1

            if ($batExecutable) {
                return $batExecutable.FullName
            }
        }
    }

    throw @"
bat.exe could not be located.

Restart PowerShell to refresh PATH, or install bat manually:
https://github.com/sharkdp/bat/releases
"@
}

# -------------------------------------------------------
# Bat Configuration Directory
# -------------------------------------------------------

function Initialize-BatConfigDirectory {
    [CmdletBinding()]
    param()

    foreach ($directory in @(
        $script:BatConfigDirectory
        $script:BatThemesDirectory
    )) {
        if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
            New-Item `
                -ItemType Directory `
                -Path $directory `
                -Force |
                Out-Null
        }
    }

    return $script:BatConfigDirectory
}

# -------------------------------------------------------
# Catppuccin Theme
# -------------------------------------------------------

function Install-CatppuccinTheme {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$BatExecutable
    )

    Initialize-BatConfigDirectory | Out-Null

    $themeFile = Join-Path `
        $script:BatThemesDirectory `
        "$($script:BatThemeName).tmTheme"

    if (Test-Path -LiteralPath $themeFile -PathType Leaf) {
        Write-Status 'Catppuccin Mocha theme already exists' -Type Info
        return
    }

    Write-Status 'Downloading Catppuccin Mocha theme...' -Type Info

    $temporaryTheme = Join-Path `
        $script:BatThemesDirectory `
        "$([guid]::NewGuid().ToString('N')).tmp"

    try {
        Invoke-WebRequest `
            -Uri $script:BatThemeUrl `
            -OutFile $temporaryTheme `
            -ErrorAction Stop

        if (
            -not (Test-Path -LiteralPath $temporaryTheme -PathType Leaf) -or
            (Get-Item -LiteralPath $temporaryTheme).Length -eq 0
        ) {
            throw 'The downloaded theme file is empty or missing.'
        }

        Move-Item `
            -LiteralPath $temporaryTheme `
            -Destination $themeFile `
            -Force

        Write-Status 'Catppuccin Mocha theme installed' -Type Success
    }
    catch {
        Remove-Item `
            -LiteralPath $temporaryTheme `
            -Force `
            -ErrorAction SilentlyContinue

        throw "Failed to install Catppuccin Mocha theme: $($_.Exception.Message)"
    }

    Write-Status 'Building bat theme cache...' -Type Info

    & $BatExecutable cache --build

    if ($LASTEXITCODE -ne 0) {
        throw "bat cache build failed. Exit code: $LASTEXITCODE"
    }

    Write-Status 'bat theme cache built successfully' -Type Success
}

# -------------------------------------------------------
# Bat Configuration
# -------------------------------------------------------

function Configure-Bat {
    [CmdletBinding()]
    param()

    Initialize-BatConfigDirectory | Out-Null

    # Delta is not a general-purpose bat pager.
    # Leave pager selection to bat unless the user configures
    # a suitable pager separately.
    $configuration = @'
# =======================================================
# bat configuration for Windows
# Repository: https://github.com/sharkdp/bat
# Documentation: https://github.com/sharkdp/bat
# Theme: Catppuccin Mocha
# =======================================================

# -------------------------------------------------------
# Core Behavior
# -------------------------------------------------------
--paging=auto
--color=auto

# -------------------------------------------------------
# Git Integration
# -------------------------------------------------------
--diff-context=3

# -------------------------------------------------------
# Display Style
# -------------------------------------------------------
--style=numbers,changes,header,grid
--wrap=auto

# -------------------------------------------------------
# Theme
# -------------------------------------------------------
# Selected through the BAT_THEME environment variable.

# -------------------------------------------------------
# Syntax Mapping
# -------------------------------------------------------
--map-syntax .ignore:Git Ignore
--map-syntax *.conf:INI
--map-syntax *.env:INI
--map-syntax Dockerfile*:Dockerfile
--map-syntax Jenkinsfile*:Groovy
--map-syntax Makefile:Makefile
--map-syntax *.mk:Makefile
'@

    Set-Content `
        -LiteralPath $script:BatConfigFile `
        -Value $configuration `
        -Encoding utf8

    Write-Status "bat configuration written to $script:BatConfigFile" -Type Success
}

# -------------------------------------------------------
# PowerShell Profile
# -------------------------------------------------------

function Configure-PowerShellProfile {
    [CmdletBinding()]
    param()

    Write-Status 'Configuring PowerShell profile...' -Type Info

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

    $startExists = $profileContent.Contains($script:ProfileStartMarker)
    $endExists = $profileContent.Contains($script:ProfileEndMarker)

    if ($startExists -xor $endExists) {
        throw @"
The bat configuration block in your PowerShell profile is incomplete.

Please check the following markers:
$($script:ProfileStartMarker)
$($script:ProfileEndMarker)
"@
    }

    $managedBlock = @'
# >>> bat Catppuccin configuration >>>
$env:BAT_THEME = 'Catppuccin Mocha'
Set-Alias -Name cat -Value bat -Option AllScope -Force
# <<< bat Catppuccin configuration <<<
'@

    if ($startExists -and $endExists) {
        $pattern = '(?s)' +
            [regex]::Escape($script:ProfileStartMarker) +
            '.*?' +
            [regex]::Escape($script:ProfileEndMarker)

        $profileContent = [regex]::Replace(
            $profileContent,
            $pattern,
            [System.Text.RegularExpressions.MatchEvaluator]{
                param($match)
                $managedBlock
            },
            1
        )

        Write-Status 'Updated existing bat profile configuration' -Type Success
    }
    else {
        if (
            $profileContent.Length -gt 0 -and
            -not $profileContent.EndsWith("`n")
        ) {
            $profileContent += [Environment]::NewLine
        }

        $profileContent += [Environment]::NewLine + $managedBlock + [Environment]::NewLine

        Write-Status 'Added bat configuration to PowerShell profile' -Type Success
    }

    Set-Content `
        -LiteralPath $PROFILE `
        -Value $profileContent `
        -Encoding utf8

    Write-Status 'PowerShell profile updated' -Type Success
}

# -------------------------------------------------------
# Execution
# -------------------------------------------------------

Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ' Bat + Catppuccin Mocha Setup' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ''

try {
    if (-not (Test-Command -Name 'bat')) {
        Install-Bat
    }
    else {
        Write-Status 'bat is already installed' -Type Info
    }

    $batExecutable = Find-BatExecutable

    Write-Status "Using bat: $batExecutable" -Type Info

    Install-CatppuccinTheme -BatExecutable $batExecutable
    Configure-Bat
    Configure-PowerShellProfile

    Write-Status 'Setup completed successfully' -Type Success

    Write-Host ''
    Write-Host 'Restart PowerShell or reload your profile:' -ForegroundColor Yellow
    Write-Host '  . $PROFILE' -ForegroundColor Yellow
}
catch {
    Write-Status $_.Exception.Message -Type Error
    exit 1
}

