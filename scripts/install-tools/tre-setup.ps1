#Requires -Version 7.0

<#
.SYNOPSIS
    Installs and configures the tre directory-tree viewer on Windows.

.DESCRIPTION
    Installs tre-command via WinGet (or Scoop as a fallback) and configures
    the PowerShell editor-aliasing wrapper required for tre's -e feature.

    tre is a modern replacement for the classic `tree` command that:
      - Respects .gitignore by default
      - Colors output using LS_COLORS
      - Can emit JSON (-j)
      - Creates numbered aliases (e1, e2, ...) that open files when
        invoked with -e

    The -e feature does not work out of the box on Windows: tre writes a
    temporary alias script after each run, and a wrapper script is needed
    to source it. This installer creates that wrapper at
    %USERPROFILE%\bin\tre.ps1 and ensures %USERPROFILE%\bin is on the
    user PATH.

    Design principles:
      - Windows-only (fails fast on other platforms).
      - Idempotent: skips installation if tre is already on PATH; skips
        wrapper creation if the wrapper already exists and matches.
      - Does not modify the user's profile beyond adding %USERPROFILE%\bin
        to PATH (which is required for the wrapper to be found).
      - Does not install Scoop; uses it only if already present as a
        fallback when WinGet fails.

.PARAMETER Force
    Reinstall tre and overwrite the wrapper script even if both already
    exist.

.PARAMETER SkipWrapper
    Install tre but do not create the editor-aliasing wrapper. Use this
    if you do not need the -e feature.

.NOTES
    Requires:
      - Windows
      - PowerShell 7.0+
      - WinGet (built into Windows 10 1809+ / Windows 11)

    tre's package is named tre-command in WinGet and Scoop, but the
    executable is tre. The WinGet ID is duan.tre.

    The wrapper at %USERPROFILE%\bin\tre.ps1 is required because:
      1. tre -e writes aliases to %TEMP%\tre_aliases_<USERNAME>.ps1
      2. PowerShell does not automatically source that file
      3. The wrapper runs tre.exe with the user's args plus -e, then
         sources the alias file

    The wrapper removes PSReadLine before running tre, because
    PSReadLine can interfere with sourcing the alias file in some
    configurations. This matches the upstream recommendation.

.EXAMPLE
    ./tre-setup.ps1

.EXAMPLE
    ./tre-setup.ps1 -Force

.EXAMPLE
    ./tre-setup.ps1 -SkipWrapper

.EXAMPLE
    ./tre-setup.ps1 -WhatIf
#>

[CmdletBinding(
    SupportsShouldProcess = $true,
    ConfirmImpact = 'Medium'
)]
param(
    [Parameter()]
    [switch]$Force,

    [Parameter()]
    [switch]$SkipWrapper
)

Set-StrictMode -Version Latest

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# ============================================================
# Configuration
# ============================================================

$script:WinGetPackageId = 'duan.tre'
$script:ScoopPackageId = 'tre-command'
$script:ExecutableName = 'tre.exe'
$script:WrapperDirectory = Join-Path $HOME 'bin'
$script:WrapperPath = Join-Path $script:WrapperDirectory 'tre.ps1'

# ============================================================
# Platform Validation
# ============================================================

function Test-PwshConfigWindowsPlatform {
    [CmdletBinding()]
    param()

    Write-Host ''
    Write-Host 'Validating platform...' -ForegroundColor Cyan

    if (-not $IsWindows) {
        throw 'This installer supports Windows only.'
    }

    if ($PSVersionTable.PSVersion.Major -lt 7) {
        throw 'PowerShell 7.0 or later is required.'
    }

    Write-Host 'Windows platform detected.' -ForegroundColor Green
    Write-Host "PowerShell version: $($PSVersionTable.PSVersion)" -ForegroundColor Green
}

# ============================================================
# Tool Detection
# ============================================================

function Test-PwshConfigCommand {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)] [string]$Name
    )

    return $null -ne (Get-Command -Name $Name -CommandType Application -ErrorAction SilentlyContinue)
}

function Get-PwshConfigTrePath {
    <#
    .SYNOPSIS
        Returns the full path to tre.exe, or $null if not installed.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $Command = Get-Command -Name 'tre' -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($null -ne $Command -and -not [string]::IsNullOrWhiteSpace($Command.Source)) {
        return $Command.Source
    }
    return $null
}

function Test-PwshConfigWrapperExists {
    <#
    .SYNOPSIS
        Returns $true if the editor-aliasing wrapper exists.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    return Test-Path -LiteralPath $script:WrapperPath -PathType Leaf
}

# ============================================================
# WinGet Installation
# ============================================================

function Test-PwshConfigWinGet {
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    return Test-PwshConfigCommand -Name 'winget'
}

function Install-PwshConfigTreWinGet {
    <#
    .SYNOPSIS
        Installs tre via WinGet.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    if (-not (Test-PwshConfigWinGet)) {
        throw 'WinGet was not found. Install or repair App Installer before running this script.'
    }

    $Action = if ($Force) {
        'Reinstall tre via WinGet'
    }
    else {
        'Install tre via WinGet'
    }

    if (-not $PSCmdlet.ShouldProcess($script:WinGetPackageId, $Action)) {
        return $false
    }

    Write-Host ''
    Write-Host 'Installing tre via WinGet...' -ForegroundColor Cyan

    $Arguments = @(
        'install'
        '--id'
        $script:WinGetPackageId
        '--exact'
        '--source'
        'winget'
        '--silent'
        '--accept-package-agreements'
        '--accept-source-agreements'
    )

    if ($Force) {
        $Arguments += '--force'
    }

    & winget @Arguments

    if ($LASTEXITCODE -ne 0) {
        throw "WinGet installation failed with exit code $LASTEXITCODE."
    }

    return $true
}

# ============================================================
# Scoop Fallback
# ============================================================

function Test-PwshConfigScoop {
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    return Test-PwshConfigCommand -Name 'scoop'
}

function Install-PwshConfigTreScoop {
    <#
    .SYNOPSIS
        Installs tre via Scoop as a fallback when WinGet is unavailable.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    if (-not (Test-PwshConfigScoop)) {
        throw 'Neither WinGet nor Scoop is available. Install one of them and re-run.'
    }

    $Action = if ($Force) {
        'Reinstall tre via Scoop'
    }
    else {
        'Install tre via Scoop'
    }

    if (-not $PSCmdlet.ShouldProcess($script:ScoopPackageId, $Action)) {
        return $false
    }

    Write-Host ''
    Write-Host 'Installing tre via Scoop...' -ForegroundColor Cyan

    if ($Force) {
        & scoop uninstall $script:ScoopPackageId
    }

    & scoop install $script:ScoopPackageId

    if ($LASTEXITCODE -ne 0) {
        throw "Scoop installation failed with exit code $LASTEXITCODE."
    }

    return $true
}

# ============================================================
# Wrapper Creation
# ============================================================

function New-PwshConfigTreWrapper {
    <#
    .SYNOPSIS
        Creates the editor-aliasing wrapper at %USERPROFILE%\bin\tre.ps1.

    .DESCRIPTION
        The wrapper:
          1. Removes PSReadLine (it can interfere with alias sourcing).
          2. Runs tre.exe with the user's arguments plus -e.
          3. Sources the alias file tre generated.

        This matches the upstream recommendation for PowerShell.

        The wrapper is written with UTF-8 (no BOM) and CRLF line endings,
        which is the correct format for PowerShell scripts on Windows.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    $Action = if (Test-PwshConfigWrapperExists) {
        'Overwrite existing tre.ps1 wrapper'
    }
    else {
        'Create tre.ps1 wrapper'
    }

    if (-not $PSCmdlet.ShouldProcess($script:WrapperPath, $Action)) {
        return $false
    }

    Write-Host ''
    Write-Host 'Creating editor-aliasing wrapper...' -ForegroundColor Cyan

    if (-not (Test-Path -LiteralPath $script:WrapperDirectory -PathType Container)) {
        $null = New-Item -Path $script:WrapperDirectory -ItemType Directory -Force -ErrorAction Stop
    }

    $WrapperContent = @'
# tre editor-aliasing wrapper
# Generated by pwsh-config/scripts/install-tools/tre-setup.ps1
#
# This wrapper runs tre.exe with -e (editor aliasing) and then sources
# the alias file that tre writes to %TEMP%. Without this wrapper, the
# numbered aliases (e1, e2, ...) would be printed but not registered.

if (Get-Module PSReadLine -ErrorAction SilentlyContinue) {
    Remove-Module -Name PSReadLine -Force -ErrorAction SilentlyContinue
}

tre.exe $args -e

$AliasFile = Join-Path $env:TEMP "tre_aliases_$env:USERNAME.ps1"
if (Test-Path -LiteralPath $AliasFile -PathType Leaf) {
    . $AliasFile
}
'@

    Set-Content -LiteralPath $script:WrapperPath -Value $WrapperContent -Encoding utf8NoBOM -ErrorAction Stop

    Write-Host "  Wrapper: $script:WrapperPath" -ForegroundColor Green
    return $true
}

# ============================================================
# PATH Management
# ============================================================

function Add-PwshConfigWrapperToPath {
    <#
    .SYNOPSIS
        Ensures %USERPROFILE%\bin is on the User PATH and the current
        process PATH.

    .DESCRIPTION
        The wrapper at %USERPROFILE%\bin\tre.ps1 is only callable if
        that directory is on PATH. This function:
          1. Adds the directory to the User PATH (persistent) if absent.
          2. Adds the directory to the current process PATH (session).
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    $CurrentUserPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if ([string]::IsNullOrWhiteSpace($CurrentUserPath)) {
        $CurrentUserPath = ''
    }

    $Entries = $CurrentUserPath -split ';'
    $Found = $false
    foreach ($Entry in $Entries) {
        if ($Entry -and $Entry.Trim().Trim('"') -eq $script:WrapperDirectory) {
            $Found = $true
            break
        }
    }

    if ($Found) {
        Write-Host ''
        Write-Host "$script:WrapperDirectory is already on the User PATH." -ForegroundColor Green
    }
    else {
        $Action = 'Add wrapper directory to the User PATH'
        if ($PSCmdlet.ShouldProcess($script:WrapperDirectory, $Action)) {
            $NewPath = if ([string]::IsNullOrWhiteSpace($CurrentUserPath)) {
                $script:WrapperDirectory
            }
            else {
                "$CurrentUserPath;$script:WrapperDirectory"
            }
            [Environment]::SetEnvironmentVariable('Path', $NewPath, 'User')
            Write-Host ''
            Write-Host "Added $script:WrapperDirectory to the User PATH." -ForegroundColor Green
        }
    }

    # Ensure current process sees it too.
    $ProcessEntries = $env:Path -split ';'
    $InProcess = $false
    foreach ($Entry in $ProcessEntries) {
        if ($Entry -and $Entry.Trim().Trim('"') -eq $script:WrapperDirectory) {
            $InProcess = $true
            break
        }
    }
    if (-not $InProcess) {
        $env:Path = "$script:WrapperDirectory;$env:Path"
    }
}

# ============================================================
# Main
# ============================================================

try {
    Write-Host ''
    Write-Host ('=' * 70) -ForegroundColor Cyan
    Write-Host ' tre installer (Windows)' -ForegroundColor Cyan
    Write-Host ' https://github.com/dduan/tre' -ForegroundColor DarkGray
    Write-Host ('=' * 70) -ForegroundColor Cyan

    # --------------------------------------------------------
    # Validate platform
    # --------------------------------------------------------

    Test-PwshConfigWindowsPlatform

    # --------------------------------------------------------
    # Check if already installed
    # --------------------------------------------------------

    $TrePath = Get-PwshConfigTrePath

    if ($TrePath -and -not $Force) {
        Write-Host ''
        Write-Host 'tre is already installed.' -ForegroundColor Green
        Write-Host "  Path: $TrePath" -ForegroundColor Green
        Write-Host ''
        Write-Host 'Use -Force to reinstall.' -ForegroundColor Cyan
    }
    else {
        # ----------------------------------------------------
        # Install tre
        # ----------------------------------------------------

        $Installed = $false

        if (Test-PwshConfigWinGet) {
            try {
                [void](Install-PwshConfigTreWinGet)
                $Installed = $true
            }
            catch {
                Write-Host ''
                Write-Host "WinGet installation failed: $($_.Exception.Message)" -ForegroundColor Yellow

                if (Test-PwshConfigScoop) {
                    Write-Host 'Falling back to Scoop...' -ForegroundColor Cyan
                    [void](Install-PwshConfigTreScoop)
                    $Installed = $true
                }
                else {
                    throw
                }
            }
        }
        elseif (Test-PwshConfigScoop) {
            [void](Install-PwshConfigTreScoop)
            $Installed = $true
        }
        else {
            throw 'Neither WinGet nor Scoop is available. Install one of them and re-run.'
        }

        if (-not $Installed) {
            throw 'tre installation did not complete.'
        }

        # Refresh PATH so the new tre.exe is visible.
        $MachinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
        $UserPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        $env:Path = "$MachinePath;$UserPath"

        $TrePath = Get-PwshConfigTrePath
        if (-not $TrePath) {
            throw 'tre installation completed but tre.exe was not found on PATH. Open a new shell and re-run, or check the installation manually.'
        }

        Write-Host ''
        Write-Host 'tre installed successfully.' -ForegroundColor Green
        Write-Host "  Path: $TrePath" -ForegroundColor Green
    }

    # --------------------------------------------------------
    # Wrapper
    # --------------------------------------------------------

    if ($SkipWrapper) {
        Write-Host ''
        Write-Host 'Skipping editor-aliasing wrapper (-SkipWrapper).' -ForegroundColor Yellow
        Write-Host 'The -e feature will not work without the wrapper.' -ForegroundColor DarkGray
    }
    else {
        $WrapperExists = Test-PwshConfigWrapperExists
        if ($WrapperExists -and -not $Force) {
            Write-Host ''
            Write-Host 'Editor-aliasing wrapper already exists.' -ForegroundColor Green
            Write-Host "  Path: $script:WrapperPath" -ForegroundColor Green
        }
        else {
            [void](New-PwshConfigTreWrapper)
        }

        Add-PwshConfigWrapperToPath
    }

    # --------------------------------------------------------
    # Summary
    # --------------------------------------------------------

    Write-Host ''
    Write-Host ('=' * 70) -ForegroundColor Cyan
    Write-Host ' Installation complete' -ForegroundColor Green
    Write-Host ('=' * 70) -ForegroundColor Cyan

    if (-not $SkipWrapper) {
        Write-Host ''
        Write-Host 'Editor aliasing is enabled.' -ForegroundColor Green
        Write-Host 'Try it:' -ForegroundColor Cyan
        Write-Host '  tre -e' -ForegroundColor DarkGray
        Write-Host '  # Then type e1, e2, ... to open the numbered file.' -ForegroundColor DarkGray
        Write-Host ''
        Write-Host 'Note: the wrapper must be invoked as `tre` (the function from' -ForegroundColor DarkGray
        Write-Host 'the wrapper script), not `tre.exe` directly, for aliases to work.' -ForegroundColor DarkGray
    }

    Write-Host ''
    Write-Host 'Usage examples:' -ForegroundColor Cyan
    Write-Host '  tre                    # tree of current directory' -ForegroundColor DarkGray
    Write-Host '  tre -l 2               # limit depth to 2' -ForegroundColor DarkGray
    Write-Host '  tre -a                 # include hidden files' -ForegroundColor DarkGray
    Write-Host '  tre -s                 # ignore .gitignore (show everything)' -ForegroundColor DarkGray
    Write-Host '  tre -e                 # tree with numbered editor aliases' -ForegroundColor DarkGray
    Write-Host '  tre -j                 # JSON output' -ForegroundColor DarkGray
}
catch {
    Write-Host ''
    Write-Host "Setup error: $($_.Exception.Message)" -ForegroundColor Red
    throw
}
