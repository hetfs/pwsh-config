#Requires -Version 7.0

<#
.SYNOPSIS
    Installs or updates official Nerd Fonts for the current Windows user.

.DESCRIPTION
    Downloads the latest official Nerd Fonts release archives and installs
    only patched Nerd Font TTF/OTF files.

    Supported families:
      - Hack
      - FiraCode
      - JetBrainsMono
      - CodeNewRoman
      - Meslo

    Supported aliases:
      - Code Pro    -> CodeNewRoman
      - MesloLGS NF -> Meslo

    Only files matching the official Nerd Font naming convention are
    installed. Unpatched font files and unrelated archive contents
    are excluded.

    Installation directory:
      $env:LOCALAPPDATA\Microsoft\Windows\Fonts

    Registry:
      HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts

.PARAMETER Fonts
    Nerd Font families or supported aliases.

.PARAMETER Force
    Re-download and reinstall selected families.

.NOTES
    Requires Windows, PowerShell 7+, and internet access.

    Official releases:
      https://github.com/ryanoasis/nerd-fonts/releases
#>

[CmdletBinding()]
param(
    [string[]]$Fonts = @(
        'Hack',
        'FiraCode',
        'JetBrainsMono',
        'CodeNewRoman',
        'Meslo'
    ),

    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ------------------------------------------------------------
# Configuration
# ------------------------------------------------------------

$NerdFontsReleaseUrl = (
    'https://github.com/ryanoasis/nerd-fonts/releases/latest/download'
)

$FontInstallDirectory = Join-Path `
    $env:LOCALAPPDATA `
    'Microsoft\Windows\Fonts'

$FontRegistryPath = (
    'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
)

$TemporaryDirectory = Join-Path `
    $env:TEMP `
    "nerd-fonts-install-$([guid]::NewGuid().ToString('N'))"

$FontAssetMap = @{
    'Hack'          = 'Hack'
    'FiraCode'      = 'FiraCode'
    'JetBrainsMono' = 'JetBrainsMono'
    'CodeNewRoman'  = 'CodeNewRoman'
    'Meslo'         = 'Meslo'

    # Supported aliases
    'Code Pro'      = 'CodeNewRoman'
    'MesloLGS NF'   = 'Meslo'
}

# Only official patched Nerd Font filenames are accepted.
#
# Examples:
#   HackNerdFont-Regular.ttf
#   HackNerdFontMono-Regular.ttf
#   HackNerdFontPropo-Regular.ttf
#
# This excludes:
#   - Unpatched font files
#   - README and license files
#   - Source files
#   - Other unrelated archive contents

$NerdFontFilePattern = (
    '(?i)NerdFont(?:Mono|Propo)?-[^\\\/]+\.(?:ttf|otf)$'
)

# ------------------------------------------------------------
# Validation
# ------------------------------------------------------------

if (-not $IsWindows) {
    throw 'This script is intended for Windows.'
}

if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
    throw 'LOCALAPPDATA is not defined.'
}

if ([string]::IsNullOrWhiteSpace($env:TEMP)) {
    throw 'TEMP is not defined.'
}

# ------------------------------------------------------------
# Normalize selected font families
# ------------------------------------------------------------

$SelectedFonts = [System.Collections.Generic.List[string]]::new()

foreach ($Font in $Fonts) {
    if ([string]::IsNullOrWhiteSpace($Font)) {
        continue
    }

    $RequestedName = $Font.Trim()

    if (-not $FontAssetMap.ContainsKey($RequestedName)) {
        $AvailableFonts = (
            $FontAssetMap.Keys |
            Sort-Object -Unique
        ) -join ', '

        throw @"
Unsupported Nerd Font family: '$RequestedName'

Supported names and aliases:
$AvailableFonts
"@
    }

    $AssetName = $FontAssetMap[$RequestedName]

    if (-not $SelectedFonts.Contains($AssetName)) {
        $SelectedFonts.Add($AssetName)
    }
}

if ($SelectedFonts.Count -eq 0) {
    throw 'No valid Nerd Font families were selected.'
}

# ------------------------------------------------------------
# Initialize installation environment
# ------------------------------------------------------------

$OriginalProgressPreference = $ProgressPreference
$ProgressPreference = 'SilentlyContinue'

try {
    New-Item `
        -ItemType Directory `
        -Path $FontInstallDirectory `
        -Force |
        Out-Null

    if (-not (Test-Path -LiteralPath $FontRegistryPath)) {
        New-Item `
            -Path $FontRegistryPath `
            -Force |
            Out-Null
    }

    New-Item `
        -ItemType Directory `
        -Path $TemporaryDirectory `
        -Force |
        Out-Null

    # --------------------------------------------------------
    # Install one Nerd Font family
    # --------------------------------------------------------

    function Install-NerdFontFamily {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [string]$AssetName
        )

        Write-Host ''
        Write-Host "Installing Nerd Font: $AssetName" `
            -ForegroundColor Cyan

        $ArchivePath = Join-Path `
            $TemporaryDirectory `
            "$AssetName.zip"

        $ExtractPath = Join-Path `
            $TemporaryDirectory `
            $AssetName

        $DownloadUrl = (
            "$NerdFontsReleaseUrl/$AssetName.zip"
        )

        # ----------------------------------------------------
        # Download latest official release
        # ----------------------------------------------------

        Write-Host 'Downloading latest official release:'
        Write-Host $DownloadUrl -ForegroundColor DarkGray

        Invoke-WebRequest `
            -Uri $DownloadUrl `
            -OutFile $ArchivePath `
            -UserAgent 'NerdFontsInstaller-PowerShell' `
            -ErrorAction Stop

        if (
            -not (
                Test-Path `
                    -LiteralPath $ArchivePath `
                    -PathType Leaf
            )
        ) {
            throw "Download failed: $AssetName.zip was not created."
        }

        $ArchiveItem = Get-Item -LiteralPath $ArchivePath

        if ($ArchiveItem.Length -le 0) {
            throw "Downloaded archive is empty: $AssetName.zip"
        }

        # ----------------------------------------------------
        # Extract archive
        # ----------------------------------------------------

        New-Item `
            -ItemType Directory `
            -Path $ExtractPath `
            -Force |
            Out-Null

        Expand-Archive `
            -LiteralPath $ArchivePath `
            -DestinationPath $ExtractPath `
            -Force

        # ----------------------------------------------------
        # Select Nerd Font files only
        # ----------------------------------------------------

        $FontFiles = @(
            Get-ChildItem `
                -LiteralPath $ExtractPath `
                -Recurse `
                -File |
            Where-Object {
                $_.Name -match $NerdFontFilePattern
            }
        )

        if ($FontFiles.Count -eq 0) {
            throw @"
No official Nerd Font TTF/OTF files were found in $AssetName.zip.

The archive may have changed its font naming convention.
No files were installed from this archive.
"@
        }

        Write-Host (
            "Nerd Font files found: {0}" -f $FontFiles.Count
        ) -ForegroundColor DarkGray

        $InstalledCount = 0
        $SkippedCount = 0

        # ----------------------------------------------------
        # Install and register Nerd Font files
        # ----------------------------------------------------

        foreach ($FontFile in $FontFiles) {
            $DestinationPath = Join-Path `
                $FontInstallDirectory `
                $FontFile.Name

            $RegistryName = if ($FontFile.Extension -eq '.otf') {
                "$($FontFile.BaseName) (OpenType)"
            }
            else {
                "$($FontFile.BaseName) (TrueType)"
            }

            # Skip identical files unless -Force was specified.
            if (
                -not $Force -and
                (
                    Test-Path `
                        -LiteralPath $DestinationPath `
                        -PathType Leaf
                )
            ) {
                $ExistingFile = Get-Item `
                    -LiteralPath $DestinationPath

                if ($ExistingFile.Length -eq $FontFile.Length) {
                    $ExistingHash = (
                        Get-FileHash `
                            -LiteralPath $DestinationPath `
                            -Algorithm SHA256
                    ).Hash

                    $SourceHash = (
                        Get-FileHash `
                            -LiteralPath $FontFile.FullName `
                            -Algorithm SHA256
                    ).Hash

                    if ($ExistingHash -eq $SourceHash) {
                        Set-ItemProperty `
                            -Path $FontRegistryPath `
                            -Name $RegistryName `
                            -Value $DestinationPath `
                            -Type String

                        $SkippedCount++
                        continue
                    }
                }
            }

            # Copy only validated Nerd Font files.
            Copy-Item `
                -LiteralPath $FontFile.FullName `
                -Destination $DestinationPath `
                -Force

            # Register for the current Windows user.
            Set-ItemProperty `
                -Path $FontRegistryPath `
                -Name $RegistryName `
                -Value $DestinationPath `
                -Type String

            $InstalledCount++

            Write-Host "Installed: $($FontFile.Name)" `
                -ForegroundColor Green
        }

        Write-Host ''
        Write-Host "$AssetName installation complete." `
            -ForegroundColor Green

        Write-Host "  Installed or updated: $InstalledCount"
        Write-Host "  Already up to date:   $SkippedCount"
    }

    # --------------------------------------------------------
    # Install selected families
    # --------------------------------------------------------

    $FailedFonts = [System.Collections.Generic.List[string]]::new()

    foreach ($Font in $SelectedFonts) {
        try {
            Install-NerdFontFamily -AssetName $Font
        }
        catch {
            $FailedFonts.Add($Font)

            Write-Host ''
            Write-Host "Failed to install $Font" `
                -ForegroundColor Red

            Write-Host $_.Exception.Message `
                -ForegroundColor DarkRed
        }
    }

    # --------------------------------------------------------
    # Notify Windows that fonts have changed
    # --------------------------------------------------------

    if (-not ('NerdFontsInstaller.NativeMethods' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

namespace NerdFontsInstaller
{
    public static class NativeMethods
    {
        [DllImport("user32.dll", SetLastError = true)]
        public static extern IntPtr SendMessageTimeoutW(
            IntPtr hWnd,
            uint Msg,
            UIntPtr wParam,
            IntPtr lParam,
            uint fuFlags,
            uint uTimeout,
            out UIntPtr lpdwResult
        );
    }
}
'@
    }

    $Result = [UIntPtr]::Zero

    [void][NerdFontsInstaller.NativeMethods]::SendMessageTimeoutW(
        [IntPtr]::Zero,
        0x001D, # WM_FONTCHANGE
        [UIntPtr]::Zero,
        [IntPtr]::Zero,
        0x0002, # SMTO_ABORTIFHUNG
        5000,
        [ref]$Result
    )

    # --------------------------------------------------------
    # Summary
    # --------------------------------------------------------

    Write-Host ''
    Write-Host '============================================' `
        -ForegroundColor Cyan

    if ($FailedFonts.Count -eq 0) {
        Write-Host 'Nerd Fonts installation completed.' `
            -ForegroundColor Green
    }
    else {
        Write-Host 'Nerd Fonts installation completed with errors.' `
            -ForegroundColor Yellow

        Write-Host ''
        Write-Host 'Failed font families:' `
            -ForegroundColor Red

        foreach ($FailedFont in $FailedFonts) {
            Write-Host "  - $FailedFont" `
                -ForegroundColor Red
        }
    }

    Write-Host ''
    Write-Host "Font directory: $FontInstallDirectory"
    Write-Host "Registry path: $FontRegistryPath"

    Write-Host ''
    Write-Host 'Restart your terminal or application to use the fonts.'

    if ($FailedFonts.Count -gt 0) {
        throw 'One or more Nerd Font families could not be installed.'
    }
}
finally {
    $ProgressPreference = $OriginalProgressPreference

    if (
        Test-Path `
            -LiteralPath $TemporaryDirectory
    ) {
        Remove-Item `
            -LiteralPath $TemporaryDirectory `
            -Recurse `
            -Force `
            -ErrorAction SilentlyContinue
    }
}
