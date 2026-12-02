#Requires -Version 7.0

# ============================================================
# PowerShell Zoxide Configuration
# Idempotent, Windows-first, PowerShell 7+
# ============================================================
# Repository: https://github.com/hetfs/pwsh-config
#
# Purpose:
#   Configure zoxide in the current user's PowerShell profile.
#
# Features:
#   - Idempotent managed configuration block
#   - Safe profile creation and backup
#   - Native zoxide PowerShell initialization
#   - Optional custom helper commands
#   - Installation and validation checks
#   - Preserves unrelated profile content
# ============================================================

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ------------------------------------------------------------
# Configuration
# ------------------------------------------------------------

$ScriptVersion = '3.1.0'

$ColorInfo    = 'Cyan'
$ColorSuccess = 'Green'
$ColorWarning = 'Yellow'
$ColorError   = 'Red'
$ColorMuted   = 'DarkGray'

$ProfilePath = $PROFILE

$BeginMarker = '# ===== BEGIN ZOXIDE CONFIGURATION ====='
$EndMarker   = '# ===== END ZOXIDE CONFIGURATION ====='

# ------------------------------------------------------------
# Output helpers
# ------------------------------------------------------------

function Write-ZoxideInfo {
    param([string]$Message)

    Write-Host $Message -ForegroundColor $ColorInfo
}

function Write-ZoxideSuccess {
    param([string]$Message)

    Write-Host $Message -ForegroundColor $ColorSuccess
}

function Write-ZoxideWarning {
    param([string]$Message)

    Write-Host $Message -ForegroundColor $ColorWarning
}

function Write-ZoxideError {
    param([string]$Message)

    Write-Host $Message -ForegroundColor $ColorError
}

# ------------------------------------------------------------
# Dependency detection
# ------------------------------------------------------------

function Test-ZoxideInstalled {
    [CmdletBinding()]
    param()

    $command = Get-Command zoxide -CommandType Application -ErrorAction SilentlyContinue

    return ($null -ne $command)
}

function Get-ZoxideVersion {
    [CmdletBinding()]
    param()

    if (-not (Test-ZoxideInstalled)) {
        return $null
    }

    $versionOutput = & zoxide --version 2>$null

    if ($LASTEXITCODE -ne 0) {
        return $null
    }

    return ($versionOutput -join ' ').Trim()
}

# ------------------------------------------------------------
# Profile initialization
# ------------------------------------------------------------

function Initialize-ZoxideProfile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $parentDirectory = Split-Path -Parent $Path

    if ([string]::IsNullOrWhiteSpace($parentDirectory)) {
        throw "Could not determine the profile directory for: $Path"
    }

    if (-not (Test-Path -LiteralPath $parentDirectory -PathType Container)) {
        New-Item -ItemType Directory -Path $parentDirectory -Force |
            Out-Null

        Write-ZoxideSuccess "Created profile directory: $parentDirectory"
    }

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        New-Item -ItemType File -Path $Path -Force |
            Out-Null

        Write-ZoxideSuccess "Created PowerShell profile: $Path"
    }
}

# ------------------------------------------------------------
# Managed zoxide configuration
# ------------------------------------------------------------

$ZoxideBlock = @'
# ===== BEGIN ZOXIDE CONFIGURATION =====

# Initialize zoxide when the executable is available.
if (Get-Command zoxide -CommandType Application -ErrorAction SilentlyContinue) {
    $zoxideInit = zoxide init powershell

    if ($LASTEXITCODE -eq 0 -and $zoxideInit) {
        Invoke-Expression ($zoxideInit -join "`n")
    }

    # --------------------------------------------------------
    # Optional environment settings
    # Uncomment and customize if needed.
    # --------------------------------------------------------

    # Exclude directories from the database.
    # $env:_ZO_EXCLUDE_DIRS = 'C:\Windows;C:\Program Files'

    # Increase the maximum database age.
    # $env:_ZO_MAXAGE = '10000'

    # Resolve symbolic links before storing paths.
    # $env:_ZO_RESOLVE_SYMLINKS = '1'

    # --------------------------------------------------------
    # Additional helper commands
    # --------------------------------------------------------

    # Add a directory to the zoxide database.
    function za {
        [CmdletBinding()]
        param(
            [Parameter(Position = 0)]
            [string]$Path = (Get-Location).Path
        )

        zoxide add $Path

        if ($LASTEXITCODE -ne 0) {
            Write-Error "zoxide failed to add directory: $Path"
        }
    }

    # Query the database without changing directories.
    function zq {
        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [string[]]$Arguments
        )

        zoxide query @Arguments

        if ($LASTEXITCODE -ne 0) {
            Write-Error 'zoxide query failed.'
        }
    }

    # List matching directories.
    function zl {
        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [string[]]$Arguments
        )

        zoxide query --list @Arguments

        if ($LASTEXITCODE -ne 0) {
            Write-Error 'zoxide list query failed.'
        }
    }

    # Remove a directory from the database.
    function zr {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory, Position = 0)]
            [string]$Path
        )

        zoxide remove $Path

        if ($LASTEXITCODE -ne 0) {
            Write-Error "zoxide failed to remove directory: $Path"
        }
    }

    # Clear the database after explicit confirmation.
    function zc {
        [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
        param()

        if (-not $PSCmdlet.ShouldProcess(
            'All directories in the zoxide database',
            'Remove'
        )) {
            return
        }

        $directories = zoxide query --list

        if ($LASTEXITCODE -ne 0) {
            Write-Error 'Unable to read the zoxide database.'
            return
        }

        foreach ($directory in $directories) {
            if (-not [string]::IsNullOrWhiteSpace($directory)) {
                zoxide remove $directory

                if ($LASTEXITCODE -ne 0) {
                    Write-Warning "Could not remove: $directory"
                }
            }
        }

        Write-Host 'zoxide database cleared.' -ForegroundColor Green
    }
}

# ------------------------------------------------------------
# Zoxide commands
#
# z    Jump to a frequently used directory
# zi   Interactive directory selection
# za   Add a directory to the database
# zq   Query the database
# zl   List matching directories
# zr   Remove a directory from the database
# zc   Clear the database (confirmation required)
#
# cd   Enhanced directory navigation through zoxide
# ------------------------------------------------------------

# ===== END ZOXIDE CONFIGURATION =====
'@

# ------------------------------------------------------------
# Profile block management
# ------------------------------------------------------------

function Update-ZoxideProfile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Block
    )

    $content = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop

    if ($null -eq $content) {
        $content = ''
    }

    # Locate the managed block using literal marker strings.
    $beginIndex = $content.IndexOf(
        $BeginMarker,
        [System.StringComparison]::Ordinal
    )

    $endIndex = $content.IndexOf(
        $EndMarker,
        [System.StringComparison]::Ordinal
    )

    $hasBegin = $beginIndex -ge 0
    $hasEnd   = $endIndex -ge 0

    # Refuse to modify a profile with broken markers.
    if ($hasBegin -xor $hasEnd) {
        throw 'The profile contains an incomplete zoxide managed block. Repair the markers before continuing.'
    }

    # Refuse duplicate managed blocks.
    if ($hasBegin -and $hasEnd) {
        $secondBegin = $content.IndexOf(
            $BeginMarker,
            $beginIndex + $BeginMarker.Length,
            [System.StringComparison]::Ordinal
        )

        $secondEnd = $content.IndexOf(
            $EndMarker,
            $endIndex + $EndMarker.Length,
            [System.StringComparison]::Ordinal
        )

        if ($secondBegin -ge 0 -or $secondEnd -ge 0) {
            throw 'Multiple zoxide managed blocks were found. Remove duplicates before continuing.'
        }

        if ($endIndex -lt $beginIndex) {
            throw 'The zoxide end marker appears before the begin marker.'
        }

        $blockEnd = $endIndex + $EndMarker.Length

        $beforeBlock = $content.Substring(0, $beginIndex)
        $afterBlock  = $content.Substring($blockEnd)

        $updatedContent = $beforeBlock + $Block.Trim() + $afterBlock

        if ($updatedContent -ceq $content) {
            Write-ZoxideSuccess 'Zoxide configuration is already up to date.'
            return $false
        }

        Write-ZoxideInfo 'Updating existing zoxide configuration block...'
    }
    else {
        if (
            [string]::IsNullOrWhiteSpace($content) -or
            $content.EndsWith("`n") -or
            $content.EndsWith("`r")
        ) {
            $separator = ''
        }
        else {
            $separator = "`r`n`r`n"
        }

        $updatedContent = $content + $separator + $Block.Trim() + "`r`n"

        Write-ZoxideInfo 'Adding zoxide configuration to profile...'
    }

    # Backup the original profile before modifying it.
    $backupPath = "$Path.bak"

    Copy-Item -LiteralPath $Path -Destination $backupPath -Force

    # Create a temporary file in the same directory.
    $profileDirectory = Split-Path -Parent $Path
    $tempFileName = [System.IO.Path]::GetRandomFileName()
    $tempPath = Join-Path -Path $profileDirectory -ChildPath $tempFileName

    try {
        [System.IO.File]::WriteAllText(
            $tempPath,
            $updatedContent,
            [System.Text.UTF8Encoding]::new($false)
        )

        Move-Item -LiteralPath $tempPath -Destination $Path -Force
    }
    finally {
        if (Test-Path -LiteralPath $tempPath) {
            Remove-Item -LiteralPath $tempPath -Force -ErrorAction SilentlyContinue
        }
    }

    Write-ZoxideSuccess "Profile updated: $Path"
    Write-ZoxideInfo "Backup created: $backupPath"

    return $true
}

# ------------------------------------------------------------
# Installation guidance
# ------------------------------------------------------------

function Show-ZoxideInstallInstructions {
    Write-ZoxideWarning 'zoxide is not installed or is not available in PATH.'
    Write-Host ''

    Write-Host 'Install zoxide using one of the following:' -ForegroundColor $ColorInfo
    Write-Host '  winget install --id ajeetdsouza.zoxide --exact' -ForegroundColor White
    Write-Host '  scoop install zoxide' -ForegroundColor White
    Write-Host '  choco install zoxide' -ForegroundColor White

    Write-Host ''
}

# ------------------------------------------------------------
# Main
# ------------------------------------------------------------

Write-Host ''
Write-Host ('=' * 64) -ForegroundColor $ColorInfo
Write-Host " PowerShell Zoxide Configuration v$ScriptVersion" -ForegroundColor $ColorInfo
Write-Host ('=' * 64) -ForegroundColor $ColorInfo
Write-Host ''

try {
    Write-ZoxideInfo 'Checking zoxide...'

    if (Test-ZoxideInstalled) {
        $version = Get-ZoxideVersion

        if ($version) {
            Write-ZoxideSuccess "zoxide detected: $version"
        }
        else {
            Write-ZoxideWarning 'zoxide was found, but its version could not be read.'
        }
    }
    else {
        Show-ZoxideInstallInstructions
    }

    Write-ZoxideInfo 'Checking PowerShell profile...'

    Initialize-ZoxideProfile -Path $ProfilePath

    $profileUpdated = Update-ZoxideProfile `
        -Path $ProfilePath `
        -Block $ZoxideBlock

    Write-Host ''
    Write-Host ('=' * 64) -ForegroundColor $ColorSuccess
    Write-Host ' ZOXIDE CONFIGURATION COMPLETE' -ForegroundColor $ColorSuccess
    Write-Host ('=' * 64) -ForegroundColor $ColorSuccess
    Write-Host ''

    Write-Host "Profile: $ProfilePath" -ForegroundColor $ColorInfo
    Write-Host ''

    Write-Host 'Available commands:' -ForegroundColor Yellow
    Write-Host '  z <query>   Jump to a directory' -ForegroundColor White
    Write-Host '  zi          Interactive directory selection' -ForegroundColor White
    Write-Host '  za <path>   Add a directory to the database' -ForegroundColor White
    Write-Host '  zq <query>  Query the database' -ForegroundColor White
    Write-Host '  zl <query>  List matching directories' -ForegroundColor White
    Write-Host '  zr <path>   Remove a directory from the database' -ForegroundColor White
    Write-Host '  zc          Clear database (confirmation required)' -ForegroundColor White
    Write-Host ''

    if (Test-ZoxideInstalled) {
        Write-Host 'Reload your profile:' -ForegroundColor Yellow
        Write-Host '  . $PROFILE' -ForegroundColor Cyan
        Write-Host ''

        Write-Host 'Try:' -ForegroundColor Yellow
        Write-Host '  z project' -ForegroundColor Cyan
        Write-Host '  zi' -ForegroundColor Cyan
    }
    else {
        Write-ZoxideWarning 'Install zoxide, then restart PowerShell or reload your profile.'
    }

    Write-Host ''
    Write-Host 'Optional: install fzf for interactive directory selection:' -ForegroundColor $ColorMuted
    Write-Host '  winget install --id junegunn.fzf --exact' -ForegroundColor White
    Write-Host ''
}
catch {
    Write-ZoxideError "Zoxide configuration failed: $($_.Exception.Message)"
    throw
}

