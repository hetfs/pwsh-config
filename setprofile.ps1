#Requires -Version 7.0

<#
.SYNOPSIS
    Installs or updates the modular PowerShell profile runtime.

.DESCRIPTION
    Deploys the managed runtime to:
        <current-host profile directory>\pwsh-config

    Installs a stable loader at $PROFILE. The loader resolves the
    runtime relative to its own directory and does not depend on the
    Git repository's location.

    All managed source scripts are parser-checked before deployment.
    A SHA-256 manifest records the managed runtime files.
    Modified or untracked managed files are not overwritten.

    Existing managed files and the current-host loader are backed up.
    Deployment is rolled back if a commit operation fails.

    HETFSCustom.ps1, Modules, Scripts, other profile files, and
    unrelated files are preserved.

    Profile startup remains offline. Run this script explicitly
    to install or update the profile.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Requires: PowerShell 7.0 or later
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# Paths and Managed File Inventory
# ============================================================

$ProjectRoot = [System.IO.Path]::GetFullPath($PSScriptRoot)
$ProfilePath = [System.IO.Path]::GetFullPath($PROFILE)
$ProfileDirectory = Split-Path -Path $ProfilePath -Parent

if ([string]::IsNullOrWhiteSpace($ProfilePath) -or
    [string]::IsNullOrWhiteSpace($ProfileDirectory)) {
    throw 'Unable to determine the current-host PowerShell profile path.'
}

$SourceEntryPoint = Join-Path -Path $ProjectRoot -ChildPath 'Microsoft.PowerShell_profile.ps1'
$SourceProfileDirectory = Join-Path -Path $ProjectRoot -ChildPath 'profile'

$RuntimeDirectory = Join-Path -Path $ProfileDirectory -ChildPath 'pwsh-config'
$ManifestPath = Join-Path -Path $RuntimeDirectory -ChildPath '.pwsh-config-manifest.json'

$ManagedRelativePaths = @(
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

# ============================================================
# Helper Functions
# ============================================================

function Get-FileSha256 {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

function Get-UniqueBackupDirectory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ParentPath
    )

    $Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $Candidate = Join-Path -Path $ParentPath -ChildPath "pwsh-config.backup.$Timestamp"

    while (Test-Path -LiteralPath $Candidate) {
        $Candidate = Join-Path -Path $ParentPath -ChildPath (
            'pwsh-config.backup.{0}.{1}' -f
            $Timestamp,
            [guid]::NewGuid().ToString('N')
        )
    }

    $Candidate
}

function ConvertTo-NormalizedText {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [string]$Text
    )

    if ($null -eq $Text) {
        return ''
    }

    ($Text -replace "`r`n?", "`n").TrimEnd([char]10)
}

function Get-StableLoaderContent {
    [CmdletBinding()]
    param()

    @'
#Requires -Version 7.0

# Managed by hetfs/pwsh-config
# https://github.com/hetfs/pwsh-config

$ProfileRuntimeRoot = Join-Path -Path $PSScriptRoot -ChildPath 'pwsh-config'
$ProfileEntryPoint = Join-Path -Path $ProfileRuntimeRoot -ChildPath 'Microsoft.PowerShell_profile.ps1'

if (-not (Test-Path -LiteralPath $ProfileEntryPoint -PathType Leaf)) {
    Write-Warning "Installed PowerShell profile runtime not found: $ProfileEntryPoint"
    return
}

. $ProfileEntryPoint
'@
}

function Test-PathIsWithinDirectory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ParentPath,

        [Parameter(Mandatory)]
        [string]$ChildPath
    )

    $ParentFull = [System.IO.Path]::GetFullPath($ParentPath).TrimEnd(
        [System.IO.Path]::DirectorySeparatorChar,
        [System.IO.Path]::AltDirectorySeparatorChar
    )
    $ChildFull = [System.IO.Path]::GetFullPath($ChildPath)
    $Prefix = $ParentFull + [System.IO.Path]::DirectorySeparatorChar

    $ChildFull.StartsWith(
        $Prefix,
        [System.StringComparison]::OrdinalIgnoreCase
    )
}

function Test-RecognizedLegacyLoader {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Content
    )

    $Normalized = ConvertTo-NormalizedText -Text $Content

    $CommonHeader = '\A#Requires -Version 7\.0\s*\n\s*# Managed by hetfs/pwsh-config\s*\n\s*# https://github\.com/hetfs/pwsh-config\s*\n\s*\$ProfileProjectRoot = ''(?:[^'']|'')*''\s*\n'
    $CommonTail = '\s*if \(-not \(Test-Path -LiteralPath \$ProfileEntryPoint -PathType Leaf\)\) \{\s*\n\s*Write-Warning "PowerShell profile project not found: \$ProfileEntryPoint"\s*\n\s*return\s*\n\s*\}\s*\n\s*\. \$ProfileEntryPoint\s*\z'

    $CorrectJoin = '\s*\$ProfileEntryPoint = Join-Path -Path \$ProfileProjectRoot -ChildPath ''Microsoft\.PowerShell_profile\.ps1''\s*\n'
    $KnownBrokenJoin = '\s*\$ProfileEntryPoint = Join-Path -Path \$ProfileProjectRoot\s*\n\s*-ChildPath ''Microsoft\.PowerShell_profile\.ps1''\s*\n'

    return (
        ($Normalized -match ($CommonHeader + $CorrectJoin + $CommonTail)) -or
        ($Normalized -match ($CommonHeader + $KnownBrokenJoin + $CommonTail))
    )
}

function Write-AtomicTextFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Content
    )

    $Parent = Split-Path -Path $Path -Parent
    New-Item -Path $Parent -ItemType Directory -Force | Out-Null

    $TemporaryPath = Join-Path -Path $Parent -ChildPath (
        '.{0}.{1}.tmp' -f
        [System.IO.Path]::GetFileName($Path),
        [guid]::NewGuid().ToString('N')
    )

    try {
        [System.IO.File]::WriteAllText(
            $TemporaryPath,
            $Content,
            [System.Text.UTF8Encoding]::new($false)
        )

        if (Test-Path -LiteralPath $Path -PathType Leaf) {
            [System.IO.File]::Move($TemporaryPath, $Path, $true)
        }
        else {
            [System.IO.File]::Move($TemporaryPath, $Path)
        }
    }
    finally {
        if (Test-Path -LiteralPath $TemporaryPath -PathType Leaf) {
            Remove-Item -LiteralPath $TemporaryPath -Force -ErrorAction SilentlyContinue
        }
    }
}

# ============================================================
# Validate Source Before Changing the Installation
# ============================================================

if (-not (Test-Path -LiteralPath $SourceEntryPoint -PathType Leaf)) {
    throw "Required managed source file is missing: $SourceEntryPoint"
}

$SourceFiles = foreach ($RelativePath in $ManagedRelativePaths) {
    Join-Path -Path $ProjectRoot -ChildPath $RelativePath
}

foreach ($SourceFile in $SourceFiles) {
    if (-not (Test-Path -LiteralPath $SourceFile -PathType Leaf)) {
        throw "Required managed source file is missing: $SourceFile"
    }

    $ParseTokens = $null
    $ParseErrors = $null

    [System.Management.Automation.Language.Parser]::ParseFile(
        $SourceFile,
        [ref]$ParseTokens,
        [ref]$ParseErrors
    ) | Out-Null

    if ($ParseErrors.Count -gt 0) {
        $ErrorText = $ParseErrors | ForEach-Object {
            '{0} (line {1}, column {2})' -f
            $_.Message,
            $_.Extent.StartLineNumber,
            $_.Extent.StartColumnNumber
        }

        throw @"
A managed source file contains PowerShell syntax errors.

File: $SourceFile

$($ErrorText -join [Environment]::NewLine)
"@
    }
}

# ============================================================
# Inspect Existing Runtime and Manifest
# ============================================================

$RuntimeExists = Test-Path -LiteralPath $RuntimeDirectory -PathType Container
$ManifestExists = Test-Path -LiteralPath $ManifestPath -PathType Leaf
$OldManifest = $null

if ($RuntimeExists -and -not $ManifestExists) {
    throw @"
The runtime directory already exists but has no ownership manifest.

To avoid overwriting unknown files, installation stopped without
changing anything.

Runtime: $RuntimeDirectory
"@
}

if ($ManifestExists) {
    try {
        $OldManifest = Get-Content -LiteralPath $ManifestPath -Raw |
            ConvertFrom-Json -AsHashtable
    }
    catch {
        throw "The installation manifest is unreadable: $ManifestPath"
    }

    if ($OldManifest.Project -ne 'hetfs/pwsh-config' -or
        -not ($OldManifest.Files -is [System.Collections.IDictionary])) {
        throw "The installation manifest is not recognized: $ManifestPath"
    }

    foreach ($RelativePath in $OldManifest.Files.Keys) {
        $RelativePath = [string]$RelativePath

        if ($RelativePath -notin $ManagedRelativePaths) {
            throw "The manifest contains an unexpected managed path: $RelativePath"
        }

        if ([System.IO.Path]::IsPathRooted($RelativePath) -or
            ($RelativePath -split '[\\/]' | Where-Object { $_ -eq '..' })) {
            throw "The manifest contains an unsafe path: $RelativePath"
        }

        $InstalledFile = Join-Path -Path $RuntimeDirectory -ChildPath $RelativePath

        if (-not (Test-PathIsWithinDirectory -ParentPath $RuntimeDirectory -ChildPath $InstalledFile)) {
            throw "The manifest path escapes the runtime directory: $RelativePath"
        }

        if (Test-Path -LiteralPath $InstalledFile -PathType Leaf) {
            $ActualHash = Get-FileSha256 -Path $InstalledFile
            $RecordedHash = [string]$OldManifest.Files[$RelativePath]

            if ($ActualHash -ne $RecordedHash) {
                throw @"
A managed runtime file has changed since the previous installation.

The installer will not overwrite it automatically.

File: $InstalledFile

Save your changes elsewhere or restore the managed file, then run
the installer again.
"@
            }
        }
    }
}

# ============================================================
# Inspect Existing Profile Loader
# ============================================================

$LoaderContent = Get-StableLoaderContent
$LoaderNormalized = ConvertTo-NormalizedText -Text $LoaderContent

$ProfileExists = Test-Path -LiteralPath $ProfilePath -PathType Leaf
$ExistingProfileContent = $null
$LoaderIsExact = $false
$LoaderIsRecognizedLegacy = $false

if ($ProfileExists) {
    $ExistingProfileContent = Get-Content -LiteralPath $ProfilePath -Raw
    $ExistingNormalized = ConvertTo-NormalizedText -Text $ExistingProfileContent

    if ([string]::Equals(
        $ExistingNormalized,
        $LoaderNormalized,
        [System.StringComparison]::Ordinal
    )) {
        $LoaderIsExact = $true
    }
    elseif ($ExistingProfileContent -match '(?m)^# Managed by hetfs/pwsh-config$') {
        if (Test-RecognizedLegacyLoader -Content $ExistingProfileContent) {
            $LoaderIsRecognizedLegacy = $true
        }
        else {
            throw @"
The current-host profile contains the project-managed marker,
but it is not the expected stable loader or a recognized legacy loader.

It may have been customized. No files were changed.

Profile: $ProfilePath
"@
        }
    }
    else {
        throw @"
The current-host profile already exists but is not a recognized
pwsh-config loader.

To protect your existing profile, the installer will not replace it.

Profile: $ProfilePath

Move or back up your existing profile content and configure it
to load HETFSCustom.ps1 or the installed runtime as appropriate,
then run the installer again.
"@
    }
}

# ============================================================
# Determine Whether an Update Is Required
# ============================================================

$SourceHashes = @{}

foreach ($RelativePath in $ManagedRelativePaths) {
    $SourceFile = Join-Path -Path $ProjectRoot -ChildPath $RelativePath
    $SourceHashes[$RelativePath] = Get-FileSha256 -Path $SourceFile
}

$RuntimeMatchesSource = $RuntimeExists -and $ManifestExists

if ($RuntimeMatchesSource) {
    foreach ($RelativePath in $ManagedRelativePaths) {
        $InstalledFile = Join-Path -Path $RuntimeDirectory -ChildPath $RelativePath

        if (-not (Test-Path -LiteralPath $InstalledFile -PathType Leaf)) {
            $RuntimeMatchesSource = $false
            break
        }

        if (-not $OldManifest.Files.Contains($RelativePath) -or
            [string]$OldManifest.Files[$RelativePath] -ne $SourceHashes[$RelativePath]) {
            $RuntimeMatchesSource = $false
            break
        }

        if ((Get-FileSha256 -Path $InstalledFile) -ne $SourceHashes[$RelativePath]) {
            $RuntimeMatchesSource = $false
            break
        }
    }
}

if ($LoaderIsExact -and $RuntimeMatchesSource) {
    Write-Host 'The PowerShell profile runtime is already up to date.' -ForegroundColor Green
    Write-Host "Loader:  $ProfilePath"
    Write-Host "Runtime: $RuntimeDirectory"
    return
}

$Operation = if ($ProfileExists) {
    'Back up and install/update the stable PowerShell profile'
}
else {
    'Install the stable PowerShell profile'
}

if (-not $PSCmdlet.ShouldProcess($ProfilePath, $Operation)) {
    return
}

# ============================================================
# Recheck Profile Destination
# ============================================================

if ((Test-Path -LiteralPath $ProfilePath -PathType Leaf) -ne $ProfileExists) {
    throw 'The profile destination changed during inspection. Run the installer again.'
}

if ($ProfileExists) {
    $RecheckedContent = Get-Content -LiteralPath $ProfilePath -Raw

    if (-not [string]::Equals(
        $RecheckedContent,
        $ExistingProfileContent,
        [System.StringComparison]::Ordinal
    )) {
        throw 'The profile changed during inspection. No files were installed.'
    }
}

# ============================================================
# Prepare Verified Backup
# ============================================================

$BackupDirectory = $null
$BackupFiles = @()

if ($ProfileExists -or $RuntimeExists) {
    $BackupDirectory = Get-UniqueBackupDirectory -ParentPath $ProfileDirectory
    New-Item -Path $BackupDirectory -ItemType Directory -Force | Out-Null

    if ($ProfileExists) {
        $BackupLoaderPath = Join-Path -Path $BackupDirectory -ChildPath 'Microsoft.PowerShell_profile.ps1'
        Copy-Item -LiteralPath $ProfilePath -Destination $BackupLoaderPath

        if ((Get-FileSha256 -Path $ProfilePath) -ne (Get-FileSha256 -Path $BackupLoaderPath)) {
            throw 'Profile loader backup verification failed.'
        }

        $BackupFiles += [pscustomobject]@{
            Original = $ProfilePath
            Backup   = $BackupLoaderPath
        }
    }

    if ($RuntimeExists -and $OldManifest) {
        foreach ($RelativePath in $OldManifest.Files.Keys) {
            $RelativePath = [string]$RelativePath
            $InstalledFile = Join-Path -Path $RuntimeDirectory -ChildPath $RelativePath

            if (Test-Path -LiteralPath $InstalledFile -PathType Leaf) {
                $BackupFile = Join-Path -Path $BackupDirectory -ChildPath $RelativePath
                New-Item -Path (Split-Path -Path $BackupFile -Parent) -ItemType Directory -Force |
                    Out-Null
                Copy-Item -LiteralPath $InstalledFile -Destination $BackupFile

                if ((Get-FileSha256 -Path $InstalledFile) -ne (Get-FileSha256 -Path $BackupFile)) {
                    throw "Backup verification failed for: $InstalledFile"
                }

                $BackupFiles += [pscustomobject]@{
                    Original = $InstalledFile
                    Backup   = $BackupFile
                }
            }
        }
    }

    if ($ManifestExists) {
        $BackupManifestPath = Join-Path -Path $BackupDirectory -ChildPath '.pwsh-config-manifest.json'
        Copy-Item -LiteralPath $ManifestPath -Destination $BackupManifestPath

        if ((Get-FileSha256 -Path $ManifestPath) -ne (Get-FileSha256 -Path $BackupManifestPath)) {
            throw 'Manifest backup verification failed.'
        }

        $BackupFiles += [pscustomobject]@{
            Original = $ManifestPath
            Backup   = $BackupManifestPath
        }
    }
}

# ============================================================
# Stage Runtime Files
# ============================================================

$StagingDirectory = Join-Path -Path $ProfileDirectory -ChildPath (
    '.pwsh-config-stage.{0}' -f [guid]::NewGuid().ToString('N')
)

New-Item -Path $StagingDirectory -ItemType Directory -Force | Out-Null

$NewManifestFiles = @{}

try {
    foreach ($RelativePath in $ManagedRelativePaths) {
        $SourceFile = Join-Path -Path $ProjectRoot -ChildPath $RelativePath
        $StagedFile = Join-Path -Path $StagingDirectory -ChildPath $RelativePath

        New-Item -Path (Split-Path -Path $StagedFile -Parent) -ItemType Directory -Force |
            Out-Null

        Copy-Item -LiteralPath $SourceFile -Destination $StagedFile
        $NewManifestFiles[$RelativePath] = Get-FileSha256 -Path $StagedFile
    }

    $Manifest = @{
        Project        = 'hetfs/pwsh-config'
        Version        = 1
        InstalledAt    = (Get-Date).ToString('o')
        SourceRepository = 'https://github.com/hetfs/pwsh-config'
        Files          = $NewManifestFiles
    }

    $ManifestJson = $Manifest | ConvertTo-Json -Depth 5
    $StagedManifestPath = Join-Path -Path $StagingDirectory -ChildPath '.pwsh-config-manifest.json'

    [System.IO.File]::WriteAllText(
        $StagedManifestPath,
        $ManifestJson,
        [System.Text.UTF8Encoding]::new($false)
    )

    # ========================================================
    # Commit Runtime and Loader
    # ========================================================

    $CommittedPaths = @()
    $ManifestCommitted = $false
    $LoaderCommitted = $false

    try {
        foreach ($RelativePath in $ManagedRelativePaths) {
            $StagedFile = Join-Path -Path $StagingDirectory -ChildPath $RelativePath
            $DestinationFile = Join-Path -Path $RuntimeDirectory -ChildPath $RelativePath

            New-Item -Path (Split-Path -Path $DestinationFile -Parent) -ItemType Directory -Force |
                Out-Null

            $HadOriginal = Test-Path -LiteralPath $DestinationFile -PathType Leaf

            if ($HadOriginal) {
                $CurrentHash = Get-FileSha256 -Path $DestinationFile
                $KnownHash = $null

                if ($OldManifest -and $OldManifest.Files.Contains($RelativePath)) {
                    $KnownHash = [string]$OldManifest.Files[$RelativePath]
                }

                if ($null -eq $KnownHash -or $CurrentHash -ne $KnownHash) {
                    throw "Refusing to replace an unmanaged or modified runtime file: $DestinationFile"
                }
            }

            [System.IO.File]::Copy($StagedFile, $DestinationFile, $true)

            $CommittedPaths += [pscustomobject]@{
                Path        = $DestinationFile
                HadOriginal = $HadOriginal
            }
        }

        # Commit the manifest after all managed runtime files.
        $StagedManifest = Get-Content -LiteralPath $StagedManifestPath -Raw
        Write-AtomicTextFile -Path $ManifestPath -Content $StagedManifest
        $ManifestCommitted = $true

        # Install the stable loader last.
        Write-AtomicTextFile -Path $ProfilePath -Content $LoaderContent
        $LoaderCommitted = $true
    }
    catch {
        $CommitError = $_

        # Restore runtime files that were replaced.
        foreach ($Committed in $CommittedPaths) {
            $BackupRecord = $BackupFiles |
                Where-Object { $_.Original -eq $Committed.Path } |
                Select-Object -First 1

            if ($Committed.HadOriginal -and $null -ne $BackupRecord) {
                Copy-Item -LiteralPath $BackupRecord.Backup -Destination $Committed.Path -Force
            }
            elseif (-not $Committed.HadOriginal -and
                (Test-Path -LiteralPath $Committed.Path -PathType Leaf)) {
                Remove-Item -LiteralPath $Committed.Path -Force
            }
        }

        # Restore or remove the manifest as appropriate.
        if ($ManifestCommitted) {
            if ($ManifestExists) {
                $ManifestBackup = Join-Path -Path $BackupDirectory -ChildPath '.pwsh-config-manifest.json'
                Copy-Item -LiteralPath $ManifestBackup -Destination $ManifestPath -Force
            }
            elseif (Test-Path -LiteralPath $ManifestPath -PathType Leaf) {
                Remove-Item -LiteralPath $ManifestPath -Force
            }
        }

        # Restore or remove the stable loader as appropriate.
        if ($LoaderCommitted) {
            if ($ProfileExists) {
                $LoaderBackup = $BackupFiles |
                    Where-Object { $_.Original -eq $ProfilePath } |
                    Select-Object -First 1

                if ($null -ne $LoaderBackup) {
                    Copy-Item -LiteralPath $LoaderBackup.Backup -Destination $ProfilePath -Force
                }
            }
            elseif (Test-Path -LiteralPath $ProfilePath -PathType Leaf) {
                Remove-Item -LiteralPath $ProfilePath -Force
            }
        }

        throw "Installation failed and rollback was attempted: $($CommitError.Exception.Message)"
    }
}
finally {
    if (Test-Path -LiteralPath $StagingDirectory -PathType Container) {
        Remove-Item -LiteralPath $StagingDirectory -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# ============================================================
# Verify Installation
# ============================================================

$InstalledLoader = Get-Content -LiteralPath $ProfilePath -Raw

if (-not [string]::Equals(
    (ConvertTo-NormalizedText -Text $InstalledLoader),
    (ConvertTo-NormalizedText -Text $LoaderContent),
    [System.StringComparison]::Ordinal
)) {
    throw "Stable profile loader verification failed: $ProfilePath"
}

foreach ($RelativePath in $ManagedRelativePaths) {
    $InstalledFile = Join-Path -Path $RuntimeDirectory -ChildPath $RelativePath

    if (-not (Test-Path -LiteralPath $InstalledFile -PathType Leaf)) {
        throw "Runtime deployment verification failed: $InstalledFile"
    }

    if ((Get-FileSha256 -Path $InstalledFile) -ne $NewManifestFiles[$RelativePath]) {
        throw "Runtime file hash verification failed: $InstalledFile"
    }
}

$InstalledManifest = Get-Content -LiteralPath $ManifestPath -Raw |
    ConvertFrom-Json -AsHashtable

if ($InstalledManifest.Project -ne 'hetfs/pwsh-config') {
    throw "Installed manifest verification failed: $ManifestPath"
}

Write-Host ''
Write-Host 'PowerShell profile runtime installed successfully.' -ForegroundColor Green
Write-Host "Loader:  $ProfilePath"
Write-Host "Runtime: $RuntimeDirectory"

if ($BackupDirectory) {
    Write-Host "Backup:  $BackupDirectory"
}

Write-Host ''
Write-Host 'Preserved: HETFSCustom.ps1, Modules, Scripts, and other user files.'
Write-Host 'Restart PowerShell to load the installed profile.'
