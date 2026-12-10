#Requires -Version 7.0

<#
.SYNOPSIS
    Bootstraps the hetfs/pwsh-config PowerShell profile on Windows.

.DESCRIPTION
    Downloads the project archive from GitHub, validates the project
    files, optionally installs developer dependencies, and deploys
    the PowerShell profile.

    The repository is extracted into a temporary directory.
    The installed profile does not depend on this temporary
    directory or on the Git repository location.

    No Git installation is required to bootstrap the profile.

    Compatible with:
        irm https://raw.githubusercontent.com/hetfs/pwsh-config/main/bootstrap.ps1 | iex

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
    Requires: Windows and PowerShell 7.0 or later.
#>

function Invoke-PwshConfigBootstrap {
    [CmdletBinding(
        SupportsShouldProcess,
        ConfirmImpact = 'Medium'
    )]
    param(
        [Parameter()]
        [ValidateScript({
            $Valid = (
                $_ -match '^[A-Za-z0-9][A-Za-z0-9._/-]*$' -and
                $_ -notmatch '\.\.' -and
                $_ -notmatch '//|@\{' -and
                $_ -notmatch '(^|/)\.' -and
                $_ -notmatch '(^|/)[^/]*\.lock($|/)' -and
                $_ -notmatch '[/.]$' -and
                $_ -notmatch '[\\:*?"<>|]'
            )

            if (-not $Valid) {
                throw "Invalid GitHub branch name: $_"
            }

            $true
        })]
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

    # ========================================================
    # 00. Platform and Configuration
    # ========================================================

    if (-not $IsWindows) {
        throw 'This bootstrap script supports Windows only.'
    }

    if ($PSVersionTable.PSVersion -lt [version]'7.0') {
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

    # ========================================================
    # 01. Preview
    # ========================================================

    if ($WhatIfPreference) {
        Write-Host ''
        Write-Host 'PowerShell Profile Bootstrap - WhatIf' -ForegroundColor Cyan
        Write-Host ''
        Write-Host "Repository: $ProjectUrl"
        Write-Host "Branch:     $Branch"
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

    # ========================================================
    # 02. Helper Functions
    # ========================================================

    function Find-PwshConfigProjectRoot {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [ValidateNotNullOrEmpty()]
            [string]$ExtractionDirectory
        )

        if (-not (
            Test-Path -LiteralPath $ExtractionDirectory -PathType Container
        )) {
            throw "Extraction directory not found: $ExtractionDirectory"
        }

        # Keep this inventory synchronized with setprofile.ps1
        # and Microsoft.PowerShell_profile.ps1.

        $RequiredFiles = @(
            'setup.ps1'
            'setprofile.ps1'
            'Microsoft.PowerShell_profile.ps1'

            # Shared profile modules.
            'profile/00-core.ps1'
            'profile/01-environment.ps1'
            'profile/02-editor.ps1'
            'profile/03-aliases.ps1'
            'profile/04-functions.ps1'
            'profile/05-navigation.ps1'
            'profile/06-git.ps1'
            'profile/07-psreadline.ps1'
            'profile/08-completions.ps1'
            'profile/09-prompt.ps1'
            'profile/10-docker.ps1'
            'profile/11-eza.ps1'
            'profile/12-bat.ps1'
            'profile/13-ripgrep.ps1'
            'profile/14-delta.ps1'
            'profile/15-fzf.ps1'
            'profile/16-zoxide.ps1'
            'profile/17-help.ps1'

            # Platform-specific extensions.
            'profile.d/windows.ps1'
            'profile.d/linux.ps1'
            'profile.d/macos.ps1'
        )

        $SetupFiles = @(
            Get-ChildItem `
                -LiteralPath $ExtractionDirectory `
                -Filter 'setup.ps1' `
                -File `
                -Recurse `
                -ErrorAction Stop
        )

        $ValidRoots = [System.Collections.Generic.List[string]]::new()
        $InvalidCandidates = [System.Collections.Generic.List[string]]::new()

        foreach ($SetupFile in $SetupFiles) {
            $CandidateRoot = $SetupFile.Directory.FullName
            $MissingFiles = [System.Collections.Generic.List[string]]::new()

            foreach ($RelativePath in $RequiredFiles) {
                $CandidateFile = Join-Path `
                    -Path $CandidateRoot `
                    -ChildPath $RelativePath

                if (-not (
                    Test-Path -LiteralPath $CandidateFile -PathType Leaf
                )) {
                    [void]$MissingFiles.Add($RelativePath)
                }
            }

            if ($MissingFiles.Count -eq 0) {
                [void]$ValidRoots.Add($CandidateRoot)
            }
            else {
                $MissingFileSummary = $MissingFiles -join ', '

                [void]$InvalidCandidates.Add(
                    "$CandidateRoot (missing: $MissingFileSummary)"
                )
            }
        }

        $UniqueRoots = @($ValidRoots | Select-Object -Unique)

        if ($UniqueRoots.Count -ne 1) {
            $CandidateDetails = if ($InvalidCandidates.Count -gt 0) {
                $InvalidCandidates -join [Environment]::NewLine
            }
            else {
                'No setup.ps1 file was found in the extracted archive.'
            }

            throw @"
Unable to identify a single valid pwsh-config project root
inside the downloaded archive.

Expected project files:
  setup.ps1
  setprofile.ps1
  Microsoft.PowerShell_profile.ps1
  profile\00-core.ps1 through profile\17-help.ps1
  profile.d\windows.ps1
  profile.d\linux.ps1
  profile.d\macos.ps1

Candidate details:
$CandidateDetails

The archive may be incomplete or the repository layout may have changed.
"@
        }

        return $UniqueRoots[0]
    }

    function Test-PwshConfigArchive {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [ValidateNotNullOrEmpty()]
            [string]$ArchivePath
        )

        if (-not (
            Test-Path -LiteralPath $ArchivePath -PathType Leaf
        )) {
            throw "Archive not found: $ArchivePath"
        }

        $ArchiveItem = Get-Item -LiteralPath $ArchivePath -ErrorAction Stop

        if ($ArchiveItem.Length -le 0) {
            throw 'The downloaded project archive is empty.'
        }

        try {
            Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop

            $ZipArchive = [System.IO.Compression.ZipFile]::OpenRead(
                $ArchivePath
            )

            try {
                if ($ZipArchive.Entries.Count -eq 0) {
                    throw 'The downloaded ZIP archive contains no entries.'
                }

                foreach ($Entry in $ZipArchive.Entries) {
                    if ([string]::IsNullOrWhiteSpace($Entry.FullName)) {
                        throw 'The archive contains an invalid entry name.'
                    }

                    if (
                        $Entry.FullName.StartsWith('/') -or
                        $Entry.FullName -match '(^|/)\.\.(/|$)' -or
                        $Entry.FullName -match '^[A-Za-z]:'
                    ) {
                        throw "Unsafe archive entry detected: $($Entry.FullName)"
                    }

                    # Reading each entry validates its compressed data
                    # and detects corrupt entries before extraction.
                    if (-not [string]::IsNullOrEmpty($Entry.Name)) {
                        $EntryStream = $null

                        try {
                            $EntryStream = $Entry.Open()
                            $Buffer = [byte[]]::new(81920)

                            while (
                                $EntryStream.Read(
                                    $Buffer,
                                    0,
                                    $Buffer.Length
                                ) -gt 0
                            ) {
                                # Read the complete entry.
                            }
                        }
                        finally {
                            if ($null -ne $EntryStream) {
                                $EntryStream.Dispose()
                            }
                        }
                    }
                }
            }
            finally {
                $ZipArchive.Dispose()
            }
        }
        catch {
            throw "ZIP archive validation failed: $($_.Exception.Message)"
        }

        return $true
    }

    function Invoke-BootstrapProjectScript {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [ValidateNotNullOrEmpty()]
            [string]$ScriptPath,

            [Parameter(Mandatory)]
            [ValidateNotNullOrEmpty()]
            [string]$Description
        )

        if (-not (
            Test-Path -LiteralPath $ScriptPath -PathType Leaf
        )) {
            throw "Required script not found: $ScriptPath"
        }

        $PreviousLastExitCode = Get-Variable `
            -Name LASTEXITCODE `
            -Scope Global `
            -ErrorAction SilentlyContinue

        $HadPreviousLastExitCode = $null -ne $PreviousLastExitCode
        $SavedLastExitCode = $null

        if ($HadPreviousLastExitCode) {
            $SavedLastExitCode = $PreviousLastExitCode.Value
        }

        $global:LASTEXITCODE = 0

        try {
            & $ScriptPath

            if (-not $?) {
                throw "$Description failed."
            }

            if ($global:LASTEXITCODE -ne 0) {
                throw (
                    '{0} failed with exit code {1}.' -f
                    $Description,
                    $global:LASTEXITCODE
                )
            }
        }
        finally {
            if ($HadPreviousLastExitCode) {
                $global:LASTEXITCODE = $SavedLastExitCode
            }
            else {
                Remove-Variable `
                    -Name LASTEXITCODE `
                    -Scope Global `
                    -ErrorAction SilentlyContinue
            }
        }
    }

    # ========================================================
    # 03. Download and Extract
    # ========================================================

    if (-not $PSCmdlet.ShouldProcess(
        $ArchiveUri,
        'Download and extract the pwsh-config project archive'
    )) {
        return
    }

    $TemporaryRoot = Join-Path `
        -Path ([System.IO.Path]::GetTempPath()) `
        -ChildPath (
            'pwsh-config-bootstrap-{0}' -f
            [guid]::NewGuid().ToString('N')
        )

    $ArchivePath = Join-Path `
        -Path $TemporaryRoot `
        -ChildPath 'pwsh-config.zip'

    $ExtractionDirectory = Join-Path `
        -Path $TemporaryRoot `
        -ChildPath 'extracted'

    $OriginalProgressPreference = $ProgressPreference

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
            -MaximumRedirection 5 `
            -ErrorAction Stop

        Write-Host 'Validating downloaded archive...' -ForegroundColor Cyan

        Test-PwshConfigArchive -ArchivePath $ArchivePath |
            Out-Null

        Write-Host 'Archive validation passed.' -ForegroundColor Green

        Write-Host 'Extracting project archive...' -ForegroundColor Cyan

        Expand-Archive `
            -LiteralPath $ArchivePath `
            -DestinationPath $ExtractionDirectory `
            -Force `
            -ErrorAction Stop

        $ProjectRoot = Find-PwshConfigProjectRoot `
            -ExtractionDirectory $ExtractionDirectory

        Write-Host ''
        Write-Host 'Project archive verified.' -ForegroundColor Green
        Write-Host "Project root: $ProjectRoot"

        # ====================================================
        # 04. Install Developer Dependencies
        # ====================================================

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

                Invoke-BootstrapProjectScript `
                    -ScriptPath $SetupPath `
                    -Description 'setup.ps1'
            }
            else {
                Write-Host 'Dependency installation was skipped.'
            }
        }
        else {
            Write-Host ''
            Write-Host 'Skipping dependency installation.'
        }

        # ====================================================
        # 05. Deploy PowerShell Profile
        # ====================================================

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

                Invoke-BootstrapProjectScript `
                    -ScriptPath $ProfileInstallerPath `
                    -Description 'setprofile.ps1'
            }
            else {
                Write-Host 'Profile deployment was skipped.'
            }
        }
        else {
            Write-Host ''
            Write-Host 'Skipping profile deployment.'
        }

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
        elseif (
            Test-Path -LiteralPath $TemporaryRoot -PathType Container
        ) {
            Remove-Item `
                -LiteralPath $TemporaryRoot `
                -Recurse `
                -Force `
                -ErrorAction SilentlyContinue
        }
    }
}

# ============================================================
# 04. Execute Bootstrap
# ============================================================

Invoke-PwshConfigBootstrap @args
