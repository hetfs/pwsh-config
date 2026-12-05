
#Requires -Version 7.0

<#
.SYNOPSIS
    Bootstraps the hetfs/pwsh-config PowerShell profile.

.DESCRIPTION
    Downloads the project archive from GitHub, validates the project
    files, optionally installs developer dependencies, and deploys
    the PowerShell profile.

    The repository is extracted into a temporary directory.
    The installed profile does not depend on this temporary
    directory or on the Git repository location.

    No Git installation is required to bootstrap the profile.

.PARAMETER Branch
    GitHub branch to download.

.PARAMETER SkipDependencies
    Skip setup.ps1 and dependency installation.

.PARAMETER SkipProfile
    Skip setprofile.ps1 and profile deployment.

.PARAMETER KeepDownload
    Keep the downloaded archive and extracted project for inspection.

.EXAMPLE
    .\bootstrap.ps1

.EXAMPLE
    .\bootstrap.ps1 -SkipDependencies

.EXAMPLE
    .\bootstrap.ps1 -WhatIf

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Requires: Windows and PowerShell 7.0 or later
#>

[CmdletBinding(
    SupportsShouldProcess,
    ConfirmImpact = 'Medium'
)]
param(
    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9._/-]+$')]
    [string]$Branch = 'main',

    [Parameter()]
    [switch]$SkipDependencies,

    [Parameter()]
    [switch]$SkipProfile,

    [Parameter()]
    [switch]$KeepDownload
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# Platform and Configuration
# ============================================================

if (-not $IsWindows) {
    throw 'This bootstrap script supports Windows only.'
}

if ($PSVersionTable.PSVersion.Major -lt 7) {
    throw 'PowerShell 7.0 or later is required.'
}

if ($SkipDependencies -and $SkipProfile) {
    throw 'Both dependency installation and profile deployment were skipped. Nothing to do.'
}

$RepositoryOwner = 'hetfs'
$RepositoryName = 'pwsh-config'

$ArchiveUri = 'https://codeload.github.com/{0}/{1}/zip/refs/heads/{2}' -f `
    $RepositoryOwner,
    $RepositoryName,
    $Branch

$ProjectUrl = 'https://github.com/{0}/{1}' -f `
    $RepositoryOwner,
    $RepositoryName

# ============================================================
# Preview
# ============================================================

if ($WhatIfPreference) {
    Write-Host ''
    Write-Host 'PowerShell Profile Bootstrap - WhatIf' -ForegroundColor Cyan
    Write-Host ''
    Write-Host "Repository: $ProjectUrl"
    Write-Host "Branch:    $Branch"
    Write-Host ''

    if (-not $SkipDependencies) {
        Write-Host 'Would download the project and run setup.ps1.'
    }

    if (-not $SkipProfile) {
        Write-Host 'Would run setprofile.ps1 to deploy the profile.'
    }

    Write-Host ''
    Write-Host 'No download, installation, or profile changes were performed.'
    return
}

# ============================================================
# Helper Functions
# ============================================================

#Requires -Version 7.0

function Invoke-PwshConfigBootstrap {
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'Stop'

    # Move the existing bootstrap logic into this function.
    #
    # Calls such as:
    #
    # $PSCmdlet.ShouldProcess(...)
    #
    # will now execute in the advanced function context.
}

Invoke-PwshConfigBootstrap
    $SetupFiles = @(
        Get-ChildItem `
            -LiteralPath $ExtractionDirectory `
            -Filter 'setup.ps1' `
            -File `
            -Recurse
    )

    $ValidRoots = foreach ($SetupFile in $SetupFiles) {
        $CandidateRoot = $SetupFile.Directory.FullName

        $RequiredFiles = @(
            'setup.ps1'
            'setprofile.ps1'
            'Microsoft.PowerShell_profile.ps1'
            'profile\00-core.ps1'
            'profile\01-environment.ps1'
            'profile\02-editor.ps1'
            'profile\03-aliases.ps1'
            'profile\04-functions.ps1'
            'profile\05-navigation.ps1'
            'profile\06-git.ps1'
            'profile\07-psreadline.ps1'
            'profile\08-completions.ps1'
            'profile\09-prompt.ps1'
            'profile\10-docker.ps1'
            'profile\11-help.ps1'
        )

        $AllFilesExist = $true

        foreach ($RelativePath in $RequiredFiles) {
            $CandidateFile = Join-Path `
                -Path $CandidateRoot `
                -ChildPath $RelativePath

            if (-not (Test-Path -LiteralPath $CandidateFile -PathType Leaf)) {
                $AllFilesExist = $false
                break
            }
        }

        if ($AllFilesExist) {
            $CandidateRoot
        }
    }

    $ValidRoots = @($ValidRoots | Select-Object -Unique)

    if ($ValidRoots.Count -ne 1) {
        throw @"
Unable to identify a single valid pwsh-config project root
inside the downloaded archive.

Expected project files:
  setup.ps1
  setprofile.ps1
  Microsoft.PowerShell_profile.ps1
  profile\00-core.ps1 through profile\11-help.ps1

The downloaded archive may be incomplete or have an unexpected layout.
"@
    }

    return $ValidRoots[0]

# ============================================================
# Download and Extract
# ============================================================

if (-not $PSCmdlet.ShouldProcess(
    $ArchiveUri,
    'Download and extract the pwsh-config project archive'
)) {
    return
}

$TemporaryRoot = Join-Path `
    -Path ([System.IO.Path]::GetTempPath()) `
    -ChildPath ('pwsh-config-bootstrap-{0}' -f [guid]::NewGuid().ToString('N'))

$ArchivePath = Join-Path -Path $TemporaryRoot -ChildPath 'pwsh-config.zip'
$ExtractionDirectory = Join-Path -Path $TemporaryRoot -ChildPath 'extracted'

$OriginalProgressPreference = $ProgressPreference
$BootstrapCompleted = $false

try {
    New-Item `
        -Path $ExtractionDirectory `
        -ItemType Directory `
        -Force |
        Out-Null

    Write-Host ''
    Write-Host 'Downloading pwsh-config...' -ForegroundColor Cyan
    Write-Host "Source: $ArchiveUri"

    $ProgressPreference = 'SilentlyContinue'

    Invoke-WebRequest `
        -Uri $ArchiveUri `
        -OutFile $ArchivePath `
        -MaximumRedirection 5

    if (-not (Test-Path -LiteralPath $ArchivePath -PathType Leaf)) {
        throw 'The project archive was not downloaded.'
    }

    $ArchiveItem = Get-Item -LiteralPath $ArchivePath

    if ($ArchiveItem.Length -le 0) {
        throw 'The downloaded project archive is empty.'
    }

    Write-Host 'Extracting project archive...' -ForegroundColor Cyan

    Expand-Archive `
        -LiteralPath $ArchivePath `
        -DestinationPath $ExtractionDirectory `
        -Force

    $ProjectRoot = Find-BootstrapProjectRoot `
        -ExtractionDirectory $ExtractionDirectory

    Write-Host ''
    Write-Host 'Project archive verified.' -ForegroundColor Green
    Write-Host "Project root: $ProjectRoot"

    # ========================================================
    # Install Developer Dependencies
    # ========================================================

    if (-not $SkipDependencies) {
        $SetupPath = Join-Path `
            -Path $ProjectRoot `
            -ChildPath 'setup.ps1'

        if ($PSCmdlet.ShouldProcess(
            $SetupPath,
            'Install pwsh-config developer dependencies'
        )) {
            Write-Host ''
            Write-Host 'Installing developer dependencies...' -ForegroundColor Cyan

            & $SetupPath

            if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) {
                throw "setup.ps1 failed with exit code $LASTEXITCODE."
            }
        }
        else {
            Write-Host 'Dependency installation was skipped.'
        }
    }
    else {
        Write-Host ''
        Write-Host 'Skipping dependency installation.'
    }

    # ========================================================
    # Deploy PowerShell Profile
    # ========================================================

    if (-not $SkipProfile) {
        $ProfileInstallerPath = Join-Path `
            -Path $ProjectRoot `
            -ChildPath 'setprofile.ps1'

        if ($PSCmdlet.ShouldProcess(
            $ProfileInstallerPath,
            'Deploy the pwsh-config PowerShell profile'
        )) {
            Write-Host ''
            Write-Host 'Deploying PowerShell profile...' -ForegroundColor Cyan

            & $ProfileInstallerPath

            if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) {
                throw "setprofile.ps1 failed with exit code $LASTEXITCODE."
            }
        }
        else {
            Write-Host 'Profile deployment was skipped.'
        }
    }
    else {
        Write-Host ''
        Write-Host 'Skipping profile deployment.'
    }

    $BootstrapCompleted = $true

    Write-Host ''
    Write-Host 'pwsh-config bootstrap completed.' -ForegroundColor Green

    if (-not $SkipProfile) {
        Write-Host 'Restart PowerShell to load the installed profile.'
    }
}
finally {
    $ProgressPreference = $OriginalProgressPreference

    if ($KeepDownload) {
        Write-Host ''
        Write-Host "Temporary project files retained: $TemporaryRoot"
    }
    elseif (Test-Path -LiteralPath $TemporaryRoot -PathType Container) {
        Remove-Item `
            -LiteralPath $TemporaryRoot `
            -Recurse `
            -Force `
            -ErrorAction SilentlyContinue
    }
}
