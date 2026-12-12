#Requires -Version 7.0
#Requires -PSEdition Core

<#
.SYNOPSIS
    Bootstraps the hetfs/pwsh-config PowerShell profile.

.DESCRIPTION
    Downloads the project archive from GitHub, validates the ZIP archive,
    safely extracts the project, verifies the project structure, and
    optionally installs dependencies and deploys the PowerShell profile.

    Project files are extracted into a temporary directory. The installed
    profile does not depend on that temporary directory or the Git repository.

    Git is not required.

    Compatible with:
        irm https://raw.githubusercontent.com/hetfs/pwsh-config/main/bootstrap.ps1 | iex

.PARAMETER Branch
    GitHub branch to download.

.PARAMETER SkipDependencies
    Skip setup.ps1 and dependency installation.

.PARAMETER SkipProfile
    Skip setprofile.ps1 and profile deployment.

.PARAMETER KeepDownload
    Retain the downloaded archive and extracted project for inspection.

.EXAMPLE
    .\bootstrap.ps1

.EXAMPLE
    .\bootstrap.ps1 -SkipDependencies

.EXAMPLE
    .\bootstrap.ps1 -SkipProfile

.EXAMPLE
    .\bootstrap.ps1 -SkipDependencies -SkipProfile -KeepDownload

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

function Invoke-PwshConfigBootstrap {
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
    # 00. Platform and Configuration
    # ============================================================

    if (-not $IsWindows) {
        throw 'This bootstrap script supports Windows only.'
    }

    if ($PSVersionTable.PSVersion -lt [version]'7.0') {
        throw 'PowerShell 7.0 or later is required.'
    }

    if (
        [string]::IsNullOrWhiteSpace($Branch) -or
        $Branch.StartsWith('/') -or
        $Branch.EndsWith('/') -or
        $Branch.Contains('//') -or
        $Branch.Split('/') -contains '..' -or
        $Branch.Split('/') -contains '.'
    ) {
        throw "Invalid GitHub branch name: $Branch"
    }

    $RepositoryOwner = 'hetfs'
    $RepositoryName = 'pwsh-config'

    $EncodedBranch = (
        $Branch.Split('/') |
            ForEach-Object {
                [System.Uri]::EscapeDataString($_)
            }
    ) -join '/'

    $ArchiveUri = (
        'https://codeload.github.com/{0}/{1}/zip/refs/heads/{2}' -f
        $RepositoryOwner,
        $RepositoryName,
        $EncodedBranch
    )

    $ProjectUrl = 'https://github.com/{0}/{1}' -f
        $RepositoryOwner,
        $RepositoryName

    # ============================================================
    # 01. WhatIf Preview
    # ============================================================

    if ($WhatIfPreference) {
        Write-Host ''
        Write-Host 'PowerShell Profile Bootstrap - WhatIf' -ForegroundColor Cyan
        Write-Host ''
        Write-Host "Repository: $ProjectUrl"
        Write-Host "Branch:     $Branch"
        Write-Host ''

        Write-Host 'Would download the project archive.'
        Write-Host 'Would validate the archive and project structure.'

        if ($SkipDependencies) {
            Write-Host 'Dependency installation: skipped.'
        }
        else {
            Write-Host 'Would verify Microsoft.WinGet.Client.'
            Write-Host 'Would run setup.ps1 in a separate PowerShell process.'
        }

        if ($SkipProfile) {
            Write-Host 'Profile deployment: skipped.'
        }
        else {
            Write-Host 'Would run setprofile.ps1 in a separate PowerShell process.'
        }

        if ($KeepDownload) {
            Write-Host 'Temporary project files: retain.'
        }
        else {
            Write-Host 'Temporary project files: remove after execution.'
        }

        Write-Host ''
        Write-Host 'WhatIf preview completed. No changes were made.' -ForegroundColor Yellow
        return
    }

    # ============================================================
    # 02. Dependency Prerequisites
    # ============================================================

    function Test-PwshConfigSetupPrerequisites {
        [CmdletBinding()]
        param()

        $AvailableModules = @(
            Get-Module -ListAvailable -Name 'Microsoft.WinGet.Client'
        )

        if ($AvailableModules.Count -eq 0) {
            throw @'
The required PowerShell module Microsoft.WinGet.Client is not installed.

Dependency installation cannot proceed because setup.ps1 requires this
module for strict WinGet package inventory.

Install it in the current user scope, then run bootstrap.ps1 again:

    Install-Module Microsoft.WinGet.Client -Scope CurrentUser -Repository PSGallery -Force

The bootstrap does not install or update this module automatically.
'@
        }

        $SelectedModule = $AvailableModules |
            Sort-Object Version -Descending |
            Select-Object -First 1

        if ($null -eq $SelectedModule) {
            throw 'Microsoft.WinGet.Client was found but no usable module version was selected.'
        }

        Write-Host (
            'WinGet module available: Microsoft.WinGet.Client {0}' -f
            $SelectedModule.Version
        ) -ForegroundColor Green

        # Confirm that the selected module can actually be imported.
        Import-Module `
            -Name $SelectedModule.Path `
            -ErrorAction Stop

        Write-Host 'WinGet module import verified.' -ForegroundColor Green

        return $true
    }

    # ============================================================
    # 03. ZIP Archive Validation
    # ============================================================

    function Test-PwshConfigArchive {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [ValidateNotNullOrEmpty()]
            [string]$ArchivePath
        )

        if (-not (Test-Path -LiteralPath $ArchivePath -PathType Leaf)) {
            throw "Archive not found: $ArchivePath"
        }

        $ArchiveItem = Get-Item -LiteralPath $ArchivePath

        if ($ArchiveItem.Length -le 0) {
            throw 'The downloaded archive is empty.'
        }

        $MaximumArchiveSize = 512MB

        if ($ArchiveItem.Length -gt $MaximumArchiveSize) {
            throw 'The downloaded archive exceeds the 512 MB size limit.'
        }

        Add-Type -AssemblyName System.IO.Compression

        $MaximumEntries = 20000
        $MaximumEntrySize = 256MB
        $MaximumTotalSize = 1GB

        $TotalUncompressedSize = [long]0
        $EntryCount = 0

        $InvalidFileNameCharacters = (
            [System.IO.Path]::GetInvalidFileNameChars()
        )

        $ReservedNamePattern = (
            '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\..*)?$'
        )

        $FileStream = $null
        $ZipArchive = $null

        try {
            $FileStream = [System.IO.File]::OpenRead($ArchivePath)

            $ZipArchive = [System.IO.Compression.ZipArchive]::new(
                $FileStream,
                [System.IO.Compression.ZipArchiveMode]::Read,
                $false
            )

            foreach ($Entry in $ZipArchive.Entries) {
                $EntryCount++

                if ($EntryCount -gt $MaximumEntries) {
                    throw "Archive contains more than $MaximumEntries entries."
                }

                $EntryName = $Entry.FullName

                if ([string]::IsNullOrWhiteSpace($EntryName)) {
                    throw 'Archive contains an entry with an empty name.'
                }

                # ZIP paths must use forward slashes.
                if ($EntryName.Contains('\')) {
                    throw "Archive contains an invalid path: $EntryName"
                }

                # Reject absolute and rooted paths.
                if (
                    $EntryName.StartsWith('/') -or
                    $EntryName -match '^[A-Za-z]:' -or
                    $EntryName.StartsWith('//')
                ) {
                    throw "Archive contains an absolute path: $EntryName"
                }

                $IsDirectory = $EntryName.EndsWith('/')
                $NormalizedName = $EntryName.TrimEnd('/')

                if ([string]::IsNullOrWhiteSpace($NormalizedName)) {
                    throw 'Archive contains an invalid directory entry.'
                }

                $Segments = $NormalizedName.Split('/')

                foreach ($Segment in $Segments) {
                    if (
                        [string]::IsNullOrWhiteSpace($Segment) -or
                        $Segment -eq '.' -or
                        $Segment -eq '..'
                    ) {
                        throw "Archive contains an unsafe path: $EntryName"
                    }

                    if ($Segment -match $ReservedNamePattern) {
                        throw "Archive contains a reserved Windows name: $EntryName"
                    }

                    if (
                        $Segment.EndsWith('.') -or
                        $Segment.EndsWith(' ')
                    ) {
                        throw "Archive contains an invalid Windows path: $EntryName"
                    }

                    foreach ($Character in $InvalidFileNameCharacters) {
                        if ($Segment.Contains([string]$Character)) {
                            throw "Archive contains an invalid filename: $EntryName"
                        }
                    }
                }

                # Reject Unix symbolic links.
                $UnixFileType = (
                    ($Entry.ExternalAttributes -shr 16) -band 0xF000
                )

                if ($UnixFileType -eq 0xA000) {
                    throw "Archive contains a symbolic link: $EntryName"
                }

                if ($IsDirectory) {
                    continue
                }

                if ($Entry.Length -lt 0) {
                    throw "Archive contains an invalid entry size: $EntryName"
                }

                if ($Entry.Length -gt $MaximumEntrySize) {
                    throw "Archive entry exceeds the 256 MB limit: $EntryName"
                }

                $TotalUncompressedSize += $Entry.Length

                if ($TotalUncompressedSize -gt $MaximumTotalSize) {
                    throw 'Archive exceeds the 1 GB uncompressed size limit.'
                }

                # Read each entry to detect corrupt or incomplete data.
                $EntryStream = $null

                try {
                    $EntryStream = $Entry.Open()
                    $Buffer = [byte[]]::new(81920)
                    $ActualEntrySize = [long]0

                    while (
                        ($BytesRead = $EntryStream.Read(
                            $Buffer,
                            0,
                            $Buffer.Length
                        )) -gt 0
                    ) {
                        $ActualEntrySize += $BytesRead

                        if ($ActualEntrySize -gt $MaximumEntrySize) {
                            throw "Archive entry exceeds the size limit: $EntryName"
                        }
                    }

                    if ($ActualEntrySize -ne $Entry.Length) {
                        throw "Archive entry size validation failed: $EntryName"
                    }
                }
                finally {
                    if ($null -ne $EntryStream) {
                        $EntryStream.Dispose()
                    }
                }
            }

            if ($EntryCount -eq 0) {
                throw 'The archive does not contain any entries.'
            }

            Write-Host (
                'Archive validation passed: {0} entries, {1:N2} MB uncompressed.' -f
                $EntryCount,
                ($TotalUncompressedSize / 1MB)
            ) -ForegroundColor Green

            return $true
        }
        catch {
            throw "ZIP archive validation failed: $($_.Exception.Message)"
        }
        finally {
            if ($null -ne $ZipArchive) {
                $ZipArchive.Dispose()
            }

            if ($null -ne $FileStream) {
                $FileStream.Dispose()
            }
        }
    }

    # ============================================================
    # 04. Safe Archive Extraction
    # ============================================================

    function Expand-PwshConfigArchive {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [ValidateNotNullOrEmpty()]
            [string]$ArchivePath,

            [Parameter(Mandatory)]
            [ValidateNotNullOrEmpty()]
            [string]$DestinationPath
        )

        Add-Type -AssemblyName System.IO.Compression

        $DestinationRoot = [System.IO.Path]::GetFullPath(
            $DestinationPath
        )

        [System.IO.Directory]::CreateDirectory(
            $DestinationRoot
        ) | Out-Null

        $RootPrefix = $DestinationRoot.TrimEnd(
            [System.IO.Path]::DirectorySeparatorChar
        ) + [System.IO.Path]::DirectorySeparatorChar

        $FileStream = $null
        $ZipArchive = $null

        try {
            $FileStream = [System.IO.File]::OpenRead($ArchivePath)

            $ZipArchive = [System.IO.Compression.ZipArchive]::new(
                $FileStream,
                [System.IO.Compression.ZipArchiveMode]::Read,
                $false
            )

            foreach ($Entry in $ZipArchive.Entries) {
                $RelativePath = $Entry.FullName.Replace(
                    '/',
                    [System.IO.Path]::DirectorySeparatorChar
                )

                $DestinationFile = [System.IO.Path]::GetFullPath(
                    [System.IO.Path]::Combine(
                        $DestinationRoot,
                        $RelativePath
                    )
                )

                # Prevent extraction outside the destination directory.
                if (
                    -not $DestinationFile.StartsWith(
                        $RootPrefix,
                        [System.StringComparison]::OrdinalIgnoreCase
                    )
                ) {
                    throw "Unsafe extraction destination: $($Entry.FullName)"
                }

                if ($Entry.FullName.EndsWith('/')) {
                    [System.IO.Directory]::CreateDirectory(
                        $DestinationFile
                    ) | Out-Null

                    continue
                }

                $ParentDirectory = [System.IO.Path]::GetDirectoryName(
                    $DestinationFile
                )

                [System.IO.Directory]::CreateDirectory(
                    $ParentDirectory
                ) | Out-Null

                $InputStream = $null
                $OutputStream = $null

                try {
                    $InputStream = $Entry.Open()

                    # CreateNew prevents silently overwriting duplicate entries.
                    $OutputStream = [System.IO.File]::Open(
                        $DestinationFile,
                        [System.IO.FileMode]::CreateNew,
                        [System.IO.FileAccess]::Write,
                        [System.IO.FileShare]::None
                    )

                    $InputStream.CopyTo($OutputStream)
                }
                finally {
                    if ($null -ne $OutputStream) {
                        $OutputStream.Dispose()
                    }

                    if ($null -ne $InputStream) {
                        $InputStream.Dispose()
                    }
                }
            }
        }
        finally {
            if ($null -ne $ZipArchive) {
                $ZipArchive.Dispose()
            }

            if ($null -ne $FileStream) {
                $FileStream.Dispose()
            }
        }
    }

    # ============================================================
    # 05. Project Root Validation
    # ============================================================

    function Find-PwshConfigProjectRoot {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [ValidateNotNullOrEmpty()]
            [string]$ExtractionDirectory
        )

        if (
            -not (
                Test-Path -LiteralPath $ExtractionDirectory -PathType Container
            )
        ) {
            throw "Extraction directory not found: $ExtractionDirectory"
        }

        $RequiredFiles = @(
            'setup.ps1'
            'setprofile.ps1'
            'uninstall.ps1'
            'Microsoft.PowerShell_profile.ps1'
            'New-HETFSCustom.ps1'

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
            'profile\11-eza.ps1'
            'profile\12-bat.ps1'
            'profile\13-ripgrep.ps1'
            'profile\14-delta.ps1'
            'profile\15-fzf.ps1'
            'profile\16-zoxide.ps1'
            'profile\17-help.ps1'

            'profile.d\windows.ps1'
            'profile.d\linux.ps1'
            'profile.d\macOS.ps1'
        )

        $SetupFiles = @(
            Get-ChildItem `
                -LiteralPath $ExtractionDirectory `
                -Filter 'setup.ps1' `
                -File `
                -Recurse `
                -ErrorAction Stop
        )

        $ValidRoots = foreach ($SetupFile in $SetupFiles) {
            $CandidateRoot = $SetupFile.Directory.FullName
            $AllFilesExist = $true

            foreach ($RelativePath in $RequiredFiles) {
                $CandidateFile = Join-Path `
                    -Path $CandidateRoot `
                    -ChildPath $RelativePath

                if (
                    -not (
                        Test-Path `
                            -LiteralPath $CandidateFile `
                            -PathType Leaf
                    )
                ) {
                    $AllFilesExist = $false
                    break
                }
            }

            if ($AllFilesExist) {
                $CandidateRoot
            }
        }

        $ValidRoots = @(
            $ValidRoots | Select-Object -Unique
        )

        if ($ValidRoots.Count -ne 1) {
            throw @"
Unable to identify a single valid pwsh-config project root.

Expected project files include:
  setup.ps1
  setprofile.ps1
  uninstall.ps1
  Microsoft.PowerShell_profile.ps1
  New-HETFSCustom.ps1
  profile\00-core.ps1 through profile\17-help.ps1
  profile.d\windows.ps1
  profile.d\linux.ps1
  profile.d\macOS.ps1

The downloaded archive may be incomplete or have an unexpected layout.
"@
        }

        return $ValidRoots[0]
    }

    # ============================================================
    # 06. Execute Project Scripts in a Child Process
    # ============================================================

    function Invoke-BootstrapProjectScript {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [ValidateScript({
                Test-Path -LiteralPath $_ -PathType Leaf
            })]
            [string]$ScriptPath,

            [Parameter(Mandatory)]
            [ValidateNotNullOrEmpty()]
            [string]$Description
        )

        $PowerShellExecutable = Join-Path `
            -Path $PSHOME `
            -ChildPath 'pwsh.exe'

        if (
            -not (
                Test-Path `
                    -LiteralPath $PowerShellExecutable `
                    -PathType Leaf
            )
        ) {
            throw "PowerShell executable not found: $PowerShellExecutable"
        }

        $ResolvedScriptPath = (
            Resolve-Path -LiteralPath $ScriptPath -ErrorAction Stop
        ).Path

        Write-Host (
            'Executing {0} in a separate PowerShell process...' -f
            $Description
        ) -ForegroundColor Cyan

        $Process = $null

        try {
            $StartInfo = [System.Diagnostics.ProcessStartInfo]::new()

            $StartInfo.FileName = $PowerShellExecutable
            $StartInfo.UseShellExecute = $false
            $StartInfo.CreateNoWindow = $false

            # Pass arguments separately to preserve paths containing spaces.
            [void]$StartInfo.ArgumentList.Add('-NoLogo')
            [void]$StartInfo.ArgumentList.Add('-NoProfile')
            [void]$StartInfo.ArgumentList.Add('-NonInteractive')
            [void]$StartInfo.ArgumentList.Add('-File')
            [void]$StartInfo.ArgumentList.Add($ResolvedScriptPath)

            $Process = [System.Diagnostics.Process]::new()
            $Process.StartInfo = $StartInfo

            if (-not $Process.Start()) {
                throw "Unable to start the PowerShell process for $Description."
            }

            $Process.WaitForExit()

            $ChildExitCode = $Process.ExitCode

            if ($ChildExitCode -ne 0) {
                throw (
                    '{0} failed with exit code {1}.' -f
                    $Description,
                    $ChildExitCode
                )
            }
        }
        catch {
            throw (
                'Unable to execute {0}: {1}' -f
                $Description,
                $_.Exception.Message
            )
        }
        finally {
            if ($null -ne $Process) {
                $Process.Dispose()
            }
        }

        Write-Host (
            '{0} completed successfully.' -f $Description
        ) -ForegroundColor Green
    }

    # ============================================================
    # 07. Download and Extract
    # ============================================================

    if (
        -not $PSCmdlet.ShouldProcess(
            $ArchiveUri,
            'Download, validate, and extract the pwsh-config project archive'
        )
    ) {
        return
    }

    # Check prerequisites before downloading or changing anything.
    if (-not $SkipDependencies) {
        Write-Host ''
        Write-Host 'Checking dependency installation prerequisites...' `
            -ForegroundColor Cyan

        Test-PwshConfigSetupPrerequisites | Out-Null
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
        [System.IO.Directory]::CreateDirectory(
            $ExtractionDirectory
        ) | Out-Null

        Write-Host ''
        Write-Host 'Downloading pwsh-config...' -ForegroundColor Cyan
        Write-Host "Source: $ArchiveUri"

        $ProgressPreference = 'SilentlyContinue'

        Invoke-WebRequest `
            -Uri $ArchiveUri `
            -OutFile $ArchivePath `
            -MaximumRedirection 5 `
            -ErrorAction Stop

        if (-not (Test-Path -LiteralPath $ArchivePath -PathType Leaf)) {
            throw 'The project archive was not downloaded.'
        }

        # Validate the archive before extracting anything.
        Write-Host ''
        Write-Host 'Validating project archive...' -ForegroundColor Cyan

        Test-PwshConfigArchive -ArchivePath $ArchivePath | Out-Null

        # Extract only after archive validation succeeds.
        Write-Host ''
        Write-Host 'Extracting project archive...' -ForegroundColor Cyan

        Expand-PwshConfigArchive `
            -ArchivePath $ArchivePath `
            -DestinationPath $ExtractionDirectory

        # Verify the expected project layout.
        $ProjectRoot = Find-PwshConfigProjectRoot `
            -ExtractionDirectory $ExtractionDirectory

        Write-Host ''
        Write-Host 'Project archive verified.' -ForegroundColor Green
        Write-Host "Project root: $ProjectRoot"

        # ========================================================
        # 08. Install Developer Dependencies
        # ========================================================

        if ($SkipDependencies) {
            Write-Host ''
            Write-Host 'Skipping dependency installation.'
        }
        else {
            $SetupPath = Join-Path `
                -Path $ProjectRoot `
                -ChildPath 'setup.ps1'

            if (
                $PSCmdlet.ShouldProcess(
                    $SetupPath,
                    'Install pwsh-config developer dependencies'
                )
            ) {
                Write-Host ''
                Write-Host 'Installing developer dependencies...' `
                    -ForegroundColor Cyan

                Invoke-BootstrapProjectScript `
                    -ScriptPath $SetupPath `
                    -Description 'setup.ps1'
            }
            else {
                Write-Host 'Dependency installation was skipped.'
            }
        }

        # ========================================================
        # 09. Deploy PowerShell Profile
        # ========================================================

        if ($SkipProfile) {
            Write-Host ''
            Write-Host 'Skipping profile deployment.'
        }
        else {
            $ProfileInstallerPath = Join-Path `
                -Path $ProjectRoot `
                -ChildPath 'setprofile.ps1'

            if (
                $PSCmdlet.ShouldProcess(
                    $ProfileInstallerPath,
                    'Deploy the pwsh-config PowerShell profile'
                )
            ) {
                Write-Host ''
                Write-Host 'Deploying PowerShell profile...' `
                    -ForegroundColor Cyan

                Invoke-BootstrapProjectScript `
                    -ScriptPath $ProfileInstallerPath `
                    -Description 'setprofile.ps1'
            }
            else {
                Write-Host 'Profile deployment was skipped.'
            }
        }

        # ========================================================
        # 10. Completion
        # ========================================================

        Write-Host ''
        Write-Host 'pwsh-config bootstrap completed.' -ForegroundColor Green

        if (-not $SkipProfile) {
            Write-Host 'Restart PowerShell to load the installed profile.'
        }

        if ($SkipDependencies -and $SkipProfile) {
            Write-Host ''
            Write-Host 'Archive-only validation completed.' -ForegroundColor Green
            Write-Host 'No dependencies were installed and no profile was deployed.'
        }
    }
    finally {
        $ProgressPreference = $OriginalProgressPreference

        if (
            $KeepDownload -and
            (Test-Path -LiteralPath $TemporaryRoot -PathType Container)
        ) {
            Write-Host ''
            Write-Host "Temporary project files retained: $TemporaryRoot" `
                -ForegroundColor Yellow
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

# ================================================================
# 11. Execute Bootstrap
# ================================================================

Invoke-PwshConfigBootstrap @PSBoundParameters
