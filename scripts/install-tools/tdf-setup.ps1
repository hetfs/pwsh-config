#Requires -Version 7.0

<#
.SYNOPSIS
    Installs the tdf terminal PDF viewer from source on Windows.

.DESCRIPTION
    Installs tdf (https://github.com/itsjunetime/tdf) via cargo install
    --git on Windows. Handles the MSVC build tools, LLVM/clang, and
    fontconfig prerequisites that cargo needs to compile tdf.

    tdf is a standalone TUI application. It has no shell integration and
    no profile module; this script only installs the binary so it is
    available on PATH.

    Features:
      - Windows-only (fails fast on other platforms)
      - Rust toolchain detection with rustup install guidance
      - System dependency checks (MSVC Build Tools, LLVM/clang, fontconfig)
      - vcpkg and MSYS2 fontconfig detection
      - Optional feature flags (epub, cbz)
      - Idempotent installation (skips if already installed)
      - Post-install verification
      - Supports -WhatIf and -Confirm

.PARAMETER Features
    Optional tdf features to enable during install. Valid values:
    none, epub, cbz, cbz,epub. Default is none (PDF only).

.PARAMETER Force
    Reinstall even if tdf is already installed at the requested feature
    set. Use this to upgrade to a newer commit from upstream.

.PARAMETER SkipDependencyCheck
    Skip the system dependency check (MSVC Build Tools, clang,
    fontconfig). Use this only when the dependencies are known to be
    present in non-standard locations (for example, a custom vcpkg
    checkout).

.NOTES
    Requires:
      - Windows
      - PowerShell 7.0+
      - Internet connectivity (for rustup, vcpkg, and cargo install)
      - Visual Studio Build Tools with the MSVC C++ toolchain
      - LLVM (clang) on PATH
      - fontconfig development files (via vcpkg or MSYS2)

    tdf installs to the cargo bin directory:
      %USERPROFILE%\.cargo\bin\tdf.exe

    Because tdf is installed from source, cargo install --git picks up
    the latest commit on the default branch at install time. There is no
    version pinning. Use -Force to reinstall when you want to upgrade.

    For fontconfig on Windows, this script detects two common setups:
      - vcpkg (VCPKG_ROOT environment variable, or vcpkg on PATH)
      - MSYS2 (C:\msys64\mingw64)

    If neither is detected, the script prints install guidance and
    exits. Use -SkipDependencyCheck only if you have fontconfig in a
    location the script cannot detect (for example, a custom prefix).

.EXAMPLE
    ./tdf-setup.ps1

.EXAMPLE
    ./tdf-setup.ps1 -Features epub,cbz

.EXAMPLE
    ./tdf-setup.ps1 -Force

.EXAMPLE
    ./tdf-setup.ps1 -WhatIf

.EXAMPLE
    ./tdf-setup.ps1 -Confirm
#>

[CmdletBinding(
    SupportsShouldProcess = $true,
    ConfirmImpact = 'Medium'
)]
param(
    [Parameter()]
    [ValidateSet('none', 'epub', 'cbz', 'cbz,epub')]
    [string]$Features = 'none',

    [Parameter()]
    [switch]$Force,

    [Parameter()]
    [switch]$SkipDependencyCheck
)

Set-StrictMode -Version Latest

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# ============================================================
# Configuration
# ============================================================

$script:TdfRepository = 'https://github.com/itsjunetime/tdf.git'
$script:CargoPackage = 'tdf'
$script:CargoBin = Join-Path $HOME '.cargo\bin'
$script:TdfExecutableName = 'tdf.exe'
$script:TdfExecutablePath = Join-Path $script:CargoBin $script:TdfExecutableName

# ============================================================
# Platform Validation (Windows only)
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

function Get-PwshConfigCargo {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $Command = Get-Command -Name 'cargo' -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($null -ne $Command -and -not [string]::IsNullOrWhiteSpace($Command.Source)) {
        return $Command.Source
    }
    return $null
}

function Get-PwshConfigRustc {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $Command = Get-Command -Name 'rustc' -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($null -ne $Command -and -not [string]::IsNullOrWhiteSpace($Command.Source)) {
        return $Command.Source
    }
    return $null
}

function Test-PwshConfigTdfInstalled {
    <#
    .SYNOPSIS
        Returns $true if tdf is installed at the expected cargo bin path.

    .DESCRIPTION
        Checks the canonical cargo bin location, not the current PATH, so
        detection works even when the cargo bin directory is not yet on
        PATH (a common first-install scenario).
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    return Test-Path -LiteralPath $script:TdfExecutablePath -PathType Leaf
}

function Get-PwshConfigTdfVersion {
    <#
    .SYNOPSIS
        Returns the installed tdf version string, or $null.

    .DESCRIPTION
        tdf --version prints a version string when invoked. Returns $null
        if the executable is absent or the version probe fails.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    if (-not (Test-PwshConfigTdfInstalled)) {
        return $null
    }

    try {
        $Output = & $script:TdfExecutablePath --version 2>&1
        if ($LASTEXITCODE -ne 0) { return $null }
        return ($Output -join ' ').Trim()
    }
    catch {
        return $null
    }
}

# ============================================================
# Windows Dependency Checks
# ============================================================

function Test-PwshConfigMsvcBuildTools {
    <#
    .SYNOPSIS
        Returns $true if Visual Studio Build Tools with the MSVC C++
        toolchain appear to be installed.

    .DESCRIPTION
        Uses vswhere.exe, which is the canonical way to detect Visual
        Studio installations. Falls back to checking for cl.exe on PATH.

        tdf's Rust build requires the MSVC toolchain (link.exe). The GNU
        toolchain is not supported by mupdf's Windows build.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    $VsWhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (Test-Path -LiteralPath $VsWhere -PathType Leaf) {
        try {
            $InstallPath = & $VsWhere `
                -latest `
                -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 `
                -property installationPath 2>$null
            if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($InstallPath)) {
                return $true
            }
        }
        catch {
            # Fall through to cl.exe check.
        }
    }

    return Test-PwshConfigCommand -Name 'cl'
}

function Test-PwshConfigClang {
    <#
    .SYNOPSIS
        Returns $true if clang appears to be available on PATH.

    .DESCRIPTION
        LLVM's Windows installer adds clang.exe to PATH. This check only
        verifies presence; the version requirement (clang 15+ for modern
        mupdf) is enforced by cargo's build, which will fail with a clear
        error if the installed clang is too old.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    return Test-PwshConfigCommand -Name 'clang'
}

function Test-PwshConfigFontconfig {
    <#
    .SYNOPSIS
        Returns $true if fontconfig development files appear to be
        available via vcpkg or MSYS2.

    .DESCRIPTION
        Detects the two common Windows fontconfig setups:
          - vcpkg: checks VCPKG_ROOT/installed/<triplet>/include/fontconfig
                   and the vcpkg command's own installed tree.
          - MSYS2: checks C:\msys64\mingw64\include\fontconfig.

        Returns the detected source so the caller can print guidance
        about which one was found.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    $Candidates = [System.Collections.Generic.List[PSCustomObject]]::new()

    # vcpkg via VCPKG_ROOT
    if (-not [string]::IsNullOrWhiteSpace($env:VCPKG_ROOT)) {
        foreach ($Triplet in @('x64-windows', 'x64-windows-static', 'x64-windows-static-md')) {
            $Header = Join-Path $env:VCPKG_ROOT "installed\$Triplet\include\fontconfig\fontconfig.h"
            $Candidates.Add([PSCustomObject]@{
                Source = 'vcpkg'
                Detail = "VCPKG_ROOT ($Triplet)"
                Header = $Header
            })
        }
    }

    # vcpkg via command
    if (Test-PwshConfigCommand -Name 'vcpkg') {
        $VcpkgExe = (Get-Command -Name 'vcpkg' -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1).Source
        if ($VcpkgExe) {
            $VcpkgRoot = Split-Path -Parent $VcpkgExe
            foreach ($Triplet in @('x64-windows', 'x64-windows-static', 'x64-windows-static-md')) {
                $Header = Join-Path $VcpkgRoot "installed\$Triplet\include\fontconfig\fontconfig.h"
                $Candidates.Add([PSCustomObject]@{
                    Source = 'vcpkg'
                    Detail = "vcpkg on PATH ($Triplet)"
                    Header = $Header
                })
            }
        }
    }

    # MSYS2
    foreach ($Msys2Root in @('C:\msys64', 'C:\msys2')) {
        $Header = Join-Path $Msys2Root 'mingw64\include\fontconfig\fontconfig.h'
        $Candidates.Add([PSCustomObject]@{
            Source = 'MSYS2'
            Detail = $Msys2Root
            Header = $Header
        })
    }

    foreach ($Candidate in $Candidates) {
        if (Test-Path -LiteralPath $Candidate.Header -PathType Leaf) {
            return [PSCustomObject]@{
                Found  = $true
                Source = $Candidate.Source
                Detail = $Candidate.Detail
                Header = $Candidate.Header
            }
        }
    }

    return [PSCustomObject]@{
        Found  = $false
        Source = $null
        Detail = $null
        Header = $null
    }
}

function Write-PwshConfigDependencyGuidance {
    <#
    .SYNOPSIS
        Prints Windows-specific guidance for installing missing
        dependencies.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string[]]$Missing
    )

    Write-Host ''
    Write-Host 'Missing system dependencies:' -ForegroundColor Yellow
    foreach ($Dep in $Missing) {
        Write-Host "  - $Dep" -ForegroundColor Yellow
    }

    Write-Host ''
    Write-Host 'Install instructions (Windows):' -ForegroundColor Cyan

    if ($Missing -contains 'MSVC Build Tools (C++ toolchain)') {
        Write-Host ''
        Write-Host '  MSVC Build Tools:' -ForegroundColor Cyan
        Write-Host '    Download: https://visualstudio.microsoft.com/visual-cpp-build-tools/'
        Write-Host '    Select the "Desktop development with C++" workload.'
        Write-Host '    Or via winget:'
        Write-Host '      winget install Microsoft.VisualStudio.2022.BuildTools'
    }

    if ($Missing -contains 'LLVM (clang)') {
        Write-Host ''
        Write-Host '  LLVM (clang):' -ForegroundColor Cyan
        Write-Host '    winget install LLVM.LLVM'
        Write-Host '    Then open a new shell so clang.exe is on PATH.'
    }

    if ($Missing -contains 'fontconfig (vcpkg or MSYS2)') {
        Write-Host ''
        Write-Host '  fontconfig — choose ONE of the following:' -ForegroundColor Cyan
        Write-Host ''
        Write-Host '  Option A: vcpkg (recommended)' -ForegroundColor Cyan
        Write-Host '    git clone https://github.com/microsoft/vcpkg.git C:\vcpkg'
        Write-Host '    C:\vcpkg\bootstrap-vcpkg.bat'
        Write-Host '    C:\vcpkg\vcpkg install fontconfig:x64-windows'
        Write-Host '    setx VCPKG_ROOT C:\vcpkg'
        Write-Host '    (open a new shell after setx)'
        Write-Host ''
        Write-Host '  Option B: MSYS2' -ForegroundColor Cyan
        Write-Host '    winget install MSYS2.MSYS2'
        Write-Host '    C:\msys64\usr\bin\bash -lc "pacman -S mingw-w64-x86_64-fontconfig"'
        Write-Host '    (the script detects C:\msys64 automatically)'
    }

    Write-Host ''
    Write-Host 'After installing dependencies, open a new PowerShell session' -ForegroundColor Cyan
    Write-Host 'and re-run this script.' -ForegroundColor Cyan
    Write-Host ''
    Write-Host 'Use -SkipDependencyCheck to bypass this check if you manage' -ForegroundColor DarkGray
    Write-Host 'dependencies in a location the script cannot detect.' -ForegroundColor DarkGray
}

# ============================================================
# Rust Toolchain
# ============================================================

function Write-PwshConfigRustGuidance {
    <#
    .SYNOPSIS
        Prints guidance for installing the Rust toolchain on Windows.
    #>
    [CmdletBinding()]
    param()

    Write-Host ''
    Write-Host 'Rust toolchain not found.' -ForegroundColor Yellow
    Write-Host ''
    Write-Host 'Install Rust via rustup-init.exe:' -ForegroundColor Cyan
    Write-Host '  https://rustup.rs/'
    Write-Host ''
    Write-Host 'Or via winget:' -ForegroundColor Cyan
    Write-Host '  winget install Rustlang.Rustup'
    Write-Host ''
    Write-Host 'rustup-init will prompt for the MSVC vs GNU toolchain.' -ForegroundColor DarkGray
    Write-Host 'tdf requires the MSVC toolchain (not GNU).' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host 'After installation, open a new PowerShell session so PATH picks up' -ForegroundColor DarkGray
    Write-Host '%USERPROFILE%\.cargo\bin.' -ForegroundColor DarkGray
}

function Test-PwshConfigRustToolchain {
    <#
    .SYNOPSIS
        Returns $true if both cargo and rustc are available.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    return (Test-PwshConfigCommand -Name 'cargo') -and (Test-PwshConfigCommand -Name 'rustc')
}

# ============================================================
# PATH Management
# ============================================================

function Add-PwshConfigCargoBinToPath {
    <#
    .SYNOPSIS
        Ensures the cargo bin directory is in the current process PATH.

    .DESCRIPTION
        cargo install places binaries in %USERPROFILE%\.cargo\bin.
        rustup-init normally adds this to the user PATH, but a fresh
        shell in the same session may not see it. This function adds it
        for the current process only; it does not persist the change.

        Users who want persistence should rely on rustup's PATH setup or
        add %USERPROFILE%\.cargo\bin to their profile themselves.
    #>
    [CmdletBinding()]
    param()

    if (-not (Test-Path -LiteralPath $script:CargoBin -PathType Container)) {
        return
    }

    $CurrentPath = $env:Path -split ';'
    foreach ($Entry in $CurrentPath) {
        if ($Entry -and $Entry.Trim().Trim('"') -eq $script:CargoBin) {
            return
        }
    }

    $env:Path = "$script:CargoBin;$env:Path"
    Write-Verbose "Added $script:CargoBin to the current process PATH."
}

# ============================================================
# Installation
# ============================================================

function Install-PwshConfigTdf {
    <#
    .SYNOPSIS
        Installs tdf via cargo install --git.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    $CargoPath = Get-PwshConfigCargo
    if (-not $CargoPath) {
        throw 'cargo was not found. Install the Rust toolchain from https://rustup.rs/ and re-run.'
    }

    $CargoArguments = [System.Collections.Generic.List[string]]::new()
    $CargoArguments.Add('install')
    $CargoArguments.Add('--git')
    $CargoArguments.Add($script:TdfRepository)
    $CargoArguments.Add('--locked')

    if ($Features -ne 'none') {
        $CargoArguments.Add('--features')
        $CargoArguments.Add($Features)
    }

    if ($Force) {
        $CargoArguments.Add('--force')
    }

    $Action = if ($Force) {
        'Reinstall tdf via cargo install'
    }
    else {
        'Install tdf via cargo install'
    }

    if (-not $PSCmdlet.ShouldProcess($script:TdfRepository, $Action)) {
        return $false
    }

    Write-Host ''
    Write-Host 'Running cargo install...' -ForegroundColor Cyan
    Write-Host ("  $CargoPath " + ($CargoArguments -join ' ')) -ForegroundColor DarkGray

    & $CargoPath @($CargoArguments.ToArray())

    if ($LASTEXITCODE -ne 0) {
        throw "cargo install exited with code $LASTEXITCODE."
    }

    return $true
}

# ============================================================
# Main
# ============================================================

try {
    Write-Host ''
    Write-Host ('=' * 70) -ForegroundColor Cyan
    Write-Host ' tdf installer (Windows)' -ForegroundColor Cyan
    Write-Host ' https://github.com/itsjunetime/tdf' -ForegroundColor DarkGray
    Write-Host ('=' * 70) -ForegroundColor Cyan

    # --------------------------------------------------------
    # Validate platform
    # --------------------------------------------------------

    Test-PwshConfigWindowsPlatform

    # --------------------------------------------------------
    # Already installed?
    # --------------------------------------------------------

    if ((Test-PwshConfigTdfInstalled) -and -not $Force) {
        $Version = Get-PwshConfigTdfVersion
        Write-Host ''
        Write-Host 'tdf is already installed.' -ForegroundColor Green
        Write-Host "  Path:    $script:TdfExecutablePath" -ForegroundColor Green
        if ($Version) {
            Write-Host "  Version: $Version" -ForegroundColor Green
        }
        Write-Host ''
        Write-Host 'Use -Force to reinstall (for example, to pick up a newer upstream commit).' -ForegroundColor Cyan
        return
    }

    # --------------------------------------------------------
    # Rust toolchain
    # --------------------------------------------------------

    if (-not (Test-PwshConfigRustToolchain)) {
        Write-PwshConfigRustGuidance
        throw 'Rust toolchain is required. Install it and re-run this script.'
    }

    $CargoPath = Get-PwshConfigCargo
    $RustcPath = Get-PwshConfigRustc
    Write-Host ''
    Write-Host 'Rust toolchain detected.' -ForegroundColor Green
    Write-Host "  cargo: $CargoPath" -ForegroundColor Green
    Write-Host "  rustc: $RustcPath" -ForegroundColor Green

    # --------------------------------------------------------
    # System dependencies
    # --------------------------------------------------------

    if (-not $SkipDependencyCheck) {
        Write-Host ''
        Write-Host 'Checking Windows system dependencies...' -ForegroundColor Cyan

        $Missing = [System.Collections.Generic.List[string]]::new()

        if (-not (Test-PwshConfigMsvcBuildTools)) {
            $Missing.Add('MSVC Build Tools (C++ toolchain)')
        }
        if (-not (Test-PwshConfigClang)) {
            $Missing.Add('LLVM (clang)')
        }

        $Fontconfig = Test-PwshConfigFontconfig
        if (-not $Fontconfig.Found) {
            $Missing.Add('fontconfig (vcpkg or MSYS2)')
        }

        if ($Missing.Count -gt 0) {
            Write-PwshConfigDependencyGuidance -Missing $Missing
            throw 'Missing system dependencies. Install them and re-run, or pass -SkipDependencyCheck to bypass.'
        }

        Write-Host '  MSVC Build Tools: OK' -ForegroundColor Green
        Write-Host '  LLVM (clang):     OK' -ForegroundColor Green
        Write-Host ("  fontconfig:       OK ({0}: {1})" -f $Fontconfig.Source, $Fontconfig.Detail) -ForegroundColor Green
    }
    else {
        Write-Host ''
        Write-Host 'Skipping system dependency check (-SkipDependencyCheck).' -ForegroundColor Yellow
    }

    # --------------------------------------------------------
    # Install
    # --------------------------------------------------------

    [void](Install-PwshConfigTdf)

    # --------------------------------------------------------
    # Verify
    # --------------------------------------------------------

    if (-not (Test-PwshConfigTdfInstalled)) {
        throw "Installation completed but tdf was not found at $script:TdfExecutablePath."
    }

    Add-PwshConfigCargoBinToPath

    $Version = Get-PwshConfigTdfVersion

    Write-Host ''
    Write-Host ('=' * 70) -ForegroundColor Cyan
    Write-Host ' Installation complete' -ForegroundColor Green
    Write-Host ('=' * 70) -ForegroundColor Cyan
    Write-Host "  Path:    $script:TdfExecutablePath" -ForegroundColor Green
    if ($Version) {
        Write-Host "  Version: $Version" -ForegroundColor Green
    }
    Write-Host ''
    Write-Host "Run 'tdf --help' to see available options." -ForegroundColor Cyan
    Write-Host ''
    Write-Host 'If tdf is not found in a new PowerShell session, ensure' -ForegroundColor Cyan
    Write-Host '%USERPROFILE%\.cargo\bin is on PATH.' -ForegroundColor Cyan
}
catch {
    Write-Host ''
    Write-Host "Setup error: $($_.Exception.Message)" -ForegroundColor Red
    throw
}
