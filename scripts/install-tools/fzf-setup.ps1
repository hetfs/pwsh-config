#Requires -Version 7.0

<#
.SYNOPSIS
    Installs and configures fzf for PowerShell.

.DESCRIPTION
    Windows-first, CI-friendly, idempotent fzf setup.

    Installs fzf through WinGet when needed, optionally installs
    preview/search dependencies, and manages a marked configuration
    block in the current PowerShell profile.

.PARAMETER SkipInstall
    Do not install fzf. Throws if fzf is missing.

.PARAMETER InstallDependencies
    Install optional dependencies: bat, fd, and ripgrep.

.PARAMETER RefreshProfile
    Replace the existing managed fzf profile block.

.PARAMETER SkipProfile
    Do not modify the PowerShell profile.

.EXAMPLE
    .\fzf-setup.ps1

.EXAMPLE
    .\fzf-setup.ps1 -InstallDependencies

.EXAMPLE
    .\fzf-setup.ps1 -RefreshProfile

.EXAMPLE
    .\fzf-setup.ps1 -WhatIf
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$SkipInstall,

    [switch]$InstallDependencies,

    [switch]$RefreshProfile,

    [switch]$SkipProfile
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# -------------------------------------------------------
# Platform
# -------------------------------------------------------

if (-not $IsWindows) {
    throw 'This setup script currently supports Windows only.'
}

# -------------------------------------------------------
# Configuration
# -------------------------------------------------------

$script:FzfPackageId = 'junegunn.fzf'

$script:FzfProfileStart = '# >>> fzf configuration >>>'
$script:FzfProfileEnd   = '# <<< fzf configuration <<<'

$script:OptionalPackages = @(
    @{
        Name = 'bat'
        Id   = 'sharkdp.bat'
    }
    @{
        Name = 'fd'
        Id   = 'sharkdp.fd'
    }
    @{
        Name = 'rg'
        Id   = 'BurntSushi.ripgrep.MSVC'
    }
)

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
            Where-Object {
                $_ -and (Test-Path -LiteralPath $_)
            } |
            Select-Object -Unique
    ) -join ';'
}

# -------------------------------------------------------
# WinGet
# -------------------------------------------------------

function Install-WinGetPackage {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [string]$PackageId,

        [Parameter(Mandatory)]
        [string]$PackageName
    )

    if (-not (Test-Command -Name 'winget')) {
        throw @"
WinGet was not found.

Install App Installer from the Microsoft Store,
or install $PackageName manually.
"@
    }

    $arguments = @(
        'install'
        '--id', $PackageId
        '--exact'
        '--source', 'winget'
        '--silent'
        '--accept-package-agreements'
        '--accept-source-agreements'
    )

    if ($PSCmdlet.ShouldProcess(
        $PackageName,
        'Install with WinGet'
    )) {
        Write-Status "Installing $PackageName..." -Type Info

        & winget @arguments

        if ($LASTEXITCODE -ne 0) {
            throw "WinGet failed to install $PackageName. Exit code: $LASTEXITCODE"
        }

        Refresh-ProcessPath

        Write-Status "$PackageName installation completed" -Type Success
    }
}

# -------------------------------------------------------
# fzf Installation
# -------------------------------------------------------

function Install-Fzf {
    [CmdletBinding()]
    param()

    if (Test-Command -Name 'fzf') {
        Write-Status 'fzf is already installed' -Type Success
        return
    }

    if ($SkipInstall) {
        throw 'fzf is missing and -SkipInstall was specified.'
    }

    Install-WinGetPackage `
        -PackageId $script:FzfPackageId `
        -PackageName 'fzf'
}

function Install-FzfDependencies {
    [CmdletBinding()]
    param()

    if (-not $InstallDependencies) {
        Write-Status 'Skipping optional dependencies' -Type Info
        return
    }

    foreach ($package in $script:OptionalPackages) {
        if (Test-Command -Name $package.Name) {
            Write-Status "$($package.Name) is already installed" -Type Success
            continue
        }

        Install-WinGetPackage `
            -PackageId $package.Id `
            -PackageName $package.Name
    }
}

# -------------------------------------------------------
# Profile Configuration
# -------------------------------------------------------

function Configure-FzfProfile {
    [CmdletBinding(SupportsShouldProcess)]
    param()

    if ([string]::IsNullOrWhiteSpace($PROFILE)) {
        throw 'The current PowerShell profile path is unavailable.'
    }

    $profilePath = $PROFILE
    $profileDirectory = Split-Path -Path $profilePath -Parent

    $profileExists = Test-Path -LiteralPath $profilePath -PathType Leaf
    $directoryExists = Test-Path -LiteralPath $profileDirectory -PathType Container

    if ($profileExists) {
        $profileContent = Get-Content -LiteralPath $profilePath -Raw

        if ($null -eq $profileContent) {
            $profileContent = ''
        }
    }
    else {
        $profileContent = ''
    }

    $startIndex = $profileContent.IndexOf(
        $script:FzfProfileStart,
        [StringComparison]::Ordinal
    )

    $endIndex = $profileContent.IndexOf(
        $script:FzfProfileEnd,
        [StringComparison]::Ordinal
    )

    $secondStartIndex = -1
    $secondEndIndex = -1

    if ($startIndex -ge 0) {
        $secondStartIndex = $profileContent.IndexOf(
            $script:FzfProfileStart,
            $startIndex + $script:FzfProfileStart.Length,
            [StringComparison]::Ordinal
        )
    }

    if ($endIndex -ge 0) {
        $secondEndIndex = $profileContent.IndexOf(
            $script:FzfProfileEnd,
            $endIndex + $script:FzfProfileEnd.Length,
            [StringComparison]::Ordinal
        )
    }

    if (
        $secondStartIndex -ge 0 -or
        $secondEndIndex -ge 0
    ) {
        throw 'Duplicate fzf profile markers were found. Inspect the profile before continuing.'
    }

    if (($startIndex -ge 0) -xor ($endIndex -ge 0)) {
        throw 'The fzf profile block has incomplete markers. Inspect the profile before continuing.'
    }

    if ($startIndex -ge 0 -and $endIndex -lt $startIndex) {
        throw 'The fzf profile markers are in the wrong order.'
    }

    if ($startIndex -ge 0 -and -not $RefreshProfile) {
        Write-Status 'fzf profile block already exists; use -RefreshProfile to update it' -Type Info
        return
    }

    # The outer here-string is single-quoted.
    # The inner profile here-strings use double-quoted delimiters.

    $fzfProfileBlock = @'
# >>> fzf configuration >>>

if (Get-Command fzf -ErrorAction SilentlyContinue) {

    # Catppuccin Mocha color palette
    # https://github.com/catppuccin/fzf

    $env:FZF_DEFAULT_OPTS = @"
--height=60%
--layout=reverse
--info=inline
--border
--margin=1
--padding=1
--multi
--walker-skip=.git,node_modules,target
--preview-window=right:60%:wrap,~3
--color=bg+:#313244,bg:#1E1E2E
--color=spinner:#F5E0DC,hl:#F38BA8
--color=fg:#CDD6F4,header:#F38BA8
--color=info:#CBA6F7,pointer:#F5E0DC
--color=marker:#B4BEFE,fg+:#CDD6F4
--color=prompt:#CBA6F7,hl+:#F38BA8
--color=selected-bg:#45475A
--color=border:#6C7086,label:#CDD6F4
--color=preview-border:#9999CC,preview-label:#CCCCFF
--color=list-border:#669966,list-label:#99CC99
--color=input-border:#996666,input-label:#FFCCCC
--color=header-border:#6699CC,header-label:#99CCFF
"@

    # Use fd for file discovery when available.
    if (Get-Command fd -ErrorAction SilentlyContinue) {
        $env:FZF_DEFAULT_COMMAND = 'fd --type f --hidden --follow --exclude .git'
        $env:FZF_CTRL_T_COMMAND = $env:FZF_DEFAULT_COMMAND
    }

    # Use bat for previews when installed.
    if (Get-Command bat -ErrorAction SilentlyContinue) {
        $env:FZF_DEFAULT_OPTS += @"

--preview="bat --color=always --style=numbers --line-range=:200 {}"
"@
    }
}

# Import PSFzf if the user has installed it separately.
if (Get-Module -ListAvailable -Name PSFzf) {
    Import-Module PSFzf -ErrorAction SilentlyContinue
}

# <<< fzf configuration <<<
'@

    if ($startIndex -ge 0) {
        $blockEndIndex = $endIndex + $script:FzfProfileEnd.Length

        $beforeBlock = $profileContent.Substring(0, $startIndex)
        $afterBlock = $profileContent.Substring($blockEndIndex)

        $updatedContent = (
            $beforeBlock +
            $fzfProfileBlock +
            $afterBlock
        )

        $statusMessage = 'Updated existing fzf profile block'
    }
    else {
        $updatedContent = $profileContent

        if (
            $updatedContent.Length -gt 0 -and
            -not $updatedContent.EndsWith("`n")
        ) {
            $updatedContent += [Environment]::NewLine
        }

        $updatedContent += (
            [Environment]::NewLine +
            $fzfProfileBlock +
            [Environment]::NewLine
        )

        $statusMessage = 'Added fzf configuration to profile'
    }

    if ($PSCmdlet.ShouldProcess($profilePath, 'Update PowerShell profile')) {
        if (-not $directoryExists) {
            New-Item `
                -ItemType Directory `
                -Path $profileDirectory `
                -Force |
                Out-Null
        }

        Set-Content `
            -LiteralPath $profilePath `
            -Value $updatedContent `
            -Encoding utf8NoBOM

        Write-Status $statusMessage -Type Success
    }
}

# -------------------------------------------------------
# Verification
# -------------------------------------------------------

function Test-FzfInstallation {
    [CmdletBinding()]
    param()

    if (-not (Test-Command -Name 'fzf')) {
        throw @"
fzf is not available in the current session.

Restart PowerShell to refresh PATH, or install fzf manually:
https://github.com/junegunn/fzf
"@
    }

    Write-Status 'Verifying fzf...' -Type Info

    & fzf --version

    if ($LASTEXITCODE -ne 0) {
        throw "fzf verification failed. Exit code: $LASTEXITCODE"
    }

    Write-Status 'fzf is operational' -Type Success
}

# -------------------------------------------------------
# Execution
# -------------------------------------------------------

Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ' PowerShell fzf Setup' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ''

try {
    Install-Fzf
    Install-FzfDependencies

    if (-not $SkipProfile) {
        Configure-FzfProfile
    }
    else {
        Write-Status 'Skipping PowerShell profile configuration' -Type Warning
    }

    if ($WhatIfPreference) {
        Write-Status 'WhatIf mode: installation and profile changes were not applied' -Type Warning
        return
    }

    Test-FzfInstallation

    Write-Host ''
    Write-Status 'FZF SETUP COMPLETE' -Type Success

    Write-Host ''
    Write-Host 'Profile:' -ForegroundColor Magenta
    Write-Host "  $PROFILE"

    Write-Host ''
    Write-Host 'Reload your profile:' -ForegroundColor Yellow
    Write-Host '  . $PROFILE'

    Write-Host ''
    Write-Host 'Useful fzf commands:' -ForegroundColor Magenta
    Write-Host '  fzf                  Interactive finder'
    Write-Host '  Get-ChildItem | fzf   Search directory entries'
    Write-Host '  Ctrl+R                History search (with PSFzf)'
    Write-Host '  Ctrl+T                File search (with PSFzf)'
    Write-Host '  Alt+C                 Directory search (with PSFzf)'
}
catch {
    Write-Status $_.Exception.Message -Type Error
    exit 1
}
